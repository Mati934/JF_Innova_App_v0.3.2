import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/database/database_helper.dart';
import '../../../../core/services/user_session.dart';
// Nombres de centros, servicios y embarcaciones se guardan con la regla de nombres (igual que el dashboard).
import '../../../../core/utils/nombre_propio.dart';
import '../../../sync/services/sync_service.dart';
import '../../data/maestros_remotos.dart';
import '../../domain/maestros_reglas.dart';

/// Resultado de guardar o eliminar un dato maestro. [pendiente]: quedó guardado solo en el teléfono (sin conexión).
typedef ResultadoMaestro = ({bool ok, bool pendiente, String mensaje});

/// Datos Maestros (centros, contratistas y embarcaciones).
///
/// Para que no haya información atrasada:
/// - Al abrir se muestra lo del teléfono y en seguida se actualiza desde Supabase (primero sube lo pendiente).
/// - Crear, editar y eliminar van directo a Supabase y luego al teléfono. Solo si no hay conexión se guarda en el
///   teléfono con `subido = 0` y lo sube el sync.
/// - Antes de guardar se revisan duplicados (mismas reglas que los índices únicos de Supabase).
class AdminCrudController extends ChangeNotifier {
  final _db = DatabaseHelper.instance;
  final _syncService = SyncService();
  final _remotos = MaestrosRemotos();
  bool _disposed = false;

  List<Map<String, dynamic>> areas = [];
  List<Map<String, dynamic>> centros = [];
  List<Map<String, dynamic>> contratistas = [];
  List<Map<String, dynamic>> embarcaciones = [];
  bool isLoading = true;

  /// Actualizando desde Supabase (subida de pendientes + descarga).
  bool actualizando = false;
  DateTime? actualizadoEn;

  /// La última actualización no llegó al servidor.
  bool sinConexion = false;

  /// Error al subir registros guardados sin conexión.
  String? lastSyncError;

  // O(1) lookup caches
  Map<String, String> _areaNombreCache = {};
  Map<String, String> _contratistaNombreCache = {};

  AdminCrudController() {
    _iniciar();
  }

  Future<void> _iniciar() async {
    await cargarCatalogos();
    await actualizarDesdeServidor();
  }

  /// Registros guardados sin conexión que aún no llegan a Supabase.
  int get pendientes => [
    ...centros,
    ...contratistas,
    ...embarcaciones,
  ].where((r) => (r['subido'] as int? ?? 1) == 0).length;

  List<Map<String, dynamic>> lista(String tabla) => switch (tabla) {
    'centros' => centros,
    'contratistas' => contratistas,
    'embarcaciones' => embarcaciones,
    _ => throw ArgumentError('Tabla no soportada: $tabla'),
  };

  void _rebuildCaches() {
    _areaNombreCache = {
      for (var a in areas) a['id'] as String: a['nombre'] as String? ?? '',
    };
    _contratistaNombreCache = {
      for (var c in contratistas)
        c['id'] as String: c['nombre'] as String? ?? '',
    };
  }

  Future<void> cargarCatalogos({bool mostrarCarga = true}) async {
    if (mostrarCarga) {
      isLoading = true;
      _safeNotify();
    }

    try {
      final empresaId = UserSession().empresaId;
      final results = await Future.wait([
        empresaId != null ? _db.getAreasByEmpresa(empresaId) : _db.getAreas(),
        _db.getAllCentros(),
        _db.getContratistas(),
        _db.getAllEmbarcaciones(),
      ]);
      final areasResult = results[0];
      // Fallback: si empresa_areas no tiene datos aún, cargar todas
      areas = areasResult.isNotEmpty ? areasResult : await _db.getAreas();
      centros = results[1];
      contratistas = results[2];
      embarcaciones = results[3];
      _rebuildCaches();
    } catch (e) {
      debugPrint('Error cargando catalogos admin: $e');
    } finally {
      isLoading = false;
      _safeNotify();
    }
  }

  /// Sube lo pendiente y descarga centros, contratistas y embarcaciones de Supabase.
  Future<void> actualizarDesdeServidor() async {
    if (actualizando) return;
    actualizando = true;
    _safeNotify();
    await _enSerie(() async {
      try {
        await _subirPendientes();
        await _descargar(const ['centros', 'contratistas', 'embarcaciones']);
        sinConexion = false;
        actualizadoEn = DateTime.now();
      } catch (e) {
        debugPrint('Datos maestros: no se pudo actualizar desde Supabase: $e');
        sinConexion = true;
      } finally {
        actualizando = false;
        await cargarCatalogos(mostrarCarga: false);
      }
    });
  }

  /// Descargas y escrituras van de a una: así una descarga que leyó el servidor antes de un guardado no lo pisa
  /// con datos viejos al terminar.
  Future<void> _cola = Future.value();

  Future<T> _enSerie<T>(Future<T> Function() tarea) {
    final resultado = _cola.then((_) => tarea());
    _cola = resultado.then((_) {}, onError: (_) {});
    return resultado;
  }

  Future<void> _descargar(List<String> tablas) async {
    final datos = await Future.wait(tablas.map(_remotos.descargar));
    for (var i = 0; i < tablas.length; i++) {
      // Lo guardado sin conexión (subido = 0) no se pisa con la versión del servidor: espera a subirse.
      final pendientes = {
        for (final r in await _db.getPendingMasterData(tablas[i])) r['id'],
      };
      final filas = [
        for (final r in datos[i])
          if (!pendientes.contains(r['id'])) r,
      ];
      // guardarMaestros no toca nada con lista vacía y no borra lo pendiente.
      await _db.guardarMaestros(tablas[i], filas);
    }
  }

  Future<void> _subirPendientes() async {
    if (pendientes == 0) {
      lastSyncError = null;
      return;
    }
    final resultados = await _syncService.sincronizarMaestros();
    final fallidos = <String>[];
    String? detalle;
    for (final entry in resultados.entries) {
      if (entry.value.fallidos > 0) {
        fallidos.add(_tituloTabla(entry.key));
        detalle ??= entry.value.ultimoError;
      }
    }
    lastSyncError = fallidos.isEmpty
        ? null
        : 'No se pudieron subir ${fallidos.join(", ")} guardados sin conexión. '
              '${_mensajeAmigable(detalle)}';
  }

  /// Crea ([id] null) o edita un centro, contratista o embarcación.
  ///
  /// [datos]: `nombre` y, según la tabla, `area_id`, `rut` (normalizado) o `contratista_id` y `matricula`.
  Future<ResultadoMaestro> guardar(
    String tabla,
    Map<String, dynamic> datos, {
    String? id,
  }) => _enSerie(() => _guardar(tabla, datos, id: id));

  Future<ResultadoMaestro> _guardar(
    String tabla,
    Map<String, dynamic> datos, {
    String? id,
  }) async {
    final esNuevo = id == null;
    final fila = <String, dynamic>{...datos};
    fila['nombre'] = esNuevo
        ? nombrePropio(datos['nombre'] as String)
        : await _nombreAlEditar(tabla, id, datos['nombre'] as String);
    for (final c in const ['rut', 'matricula']) {
      if (fila.containsKey(c)) {
        final v = (fila[c] as String?)?.trim();
        fila[c] = (v == null || v.isEmpty) ? null : v;
      }
    }

    final dup = buscarDuplicado(tabla, lista(tabla), fila, excluirId: id);
    if (dup != null) return (ok: false, pendiente: false, mensaje: dup.motivo);

    final filaId = id ?? const Uuid().v4();
    // Contratista nuevo sin RUT: Supabase exige rut NOT NULL y único.
    if (tabla == 'contratistas' && esNuevo && fila['rut'] == null) {
      fila['rut'] = 'PENDIENTE-${filaId.substring(0, 8)}';
    }
    // Al editar un contratista sin escribir RUT se conserva el que tenía.
    if (tabla == 'contratistas' && !esNuevo && fila['rut'] == null) {
      fila.remove('rut');
    }

    try {
      if (esNuevo) {
        await _remotos.insertar(tabla, {...fila, 'id': filaId});
      } else if (!await _remotos.actualizar(tabla, filaId, fila)) {
        if (await _remotos.existe(tabla, filaId)) {
          // Existe pero el update no tocó filas: las políticas no dejan editarlo.
          return (
            ok: false,
            pendiente: false,
            mensaje: 'Sin permisos en el servidor para editar este registro.',
          );
        }
        // Se había creado sin conexión y nunca se subió: se crea completo.
        final previa = lista(
          tabla,
        ).firstWhere((r) => r['id'] == filaId, orElse: () => const {});
        await _remotos.insertar(tabla, {
          for (final c in DatabaseHelper.columnasMaestro[tabla]!)
            c: fila.containsKey(c) ? fila[c] : previa[c],
          'id': filaId,
        });
      }
      await _guardarLocal(tabla, filaId, fila, subido: true);
      return (
        ok: true,
        pendiente: false,
        mensaje: esNuevo
            ? '"${fila['nombre']}" agregado.'
            : '"${fila['nombre']}" actualizado.',
      );
    } catch (e) {
      if (esErrorDeRed(e)) {
        await _guardarLocal(tabla, filaId, fila, subido: false);
        sinConexion = true;
        _safeNotify();
        return (
          ok: true,
          pendiente: true,
          mensaje:
              'Guardado sin conexión. Se subirá cuando vuelva la señal (puede '
              'chocar con uno que otra persona agregue mientras tanto).',
        );
      }
      if (esErrorDuplicado(e)) {
        // Otro usuario lo agregó y este teléfono no lo tenía: se actualiza la lista y se dice cuál es.
        try {
          await _descargar([tabla]);
          await cargarCatalogos(mostrarCarga: false);
        } catch (_) {}
        final real = buscarDuplicado(tabla, lista(tabla), fila, excluirId: id);
        return (
          ok: false,
          pendiente: false,
          mensaje:
              '${real?.motivo ?? 'Ya existe un registro con esos datos.'} '
              'Lo agregó otra persona; la lista ya se actualizó.',
        );
      }
      debugPrint('Error guardando $tabla: $e');
      return (ok: false, pendiente: false, mensaje: _mensajeAmigable('$e'));
    }
  }

  Future<void> _guardarLocal(
    String tabla,
    String id,
    Map<String, dynamic> fila, {
    required bool subido,
  }) async {
    final db = await _db.database;
    final previa = await db.query(
      tabla,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    await _db.guardarMaestroLocal(tabla, {
      if (previa.isNotEmpty) ...previa.first,
      ...fila,
      'id': id,
    }, subido: subido);
    await _recargarTabla(tabla);
  }

  /// Elimina en Supabase y luego en el teléfono. Sin conexión no se elimina (si no, volvería en la siguiente
  /// actualización). Si nunca se subió, el delete en Supabase no afecta nada y se borra igual del teléfono.
  Future<ResultadoMaestro> eliminar(String tabla, String id) =>
      _enSerie(() => _eliminar(tabla, id));

  Future<ResultadoMaestro> _eliminar(String tabla, String id) async {
    final fila = lista(
      tabla,
    ).firstWhere((r) => r['id'] == id, orElse: () => const {});
    try {
      await _remotos.eliminar(tabla, id);
      final db = await _db.database;
      await db.delete(tabla, where: 'id = ?', whereArgs: [id]);
      if (tabla == 'contratistas') {
        // En Supabase sus embarcaciones se borran en cascada (ON DELETE CASCADE).
        await db.delete(
          'embarcaciones',
          where: 'contratista_id = ?',
          whereArgs: [id],
        );
        await _recargarTabla('embarcaciones');
      }
      await _recargarTabla(tabla);
      return (
        ok: true,
        pendiente: false,
        mensaje: '"${fila['nombre']}" eliminado.',
      );
    } catch (e) {
      debugPrint('Error eliminando $tabla/$id: $e');
      if (esErrorDeRed(e)) {
        return (
          ok: false,
          pendiente: false,
          mensaje: 'Sin conexión: para eliminar hace falta internet.',
        );
      }
      if (esErrorEnUso(e)) {
        return (
          ok: false,
          pendiente: false,
          mensaje:
              'No se puede eliminar: está usado en informes o en otros datos. '
              'Puedes editarlo en vez de eliminarlo.',
        );
      }
      return (ok: false, pendiente: false, mensaje: _mensajeAmigable('$e'));
    }
  }

  /// Reload only the specific table that changed + its dependents.
  Future<void> _recargarTabla(String tabla) async {
    try {
      switch (tabla) {
        case 'centros':
          centros = await _db.getAllCentros();
          break;
        case 'contratistas':
          contratistas = await _db.getContratistas();
          _contratistaNombreCache = {
            for (var c in contratistas)
              c['id'] as String: c['nombre'] as String? ?? '',
          };
          break;
        case 'embarcaciones':
          embarcaciones = await _db.getAllEmbarcaciones();
          break;
      }
      _safeNotify();
    } catch (e) {
      debugPrint('Error recargando $tabla: $e');
    }
  }

  /// Al editar, la regla de nombres se aplica solo si se cambió el nombre: editar el RUT, la matrícula, el área o el
  /// servicio no reescribe un nombre que ya existe (ni choca con los índices únicos de Supabase por eso).
  Future<String> _nombreAlEditar(String tabla, String id, String nombre) async {
    final db = await _db.database;
    final filas = await db.query(
      tabla,
      columns: ['nombre'],
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    final actual = filas.isEmpty ? null : filas.first['nombre'] as String?;
    if (actual != null && actual.trim() == nombre.trim()) return actual;
    return nombrePropio(nombre);
  }

  static String _tituloTabla(String tabla) => switch (tabla) {
    'centros' => 'centros',
    'contratistas' => 'contratistas',
    'embarcaciones' => 'embarcaciones',
    _ => tabla,
  };

  String _mensajeAmigable(String? error) {
    if (error == null) return 'Inténtalo de nuevo.';
    final msg = error.toLowerCase();
    if (esErrorDeRed(error)) return 'Sin conexión a internet.';
    if (msg.contains('permission') ||
        msg.contains('rls') ||
        msg.contains('policy') ||
        msg.contains('42501')) {
      return 'Sin permisos en el servidor.';
    }
    if (esErrorDuplicado(error)) {
      return 'Ya existe un registro con esos datos en el servidor.';
    }
    return 'Inténtalo de nuevo.';
  }

  /// Carga la lista de usuarios desde SQLite para mostrar en panel admin
  Future<List<Map<String, dynamic>>> getUsuarios() async {
    final db = await _db.database;
    return await db.rawQuery('''
      SELECT u.id, u.nombre_completo, u.email, u.nombre_rol, e.nombre as empresa_nombre
      FROM usuarios u
      LEFT JOIN empresas e ON e.id = u.empresa_id
      ORDER BY u.nombre_completo ASC
    ''');
  }

  /// Elimina un usuario de Supabase Auth y de la tabla local.
  /// Requiere backend seguro. No debe ejecutarse desde el cliente Flutter.
  Future<String?> deleteUser(String userId) async {
    return 'La eliminacion de usuarios requiere un backend seguro y fue deshabilitada en la app cliente.';
  }

  String? getAreaNombre(String areaId) => _areaNombreCache[areaId];

  String? getContratistaNombre(String contratistaId) =>
      _contratistaNombreCache[contratistaId];

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }
}
