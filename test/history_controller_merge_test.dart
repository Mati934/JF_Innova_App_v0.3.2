import 'package:flutter_test/flutter_test.dart';
import 'package:jf_innova_app/features/history/controllers/history_controller.dart';

void main() {
  group('HistoryController.filter matching', () {
    test('aplica filtros de area, contratista y tipo', () {
      final row = {
        'modulo': 'Inspección',
        'tipo_registro': 'INSPECCION_BUCEO',
        'area_id': 'area-1',
        'contratista_id': 'ct-2',
      };

      final filters = {
        'area_id': 'area-1',
        'contratista_id': 'ct-2',
        'tipo': 'Inspección de buceo',
      };

      expect(HistoryController.matchesHistoryFilters(row, filters), isTrue);
      expect(
        HistoryController.matchesHistoryFilters({
          ...row,
          'area_id': 'area-9',
        }, filters),
        isFalse,
      );
    });
  });

  group('HistoryController tipo y datos deducidos', () {
    test('tipoLabel separa inspecciones y usa el módulo para el resto', () {
      expect(
        HistoryController.tipoLabel({
          'modulo': 'Inspección',
          'tipo_registro': 'ACTIVIDAD_FORMATIVA',
        }),
        'Registro de actividad',
      );
      expect(
        HistoryController.tipoLabel({'modulo': 'AST', 'tipo_registro': 'AST'}),
        'AST',
      );
      expect(
        HistoryController.matchesHistoryFilters(
          {'modulo': 'Hidroser', 'tipo_registro': 'GRUA_HORQUILLA_PFA'},
          {'tipo': 'AST'},
        ),
        isFalse,
      );
    });

    test('embarcación se separa por pauta y filtra por tipo de informe', () {
      expect(
        HistoryController.tipoLabel({
          'tipo_registro': 'INSPECCION_EMBARCACION',
          'formato_informe': null,
        }),
        'Embarcación · Original',
      );
      expect(
        HistoryController.tipoLabel({
          'tipo_registro': 'INSPECCION_EMBARCACION',
          'formato_informe': 'SEGURIDAD',
        }),
        'Embarcación · Seguridad',
      );
      const preZarpeNube = {
        'tipo_registro': 'INSPECCION_EMBARCACION',
        'es_pre_zarpe': true,
        'numero_seguimiento': 0,
      };
      const preZarpeLocal = {
        'tipo_registro': 'INSPECCION_BUCEO',
        'es_pre_zarpe': 1,
        'numero_seguimiento': 0,
      };
      const consecutiva = {
        'tipo_registro': 'INSPECCION_BUCEO',
        'es_pre_zarpe': false,
        'numero_seguimiento': 1,
      };
      const viejaSinSeguimiento = {
        'tipo_registro': 'INSPECCION_BUCEO',
        'numero_seguimiento': null,
      };
      const filtro = {'tipo_informe': 'PRE_ZARPE'};
      expect(
        HistoryController.matchesHistoryFilters(preZarpeNube, filtro),
        isTrue,
      );
      expect(
        HistoryController.matchesHistoryFilters(preZarpeLocal, filtro),
        isTrue,
      );
      expect(
        HistoryController.matchesHistoryFilters(consecutiva, filtro),
        isFalse,
      );
      expect(
        HistoryController.matchesHistoryFilters(consecutiva, {
          'tipo_informe': 'CONSECUTIVA',
        }),
        isTrue,
      );
      expect(
        HistoryController.matchesHistoryFilters(viejaSinSeguimiento, {
          'tipo_informe': 'INICIAL',
        }),
        isTrue,
      );
      // Otros módulos no tienen tipo de informe.
      expect(
        HistoryController.matchesHistoryFilters(
          {'modulo': 'AST', 'tipo_registro': 'AST'},
          {'tipo_informe': 'INICIAL'},
        ),
        isFalse,
      );
    });

    test('deduce área del centro y contratista de la embarcación', () {
      final row = HistoryController.enrichRow(
        {'centro_id': 'c1', 'embarcacion_id': 'e1'},
        areaPorCentro: {'c1': 'a1'},
        contratistaPorEmbarcacion: {'e1': 'ct1'},
      );
      expect(row['area_id'], 'a1');
      expect(row['contratista_id'], 'ct1');

      final propio = HistoryController.enrichRow(
        {'embarcacion_id': 'e1', 'contratista_id': 'ct9'},
        areaPorCentro: const {},
        contratistaPorEmbarcacion: {'e1': 'ct1'},
      );
      expect(propio['contratista_id'], 'ct9');
    });
  });

  group('HistoryController.mergeCloudAndLocalRecords', () {
    test('prioriza registro de nube cuando ID se repite', () {
      final cloud = [
        {
          'id': 'a1',
          'fecha_realizacion': '2026-08-03T10:00:00.000Z',
          'numero_reporte': '1234',
          'pdf_url': 'https://cloud/a1.pdf',
        },
      ];

      final local = [
        {
          'id': 'a1',
          'fecha_realizacion': '2026-08-03T09:00:00.000Z',
          'numero_reporte': 'LOCAL-1234',
          'pdf_url': null,
        },
      ];

      final merged = HistoryController.mergeCloudAndLocalRecords(cloud, local);

      expect(merged.length, 1);
      expect(merged.first['id'], 'a1');
      expect(merged.first['numero_reporte'], '1234');
      expect(merged.first['pdf_url'], 'https://cloud/a1.pdf');
    });

    test('incluye registros locales faltantes en nube', () {
      final cloud = [
        {'id': 'a1', 'fecha_realizacion': '2026-08-03T10:00:00.000Z'},
      ];

      final local = [
        {
          'id': 'a2',
          'fecha_realizacion': '2026-08-03T11:00:00.000Z',
          'numero_reporte': 'PEND-2',
        },
      ];

      final merged = HistoryController.mergeCloudAndLocalRecords(cloud, local);

      expect(merged.length, 2);
      expect(merged.map((r) => r['id']).toSet(), {'a1', 'a2'});
    });

    test('ordena por fecha descendente', () {
      final cloud = [
        {'id': 'a1', 'fecha_realizacion': '2026-08-03T08:00:00.000Z'},
      ];

      final local = [
        {'id': 'a2', 'fecha_realizacion': '2026-08-03T12:00:00.000Z'},
      ];

      final merged = HistoryController.mergeCloudAndLocalRecords(cloud, local);

      expect(merged.first['id'], 'a2');
      expect(merged.last['id'], 'a1');
    });
  });
}
