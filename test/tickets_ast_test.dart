// Tests de tickets por hallazgo AST (2026-11-29).
//
// Reglas verificadas:
// 1. Parecido de texto con casos reales: misma frase con otra puntuación = 1;
//    "coleto o pechera" vs "coleto" alcanza el vínculo automático; títulos
//    reescritos ("Barcaza no cuenta con señalética…") solo sugieren; cosas
//    distintas no se tocan.
// 2. El vínculo automático exige mismo servicio y misma embarcación, y no
//    acepta títulos de una sola palabra salvo idénticos.
// 3. Modelos: origen AST, ítem AST_HALLAZGO, el insert de inspección no lleva
//    columnas AST y el hallazgo AST guarda su vínculo.
// 4. Pendientes del formulario: caché de tickets abiertos + AST propios sin
//    ticket; nunca cerrados, vacíos, de otro servicio ni del propio informe;
//    un hallazgo que ya está en un ticket no se ofrece suelto.
// 5. Formulario: sugiere al escribir algo parecido, "No es el mismo" la
//    apaga, "Repetir hallazgo pendiente" crea el hallazgo vinculado y un
//    pendiente no se ofrece dos veces en el mismo AST.

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:jf_innova_app/core/database/database_helper.dart';
import 'package:jf_innova_app/features/ast/data/repositories/local_ast_repository.dart';
import 'package:jf_innova_app/features/ast/domain/ast_hallazgo_vinculo.dart';
import 'package:jf_innova_app/features/ast/domain/models/ast_models.dart';
import 'package:jf_innova_app/features/ast/presentation/controllers/ast_form_controller.dart';
import 'package:jf_innova_app/features/tickets/data/repositories/ticket_ast_repository.dart';
import 'package:jf_innova_app/features/tickets/domain/models/ticket_item_model.dart';
import 'package:jf_innova_app/features/tickets/domain/models/ticket_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/shared_preferences'),
          (call) async => call.method == 'getAll' ? <String, Object>{} : true,
        );
    // AstFormController crea un SyncService, que pide Supabase (sin red).
    await Supabase.initialize(
      url: 'https://tickets-ast-test.invalid',
      anonKey: 'test-key',
      debug: false,
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        detectSessionInUri: false,
        localStorage: EmptyLocalStorage(),
      ),
    );
  });

  group('Parecido de texto (casos reales de AST)', () {
    test('misma frase con otra puntuación o tildes = 1', () {
      expect(
        AstVinculo.parecido(
          'Gancho de Grúa no cuenta con seguro.',
          'Gancho de grua no cuenta con seguro',
        ),
        1,
      );
    });

    test('casi idéntico alcanza el automático', () {
      const a =
          'Se evidencia coleto o pechera de soldador en condiciones deficientes';
      const b = 'Se evidencia coleto de soldador en condiciones deficientes';
      final p = AstVinculo.parecido(a, b);
      expect(p, greaterThanOrEqualTo(AstVinculo.umbralAutomatico));
      expect(AstVinculo.sirveParaAutomatico(b, p), isTrue);
    });

    test('reescrito: sugiere, pero no vincula solo', () {
      final p = AstVinculo.parecido(
        'Barcaza no cuenta con Señalética de Peligro.',
        'No cuenta con señalética de Advertencia de Peligro.',
      );
      expect(p, greaterThanOrEqualTo(AstVinculo.umbralSugerencia));
      expect(p, lessThan(AstVinculo.umbralAutomatico));
    });

    test('hallazgos distintos no se parecen', () {
      expect(
        AstVinculo.parecido('Gancho sin seguro', 'Cuchillo con punta'),
        lessThan(AstVinculo.umbralSugerencia),
      );
      expect(
        AstVinculo.parecido(
          'Personal sin overol',
          'No se evidenció rodilleras',
        ),
        lessThan(AstVinculo.umbralSugerencia),
      );
    });

    test('una sola palabra solo vincula sola si es idéntica', () {
      expect(AstVinculo.sirveParaAutomatico('Escala', 1), isTrue);
      expect(AstVinculo.sirveParaAutomatico('Escala', 0.9), isFalse);
    });

    test('contexto: mismo servicio y misma embarcación', () {
      expect(
        AstVinculo.mismoContexto(
          contratistaA: 'c1',
          embarcacionA: 'e1',
          contratistaB: 'c1',
          embarcacionB: 'e1',
        ),
        isTrue,
      );
      expect(
        AstVinculo.mismoContexto(
          contratistaA: 'c1',
          embarcacionA: null,
          contratistaB: 'c1',
          embarcacionB: null,
        ),
        isTrue,
      );
      expect(
        AstVinculo.mismoContexto(
          contratistaA: 'c1',
          embarcacionA: 'e1',
          contratistaB: 'c1',
          embarcacionB: 'e2',
        ),
        isFalse,
      );
      expect(
        AstVinculo.mismoContexto(
          contratistaA: 'c1',
          embarcacionA: null,
          contratistaB: 'c2',
          embarcacionB: null,
        ),
        isFalse,
      );
    });

    test('mejor candidato elige el más parecido sobre el umbral', () {
      final r = AstVinculo.mejorCandidato<String>(
        texto: 'Sin EPP de verano',
        candidatos: ['Gancho sin seguro', 'Sin EPP de verano.'],
        textosDe: (c) => [c],
        umbral: AstVinculo.umbralSugerencia,
      );
      expect(r?.candidato, 'Sin EPP de verano.');
      expect(
        AstVinculo.mejorCandidato<String>(
          texto: '',
          candidatos: ['x'],
          textosDe: (c) => [c],
          umbral: 0,
        ),
        isNull,
      );
    });
  });

  group('Modelos', () {
    test('origen AST y su ítem', () {
      expect(TicketOrigen.fromValue('AST'), TicketOrigen.ast);
      expect(TicketOrigen.ast.value, 'AST');
      expect(
        TicketItemOrigen.fromValue('AST_HALLAZGO'),
        TicketItemOrigen.astHallazgo,
      );
      final t = TicketModel.fromMap({
        'id': 't1',
        'empresa_id': 'e',
        'origen': 'AST',
        'tipo_ticket': 'REVISION_OBSERVACIONES',
        'generado_por_id': 'u',
        'ast_informe_id': 'i1',
        'ast_hallazgo_id': 'h1',
      });
      expect(t.astInformeId, 'i1');
      expect(t.esHallazgoUnico, isTrue);
      expect(t.toInsertMap()['ast_hallazgo_id'], 'h1');
    });

    test('el insert de inspección no lleva columnas AST', () {
      const t = TicketModel(
        id: 't2',
        empresaId: 'e',
        origen: TicketOrigen.inspeccion,
        tipoTicket: TicketTipo.revisionObservaciones,
        generadoPorId: 'u',
      );
      final m = t.toInsertMap();
      expect(m.containsKey('ast_informe_id'), isFalse);
      expect(m.containsKey('ast_hallazgo_id'), isFalse);
      expect(t.esHallazgoUnico, isFalse);
    });

    test('AstHallazgo guarda el vínculo', () {
      final h = AstHallazgo(
        id: 'h',
        informeId: 'i',
        numero: 1,
        repiteHallazgoId: 'r',
        vinculoTipo: AstVinculoTipo.manual,
        repiteTitulo: 'Gancho sin seguro',
        repiteRef: 'AST-2026-0655 · 29 oct',
      );
      final back = AstHallazgo.fromMap(h.toMap());
      expect(back.repiteHallazgoId, 'r');
      expect(back.vinculoTipo, 'MANUAL');
      expect(back.repiteRef, 'AST-2026-0655 · 29 oct');
    });

    test('fila de caché: raíz, última ocurrencia y sus ids', () {
      final t = TicketModel.fromMap({
        'id': 't1',
        'codigo_ticket': 'TCK-2026-0100',
        'empresa_id': 'e',
        'origen': 'AST',
        'tipo_ticket': 'REVISION_OBSERVACIONES',
        'generado_por_id': 'u',
        'estado': 'TOMADO',
        'contratista_id': 'c1',
        'numero_informe': 'AST-2026-0659',
        'ast_hallazgo_id': 'h1',
      });
      final fila = TicketAstRepository.filaCache(t, [
        {
          'referencia_id': 'h2',
          'pregunta': 'Coleto de soldador deficiente',
          'descripcion': 'Pendiente',
          'foto_original_url': null,
          'orden': 1,
        },
        {
          'referencia_id': 'h1',
          'pregunta': 'Coleto o pechera de soldador deficiente',
          'descripcion': 'Reponer',
          'foto_original_url': 'https://x/f.jpg',
          'orden': 0,
        },
      ], ultimaFecha: '2026-10-30');
      expect(fila['hallazgo_id'], 'h1');
      expect(fila['titulo'], 'Coleto o pechera de soldador deficiente');
      expect(fila['titulo_ultimo'], 'Coleto de soldador deficiente');
      expect(fila['foto_url'], 'https://x/f.jpg');
      expect(fila['ocurrencias'], 2);
      expect(fila['ids_ocurrencias'], '["h1","h2"]');
    });
  });

  group('Pendientes del formulario AST', () {
    late LocalAstRepository repo;
    final ahora = DateTime.now();

    Map<String, dynamic> cache({
      required String ticket,
      required String hallazgo,
      required String titulo,
      String contratista = 'c1',
      String estado = 'ABIERTO',
      List<String> ids = const [],
    }) => {
      'ticket_id': ticket,
      'codigo_ticket': 'TCK-$ticket',
      'estado': estado,
      'empresa_id': 'emp',
      'contratista_id': contratista,
      'embarcacion_id': 'e1',
      'hallazgo_id': hallazgo,
      'titulo': titulo,
      'detalle': 'detalle $titulo',
      'ultimo_correlativo': 'AST-2026-0655',
      'ultima_fecha': '2026-10-29T10:00:00',
      'ocurrencias': ids.isEmpty ? 1 : ids.length,
      'ids_ocurrencias': '[${ids.map((i) => '"$i"').join(',')}]',
    };

    AstInforme informe(String id, {String contratista = 'c1'}) => AstInforme(
      id: id,
      empresaId: 'emp',
      contratistaId: contratista,
      embarcacionId: 'e1',
      estadoFinal: 'En Seguimiento',
      // Relativa al reloj real: el controlador usa DateTime.now().
      fechaRealizacion: DateTime.now().subtract(const Duration(days: 2)),
    );

    setUp(() async {
      repo = LocalAstRepository();
      final db = await DatabaseHelper.instance.database;
      await db.delete('ast_hallazgos_pendientes');
      await db.delete('ast_informes_pendientes');
      await db.delete('ast_hallazgos_abiertos');
      await repo.guardarCacheAbiertos('emp', [
        cache(ticket: 't1', hallazgo: 'r1', titulo: 'Gancho sin seguro'),
        cache(
          ticket: 't2',
          hallazgo: 'r2',
          titulo: 'Eslinga desgastada',
          estado: 'CERRADO',
          ids: ['r2', 'loc-cerrado'],
        ),
        cache(
          ticket: 't3',
          hallazgo: 'r3',
          titulo: 'Otro servicio',
          contratista: 'c2',
        ),
      ]);
      // AST propio de hace 2 días, sin ticket aún.
      await repo.guardarInforme(informe('ast-ayer'), [
        AstHallazgo(
          id: 'loc-1',
          informeId: 'ast-ayer',
          numero: 1,
          titulo: 'Sin EPP de verano',
        ),
        AstHallazgo(id: 'loc-vacio', informeId: 'ast-ayer', numero: 2),
        AstHallazgo(
          id: 'loc-cerrado',
          informeId: 'ast-ayer',
          numero: 3,
          titulo: 'Eslinga desgastada',
        ),
      ]);
      // El AST que se está llenando.
      await repo.guardarInforme(
        AstInforme(
          id: 'ast-hoy',
          empresaId: 'emp',
          contratistaId: 'c1',
          embarcacionId: 'e1',
          fechaRealizacion: ahora,
        ),
        [
          AstHallazgo(
            id: 'hoy-1',
            informeId: 'ast-hoy',
            numero: 1,
            titulo: 'Propio de este AST',
          ),
        ],
      );
    });

    test('caché abierta + AST propios sin ticket, con filtros', () async {
      final lista = await repo.getHallazgosAbiertos(
        contratistaId: 'c1',
        empresaId: 'emp',
        excluirInformeId: 'ast-hoy',
        ahora: ahora,
      );
      final ids = lista.map((p) => p.hallazgoId).toSet();
      expect(ids, {'r1', 'loc-1'});
      final local = lista.firstWhere((p) => p.hallazgoId == 'loc-1');
      expect(local.local, isTrue);
      expect(
        lista.firstWhere((p) => p.hallazgoId == 'r1').referencia,
        'AST-2026-0655 · 29 oct',
      );
    });

    test('formulario: sugiere, descarta y repite', () async {
      final c = AstFormController(informeId: 'ast-hoy', repo: repo);
      await c.init();
      expect(c.pendientes.map((p) => p.hallazgoId).toSet(), {'r1', 'loc-1'});

      c.agregarHallazgo();
      final nuevo = c.hallazgos.last.id;
      c.setTituloHallazgo(nuevo, 'Gancho de la grúa sin seguro');
      expect(c.sugerenciaPara(nuevo)?.hallazgoId, 'r1');

      c.descartarSugerencia(nuevo);
      expect(c.sugerenciaPara(nuevo), isNull);
      c.setTituloHallazgo(nuevo, 'Gancho sin seguro');
      expect(
        c.sugerenciaPara(nuevo),
        isNull,
        reason: 'dijo que no es el mismo: no se vuelve a sugerir',
      );
      expect(c.hallazgos.last.vinculoTipo, AstVinculoTipo.descartado);

      final r1 = c.pendientes.firstWhere((p) => p.hallazgoId == 'r1');
      final id = c.repetirHallazgo(r1);
      final h = c.hallazgos.firstWhere((x) => x.id == id);
      expect(h.repiteHallazgoId, 'r1');
      expect(h.vinculoTipo, AstVinculoTipo.manual);
      expect(h.titulo, 'Gancho sin seguro');
      expect(h.repiteRef, contains('AST-2026-0655'));
      expect(
        c.pendientesDisponibles().map((p) => p.hallazgoId),
        isNot(contains('r1')),
        reason: 'un pendiente no se usa dos veces en el mismo AST',
      );

      c.quitarVinculo(id);
      expect(h.repiteHallazgoId, isNull);
      expect(
        c.pendientesDisponibles().map((p) => p.hallazgoId),
        contains('r1'),
      );
      c.dispose();
    });
  });
}
