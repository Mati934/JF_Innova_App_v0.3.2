import 'package:flutter_test/flutter_test.dart';
import 'package:jf_innova_app/features/inspection/domain/descuento_fotos.dart';
import 'package:jf_innova_app/features/inspection/domain/models/pdf/inspection_report_data.dart';

void main() {
  group('DescuentoFotos', () {
    test('cada criticidad resta sus puntos', () {
      expect(DescuentoFotos.aplicar(100, ['Tolerable']), 99.5);
      expect(DescuentoFotos.aplicar(100, ['Moderado']), 99);
      expect(DescuentoFotos.aplicar(100, ['Importante']), 98.5);
      expect(DescuentoFotos.aplicar(100, ['Intolerable']), 98);
      expect(DescuentoFotos.aplicar(100, ['moderado', 'IMPORTANTE']), 97.5);
    });

    test('sin fotos o sin criticidad no descuenta', () {
      expect(DescuentoFotos.aplicar(95, []), 95);
      expect(DescuentoFotos.aplicar(95, [null, '', 'otra']), 95);
    });

    test('tope de 10 puntos', () {
      expect(DescuentoFotos.aplicar(100, List.filled(18, 'Intolerable')), 90);
    });

    test('no baja de 80 si las preguntas daban 80 o más', () {
      expect(DescuentoFotos.aplicar(85, List.filled(8, 'Moderado')), 80);
      expect(DescuentoFotos.aplicar(80, ['Intolerable']), 80);
    });

    test('bajo 80 sigue descontando (el resultado ya era No cumple)', () {
      expect(DescuentoFotos.aplicar(75, ['Intolerable']), 73);
      expect(DescuentoFotos.aplicar(5, List.filled(10, 'Intolerable')), 0);
    });

    test('sin preguntas que apliquen queda null', () {
      expect(DescuentoFotos.aplicar(null, ['Intolerable']), isNull);
    });
  });

  test('InspectionReportData.porcentajeCumplimiento usa pesos y fotos', () {
    InspectionReportData datos(
      double c,
      double nc,
      List<Map<String, String>> fotos,
    ) => InspectionReportData(
      appVersion: '0',
      verificacionesBuceo: const {},
      empresaContratista: '',
      cliente: '',
      logoUrl: '',
      numeroReporte: '1',
      fecha: '',
      centro: '',
      area: '',
      embarcacion: '',
      matricula: '',
      safetyPhotosPaths: const {},
      safetyObservations: const {},
      profesional: '',
      tipoFaena: 'INSPECCIÓN DE BUCEO',
      supervisor: '',
      horaInicio: '',
      horaTermino: '',
      estadoGlobal: 'HABILITADA',
      esAprobado: true,
      equipo: const [],
      items: const [],
      checklistPhotos: const [],
      mandatoryPhotos: const [],
      fotosGeneralesPaths: const [],
      fotosExtraObservaciones: fotos,
      totalCumple: 0,
      totalNoCumple: 0,
      totalNoAplica: 0,
      totalIntolerables: 0,
      sumPesoCumple: c,
      sumPesoNoCumple: nc,
      observacionPrevencionista: '',
    );

    expect(datos(0, 0, const []).porcentajeCumplimiento, isNull);
    expect(datos(30, 2, const []).porcentajeCumplimiento, 93.75);
    expect(
      datos(30, 2, [
        {'path': 'x', 'observacion': 'a', 'criticidad': 'Moderado'},
        {'path': 'y', 'observacion': 'b', 'criticidad': ''},
      ]).porcentajeCumplimiento,
      92.75,
    );
  });
}
