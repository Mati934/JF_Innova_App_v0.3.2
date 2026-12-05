/// Extrae los ids distintos y no nulos de una columna de filas crudas
/// (ej: filas de la tabla tickets), listos para usarlos en un `inFilter`.
Set<String> extractDistinctIds(
  List<Map<String, dynamic>> rows,
  String columna,
) {
  return rows
      .map((r) => r[columna])
      .where((v) => v != null)
      .map((v) => v.toString())
      .toSet();
}

/// Filtra un catalogo completo ({id, nombre}) dejando solo las filas cuyo id
/// aparece en [usedIds]. Se usa para que los selectores de filtro de Tickets
/// (area, centro, embarcacion, contratista) muestren solo opciones que
/// realmente tienen al menos un ticket vigente.
List<Map<String, dynamic>> filterCatalogByUsedIds(
  List<Map<String, dynamic>> catalogo,
  Set<String> usedIds,
) {
  return catalogo
      .where((row) => usedIds.contains(row['id']?.toString()))
      .toList();
}

/// Tamaño de lote para los `inFilter` de Tickets. Con ~520 UUID la URL pasa
/// el límite de Supabase y responde `400 Bad Request` (diciembre 2026, con
/// 549 tickets activos).
const int kTamanoLoteIds = 100;

/// Parte [ids] en lotes de [n] para no pasar el largo de URL de PostgREST en
/// los `inFilter`.
Iterable<List<String>> lotesDeIds(
  List<String> ids, [
  int n = kTamanoLoteIds,
]) sync* {
  for (var i = 0; i < ids.length; i += n) {
    yield ids.sublist(i, i + n > ids.length ? ids.length : i + n);
  }
}

/// Ejecuta [consulta] por cada lote de ids distintos y junta las filas.
/// Usar en todo `inFilter` cuya lista crece con los datos (ej: ids de tickets).
Future<List<Map<String, dynamic>>> consultarEnLotes(
  List<String> ids,
  Future<List<dynamic>> Function(List<String> lote) consulta,
) async {
  final filas = <Map<String, dynamic>>[];
  for (final lote in lotesDeIds(ids.toSet().toList())) {
    for (final r in await consulta(lote)) {
      filas.add((r as Map).cast<String, dynamic>());
    }
  }
  return filas;
}
