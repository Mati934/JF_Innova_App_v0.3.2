import 'package:supabase_flutter/supabase_flutter.dart';

/// Lecturas y escrituras directas en Supabase de centros, contratistas y embarcaciones desde Administración.
/// Con timeout corto: si no responde, el controller guarda sin conexión y lo sube el sync.
class MaestrosRemotos {
  static const _timeout = Duration(seconds: 12);

  static const columnas = {
    'centros': 'id, nombre, area_id',
    'contratistas': 'id, nombre, rut',
    'embarcaciones': 'id, nombre, contratista_id, matricula',
  };

  SupabaseClient get _sb => Supabase.instance.client;

  static const _pagina = 1000;

  /// Tabla completa, por páginas (PostgREST corta en 1000 filas por defecto).
  Future<List<Map<String, dynamic>>> descargar(String tabla) async {
    final todas = <Map<String, dynamic>>[];
    for (var desde = 0; ; desde += _pagina) {
      final filas = await _sb
          .from(tabla)
          .select(columnas[tabla]!)
          .order('id')
          .range(desde, desde + _pagina - 1)
          .timeout(_timeout);
      todas.addAll(filas);
      if (filas.length < _pagina) return todas;
    }
  }

  Future<bool> existe(String tabla, String id) async =>
      await _sb
          .from(tabla)
          .select('id')
          .eq('id', id)
          .maybeSingle()
          .timeout(_timeout) !=
      null;

  Future<void> insertar(String tabla, Map<String, dynamic> fila) =>
      _sb.from(tabla).insert(fila).timeout(_timeout);

  /// Devuelve false si no actualizó ninguna fila: el registro no existe en Supabase (se creó sin conexión y aún no
  /// se subía) o las políticas no dejan editarlo (ver [existe]).
  Future<bool> actualizar(
    String tabla,
    String id,
    Map<String, dynamic> cambios,
  ) async {
    final filas = await _sb
        .from(tabla)
        .update(cambios)
        .eq('id', id)
        .select('id')
        .timeout(_timeout);
    return filas.isNotEmpty;
  }

  Future<void> eliminar(String tabla, String id) =>
      _sb.from(tabla).delete().eq('id', id).timeout(_timeout);
}
