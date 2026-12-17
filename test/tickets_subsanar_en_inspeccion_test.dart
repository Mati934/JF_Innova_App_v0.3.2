// Subsanar tickets desde la inspección (2026-12-17).
//
// Reglas verificadas:
// 1. Una respuesta subsana su ticket solo con Cumple + foto + interruptor
//    encendido; sin foto, con No cumple o N/A el ticket sigue igual.
// 2. Solo se subsana un ticket que sigue abierto (no cerrado, no en revisión,
//    no eliminado).
// 3. Caché local: tickets por pregunta de la misma empresa, tipo y
//    embarcación; reemplazar la caché de una empresa no toca la de otra.
// 4. Modelos: la vía de subsanación y la acción nueva del historial.

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:jf_innova_app/core/database/database_helper.dart';
import 'package:jf_innova_app/features/inspection/data/repositories/local_nc_abiertos_repository.dart';
import 'package:jf_innova_app/features/tickets/domain/models/ticket_historial_entry.dart';
import 'package:jf_innova_app/features/tickets/domain/models/ticket_item_model.dart';
import 'package:jf_innova_app/features/tickets/domain/models/ticket_model.dart';
import 'package:jf_innova_app/features/tickets/domain/ticket_reglas.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/shared_preferences'),
          (call) async => call.method == 'getAll' ? <String, Object>{} : true,
        );
  });

  group('Qué respuesta subsana el ticket', () {
    String? regla({
      String? ticket = 't1',
      String? respuesta = 'C',
      bool foto = true,
      bool subsanar = true,
    }) => TicketReglas.ticketASubsanar(
      ticketAbiertoId: ticket,
      respuesta: respuesta,
      tieneFoto: foto,
      subsanar: subsanar,
    );

    test('Cumple con foto y sin apagar el interruptor subsana', () {
      expect(regla(), 't1');
    });

    test('sin foto no subsana (la foto no es obligatoria para responder)', () {
      expect(regla(foto: false), isNull);
    });

    test('No cumple, N/A o sin responder no subsanan', () {
      expect(regla(respuesta: 'NC'), isNull);
      expect(regla(respuesta: 'N/A'), isNull);
      expect(regla(respuesta: null), isNull);
    });

    test('el auditor apagó "Subsanar el ticket"', () {
      expect(regla(subsanar: false), isNull);
    });

    test('pregunta sin ticket abierto', () {
      expect(regla(ticket: null), isNull);
      expect(regla(ticket: ''), isNull);
    });
  });

  group('Qué ticket se puede subsanar', () {
    TicketModel ticket(TicketEstado estado, {bool eliminado = false}) =>
        TicketModel(
          id: 't',
          empresaId: 'e',
          origen: TicketOrigen.inspeccion,
          tipoTicket: TicketTipo.revisionObservaciones,
          generadoPorId: 'u',
          estado: estado,
          eliminado: eliminado,
        );

    test('abierto, tomado o parcial sí', () {
      for (final e in [
        TicketEstado.abierto,
        TicketEstado.tomado,
        TicketEstado.parcial,
      ]) {
        expect(TicketReglas.puedeSubsanarDesdeInspeccion(ticket(e)), isTrue);
      }
    });

    test('cerrado, en revisión o eliminado no', () {
      expect(
        TicketReglas.puedeSubsanarDesdeInspeccion(ticket(TicketEstado.cerrado)),
        isFalse,
      );
      expect(
        TicketReglas.puedeSubsanarDesdeInspeccion(
          ticket(TicketEstado.finalizadoPendienteRevision),
        ),
        isFalse,
      );
      expect(
        TicketReglas.puedeSubsanarDesdeInspeccion(
          ticket(TicketEstado.abierto, eliminado: true),
        ),
        isFalse,
      );
    });
  });

  group('Caché local de tickets abiertos', () {
    late LocalNcAbiertosRepository repo;

    Map<String, dynamic> fila(
      String ticket,
      String item, {
      String empresa = 'emp',
      String tipo = 'INSPECCION_EMBARCACION',
      String emb = 'e1',
    }) => {
      'ticket_id': ticket,
      'codigo_ticket': 'TCK-$ticket',
      'estado': 'ABIERTO',
      'empresa_id': empresa,
      'tipo_inspeccion': tipo,
      'embarcacion_id': emb,
      'item_id': item,
      'desde': '2026-11-12T10:00:00Z',
      'ocurrencias': 2,
    };

    setUp(() async {
      repo = LocalNcAbiertosRepository();
      final db = await DatabaseHelper.instance.database;
      await db.delete('inspeccion_nc_abiertos');
      await repo.guardarCache('emp', [
        fila('t1', 'p1'),
        fila('t2', 'p2', emb: 'e2'),
        fila('t3', 'p3', tipo: 'INSPECCION_BUCEO'),
      ]);
      await repo.guardarCache('otra', [fila('t4', 'p1', empresa: 'otra')]);
    });

    test('solo la misma empresa, tipo y embarcación', () async {
      final abiertos = await repo.getAbiertos(
        tipoActividad: 'INSPECCION_EMBARCACION',
        embarcacionId: 'e1',
        empresaId: 'emp',
      );
      expect(abiertos.keys, ['p1']);
      final t = abiertos['p1']!;
      expect(t.ticketId, 't1');
      expect(t.etiqueta, 'TCK-t1');
      expect(t.ocurrencias, 2);
      expect(t.desde, DateTime.utc(2026, 11, 12, 10));
    });

    test('reemplazar la caché de una empresa no toca la de otra', () async {
      await repo.guardarCache('emp', []);
      expect(
        await repo.getAbiertos(
          tipoActividad: 'INSPECCION_EMBARCACION',
          embarcacionId: 'e1',
          empresaId: 'emp',
        ),
        isEmpty,
      );
      final otra = await repo.getAbiertos(
        tipoActividad: 'INSPECCION_EMBARCACION',
        embarcacionId: 'e1',
        empresaId: 'otra',
      );
      expect(otra['p1']?.ticketId, 't4');
    });

    test('la respuesta local guarda el ticket a subsanar', () async {
      final db = await DatabaseHelper.instance.database;
      final cols = await db.rawQuery(
        'PRAGMA table_info(inspeccion_respuestas_pendientes)',
      );
      expect(cols.map((c) => c['name']), contains('subsana_ticket_id'));
    });
  });

  group('Modelos', () {
    test('ítem subsanado en inspección', () {
      final i = TicketItemModel.fromMap({
        'id': 'i',
        'ticket_id': 't',
        'subsanado': true,
        'subsanado_via': 'INSPECCION',
        'subsanado_inspeccion_id': 'a1',
      });
      expect(i.subsanadoEnInspeccion, isTrue);
      expect(i.subsanadoInspeccionId, 'a1');
    });

    test('sin columna (filas viejas) = subsanado en ticket', () {
      final i = TicketItemModel.fromMap({'id': 'i', 'ticket_id': 't'});
      expect(i.subsanadoVia, 'TICKET');
      expect(i.subsanadoEnInspeccion, isFalse);
    });

    test('acción del historial', () {
      expect(
        TicketHistorialAccion.fromValue('SUBSANADO_EN_INSPECCION'),
        TicketHistorialAccion.subsanadoEnInspeccion,
      );
      expect(
        TicketHistorialAccion.subsanadoEnInspeccion.value,
        'SUBSANADO_EN_INSPECCION',
      );
    });
  });
}
