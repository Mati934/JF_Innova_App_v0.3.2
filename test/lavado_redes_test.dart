// Lavado de redes: cálculos, sugerencias, base local, payload, PDF en una hoja
// y formulario en ancho de teléfono.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jf_innova_app/core/database/database_helper.dart';
import 'package:jf_innova_app/core/utils/nombres_parecidos.dart';
import 'package:jf_innova_app/features/history/presentation/widgets/history_card.dart';
import 'package:jf_innova_app/features/lavado_redes/data/lavado_redes_repository.dart';
import 'package:jf_innova_app/features/lavado_redes/domain/lavado_redes_models.dart';
import 'package:jf_innova_app/features/lavado_redes/domain/sugerencias_lavado.dart';
import 'package:jf_innova_app/features/lavado_redes/presentation/controllers/lavado_redes_form_controller.dart';
import 'package:jf_innova_app/features/lavado_redes/presentation/screens/lavado_redes_form_screen.dart';
import 'package:jf_innova_app/features/lavado_redes/services/lavado_redes_pdf_service.dart';
import 'package:jf_innova_app/features/lavado_redes/services/lavado_redes_sync.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const rut1 = '111111111';
const rut2 = '222222222';

/// Repositorio en memoria, para el controlador y la pantalla.
class RepoFalso implements LavadoRedesRepository {
  final guardadas = <String, Map<String, dynamic>>{};
  FichaLavado? ultima;
  SugerenciasLavado sugerencias = const SugerenciasLavado();

  @override
  Future<void> guardar(FichaLavado f) async {
    guardadas[f.id] = f.toRow();
    ultima = f;
  }

  @override
  Future<FichaLavado?> getFicha(String id) async =>
      guardadas.containsKey(id) ? ultima : null;

  @override
  Future<void> eliminarBorrador(String id) async => guardadas.remove(id);

  @override
  Future<SugerenciasLavado> getSugerencias(String? empresaId) async =>
      sugerencias;

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

FichaLavado fichaCompleta({int redes = 2, String estado = 'Finalizado'}) {
  final img = _firmaPng;
  return FichaLavado(
    id: 'f1',
    empresaId: 'e1',
    usuarioId: 'u1',
    fecha: DateTime(2026, 12, 30),
    centro: 'Jorge',
    horaIngreso: '08:05',
    horaSalida: '17:35',
    createdAt: '2026-12-30T11:05:00.000Z',
    firmaServicioNombre: 'Persona Uno',
    firmaCentroNombre: 'Persona Dos',
    firmaServicio: img,
    firmaCentro: img,
    estadoFinal: estado,
    operarios: [
      const OperarioLavado(id: 'o1', rut: rut1, nombre: 'Persona Uno'),
      const OperarioLavado(id: 'o2', rut: rut2, nombre: 'Persona Dos'),
    ],
    redes: [
      for (var i = 0; i < redes; i++)
        RedLavada(id: 'r$i', jaula: '${101 + i}', codigo: 'RP-$i'),
    ],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Con la fuente de los tests (letras cuadradas) nada cabe: se usa una real.
  setUpAll(() async {
    final loader = FontLoader('Roboto');
    for (final n in ['Regular', 'Bold']) {
      loader.addFont(
        File(
          'assets/fonts/OpenSans-$n.ttf',
        ).readAsBytes().then((b) => ByteData.view(b.buffer)),
      );
    }
    await loader.load();
  });

  group('cálculos', () {
    test('pecera 40 × 4 × 10 y lobera 40 × 1 × 10', () {
      final r = RedLavada(id: 'a');
      expect(r.m2, 1600);
      r.cambiarTipo(TipoRed.lobera);
      expect(r.m2, 400);
      expect(r.parte, ParteRed.lateral);
      r.cambiarTipo(TipoRed.otra);
      expect(r.m2, isNull);
      expect(fichaCompleta().totalM2, 3200);
    });

    test('la red nueva copia todo menos jaula y código', () {
      final a = RedLavada(id: 'a', jaula: '101', codigo: 'X')
        ..cambiarTipo(TipoRed.lobera)
        ..metodo = 'LANZA'
        ..profundidad = 12;
      final b = RedLavada.igualA(a, 'b');
      expect(
        (b.tipo, b.parte, b.metodo, b.m2),
        (a.tipo, a.parte, 'LANZA', 480),
      );
      expect((b.jaula, b.codigo), ('', ''));
    });

    test('números con coma y formato chileno', () {
      expect(parseNumero('12,5'), 12.5);
      expect(parseNumero('1.600'), 1600);
      expect(parseNumero('1.600,5'), 1600.5);
      expect(parseNumero('12.5'), 12.5);
      expect(parseNumero('0.500'), 0.5);
      for (final t in ['0', '0,004', '1000000', '12,5,', '']) {
        expect(parseNumero(t), isNull, reason: t);
      }
      expect(formatoNumero(1234567.5), '1.234.567,5');
      expect(numeroEditable(1600), '1600');
    });

    test('falta: dice qué red y qué dato', () {
      final f = fichaCompleta()..redes[1].jaula = '';
      expect(f.falta, 'Red 2: falta la jaula.');
      f.redes[1].jaula = '102';
      f.redes[1].aMano = true; // m² a mano sin escribir: no usa el cálculo
      expect(f.falta, 'Red 2: escribe los m².');
      expect(fichaCompleta().falta, isNull);
    });
  });

  test('¿Quisiste decir…?', () {
    const c = ['Jorge', 'Centro 1', 'San Antonio'];
    expect(quisisteDecir('Jorje', c), 'Jorge');
    expect(quisisteDecir('San Antoino', c), 'San Antonio');
    expect(quisisteDecir('Centro 2', c), isNull);
    expect(quisisteDecir('JORGE', c), isNull);
    expect(mismoNombre(' jórge ', c), 'Jorge');
  });

  test('payload: sin columnas locales y con booleanos', () {
    final p = fichaLavadoPayload({...fichaCompleta().toRow(), 'subido': 0});
    for (final k in [
      'subido',
      'firma_servicio_image',
      'firma_centro_image',
      'correlativo',
    ]) {
      expect(p.containsKey(k), isFalse, reason: k);
    }
    expect(p['hora_ingreso_editada'], false);
    final r = redLavadaPayload(RedLavada(id: 'a', m2Manual: 5).toRow('f', 0));
    expect((r['m2'], r['m2_manual']), (5, true));
  });

  test('base local: guardar, reabrir, sugerir y eliminar borrador', () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final dir = await Directory.systemTemp.createTemp('lavado_');
    await databaseFactory.setDatabasesPath(dir.path);
    final db = await DatabaseHelper.instance.database;
    try {
      final repo = LavadoRedesRepository();
      final f = fichaCompleta(estado: LavadoEstado.borrador);
      await repo.guardar(f);
      f.redes.removeLast();
      await repo.guardar(f); // no duplica hijos
      expect((await repo.getBorradores('u1')).single['centro_nombre'], 'Jorge');
      final g = (await repo.getFicha('f1'))!;
      expect(g.toRow(), f.toRow());
      expect((g.redes.single.jaula, g.operarios.length), ('101', 2));

      // Un borrador no alimenta sugerencias ni Historial.
      expect((await repo.getSugerencias('e1')).centros, isEmpty);
      expect(await repo.getHistorialPendiente('u1'), isEmpty);

      f.estadoFinal = LavadoEstado.finalizado;
      await repo.guardar(f);
      await repo.guardarSugerencias(
        'e1',
        '{"centros":["JORGE","Huito"],"personas":[{"rut":"$rut1","nombre":"Viejo"}],'
            '"firmantes":[],"codigos":[{"centro":"Huito","jaula":"5","tipo":"PECERA","parte":null,"codigo":"H5"}]}',
      );
      final s = await repo.getSugerencias('e1');
      expect(s.centros, ['Jorge', 'Huito']);
      expect(s.nombrePorRut(rut1), 'Persona Uno');
      expect(s.firmantesDe('jorge'), ['Persona Dos']);
      expect(s.codigoDe(centro: 'jorge', jaula: '101', tipo: 'PECERA'), 'RP-0');
      expect(s.codigoDe(centro: 'Huito', jaula: '5', tipo: 'PECERA'), 'H5');
      expect(s.codigoDe(centro: 'Huito', jaula: '5', tipo: 'LOBERA'), isNull);

      final h = (await repo.getHistorialPendiente('u1')).single;
      expect((h['detalle'] as Map)['total_m2'], 1600);
      expect((h['detalle'] as Map)['grupos'], [
        {'tipo': 'PECERA', 'metodo': 'Disco', 'n': 1},
      ]);

      // Una finalizada no se borra desde borradores.
      await repo.eliminarBorrador('f1');
      expect(await repo.getFicha('f1'), isNotNull);
      f.estadoFinal = LavadoEstado.borrador;
      await repo.guardar(f);
      await repo.eliminarBorrador('f1');
      expect(await repo.getFicha('f1'), isNull);
      expect(await db.query(LavadoRedesRepository.tDetalle), isEmpty);
    } finally {
      await db.close();
      await dir.delete(recursive: true);
    }
  });

  group('controlador', () {
    late RepoFalso repo;
    late DateTime ahora;
    late LavadoRedesFormController c;

    setUp(() async {
      repo = RepoFalso()
        ..sugerencias = const SugerenciasLavado(
          centros: ['Jorge'],
          codigos: [
            {
              'centro': 'Jorge',
              'jaula': '101',
              'tipo': 'PECERA',
              'parte': null,
              'codigo': 'RP-9',
            },
          ],
        );
      ahora = DateTime(2026, 12, 30, 8, 3);
      c = LavadoRedesFormController(
        repo: repo,
        sincronizar: () async => 0,
        ahora: () => ahora,
      );
      await c.init();
    });
    tearDown(() => c.dispose());

    test('ingreso al abrir; vacía no queda como borrador', () async {
      expect(c.ficha.horaIngreso, '08:03');
      await c.guardarBorrador();
      expect(repo.guardadas, isEmpty);
      c.setCentro('Jorge');
      await c.guardarBorrador();
      expect(repo.guardadas, hasLength(1));
      c.setCentro('');
      await c.guardarBorrador();
      expect(repo.guardadas, isEmpty);
    });

    test('código sugerido por jaula sin pisar el escrito a mano', () {
      final r = c.ficha.redes.first;
      c.setCentro('Jorge');
      c.editarRed(r, () => r.jaula = '101', cambiaRed: true);
      expect((r.codigo, r.codigoSugerido), ('RP-9', true));
      c.editarRed(r, () => r.jaula = '102', cambiaRed: true);
      expect(r.codigo, '');
      c.editarRed(r, () {
        r.codigo = 'MIO';
        r.codigoSugerido = false;
      });
      c.editarRed(r, () => r.jaula = '101', cambiaRed: true);
      expect(r.codigo, 'MIO');
    });

    test('centro parecido pregunta una vez', () {
      c.setCentro('Jorje');
      expect(c.centroParecido, 'Jorge');
      c.confirmarCentro();
      expect(c.centroParecido, isNull);
    });

    test('finalizar pone la salida y no deja volver a borrador', () async {
      final f = fichaCompleta();
      c.ficha
        ..centro = f.centro
        ..operarios = f.operarios
        ..redes = f.redes
        ..firmaServicioNombre = 'A'
        ..firmaCentroNombre = 'B'
        ..firmaServicio = Uint8List(1)
        ..firmaCentro = Uint8List(1);
      expect(c.validar(), isNull);
      ahora = DateTime(2026, 12, 30, 8, 20);
      expect(c.avisos.single, contains('menos de 30 minutos'));
      ahora = DateTime(2026, 12, 31, 9);
      expect(c.validar(), contains('otro día'));
      ahora = DateTime(2026, 12, 30, 17, 30);
      expect(await c.finalizar(), isTrue);
      expect(repo.guardadas.values.single['hora_salida'], '17:30');
      c.setCentro('Otro');
      await c.guardarBorrador();
      expect(repo.guardadas.values.single['estado_final'], 'Finalizado');
      expect(repo.guardadas.values.single['centro_nombre'], 'Jorge');
      expect(await c.subirAhora(), isNull);
    });
  });

  test('PDF: hasta 24 redes en una hoja', () async {
    Uint8List fuente(String n) =>
        File('assets/fonts/OpenSans-$n.ttf').readAsBytesSync();
    // LAVADO_PDF_DIR guarda los PDF para mirarlos.
    final salida = Platform.environment['LAVADO_PDF_DIR'];
    Future<int> hojas(FichaLavado f, String nombre) async {
      final bytes = await generateLavadoRedesPdfEntryPoint((
        ficha: f,
        fontRegular: fuente('Regular'),
        fontBold: fuente('Bold'),
        logo: null,
        empresa: 'Empresa de ejemplo',
      ));
      if (salida != null) File('$salida/$nombre.pdf').writeAsBytesSync(bytes);
      return RegExp(
        r'/Type\s*/Page[^s]',
      ).allMatches(String.fromCharCodes(bytes)).length;
    }

    FichaLavado con(int n) => fichaCompleta(redes: n)..correlativo = 'LR-0001';

    expect(await hojas(con(1), '01'), 1);
    final mixta = con(8)
      ..centro = 'CENTRO DE CULTIVO ISLA CAUCAHUÉ NORTE SECTOR DOS'
      ..numeroTalonario = '003630'
      ..estadoPuerto = EstadoPuerto.otro
      ..estadoPuertoOtro = 'Cerrado para embarcaciones menores'
      ..firmaServicioNombre = 'MAXIMILIANO ALEJANDRO CÁRDENAS BARRIENTOS'
      ..observaciones =
          'Se lavó la red 104 dos veces por exceso de fouling. '
          'Corriente fuerte desde las 15:00.';
    mixta.redes[2].cambiarTipo(TipoRed.lobera);
    mixta.redes[3]
      ..cambiarTipo(TipoRed.lobera)
      ..parte = 'TAPA_FRONTAL'
      ..metodo = 'LANZA';
    mixta.redes[4]
      ..aMano = true
      ..m2Manual = 985.5;
    mixta.redes[5]
      ..cambiarTipo(TipoRed.otra)
      ..tipoOtro = 'Red de protección aérea'
      ..aMano = true
      ..m2Manual = 300;
    for (var i = 3; i < 7; i++) {
      mixta.operarios.add(
        OperarioLavado(id: 'o$i', rut: rut1, nombre: 'Trabajador Número $i'),
      );
    }
    expect(await hojas(mixta, '08'), 1);
    expect(await hojas(con(15), '15'), 1);
    expect(await hojas(con(24), '24'), 1);
    // El código es opcional, y la vista previa se abre a medio llenar.
    final sinCodigo = con(8);
    sinCodigo.redes[3].codigo = '';
    expect(await hojas(sinCodigo, 'sin_codigo'), 1);
    final unaSinCodigo = con(1)..redes.single.codigo = ' ';
    expect(await hojas(unaSinCodigo, 'una_sin_codigo'), 1);
    final aMedias = con(2)
      ..centro = ''
      ..operarios = []
      ..firmaServicioNombre = ''
      ..firmaCentroNombre = ''
      ..firmaServicio = null
      ..firmaCentro = null;
    aMedias.redes.last
      ..cambiarTipo(TipoRed.otra)
      ..jaula = ''
      ..codigo = '';
    expect(await hojas(aMedias, 'a_medias'), 1);
    // Muchas redes o un texto largo pasan a varias hojas sin fallar.
    expect(await hojas(con(200), '200'), greaterThan(1));
    final larga = con(2)..observaciones = 'Corriente fuerte. ' * 600;
    expect(await hojas(larga, 'larga'), greaterThan(1));
  });

  testWidgets('formulario: una red nueva solo pide jaula y código', (t) async {
    t.view.physicalSize = const Size(360, 3200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final repo = RepoFalso()
      ..sugerencias = const SugerenciasLavado(
        centros: ['Jorge'],
        personas: [(rut: rut1, nombre: 'Persona Uno')],
      );
    final c = LavadoRedesFormController(
      repo: repo,
      sincronizar: () async => 0,
      ahora: () => DateTime(2026, 12, 30, 8, 3),
    );
    await t.pumpWidget(MaterialApp(home: LavadoRedesFormScreen(controller: c)));
    await t.pumpAndSettle();
    expect(find.text('08:03'), findsOneWidget);
    expect(find.text('Tipo de red'), findsOneWidget);

    await t.enterText(find.widgetWithText(TextFormField, 'Centro'), 'Jorje');
    await t.tap(find.widgetWithText(TextFormField, 'Jaula'));
    await t.pumpAndSettle();
    expect(find.text('¿Quisiste decir Jorge?'), findsOneWidget);
    await t.tap(find.text('Sí, usar Jorge'));
    await t.pumpAndSettle();
    expect(c.ficha.centro, 'Jorge');

    await t.tap(find.widgetWithText(ActionChip, 'Persona Uno'));
    await t.pumpAndSettle();
    expect(c.ficha.firmaServicioNombre, 'Persona Uno');

    await t.enterText(find.widgetWithText(TextFormField, 'Prof.'), '12');
    await t.pumpAndSettle();
    expect(find.text('1.920 m²'), findsWidgets);
    await t.tap(find.text('Agregar otra igual'));
    await t.pumpAndSettle();
    expect(find.text('Jaula'), findsNWidgets(2));
    expect(find.text('Tipo de red'), findsOneWidget); // la nueva va resumida
    expect(find.text('3.840 m²'), findsOneWidget);

    await t.tap(find.text('Ingreso'));
    await t.pumpAndSettle();
    await t.tap(find.text('Listo').last);
    await t.pumpAndSettle();
    expect(c.ficha.horaIngresoEditada, isFalse); // sin mover, no cambia
    expect(t.takeException(), isNull);

    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets('tarjeta del Historial en 320 px con letra grande', (t) async {
    t.view.physicalSize = const Size(320, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.4)),
          child: Scaffold(
            body: HistoryCard(
              showEmpresa: true,
              item: {
                'tipo_registro': 'LAVADO_REDES',
                'modulo': 'Lavado de redes',
                'ubicacion': 'Centro de cultivo Isla Caucahué Norte',
                'fecha_realizacion': '2026-12-30T08:00:00+00:00',
                'numero_reporte': 'LR-0001',
                'inspector_nombre': 'Persona Uno',
                'empresa_nombre': 'Servimaf',
                'pdf_url': 'https://example.com/a.pdf',
                'subido': 1,
                'detalle': {
                  'total_m2': 12800,
                  'peceras': 6,
                  'loberas': 8,
                  'otras': 1,
                  'grupos': [
                    {'tipo': 'PECERA', 'metodo': 'Disco', 'n': 6},
                    {'tipo': 'LOBERA', 'metodo': 'Lanza', 'n': 8},
                    {'tipo': 'OTRA', 'metodo': 'Disco', 'n': 1},
                  ],
                },
              },
            ),
          ),
        ),
      ),
    );
    expect(find.text('12.800 m²'), findsOneWidget);
    expect(
      find.text(
        '6 peceras con disco\n8 loberas con lanza\n1 otra red con disco',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Servimaf'), findsNothing);
    expect(find.text('Compartir'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}

/// PNG de 1 × 1.
final _firmaPng = Uint8List.fromList(const [
  137,
  80,
  78,
  71,
  13,
  10,
  26,
  10,
  0,
  0,
  0,
  13,
  73,
  72,
  68,
  82,
  0,
  0,
  0,
  1,
  0,
  0,
  0,
  1,
  8,
  6,
  0,
  0,
  0,
  31,
  21,
  196,
  137,
  0,
  0,
  0,
  13,
  73,
  68,
  65,
  84,
  120,
  156,
  99,
  96,
  96,
  96,
  248,
  15,
  0,
  1,
  4,
  1,
  0,
  95,
  229,
  195,
  75,
  0,
  0,
  0,
  0,
  73,
  69,
  78,
  68,
  174,
  66,
  96,
  130,
]);
