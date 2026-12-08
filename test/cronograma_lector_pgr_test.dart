// Lector del Excel del programa de trabajo: el PGR real del tío
// (docs/planificacion/02_en_progreso/cronograma/excel/), la plantilla con las
// columnas TIPO y REGISTRO EN APP, y un ejemplo ficticio de una fila por
// actividad con fecha (test/fixtures/programa_filas_ejemplo.xlsx).

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jf_innova_app/features/cronograma/programas/data/lector_pgr.dart';
import 'package:jf_innova_app/features/cronograma/programas/data/lector_xlsx.dart';
import 'package:jf_innova_app/features/cronograma/programas/domain/programa.dart';

const _carpeta = 'docs/planificacion/02_en_progreso/cronograma/excel';
const _ruta = '$_carpeta/PGR CP Paredes 2026.xlsx';
const _plantilla = '$_carpeta/PLANTILLA_PROGRAMA_TRABAJO.xlsx';
const _filas = 'test/fixtures/programa_filas_ejemplo.xlsx';

void main() {
  final archivo = File(_ruta);

  test('lee las dos hojas PGR e ignora las demás', () {
    final l = leerExcelPgr(archivo.readAsBytesSync(), 'PGR.xlsx');
    expect(
      l.hojas.map((h) => h.hoja),
      containsAll(['PGR 2026 2.0', 'pgr tipo']),
    );
    expect(l.hojasIgnoradas, contains('Control de Cambios'));
  }, skip: !archivo.existsSync());

  test(
    '"pgr tipo": 34 actividades, encabezado, meses y tipo propuesto',
    () {
      final l = leerExcelPgr(archivo.readAsBytesSync(), 'PGR.xlsx');
      final h = l.hojas.firstWhere((h) => h.hoja == 'pgr tipo');
      expect(h.formato, FormatoHoja.matriz);
      expect(h.filas.length, 34);
      expect(h.omitidas, 0);
      expect(h.codigo, 'PGR-001');
      expect(h.version, '0.3');
      expect(h.elaboradoPor, 'Jorge Fuenzalida');
      final induccion = h.filas.first;
      expect(induccion.numero, 1);
      expect(induccion.nombre, 'Inducción al hombre nuevo');
      expect(induccion.tipo, TipoActividad.capacitacion);
      expect(induccion.plan, List.filled(12, 1));
      expect(induccion.real.sublist(0, 4), [1, 1, 1, 1]);
      expect(induccion.evidencia, 'Obligación de Informar');
      expect(l.mejor!.hoja, 'pgr tipo');
      expect(h.avisos.any((a) => a.contains('promedia solo')), isTrue);
      // EVIDENCIA "Registro de Actividad" sigue llevando a Registro de Actividad.
      final conRegistro = h.filas.where(
        (f) => f.evidencia == 'Registro de Actividad',
      );
      expect(conRegistro, isNotEmpty);
      expect(
        conRegistro.every((f) => f.destino == moduloRegistroActividad),
        isTrue,
      );
    },
    skip: !archivo.existsSync(),
  );

  test(
    '"PGR 2026 2.0": nombres por fórmula, sin nombre y período del año',
    () {
      final l = leerExcelPgr(archivo.readAsBytesSync(), 'PGR.xlsx');
      final h = l.hojas.firstWhere((h) => h.hoja == 'PGR 2026 2.0');
      expect(h.filas[1].nombre, 'Charla uso de cinturón de seguridad');
      expect(h.filas[1].tipo, TipoActividad.charla);
      expect(h.omitidas, 17);
      expect(h.fecha, DateTime(2026, 1, 1));
      expect(h.periodo, (DateTime(2026, 1, 1), DateTime(2026, 12, 31)));
    },
    skip: !archivo.existsSync(),
  );

  test(
    'plantilla: TIPO, REGISTRO EN APP y FECHA INICIO/TÉRMINO',
    () {
      final l = leerExcelPgr(File(_plantilla).readAsBytesSync(), 'p.xlsx');
      final h = l.hojas.single;
      expect(h.hoja, 'PGR');
      expect(l.hojasIgnoradas, contains('Listas'));
      expect(h.periodo, (DateTime(2027, 1, 1), DateTime(2027, 12, 31)));
      expect(h.filas.map((f) => f.destino), [
        moduloRegistroActividad,
        moduloRegistroActividad,
        'VISITA_R003',
        'VISITA_R004',
        null,
      ]);
      expect(h.filas.every((f) => f.destinoDelExcel), isTrue);
      expect(h.filas[4].tipo, TipoActividad.protocolo);
      expect(h.filas[3].plan, [0, 0, 1, 0, 0, 1, 0, 0, 1, 0, 0, 1]);
      expect(
        validarCarga(h, DateTime(2027, 1, 1), DateTime(2027, 12, 31)),
        isEmpty,
      );
    },
    skip: !File(_plantilla).existsSync(),
  );

  group('una fila por actividad con fecha', () {
    late HojaPgr h;
    setUpAll(() {
      h = leerExcelPgr(File(_filas).readAsBytesSync(), 'f.xlsx').hojas.single;
    });

    test('lee fechas, tipo, destino, detalle y período', () {
      expect(h.formato, FormatoHoja.filas);
      expect(h.codigo, 'PF-01');
      expect(h.filas, hasLength(7));
      expect(h.periodo, (DateTime(2026, 9, 1), DateTime(2027, 10, 31)));
      final auto = h.filas.first;
      expect(auto.nombre, 'Auto cuidado');
      expect(auto.tipo, TipoActividad.charla);
      expect(auto.destino, moduloRegistroActividad);
      expect(auto.destinoDelExcel, isFalse); // propuesto por el tipo
      expect(auto.fechaProgramada, DateTime(2026, 9, 24));
      expect(auto.fechaRealizada, DateTime(2026, 9, 14));
      expect(auto.plan[8], 1);
      expect(auto.real[8], 1);
      expect(auto.expuestos, 'Todo el personal');
      expect(auto.detalle, contains('Modalidad: Teórica'));
      expect(h.filas[4].destino, 'VISITA_R004'); // inspección de extintores
      expect(h.filas[6].tipo, TipoActividad.protocolo);
      expect(h.filas[6].destino, isNull); // evidencia
    });

    test('se ubica en los meses del período, con su año', () {
      final a = claveMes(2026, 9);
      final auto = ubicarFila(h.filas.first, a, 14);
      expect(auto.metas, {claveMes(2026, 9): 1});
      expect(auto.real, {claveMes(2026, 9): 1});
      // Fecha 18-02-2026 fuera del período: va a febrero 2027.
      final selladora = ubicarFila(h.filas[2], a, 14);
      expect(selladora.metas, {claveMes(2027, 2): 1});
    });

    test('avisa los errores del documento', () {
      final avisos = validarCarga(
        h,
        DateTime(2026, 9, 1),
        DateTime(2027, 10, 31),
        habilitados: {moduloRegistroActividad, 'VISITA_R003'},
      );
      bool hay(String s) => avisos.any((a) => a.contains(s));
      expect(hay('18-02-2026 está fuera del período'), isTrue);
      expect(hay('dice Abril 2027 pero la fecha es 21-05-2027'), isTrue);
      expect(hay('realizada el 01-06-2026, antes del inicio'), isTrue);
      expect(hay('el tipo "Taller" no se reconoce'), isTrue);
      expect(hay('"Libro de obra" no es un registro de la app'), isTrue);
      expect(hay('Inspección Extintores, que tu empresa no tiene'), isTrue);
    });

    test('una fila con dos acciones se carga como grupo de dos', () {
      final f = h.filas.singleWhere((f) => f.partes.isNotEmpty);
      expect(f.nombre, 'Charla orden y aseo / Inspección orden y aseo');
      expect(f.partes.map((pt) => pt.nombre), [
        'Charla orden y aseo',
        'Inspección orden y aseo',
      ]);
      expect(f.partes.first.destino, moduloRegistroActividad);
      expect(f.partes.last.tipo, TipoActividad.inspeccion);
      expect(f.nombreGrupo, 'Charla orden y aseo (+1 acción)');
    });
  }, skip: !File(_filas).existsSync());

  test('fechas y meses escritos de distintas formas', () {
    expect(leerFecha('46289'), DateTime(2026, 9, 24));
    expect(leerFecha('24-09-2026'), DateTime(2026, 9, 24));
    expect(leerFecha('24/09/26'), DateTime(2026, 9, 24));
    expect(leerFecha('2026-09-24'), DateTime(2026, 9, 24));
    expect(leerFecha('A definir'), isNull);
    expect(leerFecha('2026/09/01'), DateTime(2026, 9, 1));
    expect(vecesEnMes('2'), 2);
    expect(vecesEnMes('x'), 1);
    expect(vecesEnMes('XX'), 2);
    expect(vecesEnMes('✓'), 1);
    expect(vecesEnMes('-'), 0);
    expect(vecesEnMes(''), 0);
    expect(leerFecha('31-09-2026'), isNull);
    expect(leerMes('Febrero 2027'), claveMes(2027, 2));
    expect(leerMes('Sept-26'), claveMes(2026, 9));
  });

  test('referencia de celda', () {
    expect(referencia('B7'), (7, 2));
    expect(referencia(r'$AA$10'), (10, 27));
  });

  test('ejemplo para el tío: 14 actividades sin avisos', () {
    final f = File('$_carpeta/EJEMPLO_PROGRAMA_TRABAJO.xlsx');
    final h = leerExcelPgr(f.readAsBytesSync(), 'e.xlsx').hojas.single;
    expect(h.formato, FormatoHoja.matriz);
    expect(h.filas.length, 14);
    // Solo la fila 14 junta varias acciones (una por línea): grupo de 3.
    expect(h.filas.where((f) => f.partes.isNotEmpty), hasLength(1));
    final g = h.filas[13];
    expect(g.partes.map((pt) => pt.tipo), [
      TipoActividad.charla,
      TipoActividad.inspeccion,
      TipoActividad.inspeccion,
    ]);
    expect(g.partes.map((pt) => pt.destino), [
      moduloRegistroActividad,
      null,
      null,
    ]);
    expect(
      g.nombreGrupo,
      'Charla sobre riesgos eléctricos y medidas preventivas (+2 acciones)',
    );
    expect(h.periodo, (DateTime(2027, 1, 1), DateTime(2027, 12, 31)));
    expect(h.filas[3].tipo, TipoActividad.inspeccion);
    expect(h.filas[3].destino, isNull); // Evidencia
    expect(h.filas[10].destino, 'AST');
    expect(h.filas[10].plan, List.filled(12, 2));
    expect(h.filas[12].destinoDelExcel, isFalse); // en blanco: propone la app
    final p = h.periodo!;
    expect(
      validarCarga(
        h,
        p.$1,
        p.$2,
        habilitados: {
          moduloRegistroActividad,
          'VISITA_R003',
          'VISITA_R004',
          'AST',
        },
      ),
      isEmpty,
    );
  });
}
