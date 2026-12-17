import 'package:sqflite/sqflite.dart';

import '../../../../core/database/database_helper.dart';

/// Ticket abierto de un NC por pregunta (caché `inspeccion_nc_abiertos`), para
/// avisar en la pregunta y subsanarlo desde la inspección (2026-12-17).
class NcAbierto {
  final String ticketId;
  final String? codigoTicket;
  final String? estado;
  final String itemId;
  final DateTime? desde;
  final int ocurrencias;

  const NcAbierto({
    required this.ticketId,
    required this.itemId,
    this.codigoTicket,
    this.estado,
    this.desde,
    this.ocurrencias = 1,
  });

  factory NcAbierto.fromMap(Map<String, dynamic> m) => NcAbierto(
    ticketId: m['ticket_id'] as String,
    itemId: m['item_id'] as String,
    codigoTicket: m['codigo_ticket'] as String?,
    estado: m['estado'] as String?,
    desde: DateTime.tryParse(m['desde']?.toString() ?? ''),
    ocurrencias: (m['ocurrencias'] as num?)?.toInt() ?? 1,
  );

  /// Código para mostrar ("TCK-2026-0123" o "ticket" si aún no tiene).
  String get etiqueta => (codigoTicket == null || codigoTicket!.isEmpty)
      ? 'ticket'
      : codigoTicket!;
}

/// Caché local de tickets de NC por pregunta no cerrados. La baja el sync
/// (`TicketRepository.filasCacheNcAbiertos`). Mismo contexto que el hallazgo
/// único: empresa, tipo de inspección, embarcación y pregunta.
class LocalNcAbiertosRepository {
  final DatabaseHelper _db;
  LocalNcAbiertosRepository({DatabaseHelper? db})
    : _db = db ?? DatabaseHelper.instance;

  /// Tickets abiertos por `item_id` de la pregunta.
  Future<Map<String, NcAbierto>> getAbiertos({
    required String tipoActividad,
    required String embarcacionId,
    String? empresaId,
  }) async {
    final db = await _db.database;
    final rows = await db.query(
      'inspeccion_nc_abiertos',
      where: empresaId == null
          ? 'tipo_inspeccion = ? AND embarcacion_id = ?'
          : 'tipo_inspeccion = ? AND embarcacion_id = ? AND empresa_id = ?',
      whereArgs: [tipoActividad, embarcacionId, ?empresaId],
    );
    return {
      for (final r in rows)
        if (r['item_id'] != null) r['item_id'] as String: NcAbierto.fromMap(r),
    };
  }

  /// Reemplaza la caché de [empresaId]. No se llama si la descarga falló.
  Future<void> guardarCache(
    String empresaId,
    List<Map<String, dynamic>> filas,
  ) async {
    final db = await _db.database;
    await db.transaction((txn) async {
      await txn.delete(
        'inspeccion_nc_abiertos',
        where: 'empresa_id = ?',
        whereArgs: [empresaId],
      );
      for (final f in filas) {
        await txn.insert(
          'inspeccion_nc_abiertos',
          f,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }
}
