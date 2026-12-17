import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../../../core/database/database_helper.dart';
import '../../../ast/domain/ast_hallazgo_vinculo.dart';
import '../../../tickets/domain/ticket_reglas.dart';
import '../../domain/models/foto_evidencia_item_id.dart';

/// Una observación pendiente (foto con observación con ticket abierto, o de
/// una inspección propia aún sin ticket) que se puede marcar como "la misma".
/// Mismo modelo que los hallazgos AST: `hallazgoId` es el id al que se
/// vincula (el ticket si viene de la caché; la foto local si [local]).
typedef ObservacionPendiente = AstHallazgoAbierto;

/// Observaciones pendientes para vincular las fotos con observación de una
/// inspección (2026-11-29). Mismo contexto que los NC: tipo de inspección y
/// embarcación.
class LocalObservacionesPendientesRepository {
  final DatabaseHelper _db;
  LocalObservacionesPendientesRepository({DatabaseHelper? db})
    : _db = db ?? DatabaseHelper.instance;

  /// Días hacia atrás en que se ofrecen fotos con observación de inspecciones
  /// propias que aún no tienen ticket.
  static const diasLocales = 45;

  Future<List<ObservacionPendiente>> getPendientes({
    required String tipoActividad,
    required String embarcacionId,
    String? empresaId,
    String? excluirActividadId,
    DateTime? ahora,
  }) async {
    final db = await _db.database;
    final cache = await db.query(
      'inspeccion_obs_abiertas',
      where: empresaId == null
          ? 'tipo_inspeccion = ? AND embarcacion_id = ?'
          : 'tipo_inspeccion = ? AND embarcacion_id = ? AND empresa_id = ?',
      whereArgs: [tipoActividad, embarcacionId, ?empresaId],
    );

    final conTicket = <String>{};
    final out = <ObservacionPendiente>[];
    for (final r in cache) {
      final ids = r['ids_locales'] as String?;
      if (ids != null && ids.isNotEmpty) {
        try {
          conTicket.addAll((jsonDecode(ids) as List).map((e) => e.toString()));
        } catch (_) {}
      }
      if (r['estado'] == 'CERRADO') continue;
      out.add(
        ObservacionPendiente(
          hallazgoId: r['ticket_id'] as String,
          ticketId: r['ticket_id'] as String,
          codigoTicket: r['codigo_ticket'] as String?,
          embarcacionId: r['embarcacion_id'] as String?,
          titulo: (r['observacion'] as String?) ?? '',
          tituloUltimo: r['observacion_ultima'] as String?,
          fotoUrl: r['foto_url'] as String?,
          correlativo: r['ultimo_informe'] as String?,
          fecha: DateTime.tryParse(r['ultima_fecha']?.toString() ?? ''),
          ocurrencias: (r['ocurrencias'] as int?) ?? 1,
        ),
      );
    }

    final idsPreguntas = {
      for (final r in await db.query('formulario_items', columns: ['id']))
        r['id'].toString(),
    };
    final desde = (ahora ?? DateTime.now()).subtract(
      const Duration(days: diasLocales),
    );
    final locales = await db.rawQuery(
      '''
      SELECT f.item_id, f.descripcion, f.local_path, a.numero_reporte,
             a.fecha_realizacion
        FROM fotos_pendientes f
        JOIN actividades_pendientes a ON a.id = f.actividad_id
       WHERE a.eliminado = 0
         AND a.estado_final = 'En Seguimiento'
         AND a.tipo_actividad = ?
         AND a.embarcacion_id = ?
         AND a.id <> ?
         AND a.fecha_realizacion >= ?
         AND (? IS NULL OR a.empresa_id IS NULL OR a.empresa_id = ?)
         AND f.item_id IS NOT NULL
         AND f.repite_ticket_id IS NULL
         AND f.repite_foto_id IS NULL
       ORDER BY a.fecha_realizacion DESC
    ''',
      [
        tipoActividad,
        embarcacionId,
        excluirActividadId ?? '',
        desde.toIso8601String(),
        empresaId,
        empresaId,
      ],
    );
    final vistos = <String>{};
    for (final r in locales) {
      final id = r['item_id'] as String;
      final obs = (r['descripcion'] as String?)?.trim() ?? '';
      if (conTicket.contains(id)) continue;
      if (FotoEvidenciaItemId.clasificar(id, idsPreguntas: idsPreguntas) !=
          FotoEvidenciaTipo.observacionExtra) {
        continue;
      }
      if (!TicketReglas.esObservacionFotoReal(obs)) continue;
      // Varias fotos con la misma observación en una inspección = una opción.
      final clave = '${r['fecha_realizacion']}|${AstVinculo.normalizar(obs)}';
      if (!vistos.add(clave)) continue;
      final numero = r['numero_reporte']?.toString();
      out.add(
        ObservacionPendiente(
          hallazgoId: id,
          embarcacionId: embarcacionId,
          titulo: obs,
          fotoUrl: r['local_path'] as String?,
          correlativo: numero == null || numero.isEmpty
              ? null
              : 'Informe N° $numero',
          fecha: DateTime.tryParse(r['fecha_realizacion']?.toString() ?? ''),
          local: true,
        ),
      );
    }
    return out;
  }

  /// Reemplaza la caché de [empresaId]. No se llama si la descarga falló.
  Future<void> guardarCache(
    String empresaId,
    List<Map<String, dynamic>> filas,
  ) async {
    final db = await _db.database;
    await db.transaction((txn) async {
      await txn.delete(
        'inspeccion_obs_abiertas',
        where: 'empresa_id = ?',
        whereArgs: [empresaId],
      );
      for (final f in filas) {
        await txn.insert(
          'inspeccion_obs_abiertas',
          f,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }
}
