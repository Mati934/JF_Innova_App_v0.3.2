import 'package:sqflite/sqflite.dart';

import '../../../core/database/database_helper.dart';
import '../domain/lavado_redes_models.dart';
import '../domain/sugerencias_lavado.dart';

/// Fichas de lavado de redes en SQLite. Los borradores viven solo en el
/// teléfono: suben cuando se finalizan.
class LavadoRedesRepository {
  final DatabaseHelper _db;
  LavadoRedesRepository({DatabaseHelper? db})
    : _db = db ?? DatabaseHelper.instance;

  static const tFichas = 'lavado_redes_fichas_pendientes';
  static const tOperarios = 'lavado_redes_operarios_pendientes';
  static const tDetalle = 'lavado_redes_detalle_pendientes';
  static const tSugerencias = 'lavado_redes_sugerencias';

  /// Guarda la ficha completa y la deja pendiente de subir.
  Future<void> guardar(FichaLavado f) async {
    final db = await _db.database;
    await db.transaction((txn) async {
      await txn.insert(tFichas, {
        ...f.toRow(),
        'subido': 0,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await txn.delete(tOperarios, where: 'ficha_id = ?', whereArgs: [f.id]);
      await txn.delete(tDetalle, where: 'ficha_id = ?', whereArgs: [f.id]);
      for (var i = 0; i < f.operarios.length; i++) {
        await txn.insert(tOperarios, f.operarios[i].toRow(f.id, i));
      }
      for (var i = 0; i < f.redes.length; i++) {
        await txn.insert(tDetalle, f.redes[i].toRow(f.id, i));
      }
    });
  }

  Future<FichaLavado?> getFicha(String id) async {
    final db = await _db.database;
    final rows = await db.query(tFichas, where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : _armar(db, rows.first);
  }

  Future<FichaLavado> _armar(Database db, Map<String, dynamic> row) async {
    Future<List<Map<String, dynamic>>> hijos(String tabla) => db.query(
      tabla,
      where: 'ficha_id = ?',
      whereArgs: [row['id']],
      orderBy: 'orden',
    );
    return FichaLavado.fromRow(
      row,
      operarios: (await hijos(tOperarios)).map(OperarioLavado.fromRow).toList(),
      redes: (await hijos(tDetalle)).map(RedLavada.fromRow).toList(),
    );
  }

  /// Borradores del usuario para la lista de Inicio (sin las firmas).
  Future<List<Map<String, dynamic>>> getBorradores(String? usuarioId) async {
    final db = await _db.database;
    return db.query(
      tFichas,
      columns: ['id', 'centro_nombre', 'fecha_realizacion', 'created_at'],
      where: 'estado_final = ? AND usuario_id = ?',
      whereArgs: [LavadoEstado.borrador, usuarioId ?? ''],
    );
  }

  /// Un borrador nunca llegó a Supabase: se borra del teléfono y listo.
  Future<void> eliminarBorrador(String id) async {
    final db = await _db.database;
    await db.transaction((txn) async {
      final n = await txn.delete(
        tFichas,
        where: 'id = ? AND estado_final = ?',
        whereArgs: [id, LavadoEstado.borrador],
      );
      if (n == 0) return;
      await txn.delete(tOperarios, where: 'ficha_id = ?', whereArgs: [id]);
      await txn.delete(tDetalle, where: 'ficha_id = ?', whereArgs: [id]);
    });
  }

  /// Finalizadas que todavía no suben, con el formato del Historial.
  Future<List<Map<String, dynamic>>> getHistorialPendiente(
    String? usuarioId,
  ) async {
    final db = await _db.database;
    final rows = await db.query(
      tFichas,
      where: 'estado_final = ? AND subido = 0 AND usuario_id = ?',
      whereArgs: [LavadoEstado.finalizado, usuarioId ?? ''],
    );
    return [
      for (final r in rows)
        await _armar(db, r).then(
          (f) => {
            'id': f.id,
            'modulo': 'Lavado de redes',
            'tipo_registro': kLavadoRedesModulo,
            'estado': f.estadoFinal,
            'ubicacion': f.centro,
            'fecha_realizacion':
                '${FichaLavado.fechaIso(f.fecha)}T${f.horaIngreso}:00',
            'numero_reporte': f.correlativo,
            'pdf_url': f.pdfUrl,
            'inspector_nombre': f.firmaServicioNombre,
            'usuario_id': f.usuarioId,
            'detalle': f.detalleHistorial,
            'subido': 0,
          },
        ),
    ];
  }

  Future<bool> moduloHabilitado(String empresaId) async {
    final db = await _db.database;
    final rows = await db.query(
      'empresa_modulos',
      where: 'empresa_id = ? AND modulo_key = ? AND habilitado = 1',
      whereArgs: [empresaId, kLavadoRedesModulo],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<void> guardarSugerencias(String empresaId, String json) async {
    final db = await _db.database;
    await db.insert(tSugerencias, {
      'empresa_id': empresaId,
      'json': json,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Manda lo que aún no sube de este teléfono, después lo de Supabase (todos
  /// los teléfonos) y al final lo ya subido de este teléfono, por si nunca se
  /// pudo descargar.
  Future<SugerenciasLavado> getSugerencias(String? empresaId) async {
    if (empresaId == null) return const SugerenciasLavado();
    final db = await _db.database;
    final cache = await db.query(
      tSugerencias,
      where: 'empresa_id = ?',
      whereArgs: [empresaId],
    );
    final remotas = cache.isEmpty
        ? const SugerenciasLavado()
        : SugerenciasLavado.fromJson(cache.first['json']);
    return (await _locales(
      db,
      empresaId,
      0,
    )).unir(remotas).unir(await _locales(db, empresaId, 1));
  }

  Future<SugerenciasLavado> _locales(
    Database db,
    String empresaId,
    int subido,
  ) async {
    const donde = 'f.empresa_id = ? AND f.estado_final = ? AND f.subido = ?';
    const orden = 'f.fecha_realizacion DESC, f.created_at DESC';
    final args = [empresaId, LavadoEstado.finalizado, subido];
    final fichas = await db.rawQuery(
      'SELECT f.centro_nombre, f.firma_centro_nombre FROM $tFichas f '
      'WHERE $donde ORDER BY $orden',
      args,
    );
    final personas = await db.rawQuery(
      'SELECT o.rut, o.nombre FROM $tOperarios o '
      'JOIN $tFichas f ON f.id = o.ficha_id WHERE $donde ORDER BY $orden',
      args,
    );
    final codigos = await db.rawQuery(
      'SELECT f.centro_nombre AS centro, d.jaula, d.tipo_red AS tipo, '
      'd.parte, d.codigo_red AS codigo FROM $tDetalle d '
      'JOIN $tFichas f ON f.id = d.ficha_id '
      'WHERE $donde AND d.jaula IS NOT NULL AND d.codigo_red IS NOT NULL '
      'ORDER BY $orden',
      args,
    );
    return const SugerenciasLavado().unir(
      SugerenciasLavado(
        centros: [for (final f in fichas) '${f['centro_nombre']}'],
        personas: [
          for (final p in personas)
            (rut: '${p['rut']}', nombre: '${p['nombre']}'),
        ],
        firmantes: [
          for (final f in fichas)
            (
              centro: '${f['centro_nombre']}',
              nombre: '${f['firma_centro_nombre']}',
            ),
        ],
        codigos: codigos,
      ),
    );
  }
}
