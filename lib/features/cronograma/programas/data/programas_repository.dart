// Acceso a Supabase del módulo Programa de trabajo (CRONOGRAMA_EMPRESAS). 100%
// online, como Tickets. Tablas: supabase_migration_cronograma_programas_v1.sql
// Borrado siempre lógico (eliminado = true / estado = 'ANULADO').

import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/database/database_helper.dart';
import '../../../../core/modules/module_registry.dart';
import '../../../../core/services/user_session.dart';
import '../domain/programa.dart';
import 'lector_pgr.dart';

/// La base no dejó hacer el cambio (RLS): ninguna fila afectada.
class SinPermiso implements Exception {
  const SinPermiso();
  @override
  String toString() => 'No tienes permiso para esta acción.';
}

class ProgramasRepository {
  final SupabaseClient _db;
  ProgramasRepository([SupabaseClient? db])
    : _db = db ?? Supabase.instance.client;

  String? get _uid => _db.auth.currentUser?.id;

  static const _selectPrograma =
      '*, cronograma_tareas(*, cronograma_tarea_metas(anio, mes, veces))';

  /// Programas visibles (no eliminados) con sus actividades, metas y
  /// cumplimientos válidos.
  Future<List<Programa>> listar() async {
    final rows = await _db
        .from('cronogramas')
        .select(_selectPrograma)
        .eq('eliminado', false)
        .eq('cronograma_tareas.eliminado', false)
        .order('fecha_inicio', ascending: false)
        .order('cliente_nombre');
    final programas = [
      for (final r in rows as List)
        Programa.fromMap(Map<String, dynamic>.from(r as Map)),
    ];
    await _completar(programas);
    return programas;
  }

  Future<Programa?> obtener(String id) async {
    final r = await _db
        .from('cronogramas')
        .select(_selectPrograma)
        .eq('id', id)
        .eq('cronograma_tareas.eliminado', false)
        .maybeSingle();
    if (r == null) return null;
    final p = Programa.fromMap(r);
    await _completar([p], detalle: true);
    return p;
  }

  /// Agrega cumplimientos válidos, nombres de usuarios y la última carga.
  Future<void> _completar(
    List<Programa> programas, {
    bool detalle = false,
  }) async {
    if (programas.isEmpty) return;
    final porId = {for (final p in programas) p.id: p};
    final ids = porId.keys.toList();

    final cumpl = <Map<String, dynamic>>[];
    for (final lote in _lotes(ids)) {
      cumpl.addAll(
        await _paginado(
          (desde, hasta) => _db
              .from('cronograma_cumplimientos')
              .select()
              .inFilter('cronograma_id', lote)
              .eq('estado', 'VALIDO')
              .order('id')
              .range(desde, hasta),
        ),
      );
    }
    final tareas = <String, TareaPrograma>{
      for (final p in programas)
        for (final t in p.tareas)
          if (t.id != null) t.id!: t,
    };
    final usuarios = <String>{};
    for (final c in cumpl) {
      final cu = Cumplimiento.fromMap(c);
      final p = porId[c['cronograma_id']];
      if (p == null || cu.clave < p.claveInicio || cu.clave > p.claveFin) {
        continue;
      }
      tareas[cu.tareaId]?.cumplimientos.add(cu);
      if (cu.usuarioId != null) usuarios.add(cu.usuarioId!);
    }
    for (final p in programas) {
      if (p.createdBy != null) usuarios.add(p.createdBy!);
      if (p.updatedBy != null) usuarios.add(p.updatedBy!);
    }

    if (detalle) {
      final imps = <Map<String, dynamic>>[];
      for (final lote in _lotes(ids)) {
        final rows = await _db
            .from('cronograma_importaciones')
            .select()
            .inFilter('cronograma_id', lote);
        imps.addAll([
          for (final r in rows as List) Map<String, dynamic>.from(r as Map),
        ]);
      }
      imps.sort((a, b) => '${b['created_at']}'.compareTo('${a['created_at']}'));
      for (final i in imps) {
        final p = porId[i['cronograma_id']];
        if (p == null) continue;
        p.cargasExcel++;
        if (p.ultimaImportacion == null) {
          final imp = Importacion.fromMap(Map<String, dynamic>.from(i));
          p.ultimaImportacion = imp;
          if (imp.usuarioId != null) usuarios.add(imp.usuarioId!);
        }
      }
      final empresas = programas
          .map((p) => p.clienteEmpresaId)
          .whereType<String>()
          .toSet();
      if (empresas.isNotEmpty) {
        final rows = await _db
            .from('empresas')
            .select('id, nombre')
            .inFilter('id', empresas.toList());
        final nombres = {
          for (final e in rows as List)
            (e as Map)['id']: e['nombre'] as String?,
        };
        for (final p in programas) {
          p.clienteEmpresaNombre = nombres[p.clienteEmpresaId];
        }
      }
    }

    if (usuarios.isNotEmpty) {
      final nombres = await nombresUsuarios(usuarios);
      for (final p in programas) {
        p.creadoPorNombre = nombres[p.createdBy];
        p.modificadoPorNombre = nombres[p.updatedBy];
        final imp = p.ultimaImportacion;
        if (imp != null) imp.usuarioNombre = nombres[imp.usuarioId];
        for (final t in p.tareas) {
          for (final c in t.cumplimientos) {
            c.usuarioNombre = nombres[c.usuarioId];
          }
        }
      }
    }
  }

  /// Supabase devuelve como máximo 1000 filas por consulta: se pide por
  /// páginas hasta agotar.
  static Future<List<Map<String, dynamic>>> _paginado(
    Future<List<dynamic>> Function(int desde, int hasta) consulta,
  ) async {
    const pagina = 1000;
    final out = <Map<String, dynamic>>[];
    for (var desde = 0; ; desde += pagina) {
      final rows = await consulta(desde, desde + pagina - 1);
      out.addAll([for (final r in rows) Map<String, dynamic>.from(r as Map)]);
      if (rows.length < pagina) return out;
    }
  }

  /// Lotes de ids para no superar el largo de URL (ver arreglo de Tickets).
  static Iterable<List<String>> _lotes(List<String> ids, [int n = 80]) sync* {
    for (var i = 0; i < ids.length; i += n) {
      yield ids.sublist(i, i + n > ids.length ? ids.length : i + n);
    }
  }

  /// Un UPDATE que RLS no deja hacer no da error: devuelve 0 filas.
  static void _exigirFila(List<dynamic> rows) {
    if (rows.isEmpty) throw const SinPermiso();
  }

  Future<Map<String, String>> nombresUsuarios(Set<String> ids) async {
    final out = <String, String>{};
    final lista = ids.toList();
    for (var i = 0; i < lista.length; i += 80) {
      final lote = lista.sublist(
        i,
        i + 80 > lista.length ? lista.length : i + 80,
      );
      final rows = await _db
          .from('usuarios')
          .select('id, nombre_completo, email')
          .inFilter('id', lote);
      for (final r in rows as List) {
        final m = r as Map;
        final n = (m['nombre_completo'] as String?)?.trim();
        out[m['id'] as String] = (n == null || n.isEmpty)
            ? (m['email'] as String? ?? 'Usuario')
            : n;
      }
    }
    return out;
  }

  /// Últimos cambios del programa (historial escrito por triggers).
  Future<List<CambioPrograma>> historial(String programaId) async {
    final rows = await _db
        .from('cronograma_cambios')
        .select('accion, detalle, usuario_id, created_at')
        .eq('cronograma_id', programaId)
        .order('created_at', ascending: false)
        .order('id', ascending: false)
        .limit(200);
    final lista = [
      for (final r in rows as List)
        CambioPrograma.fromMap((r as Map).cast<String, dynamic>()),
    ];
    final nombres = await nombresUsuarios({
      for (final c in lista)
        if (c.usuarioId != null) c.usuarioId!,
    });
    for (final c in lista) {
      c.usuarioNombre = nombres[c.usuarioId];
    }
    return lista;
  }

  /// Empresas del sistema, para vincular el cliente si existe.
  Future<List<({String id, String nombre})>> empresas() async {
    final rows = await _db
        .from('empresas')
        .select('id, nombre')
        .order('nombre');
    return [
      for (final r in rows as List)
        (id: (r as Map)['id'] as String, nombre: r['nombre'] as String? ?? ''),
    ];
  }

  /// Módulos habilitados para la empresa activa del usuario (copia local de
  /// `empresa_modulos`, igual que la pantalla de inicio). Null si no se puede
  /// saber (sin empresa o sin base local): entonces no se restringe nada.
  Future<Set<String>?> modulosHabilitados() async {
    try {
      final empresaId = UserSession().empresaId;
      if (empresaId == null) return null;
      final rows = await DatabaseHelper.instance.getModulosHabilitados(
        empresaId,
      );
      if (rows.isEmpty) return ModuleRegistry.defaultModuleKeys.toSet();
      return {
        for (final r in rows)
          if ((r['habilitado'] as int?) == 1) r['modulo_key'] as String,
      };
    } catch (_) {
      return null;
    }
  }

  Future<String> crearPrograma({
    required String cliente,
    String? clienteEmpresaId,
    required DateTime fechaInicio,
    required DateTime fechaFin,
    String? nombre,
  }) async {
    final r = await _db
        .from('cronogramas')
        .insert({
          'cliente_nombre': cliente.trim(),
          'cliente_empresa_id': clienteEmpresaId,
          'fecha_inicio': fechaIso(fechaInicio),
          'fecha_fin': fechaIso(fechaFin),
          if (nombre != null && nombre.trim().isNotEmpty)
            'nombre': nombre.trim(),
          'created_by': _uid,
        })
        .select('id')
        .single();
    return r['id'] as String;
  }

  Future<void> actualizarPrograma(
    String id, {
    required String cliente,
    String? clienteEmpresaId,
    required String nombre,
    required String codigo,
    required String version,
    required String elaboradoPor,
    required DateTime fechaInicio,
    required DateTime fechaFin,
  }) async {
    final rows = await _db
        .from('cronogramas')
        .update({
          'cliente_nombre': cliente.trim(),
          'cliente_empresa_id': clienteEmpresaId,
          'nombre': nombre.trim().isEmpty
              ? 'Programa de trabajo'
              : nombre.trim(),
          'codigo': _nulo(codigo),
          'version': _nulo(version),
          'elaborado_por': _nulo(elaboradoPor),
          'fecha_inicio': fechaIso(fechaInicio),
          'fecha_fin': fechaIso(fechaFin),
        })
        .eq('id', id)
        .select('id');
    _exigirFila(rows);
  }

  /// Borrado lógico del programa.
  Future<void> eliminarPrograma(String id) async {
    final rows = await _db
        .from('cronogramas')
        .update({
          'eliminado': true,
          'eliminado_at': DateTime.now().toUtc().toIso8601String(),
          'eliminado_por': _uid,
        })
        .eq('id', id)
        .select('id');
    _exigirFila(rows);
  }

  /// Carga las actividades de una hoja del Excel. Si [periodo] viene, primero
  /// cambia el período del programa a ese. Si [reemplazar], las actividades
  /// anteriores se eliminan (borrado lógico) recién al final, cuando las
  /// nuevas ya quedaron guardadas. Si algo falla antes de eso, lo creado por
  /// esta carga se elimina (lógico) y el período vuelve al anterior.
  Future<void> importarExcel({
    required Programa programa,
    required String archivo,
    required HojaPgr hoja,
    required bool conRealizado,
    required bool reemplazar,
    (DateTime, DateTime)? periodo,
    List<String> avisos = const [],
    Set<int> sinSeparar = const {},
  }) async {
    final inicio = periodo?.$1 ?? programa.fechaInicio;
    final fin = periodo?.$2 ?? programa.fechaFin;
    if (periodo != null) {
      final rows = await _db
          .from('cronogramas')
          .update({
            'fecha_inicio': fechaIso(inicio),
            'fecha_fin': fechaIso(fin),
          })
          .eq('id', programa.id)
          .select('id');
      _exigirFila(rows);
    }
    final claveInicio = claveDe(inicio);
    final nMeses = claveDe(fin) - claveInicio + 1;

    final ahora = DateTime.now().toUtc().toIso8601String();
    // La fila de la carga se inserta al final, solo si todo resultó: así una
    // carga fallida no queda registrada ni aparece en el historial.
    final importacionId = const Uuid().v4();

    var orden = reemplazar
        ? 0
        : programa.tareas.fold<int>(-1, (m, t) => t.orden > m ? t.orden : m) +
              1;
    final filasTareas = <Map<String, dynamic>>[];
    final metas = <Map<String, dynamic>>[];
    final cumplimientos = <Map<String, dynamic>>[];

    /// Fila de cronograma_tareas; las subtareas heredan los datos de su fila.
    Map<String, dynamic> filaTarea(
      FilaPgr f, {
      required String id,
      required String nombre,
      required TipoActividad tipo,
      required String? destino,
      bool esGrupo = false,
      String? padreId,
    }) => {
      'id': id,
      'cronograma_id': programa.id,
      'numero': padreId == null ? f.numero : null,
      'nombre': nombre,
      'tipo_actividad': tipo.valor,
      'tipo_cierre': destino == null
          ? TipoCierre.evidencia.valor
          : TipoCierre.modulo.valor,
      'modulo_key': destino,
      'responsable_texto': _nulo(f.responsable),
      'expuestos': _nulo(f.expuestos),
      'evidencia_esperada': _nulo(f.evidencia),
      'fecha_programada': esGrupo || f.fechaProgramada == null
          ? null
          : fechaIso(f.fechaProgramada!),
      // Subtarea: su detalle (paraParte; vacío salvo al agrupar por tipo).
      'detalle': _nulo(f.detalle),
      'orden': orden++,
      'origen': 'EXCEL',
      'importacion_id': importacionId,
      'created_by': _uid,
      if (esGrupo) 'es_grupo': true,
      if (padreId != null) 'tarea_padre_id': padreId,
      // Solo si viene: sin FRECUENCIA la carga funciona aunque falte la v3.
      if (!esGrupo && f.frecuencia != null) 'frecuencia': f.frecuencia!.valor,
    };

    /// Metas y realizado de la fila, para una actividad (no para un grupo).
    void metasYRealizado(FilaPgr f, String tareaId) {
      final u = ubicarFila(f, claveInicio, nMeses);
      for (final e in u.metas.entries) {
        metas.add({
          'tarea_id': tareaId,
          'anio': anioDe(e.key),
          'mes': mesDe(e.key),
          'veces': e.value.clamp(0, maxVecesMes),
        });
      }
      if (!conRealizado) return;
      for (final e in u.real.entries) {
        for (var k = 0; k < e.value; k++) {
          cumplimientos.add({
            'cronograma_id': programa.id,
            'tarea_id': tareaId,
            'anio': anioDe(e.key),
            'mes': mesDe(e.key),
            'tipo': TipoCumplimiento.importado.valor,
            'comentario': 'Importado del Excel ($archivo)',
            if (f.fechaRealizada != null)
              'realizado_at': f.fechaRealizada!.toUtc().toIso8601String(),
            'usuario_id': _uid,
          });
        }
      }
    }

    for (final f in hoja.filas) {
      final tareaId = const Uuid().v4();
      if (f.partes.isEmpty || sinSeparar.contains(f.fila)) {
        filasTareas.add(
          filaTarea(
            f,
            id: tareaId,
            nombre: f.nombre,
            tipo: f.tipo,
            destino: f.destino,
          ),
        );
        metasYRealizado(f, tareaId);
        continue;
      }
      // Fila con varias acciones: la fila es el grupo (sin metas propias) y
      // cada acción una subtarea con los meses de la fila o su frecuencia.
      filasTareas.add(
        filaTarea(
          f,
          id: tareaId,
          nombre: f.nombreGrupo,
          tipo: TipoActividad.otro,
          destino: null,
          esGrupo: true,
        ),
      );
      for (final pt in f.partes) {
        final subId = const Uuid().v4();
        // Cada subtarea con su frecuencia (línea de FRECUENCIA) y detalle.
        final sub = f.paraParte(pt);
        filasTareas.add(
          filaTarea(
            sub,
            id: subId,
            nombre: pt.nombre,
            tipo: pt.tipo,
            destino: pt.destino,
            padreId: tareaId,
          ),
        );
        metasYRealizado(sub, subId);
      }
    }

    // defaultToNull: false en los insert de varias filas: una columna que solo
    // traen algunas filas (es_grupo, tarea_padre_id, realizado_at) toma su
    // DEFAULT en las demás en vez de NULL (si no, viola NOT NULL).
    try {
      if (filasTareas.isNotEmpty) {
        await _db
            .from('cronograma_tareas')
            .insert(filasTareas, defaultToNull: false);
      }
      for (var i = 0; i < metas.length; i += 500) {
        await _db
            .from('cronograma_tarea_metas')
            .insert(
              metas.sublist(i, i + 500 > metas.length ? metas.length : i + 500),
              defaultToNull: false,
            );
      }
      for (var i = 0; i < cumplimientos.length; i += 500) {
        await _db
            .from('cronograma_cumplimientos')
            .insert(
              cumplimientos.sublist(
                i,
                i + 500 > cumplimientos.length ? cumplimientos.length : i + 500,
              ),
              defaultToNull: false,
            );
      }

      // Datos del documento: solo los que trae el Excel, sin borrar los demás.
      await _db
          .from('cronogramas')
          .update({
            if (hoja.nombreSinAnio.isNotEmpty) 'nombre': hoja.nombreSinAnio,
            if (hoja.codigo.trim().isNotEmpty) 'codigo': hoja.codigo.trim(),
            if (hoja.version.trim().isNotEmpty) 'version': hoja.version.trim(),
            if (hoja.elaboradoPor.trim().isNotEmpty)
              'elaborado_por': hoja.elaboradoPor.trim(),
            if (hoja.fecha != null) 'fecha_documento': fechaIso(hoja.fecha!),
            'origen': 'EXCEL',
          })
          .eq('id', programa.id);

      await _db.from('cronograma_importaciones').insert({
        'id': importacionId,
        'cronograma_id': programa.id,
        'archivo_nombre': archivo,
        'hoja': hoja.hoja,
        'filas_ok': hoja.filas.length,
        'filas_omitidas': hoja.omitidas,
        'con_realizado': conRealizado,
        'reemplazo': reemplazar,
        'avisos': [...hoja.avisos, ...avisos],
        'usuario_id': _uid,
      });
    } catch (_) {
      // Deshacer: las actividades creadas y lo realizado importado dejan de contar.
      try {
        final ids = [for (final t in filasTareas) t['id'] as String];
        for (var i = 0; i < ids.length; i += 80) {
          await _db
              .from('cronograma_cumplimientos')
              .update({
                'estado': 'ANULADO',
                'motivo_anulacion': 'Carga de Excel fallida',
                'anulado_por': _uid,
                'anulado_at': ahora,
              })
              .inFilter(
                'tarea_id',
                ids.sublist(i, i + 80 > ids.length ? ids.length : i + 80),
              )
              .eq('estado', 'VALIDO');
        }
      } catch (_) {}
      try {
        await _db
            .from('cronograma_tareas')
            .update({
              'eliminado': true,
              'eliminado_at': ahora,
              'eliminado_por': _uid,
            })
            .eq('importacion_id', importacionId);
      } catch (_) {}
      if (periodo != null) {
        try {
          await _db
              .from('cronogramas')
              .update({
                'fecha_inicio': fechaIso(programa.fechaInicio),
                'fecha_fin': fechaIso(programa.fechaFin),
              })
              .eq('id', programa.id);
        } catch (_) {}
      }
      rethrow;
    }

    if (reemplazar) {
      await _db
          .from('cronograma_tareas')
          .update({
            'eliminado': true,
            'eliminado_at': ahora,
            'eliminado_por': _uid,
          })
          .eq('cronograma_id', programa.id)
          .eq('eliminado', false)
          .neq('importacion_id', importacionId);
      // Las creadas a mano no tienen importacion_id (neq no las toma).
      await _db
          .from('cronograma_tareas')
          .update({
            'eliminado': true,
            'eliminado_at': ahora,
            'eliminado_por': _uid,
          })
          .eq('cronograma_id', programa.id)
          .eq('eliminado', false)
          .isFilter('importacion_id', null);
    }
  }

  /// Crea o actualiza una actividad y reescribe sus metas de los meses del
  /// período (las de fuera del período no se tocan).
  Future<void> guardarTarea(Programa programa, TareaPrograma t) async {
    final datos = {
      'numero': t.numero,
      'nombre': t.nombre.trim(),
      'tipo_actividad': t.tipo.valor,
      'responsable_texto': _nulo(t.responsable),
      'expuestos': _nulo(t.expuestos),
      'evidencia_esperada': _nulo(t.evidencia),
      'fecha_programada': t.fechaProgramada == null
          ? null
          : fechaIso(t.fechaProgramada!),
      'detalle': _nulo(t.detalle),
      'tipo_cierre': t.esGrupo
          ? TipoCierre.evidencia.valor
          : t.tipoCierre.valor,
      'modulo_key': !t.esGrupo && t.tipoCierre == TipoCierre.modulo
          ? t.moduloKey
          : null,
    };
    // es_grupo y tarea_padre_id solo se envían cuando importan: así una
    // actividad suelta se sigue guardando aunque falte la migración v2.
    final padre = t.esGrupo ? null : t.padreId;
    TareaPrograma? antes;
    for (final x in programa.tareas) {
      if (x.id != null && x.id == t.id) antes = x;
    }
    if (padre != null || antes?.padreId != null) {
      datos['tarea_padre_id'] = padre;
    }
    // Igual con la frecuencia (migración v3): solo si se usa o se quita.
    final frecuencia = t.esGrupo ? null : t.frecuencia;
    if (frecuencia != null || antes?.frecuencia != null) {
      datos['frecuencia'] = frecuencia?.valor;
    }
    // Días de una diaria (migración v4): solo si se eligió o ya tenía.
    final dias = frecuencia == Frecuencia.diaria ? t.diasSemana : null;
    if (dias != null || antes?.diasSemana != null) {
      datos['dias_semana'] = dias?.valor;
    }
    String id;
    if (t.id == null) {
      final r = await _db
          .from('cronograma_tareas')
          .insert({
            ...datos,
            if (t.esGrupo) 'es_grupo': true,
            'cronograma_id': programa.id,
            'orden': t.orden,
            'origen': 'MANUAL',
            'created_by': _uid,
          })
          .select('id')
          .single();
      id = r['id'] as String;
    } else {
      id = t.id!;
      final rows = await _db
          .from('cronograma_tareas')
          .update(datos)
          .eq('id', id)
          .select('id');
      _exigirFila(rows);
    }
    // Un grupo no tiene metas: cuentan las de sus subtareas.
    if (!t.esGrupo) {
      await _db.from('cronograma_tarea_metas').upsert([
        for (var i = 0; i < t.nMeses; i++)
          {
            'tarea_id': id,
            'anio': anioDe(t.clave(i)),
            'mes': mesDe(t.clave(i)),
            'veces': t.plan[i],
          },
      ], onConflict: 'tarea_id,anio,mes');
    }
    await _tocarPrograma(programa.id);
  }

  /// Marca el programa como modificado (el trigger pone updated_by), para que
  /// "Modificado por" refleje también los cambios en sus actividades.
  Future<void> _tocarPrograma(String programaId) async {
    try {
      await _db
          .from('cronogramas')
          .update({'updated_at': DateTime.now().toUtc().toIso8601String()})
          .eq('id', programaId);
    } catch (_) {
      // Solo informativo: no falla el guardado de la actividad.
    }
  }

  /// Borrado lógico de una actividad. Si es un grupo, también sus subtareas.
  Future<void> eliminarTarea(
    String tareaId, {
    String? programaId,
    bool esGrupo = false,
  }) async {
    final borrado = {
      'eliminado': true,
      'eliminado_at': DateTime.now().toUtc().toIso8601String(),
      'eliminado_por': _uid,
    };
    // Primero el grupo: si lo segundo falla, las subtareas quedan visibles
    // como actividades sueltas (no un grupo vacío con ellas ocultas).
    final rows = await _db
        .from('cronograma_tareas')
        .update(borrado)
        .eq('id', tareaId)
        .select('id');
    _exigirFila(rows);
    if (esGrupo) {
      await _db
          .from('cronograma_tareas')
          .update(borrado)
          .eq('tarea_padre_id', tareaId)
          .eq('eliminado', false);
    }
    if (programaId != null) await _tocarPrograma(programaId);
  }

  /// Registra un cumplimiento en el mes [mes] (índice del período); si trae
  /// archivo lo sube al bucket `evidencias` (carpeta
  /// `cronograma/<programa>/<tarea>/`). [registroId] = id del registro del
  /// módulo (ej. la actividad formativa), cuando se conoce.
  Future<void> registrarCumplimiento({
    required Programa programa,
    required TareaPrograma tarea,
    required int mes,
    required TipoCumplimiento tipo,
    String? comentario,
    Uint8List? archivo,
    String? archivoNombre,
    String? archivoMime,
    String? moduloKey,
    String? registroId,
  }) async {
    String? path, url;
    if (archivo != null) {
      final limpio = (archivoNombre ?? 'evidencia').replaceAll(
        RegExp(r'[^A-Za-z0-9._-]'),
        '_',
      );
      path =
          'cronograma/${programa.id}/${tarea.id}/${const Uuid().v4()}_$limpio';
      await _db.storage
          .from('evidencias')
          .uploadBinary(
            path,
            archivo,
            fileOptions: FileOptions(contentType: archivoMime, upsert: false),
          );
      url = _db.storage.from('evidencias').getPublicUrl(path);
    }
    final c = programa.clave(mes);
    await _db.from('cronograma_cumplimientos').insert({
      'cronograma_id': programa.id,
      'tarea_id': tarea.id,
      'anio': anioDe(c),
      'mes': mesDe(c),
      'tipo': tipo.valor,
      'comentario': _nulo(comentario ?? ''),
      'archivo_path': path,
      'archivo_url': url,
      'archivo_nombre': archivoNombre,
      'archivo_mime': archivoMime,
      'modulo_key': moduloKey,
      'registro_id': registroId,
      'usuario_id': _uid,
    });
  }

  /// Anula un cumplimiento (no se borra).
  Future<void> anularCumplimiento(String id, String motivo) async {
    final rows = await _db
        .from('cronograma_cumplimientos')
        .update({
          'estado': 'ANULADO',
          'motivo_anulacion': motivo.trim(),
          'anulado_por': _uid,
          'anulado_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', id)
        .select('id');
    _exigirFila(rows);
  }

  static String? _nulo(String s) => s.trim().isEmpty ? null : s.trim();
}
