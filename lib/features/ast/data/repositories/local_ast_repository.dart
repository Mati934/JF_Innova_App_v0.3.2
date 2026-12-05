import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../../../core/database/database_helper.dart';
import '../../domain/ast_hallazgo_vinculo.dart';
import '../../domain/models/ast_models.dart';

/// Repositorio local (SQLite) del módulo AST. Maneja la persistencia offline
/// de informes y hallazgos. El [SyncService] se encarga de subirlos a Supabase.
class LocalAstRepository {
  final DatabaseHelper _db;
  LocalAstRepository({DatabaseHelper? db})
    : _db = db ?? DatabaseHelper.instance;

  /// Inserta o actualiza un informe AST junto con sus hallazgos.
  /// Reescribe los hallazgos para mantener consistencia.
  Future<void> guardarInforme(
    AstInforme informe,
    List<AstHallazgo> hallazgos,
  ) async {
    final db = await _db.database;
    await db.transaction((txn) async {
      await txn.insert(
        'ast_informes_pendientes',
        _informeToRow(informe),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.delete(
        'ast_hallazgos_pendientes',
        where: 'informe_id = ?',
        whereArgs: [informe.id],
      );
      for (final h in hallazgos) {
        await txn.insert('ast_hallazgos_pendientes', {
          ...h.toMap(),
          'subido': 0,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  /// Marca el PDF generado localmente para que el sync lo suba.
  Future<void> setPdfPathLocal(String informeId, String pathLocal) async {
    final db = await _db.database;
    await db.update(
      'ast_informes_pendientes',
      {'pdf_path_local': pathLocal, 'subido': 0},
      where: 'id = ?',
      whereArgs: [informeId],
    );
  }

  /// Borradores AST (estado `En Progreso`) no eliminados, más recientes
  /// primero. Los informes finalizados ya NO se listan aquí: una vez subidos
  /// viven exclusivamente en el historial general (evita duplicar el registro
  /// en el módulo y en el historial).
  /// Incluye `num_hallazgos`: cantidad de hallazgos asociados a cada informe.
  Future<List<Map<String, dynamic>>> getBorradores() async {
    final db = await _db.database;
    return db.rawQuery('''
      SELECT i.*,
             (SELECT COUNT(*)
                FROM ast_hallazgos_pendientes h
               WHERE h.informe_id = i.id) AS num_hallazgos
        FROM ast_informes_pendientes i
       WHERE i.eliminado = 0
         AND i.estado_final = 'En Progreso'
       ORDER BY i.created_at DESC
    ''');
  }

  /// Devuelve la cabecera + hallazgos (clave `hallazgos`) para reabrir.
  Future<Map<String, dynamic>?> getInformeConHallazgosById(
    String informeId,
  ) async {
    final db = await _db.database;
    final rows = await db.query(
      'ast_informes_pendientes',
      where: 'id = ?',
      whereArgs: [informeId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final cabecera = Map<String, dynamic>.from(rows.first);
    final hallazgos = await db.query(
      'ast_hallazgos_pendientes',
      where: 'informe_id = ?',
      whereArgs: [informeId],
      orderBy: 'numero ASC',
    );
    cabecera['hallazgos'] = hallazgos;
    return cabecera;
  }

  Future<void> eliminarBorrador(String informeId) async {
    final db = await _db.database;
    await db.update(
      'ast_informes_pendientes',
      {'eliminado': 1, 'subido': 0},
      where: 'id = ?',
      whereArgs: [informeId],
    );
  }

  // --- Hallazgos pendientes para "Repetir hallazgo pendiente" ---------------

  /// Días hacia atrás en que se ofrecen hallazgos de AST propios que aún no
  /// tienen ticket (hechos offline o sin sincronizar).
  static const diasHallazgosLocales = 45;

  /// Hallazgos que el auditor puede marcar como "el mismo" en un AST del
  /// servicio [contratistaId]: los de tickets AST abiertos (caché que baja el
  /// sync) y los de sus AST finalizados en este teléfono que aún no tienen
  /// ticket. Nunca los del propio informe [excluirInformeId].
  Future<List<AstHallazgoAbierto>> getHallazgosAbiertos({
    required String contratistaId,
    String? empresaId,
    String? excluirInformeId,
    DateTime? ahora,
  }) async {
    final db = await _db.database;
    final cache = await db.query(
      'ast_hallazgos_abiertos',
      where: empresaId == null
          ? 'contratista_id = ?'
          : 'contratista_id = ? AND empresa_id = ?',
      whereArgs: [contratistaId, ?empresaId],
    );

    final conTicket = <String>{};
    final out = <AstHallazgoAbierto>[];
    for (final r in cache) {
      conTicket.add(r['hallazgo_id'] as String);
      final ids = r['ids_ocurrencias'] as String?;
      if (ids != null && ids.isNotEmpty) {
        try {
          conTicket.addAll((jsonDecode(ids) as List).map((e) => e.toString()));
        } catch (_) {}
      }
      if (r['estado'] == 'CERRADO') continue;
      out.add(
        AstHallazgoAbierto(
          hallazgoId: r['hallazgo_id'] as String,
          ticketId: r['ticket_id'] as String?,
          codigoTicket: r['codigo_ticket'] as String?,
          contratistaId: r['contratista_id'] as String?,
          embarcacionId: r['embarcacion_id'] as String?,
          titulo: (r['titulo'] as String?) ?? '',
          detalle: (r['detalle'] as String?) ?? '',
          tituloUltimo: r['titulo_ultimo'] as String?,
          fotoUrl: r['foto_url'] as String?,
          correlativo: r['ultimo_correlativo'] as String?,
          fecha: DateTime.tryParse(r['ultima_fecha']?.toString() ?? ''),
          ocurrencias: (r['ocurrencias'] as int?) ?? 1,
        ),
      );
    }

    final desde = (ahora ?? DateTime.now()).subtract(
      const Duration(days: diasHallazgosLocales),
    );
    final locales = await db.rawQuery(
      '''
      SELECT h.id, h.titulo, h.detalle, h.foto_path, i.id AS informe_id,
             i.correlativo, i.fecha_realizacion, i.contratista_id,
             i.embarcacion_id
        FROM ast_hallazgos_pendientes h
        JOIN ast_informes_pendientes i ON i.id = h.informe_id
       WHERE i.eliminado = 0
         AND i.estado_final = 'En Seguimiento'
         AND i.contratista_id = ?
         AND i.id <> ?
         AND i.fecha_realizacion >= ?
         AND h.repite_hallazgo_id IS NULL
       ORDER BY i.fecha_realizacion DESC, h.numero ASC
    ''',
      [contratistaId, excluirInformeId ?? '', desde.toIso8601String()],
    );
    for (final r in locales) {
      final id = r['id'] as String;
      if (conTicket.contains(id)) continue;
      final titulo = (r['titulo'] as String?) ?? '';
      final detalle = (r['detalle'] as String?) ?? '';
      if (AstVinculo.esVacio(titulo, detalle)) continue;
      out.add(
        AstHallazgoAbierto(
          hallazgoId: id,
          contratistaId: r['contratista_id'] as String?,
          embarcacionId: r['embarcacion_id'] as String?,
          titulo: titulo,
          detalle: detalle,
          fotoUrl: r['foto_path'] as String?,
          correlativo: r['correlativo'] as String?,
          fecha: DateTime.tryParse(r['fecha_realizacion']?.toString() ?? ''),
          local: true,
        ),
      );
    }
    return out;
  }

  /// Reemplaza la caché de hallazgos AST con ticket de [empresaId]. No se
  /// llama con una descarga fallida (así la caché anterior sigue sirviendo).
  Future<void> guardarCacheAbiertos(
    String empresaId,
    List<Map<String, dynamic>> filas,
  ) async {
    final db = await _db.database;
    await db.transaction((txn) async {
      await txn.delete(
        'ast_hallazgos_abiertos',
        where: 'empresa_id = ?',
        whereArgs: [empresaId],
      );
      for (final f in filas) {
        await txn.insert(
          'ast_hallazgos_abiertos',
          f,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  // --- Mappers --------------------------------------------------------------

  Map<String, dynamic> _informeToRow(AstInforme i) {
    return {
      'id': i.id,
      'usuario_id': i.usuarioId,
      'empresa_id': i.empresaId,
      'area_id': i.areaId,
      'centro_id': i.centroId,
      'contratista_id': i.contratistaId,
      'embarcacion_id': i.embarcacionId,
      'area_nombre': i.areaNombre,
      'centro_nombre': i.centroNombre,
      'contratista_nombre': i.contratistaNombre,
      'embarcacion_nombre': i.embarcacionNombre,
      'profesional': i.profesional,
      'fecha_realizacion': i.fechaRealizacion.toIso8601String(),
      'descripcion_actividad': i.descripcionActividad,
      'observaciones': i.observaciones,
      'correlativo': i.correlativo,
      'estado_final': i.estadoFinal,
      'pdf_url': i.pdfUrl,
      'pdf_path_local': i.pdfPathLocal,
      'fotos_generales': jsonEncode(i.fotosGenerales),
      'subido': 0,
      'eliminado': 0,
      'created_at': DateTime.now().toIso8601String(),
    };
  }
}
