import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../../ast/domain/ast_hallazgo_vinculo.dart';
import '../../domain/models/ticket_historial_entry.dart';
import '../../domain/models/ticket_item_model.dart';
import '../../domain/models/ticket_model.dart';
import '../../domain/ticket_catalog_filter.dart';

/// Qué pasó al generar los tickets de un AST.
class TicketAstResultado {
  /// Tickets nuevos (hallazgos que no repetían otro).
  final int creados;

  /// Ocurrencias sumadas a un ticket existente (repeticiones).
  final int ocurrencias;

  /// De esas, cuántas vinculó el sync solo por título parecido.
  final int automaticas;

  /// Algún hallazgo repite otro que todavía no tiene ticket (su AST no ha
  /// terminado de subir): el informe NO se marca y se reintenta.
  final bool pendiente;

  const TicketAstResultado({
    this.creados = 0,
    this.ocurrencias = 0,
    this.automaticas = 0,
    this.pendiente = false,
  });
}

/// Ticket AST abierto con los textos de sus ocurrencias, para el vínculo
/// automático por título.
class _CandidatoAst {
  final TicketModel ticket;
  final String hallazgoRaizId;
  final List<String> textos;
  const _CandidatoAst(this.ticket, this.hallazgoRaizId, this.textos);
}

/// Tickets por hallazgo AST (2026-11-29). Un ticket por hallazgo REAL: si un
/// hallazgo repite otro (vínculo del auditor o, si se le olvidó, título casi
/// idéntico del mismo servicio y embarcación), se suma como ítem al mismo
/// ticket, como las ocurrencias de los NC de inspección.
///
/// Idempotente: cada `ast_hallazgos` queda en un solo ítem
/// (`uq_ticket_items_ast_hallazgo`) y un hallazgo raíz en un solo ticket
/// (`uq_tickets_ast_hallazgo`).
class TicketAstRepository {
  final SupabaseClient _client;
  static const _uuid = Uuid();

  TicketAstRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  /// Genera o reconcilia los tickets de los hallazgos del AST [informeId].
  /// Solo lo llama el sync para AST propios, finalizados y subidos completos.
  Future<TicketAstResultado> generarDesdeAst({
    required String informeId,
    required String usuarioId,
  }) async {
    final informe = await _client
        .from('ast_informes')
        .select(
          'id, empresa_id, estado_final, correlativo, area_id, centro_id, '
          'contratista_id, embarcacion_id, fecha_realizacion',
        )
        .eq('id', informeId)
        .maybeSingle();
    if (informe == null || informe['estado_final'] != 'En Seguimiento') {
      return const TicketAstResultado();
    }
    final empresaId = informe['empresa_id'] as String?;
    if (empresaId == null) return const TicketAstResultado();
    final contratistaId = informe['contratista_id'] as String?;
    final embarcacionId = informe['embarcacion_id'] as String?;

    final hallazgos =
        ((await _client
                    .from('ast_hallazgos')
                    .select(
                      'id, numero, titulo, detalle, foto_path, '
                      'repite_hallazgo_id, vinculo_tipo',
                    )
                    .eq('informe_id', informeId)
                    .order('numero'))
                as List)
            .cast<Map<String, dynamic>>();
    if (hallazgos.isEmpty) return const TicketAstResultado();

    final idsInforme = hallazgos.map((h) => h['id'] as String).toSet();
    final yaConItem = await _hallazgosConItem(idsInforme.toList());
    final fechaInforme =
        DateTime.tryParse(informe['fecha_realizacion']?.toString() ?? '') ??
        DateTime.now();

    var creados = 0;
    var ocurrencias = 0;
    var automaticas = 0;
    var pendiente = false;
    List<_CandidatoAst>? candidatos;

    for (final h in hallazgos) {
      final hallazgoId = h['id'] as String;
      if (yaConItem.contains(hallazgoId)) continue;
      final titulo = (h['titulo'] as String?)?.trim() ?? '';
      final detalle = (h['detalle'] as String?)?.trim() ?? '';
      if (AstVinculo.esVacio(titulo, detalle)) continue;

      TicketModel? destino;
      String? vinculoAutomaticoA;
      final repite = h['repite_hallazgo_id'] as String?;

      if (repite != null) {
        final r = await _ticketDeHallazgo(
          repite,
          usuarioId: usuarioId,
          fechaInforme: fechaInforme,
        );
        if (r.esperar) {
          pendiente = true;
          continue;
        }
        destino = r.ticket;
      } else if (h['vinculo_tipo'] != AstVinculoTipo.descartado &&
          contratistaId != null) {
        candidatos ??= await _candidatos(
          empresaId: empresaId,
          contratistaId: contratistaId,
          embarcacionId: embarcacionId,
          idsInforme: idsInforme,
        );
        final texto = AstVinculo.textoComparable(titulo, detalle);
        final mejor = AstVinculo.mejorCandidato<_CandidatoAst>(
          texto: texto,
          candidatos: candidatos,
          textosDe: (c) => c.textos,
          umbral: AstVinculo.umbralAutomatico,
        );
        if (mejor != null &&
            AstVinculo.sirveParaAutomatico(texto, mejor.puntaje)) {
          destino = mejor.candidato.ticket;
          vinculoAutomaticoA = mejor.candidato.hallazgoRaizId;
        }
      }

      // Dos hallazgos del mismo AST son cosas distintas: un ticket que ya
      // recibió un hallazgo de este informe deja de ser candidato.
      if (destino != null) {
        final usado = destino.id;
        candidatos?.removeWhere((c) => c.ticket.id == usado);
      }

      final item = _item(
        ticketId: destino?.id ?? '',
        hallazgo: h,
        titulo: titulo,
        detalle: detalle,
        correlativo: informe['correlativo']?.toString(),
      );

      if (destino != null) {
        final agregado = await _agregarOcurrencia(
          ticket: destino,
          item: item,
          informe: informe,
          usuarioId: usuarioId,
          automatica: vinculoAutomaticoA != null,
        );
        if (agregado) ocurrencias++;
        if (vinculoAutomaticoA != null) {
          automaticas++;
          // Se deja en el hallazgo (fila propia) para el dashboard.
          await _client
              .from('ast_hallazgos')
              .update({
                'repite_hallazgo_id': vinculoAutomaticoA,
                'vinculo_tipo': AstVinculoTipo.automatico,
              })
              .eq('id', hallazgoId);
        }
        continue;
      }

      if (await _crearTicket(
        hallazgoId: hallazgoId,
        titulo: titulo,
        detalle: detalle,
        informe: informe,
        usuarioId: usuarioId,
        item: item,
      )) {
        creados++;
      }
    }

    return TicketAstResultado(
      creados: creados,
      ocurrencias: ocurrencias,
      automaticas: automaticas,
      pendiente: pendiente,
    );
  }

  Future<Set<String>> _hallazgosConItem(List<String> ids) async {
    if (ids.isEmpty) return {};
    final rows = await _client
        .from('ticket_items')
        .select('referencia_id')
        .eq('origen_item', TicketItemOrigen.astHallazgo.value)
        .inFilter('referencia_id', ids);
    return {
      for (final r in (rows as List))
        if (r['referencia_id'] != null) r['referencia_id'] as String,
    };
  }

  /// Corte de los tickets automáticos (igual que en inspecciones).
  static final corteTickets = DateTime.utc(2026, 8, 31);

  /// Máximo de días que un AST espera a que el hallazgo que repite tenga
  /// ticket. Después se crea un ticket nuevo (no queda trabado para siempre).
  static const diasMaxEspera = 7;

  /// Ticket donde quedó el hallazgo [hallazgoId] que se repite. `esperar` si
  /// ese hallazgo todavía no tiene ticket pero lo tendrá pronto: es de un AST
  /// propio que aún no sube o no se procesa, y el AST que lo repite
  /// ([fechaInforme]) tiene menos de [diasMaxEspera] días. Si no (vacío,
  /// eliminado, de otro usuario, anterior al corte o espera vencida), ticket
  /// null y se crea uno nuevo.
  Future<({TicketModel? ticket, bool esperar})> _ticketDeHallazgo(
    String hallazgoId, {
    required String usuarioId,
    required DateTime fechaInforme,
  }) async {
    final item = await _client
        .from('ticket_items')
        .select('ticket_id')
        .eq('origen_item', TicketItemOrigen.astHallazgo.value)
        .eq('referencia_id', hallazgoId)
        .maybeSingle();
    if (item != null) {
      final row = await _client
          .from('tickets')
          .select()
          .eq('id', item['ticket_id'] as String)
          .maybeSingle();
      if (row == null) return (ticket: null, esperar: false);
      final t = TicketModel.fromMap(row);
      return (ticket: t.eliminado ? null : t, esperar: false);
    }

    final puedeEsperar =
        DateTime.now().difference(fechaInforme).inDays <= diasMaxEspera;
    final ref = await _client
        .from('ast_hallazgos')
        .select('titulo, detalle, informe_id')
        .eq('id', hallazgoId)
        .maybeSingle();
    // Aún no sube (AST propio hecho offline): esperar.
    if (ref == null) return (ticket: null, esperar: puedeEsperar);
    if (AstVinculo.esVacio(
      ref['titulo'] as String?,
      ref['detalle'] as String?,
    )) {
      return (ticket: null, esperar: false);
    }
    final inf = await _client
        .from('ast_informes')
        .select(
          'estado_final, tickets_generados_at, usuario_id, fecha_realizacion',
        )
        .eq('id', ref['informe_id'] as String)
        .maybeSingle();
    final fechaRef = DateTime.tryParse(
      inf?['fecha_realizacion']?.toString() ?? '',
    );
    // Solo se procesará si es propio y desde el corte (el sync solo procesa
    // los AST de su dueño).
    final seProcesara =
        inf != null &&
        inf['estado_final'] == 'En Seguimiento' &&
        inf['tickets_generados_at'] == null &&
        inf['usuario_id'] == usuarioId &&
        fechaRef != null &&
        !fechaRef.isBefore(corteTickets);
    return (ticket: null, esperar: seProcesara && puedeEsperar);
  }

  /// Tickets AST abiertos del mismo servicio y embarcación, con los títulos
  /// de sus ocurrencias. No incluye los que ya tienen un hallazgo de este
  /// informe ([idsInforme]): dos hallazgos del mismo AST son cosas distintas.
  Future<List<_CandidatoAst>> _candidatos({
    required String empresaId,
    required String contratistaId,
    required String? embarcacionId,
    required Set<String> idsInforme,
  }) async {
    final rows = await _client
        .from('tickets')
        .select()
        .eq('origen', TicketOrigen.ast.value)
        .eq('empresa_id', empresaId)
        .eq('contratista_id', contratistaId)
        .eq('eliminado', false)
        .neq('estado', TicketEstado.cerrado.value);
    final tickets = (rows as List)
        .map((r) => TicketModel.fromMap(r as Map<String, dynamic>))
        .where(
          (t) => AstVinculo.mismoContexto(
            contratistaA: contratistaId,
            embarcacionA: embarcacionId,
            contratistaB: t.contratistaId,
            embarcacionB: t.embarcacionId,
          ),
        )
        .toList();
    if (tickets.isEmpty) return [];

    final items = await consultarEnLotes(
      tickets.map((t) => t.id).toList(),
      (lote) => _client
          .from('ticket_items')
          .select('ticket_id, referencia_id, pregunta, descripcion, orden')
          .eq('origen_item', TicketItemOrigen.astHallazgo.value)
          .inFilter('ticket_id', lote),
    );
    final textos = <String, List<String>>{};
    final raiz = <String, String>{};
    final ordenRaiz = <String, int>{};
    final conHallazgoDeEsteInforme = <String>{};
    for (final i in (items as List)) {
      final tid = i['ticket_id'] as String;
      if (idsInforme.contains(i['referencia_id'])) {
        conHallazgoDeEsteInforme.add(tid);
      }
      final p = (i['pregunta'] as String?)?.trim() ?? '';
      final d = (i['descripcion'] as String?)?.trim() ?? '';
      textos.putIfAbsent(tid, () => []).add(p.isNotEmpty ? p : d);
      final orden = (i['orden'] as int?) ?? 0;
      if (!ordenRaiz.containsKey(tid) || orden < ordenRaiz[tid]!) {
        ordenRaiz[tid] = orden;
        raiz[tid] = i['referencia_id'] as String;
      }
    }
    return [
      for (final t in tickets)
        if (textos[t.id] != null && !conHallazgoDeEsteInforme.contains(t.id))
          _CandidatoAst(t, t.astHallazgoId ?? raiz[t.id]!, textos[t.id]!),
    ];
  }

  TicketItemModel _item({
    required String ticketId,
    required Map<String, dynamic> hallazgo,
    required String titulo,
    required String detalle,
    required String? correlativo,
  }) {
    final foto = hallazgo['foto_path'] as String?;
    return TicketItemModel(
      id: _uuid.v4(),
      ticketId: ticketId,
      origenItem: TicketItemOrigen.astHallazgo,
      referenciaId: hallazgo['id'] as String,
      pregunta: titulo.isEmpty ? null : titulo,
      descripcion: detalle.isNotEmpty ? detalle : 'Sin detalle del hallazgo.',
      // foto_path queda como URL cuando la evidencia ya subió.
      fotoOriginalUrl: foto != null && foto.startsWith('http') ? foto : null,
      // En el detalle cada ocurrencia muestra de qué AST viene.
      categoria: correlativo ?? 'AST',
      numeroPregunta: (hallazgo['numero'] as num?)?.toInt(),
    );
  }

  TicketItemModel _conTicket(TicketItemModel i, String ticketId, int orden) =>
      TicketItemModel(
        id: i.id,
        ticketId: ticketId,
        origenItem: i.origenItem,
        referenciaId: i.referenciaId,
        pregunta: i.pregunta,
        descripcion: i.descripcion,
        fotoOriginalUrl: i.fotoOriginalUrl,
        categoria: i.categoria,
        numeroPregunta: i.numeroPregunta,
        orden: orden,
      );

  bool _esDuplicado(Object e) => e is PostgrestException && e.code == '23505';

  /// Crea el ticket del hallazgo raíz y su ítem. True si quedó creado.
  ///
  /// No se puede borrar un ticket (no hay política DELETE en `tickets`), así
  /// que no hay rollback: si un intento anterior creó el ticket pero falló el
  /// ítem, este intento encuentra el ticket por `ast_hallazgo_id` y le agrega
  /// el ítem que falta (reparación). Si el ticket se eliminó, se respeta.
  Future<bool> _crearTicket({
    required String hallazgoId,
    required String titulo,
    required String detalle,
    required Map<String, dynamic> informe,
    required String usuarioId,
    required TicketItemModel item,
  }) async {
    final existente = await _repararTicketExistente(hallazgoId, item);
    if (existente != null) return existente;

    final asunto = titulo.isNotEmpty ? titulo : detalle;
    final ticket = TicketModel(
      id: _uuid.v4(),
      empresaId: informe['empresa_id'] as String,
      origen: TicketOrigen.ast,
      tipoTicket: TicketTipo.revisionObservaciones,
      tipoInspeccion: 'AST',
      numeroInforme: informe['correlativo']?.toString(),
      areaId: informe['area_id'] as String?,
      centroId: informe['centro_id'] as String?,
      embarcacionId: informe['embarcacion_id'] as String?,
      contratistaId: informe['contratista_id'] as String?,
      asunto: asunto.length > 120 ? '${asunto.substring(0, 120)}…' : asunto,
      generadoPorId: usuarioId,
      astInformeId: informe['id'] as String,
      astHallazgoId: hallazgoId,
    );
    try {
      await _client.from('tickets').insert(ticket.toInsertMap());
    } catch (e) {
      // Otro dispositivo lo creó entre la búsqueda y el insert.
      if (_esDuplicado(e)) {
        return await _repararTicketExistente(hallazgoId, item) ?? false;
      }
      rethrow;
    }
    // Si esto falla, el próximo sync lo repara (ver arriba).
    try {
      await _client
          .from('ticket_items')
          .insert(_conTicket(item, ticket.id, 0).toInsertMap());
    } catch (e) {
      if (_esDuplicado(e)) return false;
      rethrow;
    }
    return true;
  }

  /// Si ya hay un ticket con `ast_hallazgo_id` = [hallazgoId]: le agrega el
  /// ítem si le falta y devuelve true (o false si ya estaba o el ticket se
  /// eliminó). Null si no existe.
  Future<bool?> _repararTicketExistente(
    String hallazgoId,
    TicketItemModel item,
  ) async {
    final row = await _client
        .from('tickets')
        .select('id, eliminado')
        .eq('ast_hallazgo_id', hallazgoId)
        .maybeSingle();
    if (row == null) return null;
    if (row['eliminado'] == true) return false;
    try {
      await _client
          .from('ticket_items')
          .insert(_conTicket(item, row['id'] as String, 0).toInsertMap());
      return true;
    } catch (e) {
      if (_esDuplicado(e)) return false;
      rethrow;
    }
  }

  /// Suma la ocurrencia al ticket. Como en los NC: si estaba cerrado se
  /// reabre, y si esperaba revisión vuelve a parcial. False si ya estaba.
  Future<bool> _agregarOcurrencia({
    required TicketModel ticket,
    required TicketItemModel item,
    required Map<String, dynamic> informe,
    required String usuarioId,
    required bool automatica,
  }) async {
    // Primero el estado del ticket (idempotente) y después el ítem: si algo
    // falla entre medio, el reintento vuelve a hacer ambos. Al revés, un
    // reintento vería el ítem, saltaría el hallazgo y el ticket quedaría sin
    // reabrir.
    final eraCerrado = ticket.estado == TicketEstado.cerrado;
    final eraPendienteRevision =
        ticket.estado == TicketEstado.finalizadoPendienteRevision;
    final estado = eraCerrado
        ? TicketEstado.abierto
        : eraPendienteRevision
        ? TicketEstado.parcial
        : ticket.estado;
    await _client
        .from('tickets')
        .update({
          'ast_informe_id': informe['id'],
          'numero_informe': informe['correlativo']?.toString(),
          'area_id': informe['area_id'],
          'centro_id': informe['centro_id'],
          'embarcacion_id': informe['embarcacion_id'],
          'estado': estado.value,
          if (eraCerrado || eraPendienteRevision) 'tomado_por_id': null,
          if (eraCerrado) 'revisado_por_id': null,
          if (eraCerrado) 'revisado_at': null,
          if (eraCerrado) 'rechazado': false,
          if (eraCerrado) 'motivo_rechazo': null,
          if (eraCerrado) 'rechazado_por_id': null,
          if (eraCerrado) 'rechazado_at': null,
        })
        .eq('id', ticket.id);

    final items = await _client
        .from('ticket_items')
        .select('orden')
        .eq('ticket_id', ticket.id);
    final siguiente = (items as List).fold<int>(0, (m, i) {
      final o = (i['orden'] as int?) ?? 0;
      return o >= m ? o + 1 : m;
    });
    try {
      await _client
          .from('ticket_items')
          .insert(_conTicket(item, ticket.id, siguiente).toInsertMap());
    } catch (e) {
      if (_esDuplicado(e)) return false;
      rethrow;
    }

    final ref = informe['correlativo']?.toString() ?? 'un AST nuevo';
    try {
      await _client.from('ticket_historial_tomas').insert({
        'id': _uuid.v4(),
        'ticket_id': ticket.id,
        'usuario_id': usuarioId,
        'accion': eraCerrado
            ? TicketHistorialAccion.reabierto.value
            : TicketHistorialAccion.nuevaOcurrencia.value,
        'comentario':
            '${eraCerrado ? 'Reabierto por nueva detección' : 'Nueva detección'} '
            'en $ref'
            '${automatica ? ' (vinculado automáticamente por título parecido).' : '.'}',
      });
    } catch (e) {
      debugPrint('⚠️ Historial de ticket AST ${ticket.id} falló: $e');
    }
    return true;
  }

  /// Filas para la caché local `ast_hallazgos_abiertos` de [empresaId]:
  /// tickets AST abiertos y los cerrados de los últimos 60 días (estos solo
  /// para saber qué hallazgos ya tienen ticket).
  Future<List<Map<String, dynamic>>> filasCacheAbiertos(
    String empresaId, {
    DateTime? ahora,
  }) async {
    final desde = (ahora ?? DateTime.now()).toUtc().subtract(
      const Duration(days: 60),
    );
    final rows = await _client
        .from('tickets')
        .select()
        .eq('origen', TicketOrigen.ast.value)
        .eq('empresa_id', empresaId)
        .eq('eliminado', false)
        .or(
          'estado.neq.${TicketEstado.cerrado.value},'
          'updated_at.gte.${desde.toIso8601String()}',
        );
    final tickets = (rows as List)
        .map((r) => TicketModel.fromMap(r as Map<String, dynamic>))
        .toList();
    if (tickets.isEmpty) return const [];

    final items = await consultarEnLotes(
      tickets.map((t) => t.id).toList(),
      (lote) => _client
          .from('ticket_items')
          .select(
            'ticket_id, referencia_id, pregunta, descripcion, '
            'foto_original_url, orden',
          )
          .eq('origen_item', TicketItemOrigen.astHallazgo.value)
          .inFilter('ticket_id', lote),
    );
    final porTicket = <String, List<Map<String, dynamic>>>{};
    for (final i in (items as List)) {
      porTicket
          .putIfAbsent(i['ticket_id'] as String, () => [])
          .add((i as Map).cast<String, dynamic>());
    }

    final informeIds = tickets
        .map((t) => t.astInformeId)
        .whereType<String>()
        .toSet()
        .toList();
    final fechas = <String, String>{};
    if (informeIds.isNotEmpty) {
      final inf = await consultarEnLotes(
        informeIds,
        (lote) => _client
            .from('ast_informes')
            .select('id, fecha_realizacion')
            .inFilter('id', lote),
      );
      for (final r in inf) {
        fechas[r['id'] as String] = r['fecha_realizacion']?.toString() ?? '';
      }
    }

    return [
      for (final t in tickets)
        if (porTicket[t.id]?.isNotEmpty ?? false)
          filaCache(t, porTicket[t.id]!, ultimaFecha: fechas[t.astInformeId]),
    ];
  }

  /// Una fila de la caché a partir del ticket y sus ítems AST.
  @visibleForTesting
  static Map<String, dynamic> filaCache(
    TicketModel t,
    List<Map<String, dynamic>> items, {
    String? ultimaFecha,
  }) {
    final orden = [...items]
      ..sort(
        (a, b) =>
            ((a['orden'] as int?) ?? 0).compareTo((b['orden'] as int?) ?? 0),
      );
    final primero = orden.first;
    final ultimo = orden.last;
    String? foto;
    for (final i in orden.reversed) {
      final f = i['foto_original_url'] as String?;
      if (f != null && f.isNotEmpty) {
        foto = f;
        break;
      }
    }
    return {
      'ticket_id': t.id,
      'codigo_ticket': t.codigoTicket,
      'estado': t.estado.value,
      'empresa_id': t.empresaId,
      'contratista_id': t.contratistaId,
      'embarcacion_id': t.embarcacionId,
      'centro_id': t.centroId,
      'hallazgo_id': t.astHallazgoId ?? primero['referencia_id'],
      'titulo': primero['pregunta'] ?? t.asunto ?? '',
      'detalle': primero['descripcion'] ?? '',
      'titulo_ultimo': ultimo['pregunta'],
      'foto_url': foto,
      'ultimo_correlativo': t.numeroInforme,
      'ultima_fecha': ultimaFecha,
      'ocurrencias': orden.length,
      'ids_ocurrencias': jsonEncode([
        for (final i in orden) i['referencia_id'],
      ]),
    };
  }
}
