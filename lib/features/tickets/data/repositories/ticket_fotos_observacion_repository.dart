import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../../ast/domain/ast_hallazgo_vinculo.dart';
import '../../domain/models/ticket_historial_entry.dart';
import '../../domain/models/ticket_item_model.dart';
import '../../domain/models/ticket_model.dart';
import '../../domain/ticket_catalog_filter.dart';
import '../../domain/ticket_reglas.dart';

/// Tickets de "fotos con observación" de inspecciones de buceo y embarcación
/// con continuidad entre inspecciones (2026-11-29). La unidad sigue siendo la
/// observación escrita (varias fotos con la misma observación = un ítem), pero
/// si la observación repite una pendiente (vínculo del auditor o, si se le
/// olvidó, texto casi idéntico en la misma embarcación y tipo de inspección)
/// se suma como ítem al ticket que ya existe, en vez de crear otro.
///
/// Idempotente por ítem: una foto (`registro_fotografico.id`) queda en un
/// solo ítem (`uq_ticket_items_foto_observacion` desde 2026-11-30).
class TicketFotosObservacionRepository {
  final SupabaseClient _client;
  static const _uuid = Uuid();
  static const automaticoTipo = 'FOTOS_OBSERVACION';

  /// Se apaga solo si la migración de las columnas de vínculo aún no corre.
  static bool _vinculoEnNube = true;

  TicketFotosObservacionRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  /// Genera/reconcilia los tickets de fotos con observación de la inspección.
  Future<({List<TicketModel> creados, List<TicketModel> reutilizados})>
  procesar({
    required String inspeccionId,
    required String empresaId,
    required String generadoPorId,
    DateTime? fechaLimite,
  }) async {
    final creados = <TicketModel>[];
    final reutilizados = <TicketModel>[];

    final fotos = (await _fotos(inspeccionId))
        .where(
          (f) =>
              f['inspeccion_respuesta_id'] == null &&
              TicketReglas.esObservacionFotoReal(f['descripcion'] as String?),
        )
        .toList();
    if (fotos.isEmpty) return (creados: creados, reutilizados: reutilizados);

    final grupos = <String, List<Map<String, dynamic>>>{};
    for (final f in fotos) {
      final clave = (f['descripcion'] as String).trim().toLowerCase();
      grupos.putIfAbsent(clave, () => []).add(f);
    }

    final idsFotos = fotos.map((f) => f['id'] as String).toSet();
    final conItem = await _ticketDeFotos(idsFotos.toList());

    final actividad = await _client
        .from('actividades')
        .select('tipo_actividad, numero_informe, centro_id, embarcacion_id')
        .eq('id', inspeccionId)
        .single();
    final tipo = actividad['tipo_actividad'] as String?;
    final centroId = actividad['centro_id'] as String?;
    final embarcacionId = actividad['embarcacion_id'] as String?;
    final numeroInforme = actividad['numero_informe']?.toString();
    String? areaId;
    if (centroId != null) {
      final c = await _client
          .from('centros')
          .select('area_id')
          .eq('id', centroId)
          .maybeSingle();
      areaId = c?['area_id'] as String?;
    } else {
      // Pre zarpe: sin centro, el área viene en la actividad.
      areaId = await _areaDeActividad(inspeccionId);
    }
    String? contratistaId;
    if (embarcacionId != null) {
      final e = await _client
          .from('embarcaciones')
          .select('contratista_id')
          .eq('id', embarcacionId)
          .maybeSingle();
      contratistaId = e?['contratista_id'] as String?;
    }
    final contexto = (
      inspeccionId: inspeccionId,
      empresaId: empresaId,
      tipo: tipo,
      numeroInforme: numeroInforme,
      areaId: areaId,
      centroId: centroId,
      embarcacionId: embarcacionId,
      contratistaId: contratistaId,
    );

    List<_Candidato>? candidatos;

    for (final entry in grupos.entries) {
      final grupo = entry.value;
      final yaEn = grupo
          .map((f) => conItem[f['id']])
          .whereType<String>()
          .firstOrNull;
      if (yaEn != null) {
        final t = await _ticket(yaEn);
        if (t != null) reutilizados.add(t);
        continue;
      }

      final principal = grupo.first;
      final observacion = (principal['descripcion'] as String).trim();
      final vinculo = grupo
          .map(
            (f) => (
              ticket: f['repite_ticket_id'] as String?,
              foto: f['repite_foto_id'] as String?,
              tipo: f['vinculo_tipo'] as String?,
            ),
          )
          .firstWhere(
            (v) => v.ticket != null || v.foto != null || v.tipo != null,
            orElse: () => (ticket: null, foto: null, tipo: null),
          );

      TicketModel? destino;
      var automatico = false;
      if (vinculo.ticket != null) {
        destino = await _ticket(vinculo.ticket!);
      } else if (vinculo.foto != null) {
        destino = await _ticketDeFotoLocal(vinculo.foto!);
      }
      if (destino == null &&
          vinculo.tipo != AstVinculoTipo.descartado &&
          embarcacionId != null &&
          tipo != null) {
        candidatos ??= await _candidatos(
          empresaId: empresaId,
          tipo: tipo,
          embarcacionId: embarcacionId,
          idsFotosInforme: idsFotos,
        );
        final mejor = AstVinculo.mejorCandidato<_Candidato>(
          texto: observacion,
          candidatos: candidatos,
          textosDe: (c) => c.textos,
          umbral: AstVinculo.umbralAutomatico,
        );
        if (mejor != null &&
            AstVinculo.sirveParaAutomatico(observacion, mejor.puntaje)) {
          destino = mejor.candidato.ticket;
          automatico = true;
        }
      }
      // Un vínculo elegido a mano (o una foto local) solo sirve si es del
      // mismo contexto: no se mueve un ticket de otra empresa, tipo o nave.
      if (destino != null &&
          (destino.eliminado ||
              destino.empresaId != empresaId ||
              destino.tipoInspeccion != tipo ||
              destino.embarcacionId != embarcacionId ||
              destino.camposExtra['automatico_tipo'] != automaticoTipo)) {
        destino = null;
      }

      final item = TicketItemModel(
        id: _uuid.v4(),
        ticketId: destino?.id ?? '',
        origenItem: TicketItemOrigen.fotoObservacion,
        referenciaId: principal['id'] as String,
        descripcion: observacion,
        fotoOriginalUrl: principal['foto_url'] as String?,
        // En el detalle cada ocurrencia muestra de qué informe viene.
        categoria: numeroInforme == null ? null : 'Informe N° $numeroInforme',
      );

      if (destino != null) {
        final usado = destino.id;
        candidatos?.removeWhere((c) => c.ticket.id == usado);
        await _agregarOcurrencia(
          ticket: destino,
          item: item,
          contexto: contexto,
          usuarioId: generadoPorId,
          automatica: automatico,
        );
        if (automatico) {
          await _marcarAutomatico(grupo, destino.id);
        }
        reutilizados.add(await _ticket(destino.id) ?? destino);
        continue;
      }

      final nuevo = await _crearTicket(
        clave: entry.key,
        item: item,
        contexto: contexto,
        generadoPorId: generadoPorId,
        fechaLimite: fechaLimite,
      );
      if (nuevo != null) creados.add(nuevo);
    }
    return (creados: creados, reutilizados: reutilizados);
  }

  /// Fotos de la inspección; si las columnas de vínculo no existen aún, solo
  /// las de siempre.
  Future<List<Map<String, dynamic>>> _fotos(String inspeccionId) async {
    const base = 'id, foto_url, descripcion, inspeccion_respuesta_id';
    if (_vinculoEnNube) {
      try {
        final rows = await _client
            .from('registro_fotografico')
            .select(
              '$base, foto_local_id, repite_ticket_id, repite_foto_id, '
              'vinculo_tipo',
            )
            .eq('actividad_id', inspeccionId);
        return (rows as List).cast<Map<String, dynamic>>();
      } on PostgrestException catch (e) {
        if (!_esColumnaInexistente(e)) rethrow;
        _vinculoEnNube = false;
      }
    }
    final rows = await _client
        .from('registro_fotografico')
        .select(base)
        .eq('actividad_id', inspeccionId);
    return (rows as List).cast<Map<String, dynamic>>();
  }

  static bool _esColumnaInexistente(PostgrestException e) =>
      e.code == '42703' || e.code == 'PGRST204';

  /// foto id -> ticket id, para las fotos que ya están en un ítem.
  Future<Map<String, String>> _ticketDeFotos(List<String> ids) async {
    if (ids.isEmpty) return {};
    final rows = await _client
        .from('ticket_items')
        .select('referencia_id, ticket_id')
        .eq('origen_item', TicketItemOrigen.fotoObservacion.value)
        .inFilter('referencia_id', ids);
    return {
      for (final r in (rows as List))
        r['referencia_id'] as String: r['ticket_id'] as String,
    };
  }

  Future<TicketModel?> _ticket(String id) async {
    final row = await _client
        .from('tickets')
        .select()
        .eq('id', id)
        .maybeSingle();
    return row == null ? null : TicketModel.fromMap(row);
  }

  /// Ticket de la foto con observación anterior [fotoLocalId] (de una
  /// inspección propia; RLS deja leer solo las propias). Null si aún no sube o
  /// no tiene ticket: entonces se intenta el automático o se crea uno nuevo.
  /// El sync procesa las inspecciones en orden de fecha, así que la anterior
  /// normalmente ya tiene ticket.
  Future<TicketModel?> _ticketDeFotoLocal(String fotoLocalId) async {
    if (!_vinculoEnNube) return null;
    final foto = await _client
        .from('registro_fotografico')
        .select('id')
        .eq('foto_local_id', fotoLocalId)
        .limit(1)
        .maybeSingle();
    if (foto == null) return null;
    final ticketId = (await _ticketDeFotos([
      foto['id'] as String,
    ])).values.firstOrNull;
    return ticketId == null ? null : _ticket(ticketId);
  }

  /// Tickets de fotos con observación abiertos de la misma empresa, tipo de
  /// inspección y embarcación, con los textos de sus ocurrencias. Sin los que
  /// ya recibieron una foto de esta inspección (dos observaciones del mismo
  /// informe son cosas distintas).
  Future<List<_Candidato>> _candidatos({
    required String empresaId,
    required String tipo,
    required String embarcacionId,
    required Set<String> idsFotosInforme,
  }) async {
    final rows = await _client
        .from('tickets')
        .select()
        .eq('origen', TicketOrigen.inspeccion.value)
        .eq('empresa_id', empresaId)
        .eq('tipo_inspeccion', tipo)
        .eq('embarcacion_id', embarcacionId)
        .eq('eliminado', false)
        .neq('estado', TicketEstado.cerrado.value)
        .contains('campos_extra_json', {'automatico_tipo': automaticoTipo});
    final tickets = (rows as List)
        .map((r) => TicketModel.fromMap(r as Map<String, dynamic>))
        .toList();
    if (tickets.isEmpty) return [];
    final items = await consultarEnLotes(
      tickets.map((t) => t.id).toList(),
      (lote) => _client
          .from('ticket_items')
          .select('ticket_id, referencia_id, descripcion')
          .eq('origen_item', TicketItemOrigen.fotoObservacion.value)
          .inFilter('ticket_id', lote),
    );
    final textos = <String, List<String>>{};
    final conFotoDeEste = <String>{};
    for (final i in (items as List)) {
      final tid = i['ticket_id'] as String;
      if (idsFotosInforme.contains(i['referencia_id'])) conFotoDeEste.add(tid);
      textos.putIfAbsent(tid, () => []).add(i['descripcion'] as String? ?? '');
    }
    return [
      for (final t in tickets)
        if (textos[t.id] != null && !conFotoDeEste.contains(t.id))
          _Candidato(t, textos[t.id]!),
    ];
  }

  Future<void> _marcarAutomatico(
    List<Map<String, dynamic>> grupo,
    String ticketId,
  ) async {
    if (!_vinculoEnNube) return;
    try {
      await _client
          .from('registro_fotografico')
          .update({
            'repite_ticket_id': ticketId,
            'vinculo_tipo': AstVinculoTipo.automatico,
          })
          .inFilter('id', grupo.map((f) => f['id'] as String).toList());
    } catch (e) {
      debugPrint('⚠️ No se pudo marcar el vínculo automático de fotos: $e');
    }
  }

  bool _esDuplicado(Object e) => e is PostgrestException && e.code == '23505';

  /// Ticket nuevo de la observación. No hay rollback (no hay DELETE en
  /// `tickets`): si un intento anterior creó el ticket pero falló el ítem,
  /// este lo encuentra por inspección + clave y le agrega el ítem.
  Future<TicketModel?> _crearTicket({
    required String clave,
    required TicketItemModel item,
    required _Contexto contexto,
    required String generadoPorId,
    DateTime? fechaLimite,
  }) async {
    final existente = await _ticketPorClave(contexto.inspeccionId, clave);
    if (existente != null) {
      await _insertarItem(item, existente.id, 0);
      return null;
    }
    final ticket = TicketModel(
      id: _uuid.v4(),
      empresaId: contexto.empresaId,
      origen: TicketOrigen.inspeccion,
      tipoTicket: TicketTipo.revisionObservaciones,
      inspeccionId: contexto.inspeccionId,
      tipoInspeccion: contexto.tipo,
      numeroInforme: contexto.numeroInforme,
      areaId: contexto.areaId,
      centroId: contexto.centroId,
      embarcacionId: contexto.embarcacionId,
      contratistaId: contexto.contratistaId,
      generadoPorId: generadoPorId,
      fechaLimite: fechaLimite,
      camposExtra: {
        'automatico_tipo': automaticoTipo,
        'observacion_foto_key': clave,
      },
    );
    try {
      await _client.from('tickets').insert(ticket.toInsertMap());
    } catch (e) {
      if (!_esDuplicado(e)) rethrow;
      final ganador = await _ticketPorClave(contexto.inspeccionId, clave);
      if (ganador != null) await _insertarItem(item, ganador.id, 0);
      return null;
    }
    await _insertarItem(item, ticket.id, 0);
    return await _ticket(ticket.id) ?? ticket;
  }

  Future<TicketModel?> _ticketPorClave(
    String inspeccionId,
    String clave,
  ) async {
    final rows = await _client
        .from('tickets')
        .select()
        .eq('inspeccion_id', inspeccionId)
        .eq('origen', TicketOrigen.inspeccion.value)
        .eq('eliminado', false)
        .neq('estado', TicketEstado.cerrado.value)
        .contains('campos_extra_json', {
          'automatico_tipo': automaticoTipo,
          'observacion_foto_key': clave,
        })
        .limit(1);
    final list = rows as List;
    return list.isEmpty
        ? null
        : TicketModel.fromMap(list.first as Map<String, dynamic>);
  }

  /// False si la foto ya estaba en un ítem.
  Future<bool> _insertarItem(
    TicketItemModel i,
    String ticketId,
    int orden,
  ) async {
    try {
      await _client
          .from('ticket_items')
          .insert(
            TicketItemModel(
              id: i.id,
              ticketId: ticketId,
              origenItem: i.origenItem,
              referenciaId: i.referenciaId,
              descripcion: i.descripcion,
              fotoOriginalUrl: i.fotoOriginalUrl,
              categoria: i.categoria,
              orden: orden,
            ).toInsertMap(),
          );
      return true;
    } catch (e) {
      if (_esDuplicado(e)) return false;
      rethrow;
    }
  }

  /// Suma la ocurrencia al ticket (como los NC: reabre si estaba cerrado,
  /// vuelve a parcial si esperaba revisión). Primero el estado y después el
  /// ítem, para que un reintento no deje el ticket sin reabrir.
  Future<void> _agregarOcurrencia({
    required TicketModel ticket,
    required TicketItemModel item,
    required _Contexto contexto,
    required String usuarioId,
    required bool automatica,
  }) async {
    final eraCerrado = ticket.estado == TicketEstado.cerrado;
    final eraPendienteRevision =
        ticket.estado == TicketEstado.finalizadoPendienteRevision;
    final estado = eraCerrado
        ? TicketEstado.abierto
        : eraPendienteRevision
        ? TicketEstado.parcial
        : ticket.estado;
    final cambios = <String, dynamic>{
      'inspeccion_id': contexto.inspeccionId,
      'numero_informe': contexto.numeroInforme,
      'area_id': contexto.areaId,
      'centro_id': contexto.centroId,
      'estado': estado.value,
      if (eraCerrado || eraPendienteRevision) 'tomado_por_id': null,
      if (eraCerrado) 'revisado_por_id': null,
      if (eraCerrado) 'revisado_at': null,
      if (eraCerrado) 'rechazado': false,
      if (eraCerrado) 'motivo_rechazo': null,
      if (eraCerrado) 'rechazado_por_id': null,
      if (eraCerrado) 'rechazado_at': null,
    };
    try {
      await _client.from('tickets').update(cambios).eq('id', ticket.id);
    } catch (e) {
      // `uq_tickets_fotos_observacion_por_observacion` (inspección + clave):
      // si esta inspección ya tiene otro ticket abierto con la misma clave, el
      // ticket se queda en su informe anterior (inspección, N°, área y centro
      // juntos) y solo cambia el estado.
      if (!_esDuplicado(e)) rethrow;
      for (final k in [
        'inspeccion_id',
        'numero_informe',
        'area_id',
        'centro_id',
      ]) {
        cambios.remove(k);
      }
      await _client.from('tickets').update(cambios).eq('id', ticket.id);
    }

    final items = await _client
        .from('ticket_items')
        .select('orden')
        .eq('ticket_id', ticket.id);
    final siguiente = (items as List).fold<int>(0, (m, i) {
      final o = (i['orden'] as int?) ?? 0;
      return o >= m ? o + 1 : m;
    });
    if (!await _insertarItem(item, ticket.id, siguiente)) return;

    final ref = contexto.numeroInforme == null
        ? 'una inspección nueva'
        : 'Informe N° ${contexto.numeroInforme}';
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
            '${automatica ? ' (vinculado automáticamente por observación parecida).' : '.'}',
      });
    } catch (e) {
      debugPrint('⚠️ Historial de ticket de foto ${ticket.id} falló: $e');
    }
  }

  /// Filas de la caché local `inspeccion_obs_abiertas` de [empresaId]: tickets
  /// de fotos con observación abiertos y los cerrados de 60 días (estos solo
  /// para saber qué fotos locales ya tienen ticket).
  Future<List<Map<String, dynamic>>> filasCache(
    String empresaId, {
    DateTime? ahora,
  }) async {
    final desde = (ahora ?? DateTime.now()).toUtc().subtract(
      const Duration(days: 60),
    );
    final rows = await _client
        .from('tickets')
        .select()
        .eq('origen', TicketOrigen.inspeccion.value)
        .eq('empresa_id', empresaId)
        .eq('eliminado', false)
        .not('embarcacion_id', 'is', null)
        .contains('campos_extra_json', {'automatico_tipo': automaticoTipo})
        .or(
          'estado.neq.${TicketEstado.cerrado.value},'
          'updated_at.gte.${desde.toIso8601String()}',
        );
    final tickets = (rows as List)
        .map((r) => TicketModel.fromMap(r as Map<String, dynamic>))
        .toList();
    if (tickets.isEmpty) return const [];

    final items = <dynamic>[];
    for (final lote in lotesDeIds(tickets.map((t) => t.id).toList())) {
      items.addAll(
        await _client
                .from('ticket_items')
                .select(
                  'ticket_id, referencia_id, descripcion, foto_original_url, '
                  'orden',
                )
                .eq('origen_item', TicketItemOrigen.fotoObservacion.value)
                .inFilter('ticket_id', lote)
            as List,
      );
    }
    final porTicket = <String, List<Map<String, dynamic>>>{};
    for (final i in items) {
      porTicket
          .putIfAbsent(i['ticket_id'] as String, () => [])
          .add((i as Map).cast<String, dynamic>());
    }

    // ids locales de las fotos (solo las propias: RLS de registro_fotografico).
    final locales = <String, String>{};
    final refs = [
      for (final l in porTicket.values)
        for (final i in l)
          if (i['referencia_id'] != null) i['referencia_id'] as String,
    ];
    if (_vinculoEnNube && refs.isNotEmpty) {
      try {
        final fotos = <dynamic>[];
        for (final lote in lotesDeIds(refs)) {
          fotos.addAll(
            await _client
                    .from('registro_fotografico')
                    .select('id, foto_local_id')
                    .inFilter('id', lote)
                as List,
          );
        }
        for (final f in fotos) {
          final l = f['foto_local_id'] as String?;
          if (l != null) locales[f['id'] as String] = l;
        }
      } on PostgrestException catch (e) {
        if (!_esColumnaInexistente(e)) rethrow;
      }
    }

    final fechas = <String, String>{};
    final inspIds = tickets
        .map((t) => t.inspeccionId)
        .whereType<String>()
        .toSet()
        .toList();
    if (inspIds.isNotEmpty) {
      final acts = <dynamic>[];
      for (final lote in lotesDeIds(inspIds)) {
        acts.addAll(
          await _client
                  .from('actividades')
                  .select('id, fecha_realizacion')
                  .inFilter('id', lote)
              as List,
        );
      }
      for (final a in acts) {
        fechas[a['id'] as String] = a['fecha_realizacion']?.toString() ?? '';
      }
    }

    return [
      for (final t in tickets)
        if (porTicket[t.id]?.isNotEmpty ?? false)
          filaCache(
            t,
            porTicket[t.id]!,
            idsLocales: locales,
            ultimaFecha: fechas[t.inspeccionId],
          ),
    ];
  }

  @visibleForTesting
  static Map<String, dynamic> filaCache(
    TicketModel t,
    List<Map<String, dynamic>> items, {
    Map<String, String> idsLocales = const {},
    String? ultimaFecha,
  }) {
    final orden = [...items]
      ..sort(
        (a, b) =>
            ((a['orden'] as int?) ?? 0).compareTo((b['orden'] as int?) ?? 0),
      );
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
      'tipo_inspeccion': t.tipoInspeccion,
      'embarcacion_id': t.embarcacionId,
      'observacion': orden.first['descripcion'] ?? '',
      'observacion_ultima': orden.last['descripcion'],
      'foto_url': foto,
      'ultimo_informe': t.numeroInforme == null
          ? null
          : 'Informe N° ${t.numeroInforme}',
      'ultima_fecha': ultimaFecha,
      'ocurrencias': orden.length,
      'ids_locales': jsonEncode([
        for (final i in orden)
          if (idsLocales[i['referencia_id']] != null)
            idsLocales[i['referencia_id']],
      ]),
    };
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

typedef _Contexto = ({
  String inspeccionId,
  String empresaId,
  String? tipo,
  String? numeroInforme,
  String? areaId,
  String? centroId,
  String? embarcacionId,
  String? contratistaId,
});

class _Candidato {
  final TicketModel ticket;
  final List<String> textos;
  const _Candidato(this.ticket, this.textos);
}
