// Módulo Programa de trabajo: período libre, cálculo del cumplimiento, tipo y
// destino propuestos y pantallas con un repositorio falso (sin Supabase).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jf_innova_app/features/cronograma/programas/data/programas_repository.dart';
import 'package:jf_innova_app/features/cronograma/programas/domain/programa.dart';
import 'package:jf_innova_app/features/cronograma/programas/presentation/screens/programas_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Map<String, dynamic> _mapa({
  required String inicio,
  required String fin,
  List<Map<String, dynamic>>? tareas,
}) => {
  'id': 'p1',
  'cliente_nombre': 'Empresa Benji',
  'cliente_empresa_id': null,
  'fecha_inicio': inicio,
  'fecha_fin': fin,
  'nombre': 'Programa de Gestión de Riesgos',
  'codigo': 'PGR-001',
  'version': '0.3',
  'fecha_documento': '2026-01-01',
  'elaborado_por': 'Jorge Fuenzalida',
  'origen': 'EXCEL',
  'visibilidad': 'TODAS',
  'created_by': 'u1',
  'created_at': '2026-12-01T10:00:00Z',
  'updated_at': '2026-12-02T10:00:00Z',
  'cronograma_tareas':
      tareas ??
      [
        {
          'id': 't1',
          'cronograma_id': 'p1',
          'numero': 1,
          'nombre': 'Inducción hombre nuevo',
          'tipo_actividad': 'CAPACITACION',
          'responsable_texto': 'Prevención',
          'expuestos': 'Todos',
          'evidencia_esperada': 'Registro de Actividad',
          'tipo_cierre': 'MODULO',
          'modulo_key': 'ACTIVIDADES_FORMATIVAS',
          'orden': 0,
          'cronograma_tarea_metas': [
            for (var m = 1; m <= 12; m++)
              {'anio': int.parse(inicio.substring(0, 4)), 'mes': m, 'veces': 1},
          ],
        },
        {
          'id': 't2',
          'cronograma_id': 'p1',
          'numero': 2,
          'nombre': 'Inspección de extintores',
          'tipo_actividad': 'INSPECCION',
          'evidencia_esperada': 'Informe',
          'tipo_cierre': 'EVIDENCIA',
          'orden': 1,
          'cronograma_tarea_metas': [
            {'anio': int.parse(inicio.substring(0, 4)), 'mes': 3, 'veces': 2},
          ],
        },
      ],
};

/// Programa de año calendario [anio].
Programa _programa(int anio, {DateTime? hoy}) => Programa.fromMap(
  _mapa(inicio: '$anio-01-01', fin: '$anio-12-31'),
  hoy: hoy,
);

Cumplimiento _cumpl(String tarea, int clave) => Cumplimiento(
  id: '$tarea-$clave-${DateTime.now().microsecondsSinceEpoch}',
  tareaId: tarea,
  clave: clave,
  tipo: TipoCumplimiento.evidencia,
  comentario: 'Hecho',
  archivoUrl: null,
  archivoNombre: null,
  archivoMime: null,
  moduloKey: null,
  usuarioId: 'u1',
  realizadoAt: DateTime.now(),
);

/// Tareas de un programa con un grupo ("Riesgo eléctrico") de dos subtareas
/// trimestrales y una actividad suelta mensual.
List<Map<String, dynamic>> _tareasConGrupo(int anio) => [
  {
    'id': 'g1',
    'cronograma_id': 'p1',
    'numero': 3,
    'nombre': 'Riesgo eléctrico',
    'tipo_actividad': 'OTRO',
    'tipo_cierre': 'EVIDENCIA',
    'es_grupo': true,
    'orden': 0,
    'cronograma_tarea_metas': <Map<String, dynamic>>[],
  },
  for (final (i, id, nombre, tipo, cierre, modulo) in [
    (
      1,
      's1',
      'Charla riesgos eléctricos',
      'CHARLA',
      'MODULO',
      'ACTIVIDADES_FORMATIVAS',
    ),
    (
      2,
      's2',
      'Inspección de herramientas eléctricas',
      'INSPECCION',
      'EVIDENCIA',
      null,
    ),
  ])
    {
      'id': id,
      'cronograma_id': 'p1',
      'nombre': nombre,
      'tipo_actividad': tipo,
      'tipo_cierre': cierre,
      'modulo_key': modulo,
      'tarea_padre_id': 'g1',
      'orden': i,
      'cronograma_tarea_metas': [
        for (final m in [3, 6, 9, 12]) {'anio': anio, 'mes': m, 'veces': 1},
      ],
    },
  {
    'id': 't9',
    'cronograma_id': 'p1',
    'nombre': 'Charla uso de EPP',
    'tipo_actividad': 'CHARLA',
    'tipo_cierre': 'EVIDENCIA',
    'orden': 3,
    'cronograma_tarea_metas': [
      for (var m = 1; m <= 12; m++) {'anio': anio, 'mes': m, 'veces': 1},
    ],
  },
];

class _RepoFalso extends ProgramasRepository {
  final List<Programa> programas;
  _RepoFalso(this.programas, SupabaseClient db) : super(db);

  @override
  Future<List<Programa>> listar() async => programas;

  @override
  Future<Programa?> obtener(String id) async {
    for (final p in programas) {
      if (p.id == id) return p;
    }
    return null;
  }

  @override
  Future<Set<String>?> modulosHabilitados() async => null;
}

void main() {
  // Cliente sin uso real: el repositorio falso no llama a la red.
  final db = SupabaseClient(
    'http://localhost',
    'anon',
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  );

  group('período', () {
    test('propuesto: 12 meses completos desde el mes actual', () {
      final (a, b) = periodoPropuesto(DateTime(2026, 12, 7, 15, 30));
      expect(a, DateTime(2026, 12, 1));
      expect(b, DateTime(2027, 11, 30));
      expect(validarPeriodo(a, b), isNull);
      final p = Programa.fromMap(
        _mapa(inicio: '2026-12-01', fin: '2027-11-30', tareas: []),
      );
      expect(p.nMeses, 12);
      final (c, d) = periodoPropuesto(DateTime(2027, 1, 31));
      expect((c, d), (DateTime(2027, 1, 1), DateTime(2027, 12, 31)));
    });

    test('valida término posterior y máximo 24 meses', () {
      expect(
        validarPeriodo(DateTime(2026, 9, 1), DateTime(2026, 9, 1)),
        isNotNull,
      );
      expect(
        validarPeriodo(DateTime(2026, 9, 1), DateTime(2028, 9, 1)),
        isNotNull,
      );
      expect(
        validarPeriodo(DateTime(2026, 9, 1), DateTime(2028, 8, 31)),
        isNull,
      );
      // Mismo borde que Postgres: 29-feb-2028 + 24 meses = 28-feb-2030.
      expect(
        validarPeriodo(DateTime(2028, 2, 29), DateTime(2030, 2, 28)),
        isNotNull,
      );
      expect(
        validarPeriodo(DateTime(2028, 2, 29), DateTime(2030, 2, 27)),
        isNull,
      );
    });

    test('septiembre 2026 a octubre 2027: 14 meses con su año', () {
      final p = Programa.fromMap(
        _mapa(
          inicio: '2026-09-01',
          fin: '2027-10-31',
          tareas: [
            {
              'id': 't1',
              'nombre': 'Auto cuidado',
              'tipo_actividad': 'CHARLA',
              'cronograma_tarea_metas': [
                {'anio': 2026, 'mes': 9, 'veces': 1},
                {'anio': 2027, 'mes': 9, 'veces': 2},
                {'anio': 2028, 'mes': 1, 'veces': 1}, // fuera del período
              ],
            },
          ],
        ),
        hoy: DateTime(2027, 2, 10),
      );
      expect(p.nMeses, 14);
      expect(p.periodo, 'Sep 2026 – Oct 2027');
      final t = p.tareas.single;
      expect(t.plan[0], 1); // sept 2026
      expect(t.plan[12], 2); // sept 2027: otro año, otro mes del período
      expect(t.metasFuera, {claveMes(2028, 1): 1});
      expect(p.mesActual, 5); // febrero 2027
      expect(nombreMes(p.clave(5)), 'Febrero 2027');
      // Septiembre 2026 no se hizo: atrasada, y se puede seguir haciendo.
      expect(p.atrasadas, 1);
      expect(p.cumplimiento, 0);
      t.cumplimientos.add(_cumpl('t1', claveMes(2026, 9)));
      expect(p.cumplimiento, 1);
      expect(p.atrasadas, 0);
    });

    test('lo que queda fuera al cambiar el período', () {
      final p = _programa(2026, hoy: DateTime(2026, 6, 1));
      p.tareas.first.cumplimientos.add(_cumpl('t1', claveMes(2026, 1)));
      final (metas, registros) = p.fueraDe(
        DateTime(2026, 3, 1),
        DateTime(2026, 12, 31),
      );
      expect(metas, 2); // enero y febrero de t1
      expect(registros, 1);
    });
  });

  group('cumplimiento', () {
    test('lee metas, tipo y cierre desde el mapa de Supabase', () {
      final p = _programa(2026);
      expect(p.tareas, hasLength(2));
      expect(p.tareas.first.plan, List.filled(12, 1));
      expect(p.tareas.first.tipoCierre, TipoCierre.modulo);
      expect(p.tareas.first.tipo, TipoActividad.capacitacion);
      expect(p.tareas.last.plan[2], 2);
      expect(p.iniciales, 'BE');
    });

    test('realizado ÷ planificado hasta el mes actual, con tope por mes', () {
      final p = _programa(2025, hoy: DateTime(2026, 3, 1)); // terminado
      final t1 = p.tareas.first;
      // 3 registros en enero cuentan como 1 (plan 1).
      t1.cumplimientos.addAll([
        _cumpl('t1', claveMes(2025, 1)),
        _cumpl('t1', claveMes(2025, 1)),
        _cumpl('t1', claveMes(2025, 1)),
        _cumpl('t1', claveMes(2025, 2)),
      ]);
      expect(p.mesActual, 12);
      expect(p.terminado, isTrue);
      expect(p.planHasta(11), 14); // 12 + 2
      expect(p.realHasta(11), 2);
      expect(p.cumplimiento, closeTo(2 / 14, 1e-9));
      expect(t1.realEn(0), 3);
      // Período cerrado: t1 marzo a diciembre sin hacer + t2 marzo.
      expect(p.atrasadas, 2); // actividades, no meses
    });

    test('programa que todavía no empieza: nada vence', () {
      final p = _programa(2027, hoy: DateTime(2026, 12, 7));
      expect(p.mesActual, -1);
      expect(p.porComenzar, isTrue);
      expect(p.mesVista, 0);
      expect(p.cumplimiento, isNull);
      expect(p.atrasadas, 0);
    });
  });

  group('tipo y destino', () {
    test('tipo propuesto por palabra clave', () {
      expect(detectarTipo('Charla uso de EPP'), TipoActividad.charla);
      expect(
        detectarTipo('Capacitación en conducción a la defensiva'),
        TipoActividad.capacitacion,
      );
      expect(
        detectarTipo('Inducción al hombre nuevo'),
        TipoActividad.capacitacion,
      );
      expect(detectarTipo('Inspección orden y aseo'), TipoActividad.inspeccion);
      expect(detectarTipo('Aplicar Protocolo MMC'), TipoActividad.protocolo);
      expect(
        detectarTipo('Chequeo licencia de conducir'),
        TipoActividad.chequeo,
      );
      expect(detectarTipo('Demarcar áreas de tránsito'), TipoActividad.medida);
      expect(detectarTipo('Personal apto físicamente'), TipoActividad.otro);
    });

    test('destino propuesto según el tipo', () {
      expect(
        destinoPorTipo(TipoActividad.charla, 'x'),
        moduloRegistroActividad,
      );
      expect(
        destinoPorTipo(TipoActividad.inspeccion, 'Inspección de extintores'),
        'VISITA_R004',
      );
      expect(
        destinoPorTipo(TipoActividad.inspeccion, 'Inspección vehículos'),
        'VISITA_ACTIVIDADES_VEHICULOS',
      );
      expect(
        destinoPorTipo(TipoActividad.inspeccion, 'Inspección orden y aseo'),
        isNull,
      );
      expect(destinoPorTipo(TipoActividad.protocolo, 'x'), isNull);
    });

    test('REGISTRO EN APP y TIPO escritos en el Excel', () {
      expect(destinoPorTexto('Registro de Actividad'), (
        true,
        moduloRegistroActividad,
      ));
      expect(destinoPorTexto('registro de visita'), (true, 'VISITA_R003'));
      expect(destinoPorTexto('Visita R-003'), (true, 'VISITA_R003'));
      expect(destinoPorTexto('Inspección Extintores'), (true, 'VISITA_R004'));
      expect(destinoPorTexto('Checklist Vehículos'), (
        true,
        'VISITA_ACTIVIDADES_VEHICULOS',
      ));
      expect(destinoPorTexto('AST'), (true, 'AST'));
      expect(destinoPorTexto('Evidencia'), (true, null));
      expect(destinoPorTexto('Libro de obra'), (false, null));
      expect(tipoPorTexto('Capacitación'), TipoActividad.capacitacion);
      expect(tipoPorTexto('INSPECCION'), TipoActividad.inspeccion);
      expect(tipoPorTexto('Taller'), isNull);
    });

    test('detecta celdas con varias acciones de distinto tipo', () {
      expect(
        variasAcciones(
          'Charla correcto desplazamiento / Inspección uso de calzado',
        ),
        hasLength(2),
      );
      expect(variasAcciones('Charla A / Charla B'), isNull);
      expect(variasAcciones('Uso de EPP'), isNull);
    });

    test('divide las acciones de una celda en subtareas', () {
      // Medidas de control de la matriz IPER: una por línea. El "/" dentro
      // de una línea no corta si lo que sigue no es una acción.
      expect(
        dividirAcciones(
          'Charla correcto desplazamiento por lugares de trabajo\n'
          'Inspección uso de calzado de seguridad / calzado adecuado\n'
          'inspección orden y aseo',
        ),
        [
          'Charla correcto desplazamiento por lugares de trabajo',
          'Inspección uso de calzado de seguridad / calzado adecuado',
          'Inspección orden y aseo',
        ],
      );
      expect(
        dividirAcciones(
          'Charla uso de EPP / Inspección de EPP + Chequeo de stock',
        ),
        ['Charla uso de EPP', 'Inspección de EPP', 'Chequeo de stock'],
      );
      expect(
        dividirAcciones(
          'Chequeo licencia de conducir / documentos del vehículo',
        ),
        isNull,
      );
      expect(dividirAcciones('Revisar acta/registro'), isNull);
      expect(dividirAcciones('Demarcar y señalizar'), isNull);
      expect(dividirAcciones('Uso de EPP\n\n'), isNull);
    });
  });

  group('por hacer', () {
    List<String?> ids(List<(TareaPrograma, int)> l) => [
      for (final (t, _) in l) t.id,
    ];

    test('atrasada una sola vez aunque falten varios meses', () {
      final p = _programa(2026, hoy: DateTime(2026, 6, 15));
      final x = p.porHacer;
      // t1 mensual: faltan enero a mayo y además toca junio. t2: marzo.
      expect(ids(x.atrasadas), ['t1', 't2']);
      expect(x.atrasadas.map((e) => e.$2), [0, 2]); // abre el primero
      expect(ids(x.ahora), ['t1']);
      expect(x.despues, isEmpty);
      expect(x.hechas, isEmpty);
      final t1 = p.tareas.first;
      expect(
        p.mesesEnFrase(t1.mesesAtrasados(p.mesActual)),
        'enero, febrero, marzo y 2 más',
      );
      expect(p.limiteDe(5), '30 de junio');
      expect(p.resumenDe(t1), '0 de 12 hechas');
    });

    test('hecha este mes y lo que viene', () {
      final p = _programa(2026, hoy: DateTime(2026, 1, 15));
      p.tareas.first.cumplimientos.add(_cumpl('t1', claveMes(2026, 1)));
      final x = p.porHacer;
      expect(x.atrasadas, isEmpty);
      expect(x.ahora, isEmpty);
      expect(ids(x.hechas), ['t1']);
      expect(ids(x.despues), ['t2']);
      expect(p.mesEnFrase(x.despues.single.$2), 'marzo');
    });

    test('programa por comenzar: todo es más adelante', () {
      final p = _programa(2027, hoy: DateTime(2026, 12, 7));
      final x = p.porHacer;
      expect(x.atrasadas, isEmpty);
      expect(x.ahora, isEmpty);
      expect(ids(x.despues), ['t1', 't2']);
      expect(p.mesEnFrase(0), 'enero de 2027');
    });

    test('diaria: el día que no corresponde no queda como hecha', () {
      Programa en(DateTime hoy) => Programa.fromMap(
        _mapa(
          inicio: '2026-06-01',
          fin: '2026-06-20',
          tareas: [
            {
              'id': 'd1',
              'cronograma_id': 'p1',
              'nombre': 'Chequeo diario',
              'tipo_actividad': 'CHEQUEO',
              'tipo_cierre': 'EVIDENCIA',
              'frecuencia': 'DIARIA',
              'orden': 0,
              'cronograma_tarea_metas': [
                {'anio': 2026, 'mes': 6, 'veces': 1},
              ],
            },
          ],
        ),
        hoy: hoy,
      );
      final sabado = en(DateTime(2026, 6, 13)).porHacer;
      expect(sabado.hechas, isEmpty);
      expect(ids(sabado.despues), ['d1']);
      final lunes = en(DateTime(2026, 6, 15));
      expect(ids(lunes.porHacer.ahora), ['d1']);
      expect(lunes.limiteDe(0), '20 de junio'); // el programa termina antes
    });

    test('las subtareas salen sueltas y el grupo no', () {
      final p = Programa.fromMap(
        _mapa(
          inicio: '2025-01-01',
          fin: '2025-12-31',
          tareas: _tareasConGrupo(2025),
        ),
        hoy: DateTime(2025, 3, 10),
      );
      expect(ids(p.porHacer.ahora), ['s1', 's2', 't9']);
      expect(ids(p.porHacer.atrasadas), ['t9']);
    });

    test('el buscador ignora tildes y mayúsculas', () {
      expect(contieneTexto('Inspección de EPP', 'inspeccion'), isTrue);
      expect(contieneTexto('Inspección de EPP', ' '), isTrue);
      expect(contieneTexto('Inspección de EPP', 'charla'), isFalse);
    });
  });

  group('grupos', () {
    test('el grupo no suma: cuentan sus subtareas', () {
      final p = Programa.fromMap(
        _mapa(
          inicio: '2025-01-01',
          fin: '2025-12-31',
          tareas: _tareasConGrupo(2025),
        ),
        hoy: DateTime(2025, 6, 15),
      );
      final g = p.tareas.first;
      expect(g.esGrupo, isTrue);
      expect(p.actividades.map((t) => t.id), ['s1', 's2', 't9']);
      expect(p.grupos.map((t) => t.id), ['g1']);
      expect(p.subtareasDe('g1').map((t) => t.id), ['s1', 's2']);
      expect(p.grupoDe(p.tareas[1])?.id, 'g1');
      expect(p.grupoDe(p.tareas[3]), isNull);
      // Marzo: 2 subtareas + la mensual. El grupo no aparece en el mes.
      expect(p.planMes(2), 3);
      p.tareas[1].cumplimientos.addAll([
        _cumpl('s1', claveMes(2025, 3)),
        _cumpl('s1', claveMes(2025, 3)), // de más: no compensa a s2
      ]);
      final (plan, real) = p.avanceGrupo('g1');
      expect(plan[2], 2);
      expect(real[2], 1);
      expect(plan[0], 0);
      // Hasta junio: s1 y s2 en marzo y junio (4) + t9 enero a junio (6).
      expect(p.planHasta(p.mesActual), 10);
      expect(p.realHasta(p.mesActual), 1);
    });
  });

  group('pantallas', () {
    Future<void> abrir(WidgetTester tester, List<Programa> programas) async {
      tester.view.physicalSize = const Size(1200, 2600);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(home: ProgramasScreen(repo: _RepoFalso(programas, db))),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('sin programas muestra el estado vacío', (tester) async {
      await abrir(tester, []);
      expect(find.text('Todavía no hay programas'), findsOneWidget);
    });

    testWidgets('lista, detalle, ficha e info con datos reales', (
      tester,
    ) async {
      final hoy = DateTime.now();
      final p = Programa.fromMap(
        _mapa(inicio: '${hoy.year}-01-01', fin: '${hoy.year}-12-31'),
      );
      p.creadoPorNombre = 'Mati';
      await abrir(tester, [p]);

      expect(find.text('Empresa Benji'), findsWidgets);
      await tester.tap(find.text('Empresa Benji').last);
      await tester.pumpAndSettle();

      // Pestaña Por hacer: aparece la actividad mensual.
      expect(find.textContaining('Inducción hombre nuevo'), findsWidgets);
      await tester.tap(find.textContaining('Inducción hombre nuevo').first);
      await tester.pumpAndSettle();
      expect(find.textContaining('Realizar en'), findsOneWidget);
      expect(find.textContaining('Se hizo de otra forma'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      // Pestaña Info.
      await tester.tap(find.text('Info'));
      await tester.pumpAndSettle();
      expect(find.text('Jorge Fuenzalida'), findsOneWidget);
      expect(find.text('PGR-001'), findsOneWidget);
      expect(find.text('No vinculada'), findsOneWidget);
      expect(find.text('Meses'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Mati'),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Mati'), findsOneWidget);
    });

    testWidgets('grupo: tarjeta con sus subtareas y su ficha', (tester) async {
      final hoy = DateTime.now();
      final p = Programa.fromMap(
        _mapa(
          inicio: '${hoy.year}-01-01',
          fin: '${hoy.year}-12-31',
          tareas: _tareasConGrupo(hoy.year),
        ),
      );
      await abrir(tester, [p]);
      await tester.tap(find.text('Empresa Benji').last);
      await tester.pumpAndSettle();

      // Pestaña Actividades: el grupo como encabezado y sus subtareas debajo.
      await tester.tap(find.text('Actividades'));
      await tester.pumpAndSettle();
      expect(find.text('3. Riesgo eléctrico'), findsOneWidget);
      expect(find.text('Charla riesgos eléctricos'), findsOneWidget);

      // Ficha del grupo: lista sus subtareas; tocar una abre su ficha.
      await tester.tap(find.text('3. Riesgo eléctrico'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Grupo de 2 subtareas'), findsOneWidget);
      await tester.tap(find.text('Inspección de herramientas eléctricas').last);
      await tester.pumpAndSettle();
      expect(find.text('Parte de: Riesgo eléctrico'), findsOneWidget);
      expect(find.textContaining('subir foto o archivo'), findsOneWidget);
      // Volver al grupo desde la subtarea.
      await tester.tap(find.text('Parte de: Riesgo eléctrico'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Grupo de 2 subtareas'), findsOneWidget);
    });

    testWidgets('semanal hecha esta semana no figura como completa', (
      tester,
    ) async {
      final hoy = DateTime.now();
      final p = Programa.fromMap(
        _mapa(
          inicio: fechaIso(DateTime(hoy.year, hoy.month)),
          fin: fechaIso(DateTime(hoy.year, hoy.month + 1, 0)),
          tareas: [
            {
              'id': 'w1',
              'cronograma_id': 'p1',
              'nombre': 'Orden y aseo',
              'tipo_actividad': 'INSPECCION',
              'tipo_cierre': 'EVIDENCIA',
              'frecuencia': 'SEMANAL',
              'orden': 0,
              'cronograma_tarea_metas': [
                {'anio': hoy.year, 'mes': hoy.month, 'veces': 4},
              ],
            },
          ],
        ),
      );
      p.tareas.single.cumplimientos.add(_cumpl('w1', claveDe(hoy)));
      await abrir(tester, [p]);
      await tester.tap(find.text('Empresa Benji').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Actividades'));
      await tester.pumpAndSettle();
      expect(find.text('Completa'), findsNothing);
      expect(find.text('Hecha esta semana · 1 de 4 semanas'), findsOneWidget);
    });

    testWidgets('programa que todavía no empieza no se cae', (tester) async {
      final anio = DateTime.now().year + 1;
      await abrir(tester, [
        Programa.fromMap(_mapa(inicio: '$anio-01-01', fin: '$anio-12-31')),
      ]);
      await tester.tap(find.text('Empresa Benji').last);
      await tester.pumpAndSettle();
      expect(find.textContaining('Comienza en'), findsOneWidget);
    });
  });

  group('historial', () {
    test('describe cada cambio en palabras', () {
      expect(
        describirCambio('PROGRAMA_MODIFICADO', {
          'fecha_fin': {'antes': '2027-11-30', 'despues': '2027-12-31'},
        }),
        contains('término:'),
      );
      expect(
        describirCambio('ACTIVIDAD_MODIFICADA', {
          'actividad': 'Charla EPP',
          'campos': {
            'tipo_actividad': {'antes': 'OTRO', 'despues': 'CHARLA'},
          },
        }),
        'Modificó «Charla EPP»: tipo: Otro → Charla',
      );
      expect(
        describirCambio('META_CAMBIADA', {
          'actividad': 'Charla EPP',
          'anio': 2027,
          'mes': 3,
          'antes': 1,
          'despues': 2,
        }),
        '«Charla EPP» en Marzo 2027: de 1 a 2 veces',
      );
      expect(
        describirCambio('EXCEL_CARGADO', {'archivo': 'pgr.xlsx', 'filas': 12}),
        'Cargó el Excel pgr.xlsx (12 actividades)',
      );
      expect(
        describirCambio('EXCEL_CARGADO', {
          'archivo': 'pgr.xlsx',
          'filas': 3,
          'reemplazo': true,
        }),
        endsWith('y reemplazó las actividades anteriores'),
      );
    });
  });
}
