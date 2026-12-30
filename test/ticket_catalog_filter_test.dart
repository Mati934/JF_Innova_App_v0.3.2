import 'package:flutter_test/flutter_test.dart';
import 'package:jf_innova_app/features/tickets/domain/ticket_catalog_filter.dart';

void main() {
  group('extractDistinctIds', () {
    test('ignores null values and removes duplicates', () {
      final rows = [
        {'area_id': 'a1'},
        {'area_id': 'a2'},
        {'area_id': 'a1'},
        {'area_id': null},
      ];

      final ids = extractDistinctIds(rows, 'area_id');

      expect(ids, {'a1', 'a2'});
    });

    test('returns empty set when there are no rows', () {
      expect(extractDistinctIds(const [], 'area_id'), isEmpty);
    });
  });

  group('filterCatalogByUsedIds', () {
    test('keeps only catalog rows referenced by at least one ticket', () {
      final catalogo = [
        {'id': 'c1', 'nombre': 'Centro Uno'},
        {'id': 'c2', 'nombre': 'Centro Dos'},
        {'id': 'c3', 'nombre': 'Centro Tres (sin tickets)'},
      ];

      final resultado = filterCatalogByUsedIds(catalogo, {'c1', 'c2'});

      expect(resultado.map((r) => r['id']), ['c1', 'c2']);
    });

    test('returns an empty list when nothing is used', () {
      final catalogo = [
        {'id': 'c1', 'nombre': 'Centro Uno'},
      ];

      expect(filterCatalogByUsedIds(catalogo, {}), isEmpty);
    });
  });

  group('consultarEnLotes', () {
    test('con 549 tickets ningún inFilter supera el tamaño de lote', () async {
      // Diciembre 2026: 549 ids en un solo inFilter -> 400 Bad Request.
      final ids = [for (var i = 0; i < 549; i++) 'id-$i', 'id-0'];
      final lotes = <List<String>>[];

      final filas = await consultarEnLotes(ids, (lote) async {
        lotes.add(lote);
        return [
          for (final id in lote) {'ticket_id': id},
        ];
      });

      expect(lotes.every((l) => l.length <= kTamanoLoteIds), isTrue);
      expect(lotes.length, 6);
      expect(filas.length, 549); // sin duplicados y sin perder filas
      expect(filas.map((f) => f['ticket_id']).toSet().length, 549);
    });

    test('lista vacía no consulta', () async {
      var llamadas = 0;
      final filas = await consultarEnLotes([], (lote) async {
        llamadas++;
        return [];
      });
      expect(filas, isEmpty);
      expect(llamadas, 0);
    });
  });
}
