import 'package:flutter_test/flutter_test.dart';
import 'package:jf_innova_app/features/inspection/domain/formato_inspeccion.dart';
import 'package:jf_innova_app/features/inspection/domain/models/pdf/inspection_report_data.dart';
import 'package:jf_innova_app/features/inspection/domain/resultado_pauta.dart';
import 'package:jf_innova_app/features/inspection/domain/tipos_inspeccion.dart';

/// Pautas de embarcación (2026-12-08). Los casos son los de
/// docs/planificacion/02_en_progreso/embarcaciones/PESOS_Y_RESULTADO.md.
typedef _Item = ({String respuesta, String criticidad, double peso});

const _peso = {
  'Tolerable': 1.0,
  'Moderado': 2.0,
  'Importante': 3.0,
  'Intolerable': 4.0,
};

/// Pauta con la cantidad de preguntas por criticidad de la hoja real.
List<String> _pauta({
  int tolerable = 0,
  int moderado = 0,
  int importante = 0,
  int intolerable = 0,
}) => [
  for (var i = 0; i < tolerable; i++) 'Tolerable',
  for (var i = 0; i < moderado; i++) 'Moderado',
  for (var i = 0; i < importante; i++) 'Importante',
  for (var i = 0; i < intolerable; i++) 'Intolerable',
];

final _seguridad = _pauta(
  tolerable: 1,
  moderado: 9,
  importante: 21,
  intolerable: 3,
);
final _habitabilidad = _pauta(tolerable: 4, moderado: 15, importante: 5);

/// Responde todo Cumple salvo [nc] (criticidad → cuántas No cumple) y
/// [na] (criticidad → cuántas No aplica).
CalculoPauta _calc(
  List<String> pauta, {
  Map<String, int> nc = const {},
  Map<String, int> na = const {},
}) {
  final quedanNc = Map.of(nc);
  final quedanNa = Map.of(na);
  final items = <_Item>[];
  for (final c in pauta) {
    var r = 'C';
    if ((quedanNc[c] ?? 0) > 0) {
      quedanNc[c] = quedanNc[c]! - 1;
      r = 'NC';
    } else if ((quedanNa[c] ?? 0) > 0) {
      quedanNa[c] = quedanNa[c]! - 1;
      r = 'N/A';
    }
    items.add((respuesta: r, criticidad: c, peso: _peso[c]!));
  }
  return CalculoPauta.calcular(items);
}

void main() {
  group('Pesos totales de las pautas reales', () {
    test('Seguridad 34 preguntas, peso 94; Habitabilidad 24, peso 49', () {
      expect(_seguridad.length, 34);
      expect(_seguridad.fold<double>(0, (s, c) => s + _peso[c]!), 94);
      expect(_habitabilidad.length, 24);
      expect(_habitabilidad.fold<double>(0, (s, c) => s + _peso[c]!), 49);
    });
  });

  group('Seguridad (casos del documento)', () {
    test('1. sin No cumple → conforme 100 %', () {
      final r = _calc(_seguridad);
      expect(r.resultado, ResultadoPauta.conforme);
      expect(r.porcentaje, 100);
    });
    test('2. 1 Tolerable → conforme', () {
      final r = _calc(_seguridad, nc: {'Tolerable': 1});
      expect(r.resultado, ResultadoPauta.conforme);
      expect(r.porcentaje, closeTo(98.9, 0.05));
    });
    test('3. 3 Moderados → con observaciones', () {
      final r = _calc(_seguridad, nc: {'Moderado': 3});
      expect(r.resultado, ResultadoPauta.conObservaciones);
      expect(r.porcentaje, closeTo(93.6, 0.05));
    });
    test('5. 6 Importantes → con observaciones (80,9 %)', () {
      final r = _calc(_seguridad, nc: {'Importante': 6});
      expect(r.resultado, ResultadoPauta.conObservaciones);
      expect(r.porcentaje, closeTo(80.9, 0.05));
    });
    test('6. 7 Importantes → no cumple (77,7 %)', () {
      final r = _calc(_seguridad, nc: {'Importante': 7});
      expect(r.resultado, ResultadoPauta.noCumple);
      expect(r.porcentaje, closeTo(77.7, 0.05));
    });
    test('7. 4 Importantes + 4 Moderados → no cumple', () {
      final r = _calc(_seguridad, nc: {'Importante': 4, 'Moderado': 4});
      expect(r.resultado, ResultadoPauta.noCumple);
      expect(r.porcentaje, closeTo(78.7, 0.05));
    });
    test('8. 1 Intolerable → no cumple aunque el % sea alto', () {
      final r = _calc(_seguridad, nc: {'Intolerable': 1});
      expect(r.resultado, ResultadoPauta.noCumple);
      expect(r.porcentaje, closeTo(95.7, 0.05));
      expect(r.noCumpleIntolerables, 1);
    });
    test(
      'Con N/A el margen baja: sin brazo hidráulico, 6 Importantes → no cumple',
      () {
        final r = _calc(
          _seguridad,
          nc: {'Importante': 6},
          na: {'Importante': 2, 'Moderado': 1},
        );
        expect(r.porcentaje, closeTo(79.1, 0.05));
        expect(r.resultado, ResultadoPauta.noCumple);
      },
    );
  });

  group('Habitabilidad (casos del documento)', () {
    test('1. 4 Tolerables → conforme', () {
      final r = _calc(_habitabilidad, nc: {'Tolerable': 4});
      expect(r.resultado, ResultadoPauta.conforme);
      expect(r.porcentaje, closeTo(91.8, 0.05));
    });
    test('3. 4 Moderados + 1 Tolerable → con observaciones', () {
      final r = _calc(_habitabilidad, nc: {'Moderado': 4, 'Tolerable': 1});
      expect(r.resultado, ResultadoPauta.conObservaciones);
      expect(r.porcentaje, closeTo(81.6, 0.05));
    });
    test('4. 5 Moderados → no cumple', () {
      final r = _calc(_habitabilidad, nc: {'Moderado': 5});
      expect(r.resultado, ResultadoPauta.noCumple);
      expect(r.porcentaje, closeTo(79.6, 0.05));
    });
    test('5. 3 Importantes → con observaciones', () {
      final r = _calc(_habitabilidad, nc: {'Importante': 3});
      expect(r.resultado, ResultadoPauta.conObservaciones);
    });
  });

  group('Bordes', () {
    test('Todo N/A o sin responder → sin aplicables', () {
      final r = CalculoPauta.calcular([
        (respuesta: 'N/A', criticidad: 'Moderado', peso: 2),
        (respuesta: 'N/A', criticidad: 'Intolerable', peso: 4),
      ]);
      expect(r.hayAplicables, isFalse);
      expect(r.porcentaje, isNull);
      expect(r.resultado, ResultadoPauta.conforme);
    });
    test('Las etiquetas se guardan en estado_faena', () {
      expect(ResultadoPauta.conforme.etiqueta, 'CUMPLE CONFORME');
      expect(
        ResultadoPauta.conObservaciones.etiqueta,
        'CUMPLE CON OBSERVACIONES',
      );
      expect(ResultadoPauta.noCumple.etiqueta, 'NO CUMPLE');
    });
  });

  group('Formatos y nombres', () {
    test('Banco de preguntas de cada pauta', () {
      expect(
        FormatoInspeccion.bancoPreguntas('INSPECCION_EMBARCACION', 'SEGURIDAD'),
        'INSPECCION_EMBARCACION_SEGURIDAD',
      );
      expect(
        FormatoInspeccion.bancoPreguntas(
          'INSPECCION_EMBARCACION',
          'HABITABILIDAD',
        ),
        'INSPECCION_EMBARCACION_HABITABILIDAD',
      );
      expect(
        FormatoInspeccion.bancoPreguntas('INSPECCION_EMBARCACION', 'ESTANDAR'),
        'INSPECCION_EMBARCACION',
      );
      expect(FormatoInspeccion.esPautaPonderada('SEAROV'), isFalse);
      expect(FormatoInspeccion.esPautaPonderada('SEGURIDAD'), isTrue);
    });

    test('Opciones del tipo de inspección', () {
      expect(TipoInspeccion.opciones.map((o) => o.etiqueta), [
        'Inspección de buceo',
        'Embarcación · Original',
        'Embarcación · Seguridad',
        'Embarcación · Habitabilidad',
      ]);
      expect(
        TipoInspeccion.opcion('INSPECCION_EMBARCACION|SEGURIDAD')?.formato,
        'SEGURIDAD',
      );
      expect(
        TipoInspeccion.etiqueta('INSPECCION_EMBARCACION', 'HABITABILIDAD'),
        'Embarcación · Habitabilidad',
      );
      expect(
        TipoInspeccion.etiqueta('INSPECCION_BUCEO'),
        'Inspección de buceo',
      );
    });

    test('Título del PDF: el diseño sigue detectando embarcación', () {
      final t = InspectionReportData.tipoFaenaDe(
        'INSPECCION_EMBARCACION',
        'SEGURIDAD',
      );
      expect(t, 'INSPECCIÓN DE EMBARCACIÓN · SEGURIDAD');
      expect(t.contains('EMBARCACIÓN'), isTrue);
      expect(
        InspectionReportData.tipoFaenaDe('INSPECCION_BUCEO', 'ESTANDAR'),
        'INSPECCIÓN DE BUCEO',
      );
    });
  });
}
