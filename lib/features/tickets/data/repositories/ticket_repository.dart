import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../domain/models/ticket_model.dart';
import '../../domain/models/ticket_item_model.dart';
import 'ticket_fotos_observacion_repository.dart';
import '../../domain/models/ticket_historial_entry.dart';
import '../../domain/models/ticket_notificacion_model.dart';
import '../../domain/ticket_catalog_filter.dart';
import '../../domain/ticket_reglas.dart';

/// Se lanza cuando una acción de ciclo de vida no pudo aplicarse porque el
/// ticket ya cambió de estado en el servidor (ej: alguien más lo tomó primero).
class TicketAccionFallidaException implements Exception {
  final String mensaje;
  TicketAccionFallidaException(this.mensaje);
  @override
  String toString() => mensaje;
}

/// Resultado agregado de la generación automática por hallazgos únicos.
class TicketGeneracionResultado {
  final List<TicketModel> creados;
  final List<TicketModel> reutilizados;
  final int respuestasNcProcesadas;
  final bool omitidaPorFaltaEmbarcacion;

  const TicketGeneracionResultado({
    required this.creados,
    required this.reutilizados,
    required this.respuestasNcProcesadas,
    this.omitidaPorFaltaEmbarcacion = false,
  });

  int get totalTicketsInvolucrados => creados.length + reutilizados.length;
}

class TicketGeneracionPreviewItem {
  final String itemId;
  final String pregunta;
  final String? categoria;
  final int? numeroPregunta;
  final String? observacion;
  final String? hallazgoId;
  final TicketModel? ticketActivoExistente;

  const TicketGeneracionPreviewItem({
    required this.itemId,
    required this.pregunta,
    this.categoria,
    this.numeroPregunta,
    this.observacion,
    this.hallazgoId,
    this.ticketActivoExistente,
  });

  bool get seCrearaTicket => ticketActivoExistente == null;
}

class TicketGeneracionPreview {
  final List<TicketGeneracionPreviewItem> hallazgos;
  final int cantidadNoCumple;
  final int cantidadFotosConObservacion;
  final bool usaFlujoLegacySinNc;

  const TicketGeneracionPreview({
    required this.hallazgos,
    required this.cantidadNoCumple,
    required this.cantidadFotosConObservacion,
    required this.usaFlujoLegacySinNc,
  });

  int get ticketsNuevos =>
      hallazgos.where((hallazgo) => hallazgo.seCrearaTicket).length;

  int get ticketsReutilizados =>
      hallazgos.where((hallazgo) => !hallazgo.seCrearaTicket).length;
}

/// Repositorio 100% online del módulo de Tickets (ver docs/planificacion/02_en_progreso/PLAN_TICKETS_MVP.md).
/// No existen tablas `_pendientes` en SQLite: todo se lee/escribe directo en
/// Supabase. La visibilidad por empresa/admin la aplica RLS en el servidor.
class TicketRepository {
  final SupabaseClient _client;
  static const _uuid = Uuid();

  /// Inyección opcional del cliente (para tests con backend simulado).
  /// En producción se usa el singleton global de Supabase.
  TicketRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  // ---------------------------------------------------------------------
  // LECTURA
  // ---------------------------------------------------------------------

  /// [tipoInspeccion] puede traer el formato de la inspección
  /// (`INSPECCION_EMBARCACION|SEGURIDAD`, ver `OpcionInspeccion.clave`).
  /// [tipoInforme]: `INICIAL`, `CONSECUTIVA` o `PRE_ZARPE`. El formato y el
  /// tipo de informe no están en `tickets`: se filtran por la inspección que
  /// originó el ticket (join a `actividades`, que todos pueden leer).
  Future<List<TicketModel>> getTickets({
    String? estado,
    String? tipoTicket,
    String? tipoInspeccion,
    String? tipoInforme,
    String? centroId,
    String? embarcacionId,
    String? areaId,
    String? contratistaId,
  }) async {
    final partes = tipoInspeccion?.split('|');
    final formato = (partes != null && partes.length > 1) ? partes[1] : null;
    final conActividad = formato != null || tipoInforme != null;
    var query = _client
        .from('tickets')
        .select(
          conActividad
              ? '*, actividades!tickets_inspeccion_id_fkey!inner('
                    'formato_informe, es_pre_zarpe, numero_seguimiento)'
              : '*',
        )
        .eq('eliminado', false);

    if (estado != null) query = query.eq('estado', estado);
    if (tipoTicket != null) query = query.eq('tipo_ticket', tipoTicket);
    if (partes != null) {
      query = query.eq('tipo_inspeccion', partes.first);
    }
    if (formato == 'ESTANDAR') {
      // Las inspecciones anteriores a los formatos tienen formato NULL.
      query = query.or(
        'formato_informe.is.null,formato_informe.eq.ESTANDAR',
        referencedTable: 'actividades',
      );
    } else if (formato != null) {
      query = query.eq('actividades.formato_informe', formato);
    }
    switch (tipoInforme) {
      case 'PRE_ZARPE':
        query = query.eq('actividades.es_pre_zarpe', true);
      case 'CONSECUTIVA':
        query = query
            .not('actividades.es_pre_zarpe', 'is', true)
            .gt('actividades.numero_seguimiento', 0);
      case 'INICIAL':
        query = query
            .not('actividades.es_pre_zarpe', 'is', true)
            .not('actividades.numero_seguimiento', 'gt', 0);
    }
    if (centroId != null) query = query.eq('centro_id', centroId);
    if (embarcacionId != null) {
      query = query.eq('embarcacion_id', embarcacionId);
    }
    if (areaId != null) query = query.eq('area_id', areaId);
    if (contratistaId != null) {
      query = query.eq('contratista_id', contratistaId);
    }

    final rows = await query.order('created_at', ascending: false);
    return (rows as List)
        .map((e) => TicketModel.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  Future<TicketModel?> getTicketById(String id) async {
    final row = await _client
        .from('tickets')
        .select()
        .eq('id', id)
        .maybeSingle();
    if (row == null) return null;
    return TicketModel.fromMap(row);
  }

  Future<String?> getPdfUrlInspeccion(String inspeccionId) async {
    final row = await _client
        .from('actividades')
        .select('pdf_url')
        .eq('id', inspeccionId)
        .maybeSingle();
    return row?['pdf_url'] as String?;
  }

  /// Ticket automático ya existente para una inspección (si lo hay). Ignora
  /// los tickets eliminados (borrado lógico): si el único ticket automático
  /// previo fue eliminado, se debe poder generar uno nuevo.
  Future<TicketModel?> getTicketAutomaticoDeInspeccion(
    String inspeccionId,
  ) async {
    final row = await _client
        .from('tickets')
        .select()
        .eq('inspeccion_id', inspeccionId)
        .eq('origen', TicketOrigen.inspeccion.value)
        .eq('eliminado', false)
        .maybeSingle();
    if (row == null) return null;
    return TicketModel.fromMap(row);
  }

  Future<List<TicketItemModel>> getItems(String ticketId) async {
    final rows = await _client
        .from('ticket_items')
        .select()
        .eq('ticket_id', ticketId)
        .order('orden');
    return (rows as List)
        .map((e) => TicketItemModel.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<TicketHistorialEntry>> getHistorial(String ticketId) async {
    final rows = await _client
        .from('ticket_historial_tomas')
        .select()
        .eq('ticket_id', ticketId)
        .order('created_at');
    return (rows as List)
        .map((e) => TicketHistorialEntry.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  /// Cuenta tickets `ABIERTO` visibles para el usuario actual (badge de Home).
  Future<int> countAbiertos() async {
    final rows = await _client
        .from('tickets')
        .select('id')
        .eq('estado', TicketEstado.abierto.value)
        .eq('eliminado', false);
    return (rows as List).length;
  }

  /// Resuelve nombres de usuarios en lote (para mostrar en historial/detalle).
  Future<Map<String, String>> getNombresUsuarios(List<String> ids) async {
    final rows = await consultarEnLotes(
      ids,
      (lote) => _client
          .from('usuarios')
          .select('id, nombre_completo')
          .inFilter('id', lote),
    );
    return {
      for (final r in rows)
        (r['id'] as String): (r['nombre_completo'] as String? ?? 'Usuario'),
    };
  }

  /// Resuelve nombres de centros en lote (para mostrar en tarjetas/detalle).
  Future<Map<String, String>> getNombresCentros(List<String> ids) =>
      _resolverNombres('centros', ids);

  /// Resuelve nombres de embarcaciones en lote (para mostrar en
  /// tarjetas/detalle).
  Future<Map<String, String>> getNombresEmbarcaciones(List<String> ids) =>
      _resolverNombres('embarcaciones', ids);

  /// Resuelve nombres de contratistas (servicios) en lote.
  Future<Map<String, String>> getNombresContratistas(List<String> ids) =>
      _resolverNombres('contratistas', ids);

  /// URL del PDF de un AST (tickets de origen AST).
  Future<String?> getPdfUrlAst(String astInformeId) async {
    final row = await _client
        .from('ast_informes')
        .select('pdf_url')
        .eq('id', astInformeId)
        .maybeSingle();
    final url = row?['pdf_url'] as String?;
    return (url == null || url.isEmpty) ? null : url;
  }

  /// Catálogo de áreas que tienen al menos un ticket vigente (no eliminado).
  Future<List<Map<String, dynamic>>> getCatalogoAreas() =>
      _catalogoConTickets('areas', 'area_id');

  /// Catálogo de centros que tienen al menos un ticket vigente.
  Future<List<Map<String, dynamic>>> getCatalogoCentros() =>
      _catalogoConTickets('centros', 'centro_id');

  /// Catálogo de embarcaciones que tienen al menos un ticket vigente.
  Future<List<Map<String, dynamic>>> getCatalogoEmbarcaciones() =>
      _catalogoConTickets('embarcaciones', 'embarcacion_id');

  /// Catálogo de contratistas que tienen al menos un ticket vigente.
  Future<List<Map<String, dynamic>>> getCatalogoContratistas() =>
      _catalogoConTickets('contratistas', 'contratista_id');

  /// Trae el catalogo completo de [tabla] y lo reduce a las filas cuyo id
  /// aparece en al menos un ticket no eliminado (columna [columnaTicket]).
  Future<List<Map<String, dynamic>>> _catalogoConTickets(
    String tabla,
    String columnaTicket,
  ) async {
    final ticketRows = await _client
        .from('tickets')
        .select(columnaTicket)
        .eq('eliminado', false)
        .not(columnaTicket, 'is', null);
    final usedIds = extractDistinctIds(
      (ticketRows as List).cast<Map<String, dynamic>>(),
      columnaTicket,
    );
    if (usedIds.isEmpty) return [];

    final rows = await consultarEnLotes(
      usedIds.toList(),
      (lote) => _client.from(tabla).select('id, nombre').inFilter('id', lote),
    );
    rows.sort(
      (a, b) => (a['nombre']?.toString() ?? '').toLowerCase().compareTo(
        (b['nombre']?.toString() ?? '').toLowerCase(),
      ),
    );
    return rows;
  }

  Future<Map<String, String>> _resolverNombres(
    String tabla,
    List<String> ids,
  ) async {
    final rows = await consultarEnLotes(
      ids,
      (lote) => _client.from(tabla).select('id, nombre').inFilter('id', lote),
    );
    return {
      for (final r in rows)
        (r['id'] as String): (r['nombre'] as String? ?? '—'),
    };
  }

  /// Cuenta, en lote, cuántos ítems tiene cada ticket y cuántos ya están
  /// subsanados (para la barra de progreso de la tarjeta del listado).
  Future<Map<String, ({int total, int subsanados})>> getConteoItemsPorTicket(
    List<String> ticketIds,
  ) async {
    final rows = await consultarEnLotes(
      ticketIds,
      (lote) => _client
          .from('ticket_items')
          .select('ticket_id, subsanado')
          .inFilter('ticket_id', lote),
    );

    final totales = <String, int>{};
    final subsanados = <String, int>{};
    for (final r in rows) {
      final ticketId = r['ticket_id'] as String;
      totales[ticketId] = (totales[ticketId] ?? 0) + 1;
      if (r['subsanado'] == true) {
        subsanados[ticketId] = (subsanados[ticketId] ?? 0) + 1;
      }
    }
    return {
      for (final ticketId in totales.keys)
        ticketId: (
          total: totales[ticketId]!,
          subsanados: subsanados[ticketId] ?? 0,
        ),
    };
  }

  /// Trae una referencia resumida del ítem principal por ticket para mostrar
  /// en la tarjeta del listado (número de ítem y/o categoría).
  ///
  /// Regla de prioridad por ticket:
  /// 1) Primer ítem NO subsanado.
  /// 2) Si todos están subsanados, primer ítem disponible.
  /// 3) Orden ascendente por `orden` (y luego por `numero_pregunta`).
  Future<Map<String, TicketItemReferencia>> getReferenciaItemPorTicket(
    List<String> ticketIds,
  ) async {
    final rows = await consultarEnLotes(
      ticketIds,
      (lote) => _client
          .from('ticket_items')
          .select(
            'ticket_id, numero_pregunta, categoria, origen_item, subsanado, '
            'orden, pregunta, descripcion, foto_original_url',
          )
          .inFilter('ticket_id', lote),
    );

    final byTicket = <String, List<Map<String, dynamic>>>{};
    for (final map in rows) {
      final ticketId = map['ticket_id']?.toString() ?? '';
      if (ticketId.isEmpty) continue;
      byTicket.putIfAbsent(ticketId, () => <Map<String, dynamic>>[]).add(map);
    }

    int toInt(dynamic value) {
      if (value is int) return value;
      return int.tryParse(value?.toString() ?? '') ?? 0;
    }

    int? toNullableInt(dynamic value) {
      if (value == null) return null;
      if (value is int) return value;
      return int.tryParse(value.toString());
    }

    final result = <String, TicketItemReferencia>{};

    for (final entry in byTicket.entries) {
      final items = entry.value;
      items.sort((a, b) {
        final aSubsanado = a['subsanado'] == true ? 1 : 0;
        final bSubsanado = b['subsanado'] == true ? 1 : 0;
        if (aSubsanado != bSubsanado) return aSubsanado - bSubsanado;

        final byOrden = toInt(a['orden']).compareTo(toInt(b['orden']));
        if (byOrden != 0) return byOrden;

        final aNumero = toNullableInt(a['numero_pregunta']) ?? 999999;
        final bNumero = toNullableInt(b['numero_pregunta']) ?? 999999;
        return aNumero.compareTo(bNumero);
      });

      final first = items.first;
      result[entry.key] = (
        numeroPregunta: toNullableInt(first['numero_pregunta']),
        categoria: first['categoria']?.toString(),
        origenItem:
            first['origen_item']?.toString() ??
            TicketItemOrigen.respuestaInspeccion.value,
        pregunta: first['pregunta']?.toString(),
        descripcion: first['descripcion']?.toString(),
        fotoUrl: first['foto_original_url']?.toString(),
      );
    }

    return result;
  }

  // ---------------------------------------------------------------------
  // CREACIÓN
  // ---------------------------------------------------------------------

  /// Previsualiza qué hallazgos crearán ticket nuevo y cuáles ya tienen un
  /// ticket activo asociado.
  Future<TicketGeneracionPreview> previewGeneracionDesdeInspeccionPorHallazgos(
    String inspeccionId,
    String empresaId,
  ) async {
    final conteo = await contarObservacionesPotenciales(inspeccionId);

    final actividad = await _client
        .from('actividades')
        .select('id, tipo_actividad, centro_id, embarcacion_id')
        .eq('id', inspeccionId)
        .maybeSingle();
    if (actividad == null) {
      throw TicketAccionFallidaException(
        'No se encontró la inspección indicada.',
      );
    }

    final tipoInspeccion = actividad['tipo_actividad'] as String?;
    final embarcacionId = actividad['embarcacion_id'] as String?;
    if (tipoInspeccion == null || tipoInspeccion.isEmpty) {
      throw TicketAccionFallidaException(
        'La inspección no tiene tipo de actividad válido.',
      );
    }

    if (embarcacionId == null || embarcacionId.isEmpty) {
      return TicketGeneracionPreview(
        hallazgos: const [],
        cantidadNoCumple: conteo.noCumple,
        cantidadFotosConObservacion: conteo.fotosConObservacion,
        usaFlujoLegacySinNc: conteo.fotosConObservacion > 0,
      );
    }

    final respuestasNc = await _client
        .from('inspeccion_respuestas')
        .select('id, item_id, observacion')
        .eq('actividad_id', inspeccionId)
        .eq('estado', 'NC');

    final ncRows = (respuestasNc as List)
        .cast<Map<String, dynamic>>()
        .where((row) => row['item_id'] != null)
        .toList();

    if (ncRows.isEmpty) {
      return TicketGeneracionPreview(
        hallazgos: const [],
        cantidadNoCumple: conteo.noCumple,
        cantidadFotosConObservacion: conteo.fotosConObservacion,
        usaFlujoLegacySinNc: conteo.fotosConObservacion > 0,
      );
    }

    final itemIds = ncRows
        .map((row) => row['item_id'] as String)
        .toSet()
        .toList(growable: false);
    final preguntas = await _client
        .from('formulario_items')
        .select('id, pregunta, categoria, orden')
        .inFilter('id', itemIds);
    final preguntasPorItemId = {
      for (final p in (preguntas as List))
        (p['id'] as String): (
          pregunta: p['pregunta'] as String? ?? 'Ítem sin descripción',
          categoria: p['categoria'] as String?,
          orden: p['orden'] as int?,
        ),
    };

    final previewItems = <TicketGeneracionPreviewItem>[];
    final ticketsCache = <String, TicketModel>{};
    const dedupeMode = 'EMBARCACION';

    for (final row in ncRows) {
      final itemId = row['item_id'] as String;
      final info = preguntasPorItemId[itemId];
      final rowsHallazgo = await _client
          .from('nc_hallazgos')
          .select('id')
          .eq('empresa_id', empresaId)
          .eq('tipo_actividad', tipoInspeccion)
          .eq('item_id', itemId)
          .eq('dedupe_mode', dedupeMode)
          .eq('embarcacion_id', embarcacionId)
          .inFilter('estado_hallazgo', ['ABIERTO', 'EN_SEGUIMIENTO'])
          .limit(1);

      String? hallazgoId;
      TicketModel? existente;
      if (rowsHallazgo.isNotEmpty) {
        hallazgoId = rowsHallazgo.first['id'] as String;
        if (!ticketsCache.containsKey(hallazgoId)) {
          final ticketActivoRows = await _client
              .from('tickets')
              .select()
              .eq('hallazgo_id', hallazgoId)
              .eq('eliminado', false)
              .neq('estado', TicketEstado.cerrado.value)
              .limit(1);
          if (ticketActivoRows.isNotEmpty) {
            ticketsCache[hallazgoId] = TicketModel.fromMap(
              ticketActivoRows.first,
            );
          } else {
            final ticketCerradoRows = await _client
                .from('tickets')
                .select()
                .eq('hallazgo_id', hallazgoId)
                .eq('eliminado', false)
                .eq('estado', TicketEstado.cerrado.value)
                .order('updated_at', ascending: false)
                .limit(1);
            if (ticketCerradoRows.isNotEmpty) {
              ticketsCache[hallazgoId] = TicketModel.fromMap(
                ticketCerradoRows.first,
              );
            }
          }
        }
        existente = ticketsCache[hallazgoId];
      }

      previewItems.add(
        TicketGeneracionPreviewItem(
          itemId: itemId,
          pregunta: info?.pregunta ?? 'Ítem sin descripción',
          categoria: info?.categoria,
          numeroPregunta: info?.orden,
          observacion: (row['observacion'] as String?)?.trim(),
          hallazgoId: hallazgoId,
          ticketActivoExistente: existente,
        ),
      );
    }

    return TicketGeneracionPreview(
      hallazgos: previewItems,
      cantidadNoCumple: conteo.noCumple,
      cantidadFotosConObservacion: conteo.fotosConObservacion,
      usaFlujoLegacySinNc: false,
    );
  }

  /// Genera el ticket automático de tipo REVISION_OBSERVACIONES a partir de
  /// una inspección de buceo/embarcación ya finalizada.
  Future<TicketModel> generarDesdeInspeccion({
    required String inspeccionId,
    required String empresaId,
    required String generadoPorId,
    DateTime? fechaLimite,
  }) async {
    final resultado = await generarDesdeInspeccionPorHallazgos(
      inspeccionId: inspeccionId,
      empresaId: empresaId,
      generadoPorId: generadoPorId,
      fechaLimite: fechaLimite,
    );

    if (resultado.creados.isNotEmpty) {
      return resultado.creados.first;
    }
    if (resultado.reutilizados.isNotEmpty) {
      return resultado.reutilizados.first;
    }
    throw TicketAccionFallidaException(
      'No se encontraron hallazgos NC para generar tickets automáticos.',
    );
  }

  /// Nuevo flujo: 1 hallazgo NC = 1 ticket.
  ///
  /// - Si el hallazgo ya existe y tiene ticket activo, reutiliza ese ticket.
  /// - Si el hallazgo existe pero no tiene ticket activo, crea ticket nuevo.
  /// - Si el hallazgo no existe, crea hallazgo + ocurrencia + ticket nuevo.
  Future<TicketGeneracionResultado> generarDesdeInspeccionPorHallazgos({
    required String inspeccionId,
    required String empresaId,
    required String generadoPorId,
    DateTime? fechaLimite,
  }) async {
    late final TicketGeneracionResultado resultado;
    try {
      resultado = await _generarDesdeInspeccionPorHallazgosCore(
        inspeccionId: inspeccionId,
        empresaId: empresaId,
        generadoPorId: generadoPorId,
        fechaLimite: fechaLimite,
      );
    } catch (e) {
      // Compatibilidad temporal: si la migración nueva aún no está ejecutada,
      // se usa el flujo legacy (1 ticket por inspección) para no bloquear
      // operación en terreno.
      final msg = e.toString().toLowerCase();
      final pareceSchemaIncompleto =
          msg.contains('nc_hallazgos') ||
          msg.contains('nc_hallazgo_ocurrencias') ||
          msg.contains('hallazgo_id') ||
          msg.contains('42p01') ||
          msg.contains('42703');

      // OJO: se compara el NOMBRE EXACTO del índice. Antes se aceptaba
      // cualquier '23505' (duplicado), lo que reportaba como "índice legacy"
      // errores que en realidad eran carreras sobre uq_tickets_hallazgo_activo
      // o uq_tickets_fotos_observacion_automatico (mensaje engañoso).
      final indiceLegacyPorInspeccion = msg.contains(
        'uq_tickets_inspeccion_automatico',
      );

      if (indiceLegacyPorInspeccion) {
        throw TicketAccionFallidaException(
          'La base aún mantiene el índice antiguo de 1 ticket por inspección. '
          'Debes eliminar/reemplazar `uq_tickets_inspeccion_automatico` para '
          'permitir 1 ticket por hallazgo único.',
        );
      }

      if (!pareceSchemaIncompleto) rethrow;

      final legacy = await _generarDesdeInspeccionLegacy(
        inspeccionId: inspeccionId,
        empresaId: empresaId,
        generadoPorId: generadoPorId,
        fechaLimite: fechaLimite,
      );
      return TicketGeneracionResultado(
        creados: legacy == null ? const [] : [legacy],
        reutilizados: const [],
        respuestasNcProcesadas: 0,
      );
    }

    // El ticket de fotos con observación es SECUNDARIO respecto de los
    // tickets NC: si falla, no debe tumbar la operación completa. Si la
    // excepción escapaba aquí, el sync nunca marcaba tickets_generados_at y
    // reprocesaba la inspección en cada sincronización, consumiendo
    // correlativo en cada intento (incidente 2026-08-21: salto
    // TCK-2026-0001 -> TCK-2026-0005 con actividades nunca marcadas).
    // Sin embarcación tampoco se procesan las fotos (no hay contexto para la
    // continuidad): la inspección queda pendiente entera, como los NC.
    if (resultado.omitidaPorFaltaEmbarcacion) return resultado;
    // Preguntas que ahora cumplen y el auditor eligió subsanar su ticket
    // (2026-12-17). Secundario como las fotos: un error de la base se omite
    // (ej. migración aún no aplicada); uno de red sube y el sync reintenta
    // (idempotente: un ticket ya en revisión no se vuelve a tocar).
    try {
      await _subsanarTicketsDesdeInspeccion(
        inspeccionId: inspeccionId,
        empresaId: empresaId,
        usuarioId: generadoPorId,
      );
    } on PostgrestException catch (e) {
      debugPrint(
        '⚠️ No se pudieron subsanar tickets desde la inspección '
        '$inspeccionId (se omite): $e',
      );
    }
    try {
      return await _agregarTicketFotosConObservacion(
        resultado: resultado,
        inspeccionId: inspeccionId,
        empresaId: empresaId,
        generadoPorId: generadoPorId,
        fechaLimite: fechaLimite,
      );
    } on PostgrestException catch (e) {
      // Error de la base (permanente): se omite para no reintentar en cada
      // sync. Uno de red (otra excepción) sí sube y el sync reintenta; el
      // proceso es idempotente (no duplica tickets ni ítems).
      debugPrint(
        '⚠️ Tickets NC procesados, pero falló el ticket de fotos con '
        'observación para $inspeccionId (se omite solo ese ticket): $e',
      );
      return resultado;
    }
  }

  Future<TicketGeneracionResultado> _generarDesdeInspeccionPorHallazgosCore({
    required String inspeccionId,
    required String empresaId,
    required String generadoPorId,
    DateTime? fechaLimite,
  }) async {
    // Nota: con hallazgos únicos, una misma inspección puede terminar
    // generando múltiples tickets (uno por hallazgo). Por compatibilidad,
    // si ya existe un ticket legacy de esta inspección, se sigue permitiendo
    // generar/reutilizar por hallazgo sin bloquear por inspección.

    final actividad = await _client
        .from('actividades')
        .select('id, tipo_actividad, numero_informe, centro_id, embarcacion_id')
        .eq('id', inspeccionId)
        .maybeSingle();
    if (actividad == null) {
      throw TicketAccionFallidaException(
        'No se encontró la inspección indicada.',
      );
    }

    final centroId = actividad['centro_id'] as String?;
    final embarcacionId = actividad['embarcacion_id'] as String?;

    final tipoInspeccion = actividad['tipo_actividad'] as String?;
    if (tipoInspeccion == null || tipoInspeccion.isEmpty) {
      throw TicketAccionFallidaException(
        'La inspección no tiene tipo de actividad válido.',
      );
    }

    if (embarcacionId == null || embarcacionId.isEmpty) {
      return TicketGeneracionResultado(
        creados: const [],
        reutilizados: const [],
        respuestasNcProcesadas: 0,
        omitidaPorFaltaEmbarcacion: true,
      );
    }

    String? areaId;
    if (centroId != null) {
      final centro = await _client
          .from('centros')
          .select('area_id')
          .eq('id', centroId)
          .maybeSingle();
      areaId = centro?['area_id'] as String?;
    } else {
      // Pre zarpe: sin centro, el área viene en la actividad.
      areaId = await _areaDeActividad(inspeccionId);
    }

    // El ticket hereda el contratista dueño de la embarcación (si aplica).
    String? contratistaId;
    final embarcacion = await _client
        .from('embarcaciones')
        .select('contratista_id')
        .eq('id', embarcacionId)
        .maybeSingle();
    contratistaId = embarcacion?['contratista_id'] as String?;

    final respuestasNc = await _client
        .from('inspeccion_respuestas')
        .select('id, item_id, observacion, criticidad_registrada')
        .eq('actividad_id', inspeccionId)
        .eq('estado', 'NC');

    final ncRows = (respuestasNc as List)
        .cast<Map<String, dynamic>>()
        .where((r) => r['item_id'] != null)
        .toList();

    if (ncRows.isEmpty) {
      return TicketGeneracionResultado(
        creados: [],
        reutilizados: const [],
        respuestasNcProcesadas: 0,
      );
    }

    final itemIds = ncRows
        .map((r) => r['item_id'] as String)
        .toSet()
        .toList(growable: false);

    final preguntas = await _client
        .from('formulario_items')
        .select('id, pregunta, categoria, orden')
        .inFilter('id', itemIds);
    final preguntasPorItemId = {
      for (final p in (preguntas as List))
        (p['id'] as String): (
          pregunta: p['pregunta'] as String? ?? 'Ítem sin descripción',
          categoria: p['categoria'] as String?,
          orden: p['orden'] as int?,
        ),
    };

    final fotos = await _client
        .from('registro_fotografico')
        .select('foto_url, inspeccion_respuesta_id')
        .eq('actividad_id', inspeccionId);
    final fotoPorRespuestaId = <String, String>{};
    for (final f in (fotos as List)) {
      final respId = f['inspeccion_respuesta_id'] as String?;
      final url = f['foto_url'] as String?;
      if (respId != null && url != null && url.isNotEmpty) {
        fotoPorRespuestaId[respId] = url;
      }
    }

    final creados = <TicketModel>[];
    final reutilizadosPorId = <String, TicketModel>{};

    for (final row in ncRows) {
      final respuestaId = row['id'] as String;
      final itemId = row['item_id'] as String;
      final observacion = (row['observacion'] as String?)?.trim();
      final criticidad = row['criticidad_registrada'] as String?;

      const dedupeMode = 'EMBARCACION';

      final rowsHallazgo = await _client
          .from('nc_hallazgos')
          .select()
          .eq('empresa_id', empresaId)
          .eq('tipo_actividad', tipoInspeccion)
          .eq('item_id', itemId)
          .eq('dedupe_mode', dedupeMode)
          .eq('embarcacion_id', embarcacionId)
          .inFilter('estado_hallazgo', ['ABIERTO', 'EN_SEGUIMIENTO'])
          .limit(1);

      Map<String, dynamic>? hallazgo;
      if (rowsHallazgo.isNotEmpty) {
        hallazgo = rowsHallazgo.first;
        await _client
            .from('nc_hallazgos')
            .update({
              'criticidad_actual': criticidad,
              'fecha_ultima_deteccion': DateTime.now().toIso8601String(),
              'informe_ultima_ocurrencia_id': inspeccionId,
              'estado_hallazgo': 'EN_SEGUIMIENTO',
            })
            .eq('id', hallazgo['id'] as String);
      } else {
        final inserted = await _client
            .from('nc_hallazgos')
            .insert({
              'id': _uuid.v4(),
              'empresa_id': empresaId,
              'tipo_actividad': tipoInspeccion,
              'item_id': itemId,
              'dedupe_mode': dedupeMode,
              'embarcacion_id': embarcacionId,
              'centro_id': centroId,
              'estado_hallazgo': 'ABIERTO',
              'criticidad_inicial': criticidad,
              'criticidad_actual': criticidad,
              'fecha_primera_deteccion': DateTime.now().toIso8601String(),
              'fecha_ultima_deteccion': DateTime.now().toIso8601String(),
              'informe_inicial_id': inspeccionId,
              'informe_ultima_ocurrencia_id': inspeccionId,
              'creado_por': generadoPorId,
            })
            .select()
            .single();
        hallazgo = inserted;
      }

      final hallazgoId = hallazgo['id'] as String;

      final ocurrenciaExistente = await _client
          .from('nc_hallazgo_ocurrencias')
          .select('id')
          .eq('inspeccion_respuesta_id', respuestaId)
          .maybeSingle();

      String? ocurrenciaId;
      if (ocurrenciaExistente != null) {
        ocurrenciaId = ocurrenciaExistente['id'] as String;
      } else {
        final insertedOcurrencia = await _client
            .from('nc_hallazgo_ocurrencias')
            .insert({
              'id': _uuid.v4(),
              'hallazgo_id': hallazgoId,
              'inspeccion_respuesta_id': respuestaId,
              'informe_id': inspeccionId,
              'empresa_id': empresaId,
              'contratista_id': contratistaId,
              'centro_id': centroId,
              'embarcacion_id': embarcacionId,
              'fecha_ocurrencia': DateTime.now().toIso8601String(),
              'observacion': observacion,
              'criticidad_registrada': criticidad,
              'evidencia_foto_count': fotoPorRespuestaId[respuestaId] == null
                  ? 0
                  : 1,
              'creado_por': generadoPorId,
            })
            .select('id')
            .single();
        ocurrenciaId = insertedOcurrencia['id'] as String;
      }

      final info = preguntasPorItemId[itemId];
      final numeroInforme = actividad['numero_informe']?.toString();
      final ticketActivoRows = await _client
          .from('tickets')
          .select()
          .eq('hallazgo_id', hallazgoId)
          .eq('eliminado', false)
          .neq('estado', TicketEstado.cerrado.value)
          .limit(1);

      if (ticketActivoRows.isNotEmpty) {
        final t = TicketModel.fromMap(ticketActivoRows.first);
        await _agregarOcurrenciaAlExpediente(
          ticket: t,
          respuestaId: respuestaId,
          ocurrenciaId: ocurrenciaId,
          inspeccionId: inspeccionId,
          numeroInforme: numeroInforme,
          areaId: areaId,
          centroId: centroId,
          embarcacionId: embarcacionId,
          contratistaId: contratistaId,
          info: info,
          observacion: observacion,
          fotoOriginalUrl: fotoPorRespuestaId[respuestaId],
          usuarioId: generadoPorId,
        );
        reutilizadosPorId[t.id] = await getTicketById(t.id) ?? t;
        continue;
      }

      final ticketCerradoRows = await _client
          .from('tickets')
          .select()
          .eq('hallazgo_id', hallazgoId)
          .eq('eliminado', false)
          .eq('estado', TicketEstado.cerrado.value)
          .order('updated_at', ascending: false)
          .limit(1);

      if (ticketCerradoRows.isNotEmpty) {
        final t = TicketModel.fromMap(ticketCerradoRows.first);
        await _agregarOcurrenciaAlExpediente(
          ticket: t,
          respuestaId: respuestaId,
          ocurrenciaId: ocurrenciaId,
          inspeccionId: inspeccionId,
          numeroInforme: numeroInforme,
          areaId: areaId,
          centroId: centroId,
          embarcacionId: embarcacionId,
          contratistaId: contratistaId,
          info: info,
          observacion: observacion,
          fotoOriginalUrl: fotoPorRespuestaId[respuestaId],
          usuarioId: generadoPorId,
        );
        reutilizadosPorId[t.id] = await getTicketById(t.id) ?? t;
        continue;
      }

      final ticket = TicketModel(
        id: _uuid.v4(),
        empresaId: empresaId,
        origen: TicketOrigen.inspeccion,
        tipoTicket: TicketTipo.revisionObservaciones,
        inspeccionId: inspeccionId,
        tipoInspeccion: tipoInspeccion,
        numeroInforme: numeroInforme,
        areaId: areaId,
        centroId: centroId,
        embarcacionId: embarcacionId,
        contratistaId: contratistaId,
        generadoPorId: generadoPorId,
        fechaLimite: fechaLimite,
      );

      try {
        await _client.from('tickets').insert({
          ...ticket.toInsertMap(),
          'hallazgo_id': hallazgoId,
          'hallazgo_ocurrencia_id': ocurrenciaId,
        });
      } on PostgrestException catch (e) {
        // Carrera entre dos syncs/dispositivos: otro proceso creó el ticket
        // de este hallazgo entre nuestro SELECT y este INSERT. Se re-lee el
        // ganador y se agrega la ocurrencia a su expediente.
        if (e.code == '23505' &&
            e.message.contains('uq_tickets_hallazgo_activo')) {
          final ganadorRows = await _client
              .from('tickets')
              .select()
              .eq('hallazgo_id', hallazgoId)
              .eq('eliminado', false)
              .neq('estado', TicketEstado.cerrado.value)
              .limit(1);
          if (ganadorRows.isNotEmpty) {
            final ganador = TicketModel.fromMap(ganadorRows.first);
            await _agregarOcurrenciaAlExpediente(
              ticket: ganador,
              respuestaId: respuestaId,
              ocurrenciaId: ocurrenciaId,
              inspeccionId: inspeccionId,
              numeroInforme: numeroInforme,
              areaId: areaId,
              centroId: centroId,
              embarcacionId: embarcacionId,
              contratistaId: contratistaId,
              info: info,
              observacion: observacion,
              fotoOriginalUrl: fotoPorRespuestaId[respuestaId],
              usuarioId: generadoPorId,
            );
            reutilizadosPorId[ganador.id] =
                await getTicketById(ganador.id) ?? ganador;
            continue;
          }
        }
        rethrow;
      }

      final ticketItem = TicketItemModel(
        id: _uuid.v4(),
        ticketId: ticket.id,
        origenItem: TicketItemOrigen.respuestaInspeccion,
        referenciaId: respuestaId,
        pregunta: info?.pregunta ?? 'Ítem sin descripción',
        categoria: info?.categoria,
        numeroPregunta: info?.orden,
        descripcion: observacion != null && observacion.isNotEmpty
            ? observacion
            : 'Sin observación adicional del inspector.',
        fotoOriginalUrl: fotoPorRespuestaId[respuestaId],
        orden: 0,
      );
      try {
        await _client.from('ticket_items').insert(ticketItem.toInsertMap());
      } catch (e) {
        // Rollback: no dejar un ticket fantasma sin ítems (bloquea el índice
        // único del hallazgo y confunde al usuario). Regresión del flujo por
        // hallazgos respecto del fix original de 2026-07-06 (TCK-2026-0003).
        try {
          await _client.from('tickets').delete().eq('id', ticket.id);
        } catch (rollbackError) {
          debugPrint(
            '⚠️ Rollback de ticket ${ticket.id} falló: $rollbackError',
          );
        }
        rethrow;
      }

      final creado = await getTicketById(ticket.id);
      creados.add(creado ?? ticket);
    }

    return TicketGeneracionResultado(
      creados: creados,
      reutilizados: reutilizadosPorId.values.toList(growable: false),
      respuestasNcProcesadas: ncRows.length,
    );
  }

  Future<void> _agregarOcurrenciaAlExpediente({
    required TicketModel ticket,
    required String respuestaId,
    required String ocurrenciaId,
    required String inspeccionId,
    required String? numeroInforme,
    required String? areaId,
    required String? centroId,
    required String? embarcacionId,
    required String? contratistaId,
    required ({String pregunta, String? categoria, int? orden})? info,
    required String? observacion,
    required String? fotoOriginalUrl,
    required String usuarioId,
  }) async {
    final itemExistente = await _client
        .from('ticket_items')
        .select('id, foto_original_url')
        .eq('ticket_id', ticket.id)
        .eq('referencia_id', respuestaId)
        .maybeSingle();

    if (itemExistente != null) {
      final fotoActual = itemExistente['foto_original_url'] as String?;
      if (fotoOriginalUrl != null &&
          fotoOriginalUrl.isNotEmpty &&
          (fotoActual == null || fotoActual.isEmpty)) {
        await _client
            .from('ticket_items')
            .update({'foto_original_url': fotoOriginalUrl})
            .eq('id', itemExistente['id'] as String);
      }
      return;
    }

    final eraCerrado = ticket.estado == TicketEstado.cerrado;
    final eraPendienteRevision =
        ticket.estado == TicketEstado.finalizadoPendienteRevision;
    final estadoActualizado = eraCerrado
        ? TicketEstado.abierto
        : eraPendienteRevision
        ? TicketEstado.parcial
        : ticket.estado;

    await _client
        .from('tickets')
        .update({
          'inspeccion_id': inspeccionId,
          'hallazgo_ocurrencia_id': ocurrenciaId,
          'numero_informe': numeroInforme,
          'area_id': areaId,
          'centro_id': centroId,
          'embarcacion_id': embarcacionId,
          'contratista_id': contratistaId,
          'estado': estadoActualizado.value,
          if (eraCerrado || eraPendienteRevision) 'tomado_por_id': null,
          if (eraCerrado) 'revisado_por_id': null,
          if (eraCerrado) 'revisado_at': null,
          if (eraCerrado) 'rechazado': false,
          if (eraCerrado) 'motivo_rechazo': null,
          if (eraCerrado) 'rechazado_por_id': null,
          if (eraCerrado) 'rechazado_at': null,
        })
        .eq('id', ticket.id);

    final items = await getItems(ticket.id);
    final siguienteOrden = items.fold<int>(
      0,
      (maximo, item) => item.orden >= maximo ? item.orden + 1 : maximo,
    );
    await _client
        .from('ticket_items')
        .insert(
          TicketItemModel(
            id: _uuid.v4(),
            ticketId: ticket.id,
            origenItem: TicketItemOrigen.respuestaInspeccion,
            referenciaId: respuestaId,
            pregunta: info?.pregunta ?? 'Ítem sin descripción',
            categoria: info?.categoria,
            numeroPregunta: info?.orden,
            descripcion: observacion != null && observacion.isNotEmpty
                ? observacion
                : 'Sin observación adicional del inspector.',
            fotoOriginalUrl: fotoOriginalUrl,
            orden: siguienteOrden,
          ).toInsertMap(),
        );

    final informe = numeroInforme == null || numeroInforme.isEmpty
        ? 'nueva inspección'
        : 'Informe N° $numeroInforme';
    await _registrarHistorial(
      ticketId: ticket.id,
      usuarioId: usuarioId,
      accion: eraCerrado
          ? TicketHistorialAccion.reabierto
          : TicketHistorialAccion.nuevaOcurrencia,
      comentario: eraCerrado
          ? 'Reabierto por nueva detección en $informe.'
          : 'Nueva evidencia registrada desde $informe.',
    );
  }

  /// Tickets de fotos con observación, con continuidad entre inspecciones
  /// (2026-11-29): ver [TicketFotosObservacionRepository].
  Future<TicketGeneracionResultado> _agregarTicketFotosConObservacion({
    required TicketGeneracionResultado resultado,
    required String inspeccionId,
    required String empresaId,
    required String generadoPorId,
    DateTime? fechaLimite,
  }) async {
    final r = await TicketFotosObservacionRepository(client: _client).procesar(
      inspeccionId: inspeccionId,
      empresaId: empresaId,
      generadoPorId: generadoPorId,
      fechaLimite: fechaLimite,
    );
    // Sin fotos con observación, el resultado NC queda intacto (incluida la
    // marca "sin embarcación", que deja la inspección para reprocesar).
    if (r.creados.isEmpty && r.reutilizados.isEmpty) return resultado;
    return TicketGeneracionResultado(
      creados: [...resultado.creados, ...r.creados],
      reutilizados: [...resultado.reutilizados, ...r.reutilizados],
      respuestasNcProcesadas: resultado.respuestasNcProcesadas,
    );
  }

  /// Devuelve null si la inspección no tiene nada que subsanar.
  Future<TicketModel?> _generarDesdeInspeccionLegacy({
    required String inspeccionId,
    required String empresaId,
    required String generadoPorId,
    DateTime? fechaLimite,
  }) async {
    final existente = await getTicketAutomaticoDeInspeccion(inspeccionId);
    if (existente != null) {
      throw TicketAccionFallidaException(
        'Ya existe un ticket generado para esta inspección '
        '(${existente.codigoTicket ?? existente.id}).',
      );
    }

    final actividad = await _client
        .from('actividades')
        .select('id, tipo_actividad, numero_informe, centro_id, embarcacion_id')
        .eq('id', inspeccionId)
        .maybeSingle();
    if (actividad == null) {
      throw TicketAccionFallidaException(
        'No se encontró la inspección indicada.',
      );
    }

    final centroId = actividad['centro_id'] as String?;
    final embarcacionId = actividad['embarcacion_id'] as String?;

    if (embarcacionId == null || embarcacionId.isEmpty) return null;

    String? areaId;
    if (centroId != null) {
      final centro = await _client
          .from('centros')
          .select('area_id')
          .eq('id', centroId)
          .maybeSingle();
      areaId = centro?['area_id'] as String?;
    } else {
      // Pre zarpe: sin centro, el área viene en la actividad.
      areaId = await _areaDeActividad(inspeccionId);
    }

    final embarcacion = await _client
        .from('embarcaciones')
        .select('contratista_id')
        .eq('id', embarcacionId)
        .maybeSingle();
    final contratistaId = embarcacion?['contratista_id'] as String?;

    final ticket = TicketModel(
      id: _uuid.v4(),
      empresaId: empresaId,
      origen: TicketOrigen.inspeccion,
      tipoTicket: TicketTipo.revisionObservaciones,
      inspeccionId: inspeccionId,
      tipoInspeccion: actividad['tipo_actividad'] as String?,
      numeroInforme: actividad['numero_informe']?.toString(),
      areaId: areaId,
      centroId: centroId,
      embarcacionId: embarcacionId,
      contratistaId: contratistaId,
      generadoPorId: generadoPorId,
      fechaLimite: fechaLimite,
    );

    // Los ítems se arman ANTES de insertar el ticket: si no hay nada que
    // subsanar, no se crea el ticket ni se quema un correlativo. Se devuelve
    // null (no una excepción) para que el sync marque la actividad como
    // procesada y no la reintente en cada sincronización.
    final items = await _armarItemsDesdeInspeccion(
      ticketId: ticket.id,
      inspeccionId: inspeccionId,
    );
    if (items.isEmpty) return null;

    await _client.from('tickets').insert(ticket.toInsertMap());

    try {
      await _client
          .from('ticket_items')
          .insert(items.map((e) => e.toInsertMap()).toList());
    } catch (e) {
      // Si no se pudieron insertar los ítems, no dejamos un ticket
      // "fantasma" sin observaciones: además de confundir al usuario, el
      // índice único de "1 ticket automático por inspección" bloquearía
      // cualquier reintento posterior para la misma inspección. Se revierte
      // el ticket recién creado y se relanza el error original.
      await _client.from('tickets').delete().eq('id', ticket.id);
      rethrow;
    }

    final creado = await getTicketById(ticket.id);
    return creado ?? ticket;
  }

  /// Cuenta cuántos `ticket_items` se generarían para [inspeccionId] sin
  /// crearlos: respuestas `NC` y fotos con observación no asociadas a una
  /// respuesta. Se usa para advertir al usuario cuando intenta generar un
  /// ticket de una inspección con 100% de cumplimiento (sin nada que
  /// subsanar), en vez de dejarlo crear un ticket vacío en silencio.
  Future<({int noCumple, int fotosConObservacion})>
  contarObservacionesPotenciales(String inspeccionId) async {
    final respuestasNc = await _client
        .from('inspeccion_respuestas')
        .select('id')
        .eq('actividad_id', inspeccionId)
        .eq('estado', 'NC');

    final fotos = await _client
        .from('registro_fotografico')
        .select('descripcion, inspeccion_respuesta_id')
        .eq('actividad_id', inspeccionId);

    var fotosConObservacion = 0;
    for (final f in (fotos as List)) {
      final respId = f['inspeccion_respuesta_id'] as String?;
      final descripcion = f['descripcion'] as String?;
      if (respId == null && TicketReglas.esObservacionFotoReal(descripcion)) {
        fotosConObservacion++;
      }
    }

    return (
      noCumple: (respuestasNc as List).length,
      fotosConObservacion: fotosConObservacion,
    );
  }

  /// Arma los `ticket_items` a partir de las respuestas `NC` y las fotos con
  /// observación de una inspección (ver plan §5.1).
  Future<List<TicketItemModel>> _armarItemsDesdeInspeccion({
    required String ticketId,
    required String inspeccionId,
  }) async {
    final items = <TicketItemModel>[];
    int orden = 0;

    final respuestasNc = await _client
        .from('inspeccion_respuestas')
        .select('id, item_id, observacion')
        .eq('actividad_id', inspeccionId)
        .eq('estado', 'NC');

    final itemIds = (respuestasNc as List)
        .map((r) => r['item_id'] as String?)
        .whereType<String>()
        .toList();

    Map<String, ({String pregunta, String? categoria, int? orden})>
    preguntasPorItemId = {};
    if (itemIds.isNotEmpty) {
      final preguntas = await _client
          .from('formulario_items')
          .select('id, pregunta, categoria, orden')
          .inFilter('id', itemIds);
      preguntasPorItemId = {
        for (final p in (preguntas as List))
          (p['id'] as String): (
            pregunta: p['pregunta'] as String? ?? 'Ítem',
            categoria: p['categoria'] as String?,
            orden: p['orden'] as int?,
          ),
      };
    }

    final fotos = await _client
        .from('registro_fotografico')
        .select('id, foto_url, descripcion, inspeccion_respuesta_id')
        .eq('actividad_id', inspeccionId);

    final fotoPorRespuestaId = <String, String>{};
    final fotosGeneralesConObservacion = <Map<String, dynamic>>[];
    for (final f in (fotos as List)) {
      final respId = f['inspeccion_respuesta_id'] as String?;
      final descripcion = (f['descripcion'] as String?)?.trim() ?? '';
      if (respId != null) {
        fotoPorRespuestaId[respId] = f['foto_url'] as String;
      } else if (TicketReglas.esObservacionFotoReal(descripcion)) {
        fotosGeneralesConObservacion.add(f);
      }
    }

    for (final r in respuestasNc) {
      final respuestaId = r['id'] as String;
      final itemId = r['item_id'] as String?;
      final info = preguntasPorItemId[itemId];
      final observacion = (r['observacion'] as String?)?.trim();
      items.add(
        TicketItemModel(
          id: _uuid.v4(),
          ticketId: ticketId,
          origenItem: TicketItemOrigen.respuestaInspeccion,
          referenciaId: respuestaId,
          pregunta: info?.pregunta ?? 'Ítem sin descripción',
          categoria: info?.categoria,
          numeroPregunta: info?.orden,
          descripcion: observacion != null && observacion.isNotEmpty
              ? observacion
              : 'Sin observación adicional del inspector.',
          fotoOriginalUrl: fotoPorRespuestaId[respuestaId],
          orden: orden++,
        ),
      );
    }

    for (final f in fotosGeneralesConObservacion) {
      items.add(
        TicketItemModel(
          id: _uuid.v4(),
          ticketId: ticketId,
          origenItem: TicketItemOrigen.fotoObservacion,
          referenciaId: f['id'] as String?,
          descripcion:
              (f['descripcion'] as String?)?.trim() ??
              'Observación fotográfica',
          fotoOriginalUrl: f['foto_url'] as String?,
          orden: orden++,
        ),
      );
    }

    return items;
  }

  /// Crea un ticket de tipo SOLICITUD (manual, sin inspección asociada).
  Future<TicketModel> crearSolicitud({
    required String empresaId,
    required String generadoPorId,
    required String motivo,
    String? asunto,
    String? areaId,
    String? centroId,
    String? embarcacionId,
    String? contratistaId,
    DateTime? fechaLimite,
  }) async {
    final ticket = TicketModel(
      id: _uuid.v4(),
      empresaId: empresaId,
      origen: TicketOrigen.solicitud,
      tipoTicket: TicketTipo.solicitud,
      areaId: areaId,
      centroId: centroId,
      embarcacionId: embarcacionId,
      contratistaId: contratistaId,
      asunto: asunto,
      motivo: motivo,
      generadoPorId: generadoPorId,
      fechaLimite: fechaLimite,
    );
    await _client.from('tickets').insert(ticket.toInsertMap());
    final creado = await getTicketById(ticket.id);
    return creado ?? ticket;
  }

  // ---------------------------------------------------------------------
  // CICLO DE VIDA: TOMAR / SOLTAR / SUBSANAR / FINALIZAR
  // ---------------------------------------------------------------------

  /// Intenta tomar el ticket de forma atómica (gana el primero en confirmar).
  Future<TicketModel> tomarTicket({
    required String ticketId,
    required String usuarioId,
  }) async {
    final rows = await _client
        .from('tickets')
        .update({
          'estado': TicketEstado.tomado.value,
          'tomado_por_id': usuarioId,
        })
        .eq('id', ticketId)
        .filter('tomado_por_id', 'is', null)
        .inFilter('estado', [
          TicketEstado.abierto.value,
          TicketEstado.parcial.value,
        ])
        .select();

    if ((rows as List).isEmpty) {
      final actual = await getTicketById(ticketId);
      String detalle = 'ya fue tomado por otro usuario';
      if (actual?.tomadoPorId != null) {
        final nombres = await getNombresUsuarios([actual!.tomadoPorId!]);
        final nombre = nombres[actual.tomadoPorId];
        if (nombre != null) detalle = 'ya fue tomado por $nombre';
      }
      throw TicketAccionFallidaException(
        'No se pudo tomar el ticket: $detalle.',
      );
    }

    await _registrarHistorial(
      ticketId: ticketId,
      usuarioId: usuarioId,
      accion: TicketHistorialAccion.tomado,
    );

    final ticket = TicketModel.fromMap(rows.first);
    if (ticket.generadoPorId != usuarioId) {
      await _crearNotificacion(
        ticketId: ticketId,
        usuarioDestinoId: ticket.generadoPorId,
        tipo: TicketNotificacionTipo.tomado,
        mensaje: 'Tu ticket fue tomado por un profesional.',
      );
    }
    return ticket;
  }

  /// Suelta el ticket que el usuario tiene tomado (queda `PARCIAL`).
  Future<void> soltarTicket({
    required String ticketId,
    required String usuarioId,
  }) async {
    final rows = await _client
        .from('tickets')
        .update({'estado': TicketEstado.parcial.value, 'tomado_por_id': null})
        .eq('id', ticketId)
        .eq('tomado_por_id', usuarioId)
        .select();

    if ((rows as List).isEmpty) {
      throw TicketAccionFallidaException(
        'No se pudo soltar el ticket: ya no lo tienes tomado.',
      );
    }

    await _registrarHistorial(
      ticketId: ticketId,
      usuarioId: usuarioId,
      accion: TicketHistorialAccion.soltado,
    );

    final ticket = TicketModel.fromMap(rows.first);
    if (ticket.generadoPorId != usuarioId) {
      await _crearNotificacion(
        ticketId: ticketId,
        usuarioDestinoId: ticket.generadoPorId,
        tipo: TicketNotificacionTipo.parcial,
        mensaje:
            'Tu ticket quedó parcialmente resuelto y está disponible de nuevo.',
      );
    }
  }

  /// Marca (o desmarca) un ítem como subsanado. Al activar exige [foto].
  Future<TicketItemModel> marcarItemSubsanado({
    required TicketItemModel item,
    required String usuarioId,
    required bool subsanado,
    File? foto,
  }) async {
    String? fotoUrl;
    if (subsanado) {
      if (foto == null) {
        throw TicketAccionFallidaException(
          'Debes adjuntar una foto para marcar esta observación como subsanada.',
        );
      }
      final path =
          'tickets/${item.ticketId}/${item.id}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      await _client.storage.from('evidencias').upload(path, foto);
      fotoUrl = _client.storage.from('evidencias').getPublicUrl(path);
    }

    final update = <String, dynamic>{
      'subsanado': subsanado,
      'foto_subsanacion_url': subsanado ? fotoUrl : null,
      'subsanado_por_id': subsanado ? usuarioId : null,
      'subsanado_at': subsanado ? DateTime.now().toIso8601String() : null,
      ..._viaTicket,
    };

    final rows = await _client
        .from('ticket_items')
        .update(update)
        .eq('id', item.id)
        .select();

    final actualizado = TicketItemModel.fromMap((rows as List).first);

    // Auditoría histórica por item: permite reportar última subsanación,
    // recuento de retrabajos y tiempos de ciclo en dashboard.
    try {
      final ticket = await getTicketById(item.ticketId);
      await _client.from('ticket_item_subsanaciones').insert({
        'id': _uuid.v4(),
        'ticket_id': item.ticketId,
        'ticket_item_id': item.id,
        'hallazgo_id': ticket?.hallazgoId,
        'accion': subsanado ? 'SUBSANADO' : 'DESHECHO',
        'usuario_id': usuarioId,
        'foto_subsanacion_url': actualizado.fotoSubsanacionUrl,
      });
    } catch (e) {
      debugPrint(
        '⚠️ [TicketRepository] Error guardando bitácora de subsanación: $e',
      );
    }

    // Ya no se finaliza solo: quien lo tomó pulsa "Finalizar" y deja el
    // comentario de cierre para quien lo revisa (reunión 2026-10-29).
    return actualizado;
  }

  /// Subsana (o deshace) un ticket de hallazgo completo con una sola foto.
  ///
  /// En un ticket con `hallazgo_id` cada ítem es una ocurrencia del mismo
  /// problema en otro informe: se corrige una vez, así que la misma evidencia
  /// marca todos los ítems. Subsanar de nuevo reemplaza la foto en todos (caso
  /// de un rechazo del admin).
  Future<void> subsanarHallazgo({
    required TicketModel ticket,
    required String usuarioId,
    required bool subsanado,
    File? foto,
  }) async {
    String? fotoUrl;
    if (subsanado) {
      if (foto == null) {
        throw TicketAccionFallidaException(
          'Debes adjuntar una foto para marcar el hallazgo como subsanado.',
        );
      }
      final path =
          'tickets/${ticket.id}/hallazgo_${DateTime.now().millisecondsSinceEpoch}.jpg';
      await _client.storage.from('evidencias').upload(path, foto);
      fotoUrl = _client.storage.from('evidencias').getPublicUrl(path);
    }

    final rows = await _client
        .from('ticket_items')
        .update({
          'subsanado': subsanado,
          'foto_subsanacion_url': fotoUrl,
          'subsanado_por_id': subsanado ? usuarioId : null,
          'subsanado_at': subsanado ? DateTime.now().toIso8601String() : null,
          ..._viaTicket,
        })
        .eq('ticket_id', ticket.id)
        .select('id');

    try {
      final bitacora = [
        for (final row in (rows as List))
          {
            'id': _uuid.v4(),
            'ticket_id': ticket.id,
            'ticket_item_id': row['id'] as String,
            'hallazgo_id': ticket.hallazgoId,
            'accion': subsanado ? 'SUBSANADO' : 'DESHECHO',
            'usuario_id': usuarioId,
            'foto_subsanacion_url': fotoUrl,
          },
      ];
      if (bitacora.isNotEmpty) {
        await _client.from('ticket_item_subsanaciones').insert(bitacora);
      }
    } catch (e) {
      debugPrint(
        '⚠️ [TicketRepository] Error guardando bitácora de subsanación: $e',
      );
    }
  }

  /// Subsanar o deshacer en el módulo Tickets deja la vía en `TICKET` (borra
  /// la inspección si antes se había subsanado en terreno).
  static const Map<String, dynamic> _viaTicket = {
    'subsanado_via': 'TICKET',
    'subsanado_inspeccion_id': null,
    'subsanado_respuesta_id': null,
  };

  /// Subsana los tickets que las respuestas "Cumple" de [inspeccionId]
  /// marcaron con `subsana_ticket_id` (2026-12-17). Por cada una: el ticket
  /// debe seguir abierto, ser del mismo hallazgo (pregunta y embarcación) y la
  /// respuesta debe tener foto. Marca todos sus ítems como subsanados en
  /// inspección y lo envía a revisión del admin (no lo cierra).
  Future<int> _subsanarTicketsDesdeInspeccion({
    required String inspeccionId,
    required String empresaId,
    required String usuarioId,
  }) async {
    final respuestas = await _client
        .from('inspeccion_respuestas')
        .select('id, item_id, subsana_ticket_id')
        .eq('actividad_id', inspeccionId)
        .eq('estado', 'C')
        .not('subsana_ticket_id', 'is', null);
    if ((respuestas as List).isEmpty) return 0;

    final actividad = await _client
        .from('actividades')
        .select('numero_informe, embarcacion_id')
        .eq('id', inspeccionId)
        .maybeSingle();
    final numeroInforme = actividad?['numero_informe']?.toString();
    final embarcacionId = actividad?['embarcacion_id'] as String?;

    final fotos = await _client
        .from('registro_fotografico')
        .select('foto_url, inspeccion_respuesta_id')
        .eq('actividad_id', inspeccionId)
        .not('inspeccion_respuesta_id', 'is', null);
    final fotoPorRespuesta = <String, String>{
      for (final f in (fotos as List))
        if ((f['foto_url'] as String?)?.isNotEmpty == true)
          f['inspeccion_respuesta_id'] as String: f['foto_url'] as String,
    };

    var subsanados = 0;
    for (final r in respuestas) {
      final respuestaId = r['id'] as String;
      final ticketId = r['subsana_ticket_id'] as String;
      final fotoUrl = fotoPorRespuesta[respuestaId];
      if (fotoUrl == null) {
        debugPrint('🎫 Subsanar $ticketId: la respuesta no tiene foto.');
        continue;
      }
      final ticket = await getTicketById(ticketId);
      if (ticket == null ||
          !TicketReglas.puedeSubsanarDesdeInspeccion(ticket) ||
          ticket.empresaId != empresaId ||
          ticket.hallazgoId == null ||
          ticket.embarcacionId != embarcacionId) {
        debugPrint('🎫 Subsanar $ticketId: ya no corresponde, se omite.');
        continue;
      }
      final hallazgo = await _client
          .from('nc_hallazgos')
          .select('item_id')
          .eq('id', ticket.hallazgoId!)
          .maybeSingle();
      if (hallazgo?['item_id'] != r['item_id']) continue;

      final ahora = DateTime.now().toIso8601String();
      final items = await _client
          .from('ticket_items')
          .update({
            'subsanado': true,
            'foto_subsanacion_url': fotoUrl,
            'subsanado_por_id': usuarioId,
            'subsanado_at': ahora,
            'subsanado_via': 'INSPECCION',
            'subsanado_inspeccion_id': inspeccionId,
            'subsanado_respuesta_id': respuestaId,
          })
          .eq('ticket_id', ticketId)
          .select('id');
      try {
        final bitacora = [
          for (final i in (items as List))
            {
              'id': _uuid.v4(),
              'ticket_id': ticketId,
              'ticket_item_id': i['id'] as String,
              'hallazgo_id': ticket.hallazgoId,
              'accion': 'SUBSANADO',
              'usuario_id': usuarioId,
              'foto_subsanacion_url': fotoUrl,
              'via': 'INSPECCION',
              'inspeccion_id': inspeccionId,
              'inspeccion_respuesta_id': respuestaId,
            },
        ];
        if (bitacora.isNotEmpty) {
          await _client.from('ticket_item_subsanaciones').insert(bitacora);
        }
      } catch (e) {
        debugPrint('⚠️ Bitácora de subsanación en inspección falló: $e');
      }

      // Después de los ítems (si algo falla antes, el ticket no queda en
      // revisión sin ítems subsanados). Condicionado al estado leído: si otro
      // lo cambió entre medio, los ítems quedan subsanados y el ticket sigue
      // su curso normal.
      final rows = await _client
          .from('tickets')
          .update({
            'estado': TicketEstado.finalizadoPendienteRevision.value,
            // Si un técnico lo tenía tomado sigue como responsable (un
            // rechazo le llega a él); si estaba libre, queda el auditor.
            if (ticket.tomadoPorId == null) 'tomado_por_id': usuarioId,
          })
          .eq('id', ticketId)
          .eq('estado', ticket.estado.value)
          .select('id');
      if ((rows as List).isEmpty) continue;

      final ref = numeroInforme == null
          ? 'la inspección'
          : 'el informe N° $numeroInforme';
      await _registrarHistorial(
        ticketId: ticketId,
        usuarioId: usuarioId,
        accion: TicketHistorialAccion.subsanadoEnInspeccion,
        comentario: 'Verificado en terreno en $ref: cumple.',
      );
      final destinatarios = <String>{
        ticket.generadoPorId,
        if (ticket.tomadoPorId != null) ticket.tomadoPorId!,
      }..remove(usuarioId);
      for (final id in destinatarios) {
        await _crearNotificacion(
          ticketId: ticketId,
          usuarioDestinoId: id,
          tipo: TicketNotificacionTipo.tomado,
          mensaje: 'El ticket se subsanó en terreno ($ref) y pasó a revisión.',
        );
      }
      subsanados++;
    }
    return subsanados;
  }

  /// Filas de la caché local `inspeccion_nc_abiertos` de [empresaId]: tickets
  /// de NC por pregunta (con hallazgo) no cerrados, con la pregunta y la
  /// embarcación del hallazgo (2026-12-17).
  Future<List<Map<String, dynamic>>> filasCacheNcAbiertos(
    String empresaId,
  ) async {
    final rows = await _client
        .from('tickets')
        .select(
          'id, codigo_ticket, estado, embarcacion_id, created_at, '
          'nc_hallazgos!inner(item_id, tipo_actividad, embarcacion_id, '
          'fecha_primera_deteccion), ticket_items(count)',
        )
        .eq('empresa_id', empresaId)
        .eq('eliminado', false)
        // En revisión tampoco: ya no se puede subsanar desde la inspección.
        .inFilter('estado', [
          TicketEstado.abierto.value,
          TicketEstado.tomado.value,
          TicketEstado.parcial.value,
        ])
        .not('hallazgo_id', 'is', null);
    return [
      for (final r in (rows as List).cast<Map<String, dynamic>>())
        if (r['nc_hallazgos'] is Map)
          _filaNcAbierto(empresaId, r, r['nc_hallazgos'] as Map),
    ];
  }

  static Map<String, dynamic> _filaNcAbierto(
    String empresaId,
    Map<String, dynamic> r,
    Map h,
  ) {
    final conteo = r['ticket_items'];
    final ocurrencias = conteo is List && conteo.isNotEmpty
        ? (conteo.first['count'] as num?)?.toInt() ?? 1
        : 1;
    return {
      'ticket_id': r['id'],
      'codigo_ticket': r['codigo_ticket'],
      'estado': r['estado'],
      'empresa_id': empresaId,
      'tipo_inspeccion': h['tipo_actividad'],
      'embarcacion_id': h['embarcacion_id'] ?? r['embarcacion_id'],
      'item_id': h['item_id'],
      'desde': (h['fecha_primera_deteccion'] ?? r['created_at'])?.toString(),
      'ocurrencias': ocurrencias,
    };
  }

  /// Finaliza el ticket que [usuarioId] tiene tomado y lo envía a revisión
  /// del admin, con el [comentario] de cierre (qué se hizo) para el revisor.
  /// Sirve también para tickets sin ítems (ej. SOLICITUD).
  Future<void> finalizarTicket({
    required String ticketId,
    required String usuarioId,
    required String comentario,
  }) async {
    if (comentario.trim().isEmpty) {
      throw TicketAccionFallidaException('Escribe el comentario de cierre.');
    }
    final items = await getItems(ticketId);
    if (items.isNotEmpty && items.any((i) => !i.subsanado)) {
      throw TicketAccionFallidaException('Aún hay observaciones sin subsanar.');
    }

    final rows = await _client
        .from('tickets')
        .update({'estado': TicketEstado.finalizadoPendienteRevision.value})
        .eq('id', ticketId)
        .eq('estado', TicketEstado.tomado.value)
        .eq('tomado_por_id', usuarioId)
        .select();

    if ((rows as List).isEmpty) {
      throw TicketAccionFallidaException(
        'No se pudo finalizar: el ticket ya no está tomado por ti.',
      );
    }

    await _registrarHistorial(
      ticketId: ticketId,
      usuarioId: usuarioId,
      accion: TicketHistorialAccion.finalizado,
      comentario: comentario.trim(),
    );
  }

  /// Elimina (borrado lógico) un ticket. Solo el autor del ticket o un admin
  /// pueden hacerlo (reforzado también por un trigger en la base de datos,
  /// ver supabase_migration_tickets_borrado_y_mejoras.sql).
  Future<void> eliminarTicket({
    required String ticketId,
    required String usuarioId,
  }) async {
    try {
      final rows = await _client
          .from('tickets')
          .update({'eliminado': true})
          .eq('id', ticketId)
          .select();

      if ((rows as List).isEmpty) {
        throw TicketAccionFallidaException(
          'No se pudo eliminar: el ticket ya no existe o no tienes permiso.',
        );
      }
    } on PostgrestException catch (e) {
      throw TicketAccionFallidaException(
        'No se pudo eliminar el ticket: ${e.message}',
      );
    }
  }

  // ---------------------------------------------------------------------
  // REVISIÓN (ADMIN)
  // ---------------------------------------------------------------------

  Future<void> aprobarTicket({
    required String ticketId,
    required String adminId,
  }) async {
    final rows = await _client
        .from('tickets')
        .update({
          'estado': TicketEstado.cerrado.value,
          'revisado_por_id': adminId,
          'revisado_at': DateTime.now().toIso8601String(),
          'rechazado': false,
        })
        .eq('id', ticketId)
        .eq('estado', TicketEstado.finalizadoPendienteRevision.value)
        .select();

    if ((rows as List).isEmpty) {
      throw TicketAccionFallidaException(
        'No se pudo aprobar: el ticket ya no está pendiente de revisión.',
      );
    }

    await _registrarHistorial(
      ticketId: ticketId,
      usuarioId: adminId,
      accion: TicketHistorialAccion.revisadoAprobado,
    );

    final ticket = TicketModel.fromMap(rows.first);
    final destinatarios = <String>{ticket.generadoPorId};
    for (final id in destinatarios) {
      await _crearNotificacion(
        ticketId: ticketId,
        usuarioDestinoId: id,
        tipo: TicketNotificacionTipo.aprobado,
        mensaje: 'Tu ticket fue aprobado.',
      );
    }
  }

  Future<void> rechazarTicket({
    required String ticketId,
    required String adminId,
    required String motivo,
  }) async {
    final antes = await getTicketById(ticketId);
    final rows = await _client
        .from('tickets')
        .update({
          'estado': TicketEstado.parcial.value,
          'tomado_por_id': null,
          'rechazado': true,
          'motivo_rechazo': motivo,
          'rechazado_por_id': adminId,
          'rechazado_at': DateTime.now().toIso8601String(),
        })
        .eq('id', ticketId)
        .eq('estado', TicketEstado.finalizadoPendienteRevision.value)
        .select();

    if ((rows as List).isEmpty) {
      throw TicketAccionFallidaException(
        'No se pudo rechazar: el ticket ya no está pendiente de revisión.',
      );
    }

    await _registrarHistorial(
      ticketId: ticketId,
      usuarioId: adminId,
      accion: TicketHistorialAccion.revisadoRechazado,
      comentario: motivo,
    );

    final ticket = TicketModel.fromMap(rows.first);
    final destinatarios = <String>{
      ticket.generadoPorId,
      if (antes?.tomadoPorId != null) antes!.tomadoPorId!,
    };
    for (final id in destinatarios) {
      await _crearNotificacion(
        ticketId: ticketId,
        usuarioDestinoId: id,
        tipo: TicketNotificacionTipo.rechazado,
        mensaje: 'Tu ticket fue rechazado: $motivo',
      );
    }
  }

  Future<void> _registrarHistorial({
    required String ticketId,
    required String usuarioId,
    required TicketHistorialAccion accion,
    String? comentario,
  }) async {
    try {
      await _client.from('ticket_historial_tomas').insert({
        'id': _uuid.v4(),
        'ticket_id': ticketId,
        'usuario_id': usuarioId,
        'accion': accion.value,
        'comentario': comentario,
      });
    } catch (e) {
      debugPrint('⚠️ [TicketRepository] Error registrando historial: $e');
    }
  }

  Future<void> _crearNotificacion({
    required String ticketId,
    required String usuarioDestinoId,
    required TicketNotificacionTipo tipo,
    required String mensaje,
  }) async {
    try {
      await _client.from('ticket_notificaciones').insert({
        'id': _uuid.v4(),
        'ticket_id': ticketId,
        'usuario_destino_id': usuarioDestinoId,
        'tipo': tipo.value,
        'mensaje': mensaje,
      });
    } catch (e) {
      debugPrint('⚠️ [TicketRepository] Error creando notificación: $e');
    }
  }

  // ---------------------------------------------------------------------
  // NOTIFICACIONES IN-APP
  // ---------------------------------------------------------------------

  Future<List<TicketNotificacionModel>> getNotificaciones(
    String usuarioId, {
    int limit = 30,
  }) async {
    final rows = await _client
        .from('ticket_notificaciones')
        .select()
        .eq('usuario_destino_id', usuarioId)
        .order('created_at', ascending: false)
        .limit(limit);
    return (rows as List)
        .map((e) => TicketNotificacionModel.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  Future<int> countNoLeidas(String usuarioId) async {
    final rows = await _client
        .from('ticket_notificaciones')
        .select('id')
        .eq('usuario_destino_id', usuarioId)
        .eq('leido', false);
    return (rows as List).length;
  }

  Future<void> marcarNotificacionLeida(String id) async {
    await _client
        .from('ticket_notificaciones')
        .update({'leido': true})
        .eq('id', id);
  }

  // ---------------------------------------------------------------------
  // REALTIME
  // ---------------------------------------------------------------------

  /// Se suscribe a cambios de la tabla `tickets` para refrescar listas en vivo.
  RealtimeChannel subscribeTickets(void Function() onChange) {
    final channel = _client.channel('tickets_realtime_${_uuid.v4()}');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'tickets',
          callback: (payload) => onChange(),
        )
        .subscribe();
    return channel;
  }

  /// Se suscribe a notificaciones nuevas para el usuario actual.
  RealtimeChannel subscribeNotificaciones({
    required String usuarioId,
    required void Function(TicketNotificacionModel) onNotify,
  }) {
    final channel = _client.channel('ticket_notif_realtime_${_uuid.v4()}');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'ticket_notificaciones',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'usuario_destino_id',
            value: usuarioId,
          ),
          callback: (payload) {
            onNotify(TicketNotificacionModel.fromMap(payload.newRecord));
          },
        )
        .subscribe();
    return channel;
  }

  Future<void> unsubscribe(RealtimeChannel channel) async {
    await _client.removeChannel(channel);
  }

  /// Área guardada en la actividad (pre zarpe: sin centro). Consulta aparte y
  /// tolerante: si la columna aún no existe en Supabase, devuelve null.
  Future<String?> _areaDeActividad(String actividadId) async {
    try {
      final r = await _client
          .from('actividades')
          .select('area_id')
          .eq('id', actividadId)
          .maybeSingle();
      return r?['area_id'] as String?;
    } catch (_) {
      return null;
    }
  }
}
