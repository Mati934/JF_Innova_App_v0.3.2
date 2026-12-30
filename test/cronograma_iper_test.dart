// Carga de una matriz IPER como programa de trabajo: la actividad es la
// MEDIDA DE CONTROL, varias medidas por celda (una por línea) y medidas que
// se repiten entre filas. Las 3 formas de cargar (por fila, por medida, por
// tipo), la FRECUENCIA por línea con Mensual por defecto y los archivos reales
// de San Agustín (de cliente; se saltan si no están).

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jf_innova_app/features/cronograma/programas/data/lector_pgr.dart';
import 'package:jf_innova_app/features/cronograma/programas/data/lector_xlsx.dart';
import 'package:jf_innova_app/features/cronograma/programas/domain/programa.dart';

const _carpeta = 'docs/planificacion/02_en_progreso/cronograma/excel';

/// Hoja desde filas de texto (fila 1 = encabezado).
HojaXlsx _hoja(List<List<String>> filas) => HojaXlsx(
  nombre: 'IPER',
  celdas: {
    for (var r = 0; r < filas.length; r++)
      for (var c = 0; c < filas[r].length; c++)
        if (filas[r][c].isNotEmpty)
          (r + 1, c + 1): CeldaXlsx(filas[r][c], null),
  },
  maxFila: filas.length,
  maxColumna: filas.map((f) => f.length).reduce((a, b) => a > b ? a : b),
);

// Área | (puesto, sin título) | Tarea | Peligros | Medida | REGISTRO | FRECUENCIA
final _iper = _hoja([
  [
    'Área',
    '',
    'Tarea',
    'Peligros',
    'Medida de Control',
    'Tipo Medida de Control',
    'REGISTRO EN APP',
    'FRECUENCIA',
  ],
  [
    'BODEGA',
    'Jefe de planta / Operarios',
    'Almacenar',
    'Falta de orden',
    'Charla correcto desplazamiento\nInspección orden y aseo',
    '',
    'Registro de Actividad\nEvidencia',
    'Mensual\nSemanal',
  ],
  // Área combinada: viene vacía y se toma la de arriba. Sin FRECUENCIA.
  [
    '',
    'Todo el personal',
    'Limpiar',
    'Productos químicos',
    'Inspección orden y aseo\nCharla correcto manejo de sustancias peligrosas',
    '',
    '',
    '',
  ],
  [
    'PATIO',
    'Operarios',
    'Maniobras',
    'Radiación UV',
    'Aplicar Protocolo RUV',
    '',
    'Evidencia',
    'Anual',
  ],
]);

File? _buscar(bool Function(String nombre) calza) {
  final d = Directory(_carpeta);
  if (!d.existsSync()) return null;
  for (final f in d.listSync().whereType<File>()) {
    if (calza(f.uri.pathSegments.last)) return f;
  }
  return null;
}

void main() {
  group('lectura de la matriz IPER', () {
    final h = leerHojaPgr(_iper)!;

    test('la actividad es la medida de control, no la tarea', () {
      expect(h.esIper, isTrue);
      expect(h.filas.length, 3);
      expect(h.filas.first.partes.map((p) => p.nombre), [
        'Charla correcto desplazamiento',
        'Inspección orden y aseo',
      ]);
      expect(h.filas.last.nombre, 'Aplicar Protocolo RUV');
    });

    test('área combinada, puesto como dirigido a y nombre del grupo', () {
      expect(h.filas[1].area, 'BODEGA');
      expect(h.filas[0].expuestos, 'Jefe de planta / Operarios');
      expect(h.filas[0].nombreGrupo, 'Bodega · Falta de orden');
      expect(h.filas[0].detalle, contains('Área: Bodega'));
    });

    test('FRECUENCIA y REGISTRO EN APP con una línea por medida', () {
      final p = h.filas[0].partes;
      expect(p.map((x) => x.frecuencia), [
        Frecuencia.mensual,
        Frecuencia.semanal,
      ]);
      expect(p.first.destino, moduloRegistroActividad);
      expect(p.first.destinoDelExcel, isTrue);
      expect(p.last.destino, isNull);
      // La subtarea se carga con su propia frecuencia.
      expect(h.filas[0].paraParte(p.last).frecuencia, Frecuencia.semanal);
      // La fila entera (si no se separa): la más frecuente.
      expect(h.filas[0].frecuencia, Frecuencia.semanal);
    });

    test('sin FRECUENCIA queda Mensual y se avisa', () {
      expect(h.filas[1].partes.map((x) => x.frecuencia).toSet(), {
        Frecuencia.mensual,
      });
      expect(h.avisos.where((a) => a.contains('no tienen FRECUENCIA')), [
        isNotEmpty,
      ]);
    });

    test('FRECUENCIA con otra cantidad de líneas: avisa', () {
      final mal = leerHojaPgr(
        _hoja([
          ['Área', 'Medida de Control', 'FRECUENCIA'],
          ['A', 'Charla X\nInspección Y\nCharla Z', 'Semanal\nAnual'],
        ]),
      )!;
      expect(mal.avisos.where((a) => a.contains('2 líneas')), [isNotEmpty]);
      expect(mal.filas.single.partes.map((p) => p.frecuencia).toSet(), {
        Frecuencia.mensual,
      });
    });
  });

  group('formas de cargar', () {
    final h = leerHojaPgr(_iper)!;
    final opciones = opcionesDeCarga(h)!;
    OpcionCarga op(ModoCarga m) => opciones.firstWhere((o) => o.modo == m);

    test('cuenta lo que deja cada forma y recomienda una', () {
      expect(op(ModoCarga.porFila).actividades, 5);
      expect(op(ModoCarga.porFila).grupos, 2);
      expect(op(ModoCarga.porMedida).actividades, 4);
      expect(op(ModoCarga.porTipo).actividades, 4);
      expect(
        opciones.where((o) => o.recomendada).single.modo,
        ModoCarga.porMedida,
      );
      expect(op(ModoCarga.porFila).porQue, contains('Inspección orden y aseo'));
    });

    test('por medida: sin repetir, junta áreas, puestos y frecuencias', () {
      final c = cargarComo(h, ModoCarga.porMedida);
      expect(c.filas.length, 4);
      expect(c.filas.every((f) => f.partes.isEmpty), isTrue);
      final orden = c.filas.firstWhere(
        (f) => f.nombre == 'Inspección orden y aseo',
      );
      expect(orden.frecuencia, Frecuencia.semanal);
      expect(orden.expuestos, 'Todo el personal');
      expect(orden.detalle, contains('Área: Bodega'));
      expect(orden.detalle, contains('Falta de orden; Productos químicos'));
      expect(c.avisos.where((a) => a.contains('frecuencias distintas')), [
        isNotEmpty,
      ]);
      // Metas desde la frecuencia: 4 al mes en todo el período.
      final u = ubicarFila(orden, claveMes(2027, 1), 3);
      expect(u.metas.values.toList(), [4, 4, 4]);
    });

    test(
      'por tipo: un grupo por tipo; un tipo con una sola medida, suelta',
      () {
        final c = cargarComo(h, ModoCarga.porTipo);
        expect(
          c.filas.map((f) => f.partes.isEmpty ? f.nombre : f.nombreGrupo),
          ['Charlas', 'Inspección orden y aseo', 'Aplicar Protocolo RUV'],
        );
        final charlas = c.filas.first;
        expect(charlas.partes.length, 2);
        final sub = charlas.paraParte(charlas.partes.first);
        expect(sub.frecuencia, Frecuencia.mensual);
        expect(sub.detalle, contains('Área: Bodega'));
      },
    );

    test('por fila: la lectura tal cual', () {
      expect(identical(cargarComo(h, ModoCarga.porFila), h), isTrue);
    });

    test('por tipo conserva responsable y evidencia de cada medida', () {
      final conResp = leerHojaPgr(
        _hoja([
          ['Área', 'Medida de Control', 'RESPONSABLE', 'EVIDENCIA'],
          ['A', 'Charla X\nCharla Y', 'APR', 'Lista de asistencia'],
          ['B', 'Charla X', 'APR', 'Lista de asistencia'],
        ]),
      )!;
      final g = cargarComo(conResp, ModoCarga.porTipo).filas.single;
      final sub = g.paraParte(g.partes.first);
      expect(sub.responsable, 'APR');
      expect(sub.evidencia, 'Lista de asistencia');
    });

    test('FRECUENCIA de varias líneas con una sola acción: avisa', () {
      final h1 = leerHojaPgr(
        _hoja([
          ['Área', 'Medida de Control', 'FRECUENCIA'],
          ['A', 'Charla X', 'Semanal\nAnual'],
        ]),
      )!;
      expect(h1.avisos.where((a) => a.contains('2 líneas')), [isNotEmpty]);
      expect(h1.filas.single.frecuencia, Frecuencia.mensual);
    });

    test('con fechas no se ofrece (juntar filas mezclaría fechas)', () {
      final conFechas = leerHojaPgr(
        _hoja([
          ['ACTIVIDAD', 'FECHA PROGRAMADA'],
          ['Charla X', '01-03-2027'],
          ['Charla X', '01-06-2027'],
        ]),
      )!;
      expect(opcionesDeCarga(conFechas), isNull);
    });
  });

  final original = _buscar(
    (n) => n.startsWith('Matriz IPER') && n.endsWith('.xlsm'),
  );
  test(
    'IPER original de San Agustín, sin columnas nuevas: todo Mensual',
    () {
      final h = leerExcelPgr(original!.readAsBytesSync(), 'iper.xlsx').mejor!;
      expect(h.esIper, isTrue);
      expect(h.filas.length, 49);
      expect(h.omitidas, 0);
      final opciones = opcionesDeCarga(h)!;
      expect(
        opciones.firstWhere((o) => o.modo == ModoCarga.porFila).actividades,
        102,
      );
      expect(
        opciones.firstWhere((o) => o.modo == ModoCarga.porMedida).actividades,
        33,
      );
      final c = cargarComo(h, ModoCarga.porMedida);
      expect(c.filas.every((f) => f.frecuencia == Frecuencia.mensual), isTrue);
    },
    skip: original == null,
  );

  final conColumnas = _buscar((n) => n.endsWith('con columnas app.xlsx'));
  test(
    'IPER de San Agustín con REGISTRO EN APP y FRECUENCIA',
    () {
      final h = leerExcelPgr(
        conColumnas!.readAsBytesSync(),
        'iper.xlsx',
      ).mejor!;
      expect(h.filas.length, 49);
      expect(h.avisos.where((a) => a.contains('FRECUENCIA')), isEmpty);
      final opciones = opcionesDeCarga(h)!;
      expect(
        opciones.where((o) => o.recomendada).single.modo,
        ModoCarga.porTipo,
      );

      final c = cargarComo(h, ModoCarga.porMedida);
      expect(c.filas.length, 33);
      expect(c.avisos, isNot(contains(contains('distint'))));
      FilaPgr medida(String empieza) =>
          c.filas.firstWhere((f) => f.nombre.startsWith(empieza));
      expect(medida('Aplicar Protocolo MMC').frecuencia, Frecuencia.anual);
      expect(medida('Demarcar').frecuencia, Frecuencia.unica);
      expect(medida('Chequeo permanente').frecuencia, Frecuencia.diaria);
      expect(
        medida('Charla correcto desplazamiento').frecuencia,
        Frecuencia.mensual,
      );
      expect(
        medida('Charla correcto desplazamiento').destino,
        moduloRegistroActividad,
      );
      expect(
        medida('Inspección periódica vehículos').destino,
        'VISITA_ACTIVIDADES_VEHICULOS',
      );
      expect(c.filas.every((f) => f.destinoDelExcel), isTrue);
      expect(c.filas.every((f) => f.destinoDesconocido.isEmpty), isTrue);
      expect(medida('Inspección orden y aseo').detalle, startsWith('Áreas ('));

      for (final m in ModoCarga.values) {
        final hm = cargarComo(h, m);
        final avisos = validarCarga(
          hm,
          DateTime(2026, 9, 1),
          DateTime(2027, 10, 31),
        );
        expect(avisos.where((a) => a.contains('no se reconoce')), isEmpty);
        expect(avisos.where((a) => a.contains('no es un registro')), isEmpty);
      }
    },
    skip: conColumnas == null,
  );
}
