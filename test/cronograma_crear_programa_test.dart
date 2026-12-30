// Asistente para crear un programa de trabajo (con Excel o a mano), con un
// repositorio falso: qué se pregunta, qué se marca para revisar y que nada se
// guarda hasta el final.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jf_innova_app/features/cronograma/programas/data/lector_pgr.dart';
import 'package:jf_innova_app/features/cronograma/programas/data/programas_repository.dart';
import 'package:jf_innova_app/features/cronograma/programas/domain/programa.dart';
import 'package:jf_innova_app/features/cronograma/programas/presentation/screens/armar_programa_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _ejemplo =
    'docs/planificacion/02_en_progreso/cronograma/excel/EJEMPLO_PROGRAMA_TRABAJO.xlsx';

class _Repo extends ProgramasRepository {
  final bool falla;
  final llamadas = <String>[];
  final guardadas = <TareaPrograma>[];
  HojaPgr? hoja;
  (DateTime, DateTime)? fechas;
  _Repo(super.db, {this.falla = false});

  @override
  Future<Set<String>?> modulosHabilitados() async => {
    moduloRegistroActividad,
    'VISITA_R003',
    'VISITA_R004',
    'AST',
  };

  @override
  Future<List<({String id, String nombre})>> empresas() async => [];

  @override
  Future<String> crearPrograma({
    required String cliente,
    String? clienteEmpresaId,
    required DateTime fechaInicio,
    required DateTime fechaFin,
    String? nombre,
  }) async {
    llamadas.add('crear $cliente');
    fechas = (fechaInicio, fechaFin);
    return 'nuevo';
  }

  @override
  Future<Programa?> obtener(String id) async => Programa.fromMap({
    'id': id,
    'cliente_nombre': 'Benji',
    'fecha_inicio': fechaIso(fechas!.$1),
    'fecha_fin': fechaIso(fechas!.$2),
    'nombre': 'Programa de trabajo',
  });

  @override
  Future<void> importarExcel({
    required Programa programa,
    required String archivo,
    required HojaPgr hoja,
    required bool conRealizado,
    required bool reemplazar,
    (DateTime, DateTime)? periodo,
    List<String> avisos = const [],
    Set<int> sinSeparar = const {},
  }) async {
    llamadas.add('importar');
    if (falla) throw Exception('se cayó');
    this.hoja = hoja;
  }

  @override
  Future<void> guardarTarea(Programa programa, TareaPrograma t) async {
    llamadas.add('guardar ${t.nombre}');
    guardadas.add(t);
  }

  @override
  Future<void> eliminarPrograma(String id) async => llamadas.add('eliminar');
}

void main() {
  final db = SupabaseClient(
    'http://localhost',
    'anon',
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  );
  LecturaExcel leer() =>
      leerExcelPgr(File(_ejemplo).readAsBytesSync(), 'ejemplo.xlsx');

  Future<void> abrir(
    WidgetTester tester,
    _Repo repo, {
    Programa? programa,
    LecturaExcel? lectura,
  }) async {
    tester.view.physicalSize = const Size(800, 3600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: ArmarProgramaScreen(
          repo: repo,
          programa: programa,
          leerArchivo: () async => lectura ?? leer(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tocar(WidgetTester tester, String texto) async {
    await tester.ensureVisible(find.text(texto).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(texto).last);
    await tester.pumpAndSettle();
  }

  Future<void> hastaRevisar(WidgetTester tester) async {
    await tester.enterText(find.byType(TextField).first, 'Benji');
    await tocar(tester, 'Tengo un Excel');
    await tocar(tester, 'Elegir archivo (.xlsx)');
    expect(find.text('16 actividades encontradas'), findsOneWidget);
    await tocar(tester, 'Continuar');
    expect(find.text('Son las fechas que trae tu Excel.'), findsOneWidget);
    await tocar(tester, 'Continuar');
  }

  testWidgets('con Excel: marca lo dudoso, se corrige ahí y se crea al final', (
    tester,
  ) async {
    final repo = _Repo(db);
    await abrir(tester, repo);
    await hastaRevisar(tester);

    // Solo "Simulacro de emergencia" no trae tipo ni registro.
    expect(find.text('Revisa esta'), findsOneWidget);
    expect(find.text('Simulacro de emergencia'), findsOneWidget);
    expect(find.text('15 están listas'), findsOneWidget);
    expect(repo.llamadas, isEmpty); // nada guardado todavía

    await tocar(tester, 'Foto o archivo'); // el registro de la dudosa
    await tocar(tester, 'Registro de Visita');
    expect(find.text('Revisa esta'), findsNothing);
    expect(find.text('16 están listas'), findsOneWidget);

    await tocar(tester, 'Crear programa con 16 actividades');
    expect(repo.llamadas, ['crear Benji', 'importar']);
    expect(repo.fechas, (DateTime(2027, 1, 1), DateTime(2027, 12, 31)));
    final simulacro = repo.hoja!.filas.firstWhere(
      (f) => f.nombre.startsWith('Simulacro'),
    );
    expect(simulacro.destino, 'VISITA_R003');
    // Lo demás de la fila no se pierde al corregirla.
    expect(simulacro.plan[10], 1);
    expect(simulacro.evidencia, 'Acta del simulacro');
  });

  testWidgets('si la carga falla no queda un programa vacío', (tester) async {
    final repo = _Repo(db, falla: true);
    await abrir(tester, repo);
    await hastaRevisar(tester);
    await tocar(tester, 'Crear programa con 16 actividades');
    expect(repo.llamadas, ['crear Benji', 'importar', 'eliminar']);
    expect(find.textContaining('No se guardó nada'), findsOneWidget);
    expect(find.text('Crear programa con 16 actividades'), findsOneWidget);
  });

  testWidgets('a mano: tres preguntas y mensual por defecto', (tester) async {
    final repo = _Repo(db);
    await abrir(tester, repo);
    await tester.enterText(find.byType(TextField).first, 'Benji');
    await tocar(tester, 'Lo armo a mano');
    await tocar(tester, 'Continuar');
    await tocar(tester, 'Continuar');
    expect(find.text('Agrega al menos una actividad'), findsOneWidget);

    await tocar(tester, 'Agregar la primera actividad');
    await tester.enterText(find.byType(TextField).first, 'Charla uso de EPP');
    await tester.pumpAndSettle();
    await tocar(tester, 'Agregar actividad');
    expect(find.text('Charla uso de EPP'), findsOneWidget);
    expect(find.text('Mensual · Registro de Actividad'), findsOneWidget);

    // Volver a las fechas y seguir no pierde lo agregado.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tocar(tester, 'Continuar');
    expect(repo.llamadas, isEmpty);
    await tocar(tester, 'Crear programa con 1 actividad');
    expect(repo.llamadas, ['crear Benji', 'guardar Charla uso de EPP']);
    final t = repo.guardadas.single;
    expect(t.tipo, TipoActividad.charla);
    expect(t.moduloKey, moduloRegistroActividad);
    expect(t.plan, List.filled(12, 1));
  });

  Programa existente() => Programa.borrador(
    cliente: 'Benji',
    inicio: DateTime(2027),
    fin: DateTime(2027, 12, 31),
    tareas: [
      TareaPrograma(
        nombre: 'Vieja',
        claveInicio: claveMes(2027, 1),
        nMeses: 12,
        plan: List.filled(12, 1),
      ),
    ],
  );

  testWidgets('en un programa con actividades hay que elegir y confirmar', (
    tester,
  ) async {
    final repo = _Repo(db, falla: true);
    await abrir(tester, repo, programa: existente());
    await tocar(tester, 'Elegir archivo (.xlsx)');
    await tocar(tester, 'Continuar'); // sin elegir no avanza
    expect(find.text('Paso 1 de 3'), findsOneWidget);
    await tocar(tester, 'Reemplazarlas');
    await tocar(tester, 'Continuar');
    await tocar(tester, 'Continuar');
    await tocar(tester, 'Cargar 16 actividades');
    expect(find.text('¿Reemplazar las actividades?'), findsOneWidget);
    await tocar(tester, 'Cancelar');
    expect(repo.llamadas, isEmpty);
    await tocar(tester, 'Cargar 16 actividades');
    await tocar(tester, 'Reemplazar');
    // Nunca elimina el programa que ya existía, y no dice "No se guardó nada".
    expect(repo.llamadas, ['importar']);
    expect(find.textContaining('Puede haber quedado'), findsOneWidget);
  });

  testWidgets('quitar acciones de una fila que junta varias', (tester) async {
    final repo = _Repo(db);
    await abrir(tester, repo);
    await hastaRevisar(tester);
    await tocar(tester, 'Ver las 15');
    expect(find.text('Dejar como una'), findsOneWidget);

    Future<void> quitar(String nombre) async {
      await tocar(tester, nombre);
      await tocar(tester, 'No cargar esta actividad');
    }

    await quitar('Inspección de equipos y herramientas eléctricas');
    expect(find.text('Dejar como una'), findsNothing);
    expect(find.text('Grupo de 2 actividades'), findsOneWidget);
    await quitar('Inspección de señalización de riesgos eléctricos');
    expect(find.textContaining('Grupo de'), findsNothing);
    await tocar(tester, 'Crear programa con 14 actividades');
    final f = repo.hoja!.filas.firstWhere(
      (f) => f.nombre.startsWith('Charla sobre riesgos eléctricos'),
    );
    expect(f.partes, isEmpty);
    expect(f.nombre, 'Charla sobre riesgos eléctricos y medidas preventivas');
  });

  test('una actividad dudosa dice todos los motivos', () {
    const f = FilaPgr(
      fila: 5,
      numero: null,
      nombre: 'X',
      tipo: TipoActividad.otro,
      tipoDesconocido: 'Raro',
      destino: null,
      destinoDelExcel: false,
      responsable: '',
      expuestos: '',
      evidencia: '',
      plan: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
      real: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
    );
    final d = dudaDe(f, DateTime(2027), DateTime(2027, 12, 31))!;
    expect(d.split('\n'), hasLength(2));
    expect(d, contains('Raro'));
    expect(d, contains('No tiene meses'));
  });

  test('cuándo toca, en palabras', () {
    final ene = claveMes(2027, 1);
    List<int> plan(List<int> meses, [int n = 1]) => [
      for (var m = 1; m <= 12; m++) meses.contains(m) ? n : 0,
    ];
    expect(cuandoToca(List.filled(12, 1), ene), 'Todos los meses');
    expect(
      cuandoToca(List.filled(12, 2), ene),
      'Todos los meses (2 veces al mes)',
    );
    expect(cuandoToca(plan([3, 6, 9, 12]), ene), 'En mar, jun, sep y dic');
    expect(cuandoToca(plan([11]), ene), 'En nov 2027');
    expect(cuandoToca(plan([]), ene), 'Sin meses asignados');
    expect(
      cuandoToca(plan([3, 6, 9, 12]), ene, Frecuencia.trimestral),
      'Trimestral, desde mar 2027',
    );
  });

  test('cambiar las fechas mueve los meses de lo agregado a mano', () {
    final t = TareaPrograma(
      nombre: 'X',
      claveInicio: claveMes(2027, 1),
      nMeses: 12,
    );
    t.plan[2] = 1; // marzo 2027
    final m = t.enPeriodo(claveMes(2027, 3), 6);
    expect(m.plan, [1, 0, 0, 0, 0, 0]);
    final f = TareaPrograma(
      nombre: 'Y',
      frecuencia: Frecuencia.mensual,
      claveInicio: claveMes(2027, 1),
      nMeses: 2,
      plan: [1, 1],
    ).enPeriodo(claveMes(2027, 1), 4);
    expect(f.plan, [1, 1, 1, 1]);
  });
}
