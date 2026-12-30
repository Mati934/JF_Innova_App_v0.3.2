import 'dart:convert';

import '../../../core/utils/nombres_parecidos.dart';
import '../../../core/utils/rut_utils.dart';

typedef PersonaSugerida = ({String rut, String nombre});

/// Lo ya escrito en fichas anteriores de la empresa, para no volver a
/// escribirlo. En cada lista, lo que está primero manda.
class SugerenciasLavado {
  final List<String> centros;
  final List<PersonaSugerida> personas;
  final List<({String centro, String nombre})> firmantes;
  final List<Map<String, dynamic>>
  codigos; // centro, jaula, tipo, parte, codigo

  const SugerenciasLavado({
    this.centros = const [],
    this.personas = const [],
    this.firmantes = const [],
    this.codigos = const [],
  });

  /// Respuesta de `lavado_redes_sugerencias` (o su copia local en texto).
  factory SugerenciasLavado.fromJson(Object? json) {
    final m = json is String ? jsonDecode(json) : json;
    if (m is! Map) return const SugerenciasLavado();
    List<Map<String, dynamic>> filas(String k) => [
      for (final e in (m[k] as List? ?? const []))
        Map<String, dynamic>.from(e as Map),
    ];
    return SugerenciasLavado(
      centros: [for (final c in (m['centros'] as List? ?? const [])) '$c'],
      personas: [
        for (final p in filas('personas'))
          (rut: '${p['rut']}', nombre: '${p['nombre']}'),
      ],
      firmantes: [
        for (final f in filas('firmantes'))
          (centro: '${f['centro']}', nombre: '${f['nombre']}'),
      ],
      codigos: filas('codigos'),
    );
  }

  /// Une dos listas sin repetir; ante un choque gana esta.
  SugerenciasLavado unir(SugerenciasLavado otra) {
    List<T> sinRepetir<T>(Iterable<T> xs, String Function(T) clave) {
      final vistos = <String>{};
      return [
        for (final x in xs)
          if (vistos.add(clave(x))) x,
      ];
    }

    return SugerenciasLavado(
      centros: sinRepetir([...centros, ...otra.centros], claveComparable),
      personas: sinRepetir([
        ...personas,
        ...otra.personas,
      ], (p) => RutUtils.normalize(p.rut)),
      firmantes: sinRepetir([
        ...firmantes,
        ...otra.firmantes,
      ], (f) => '${claveComparable(f.centro)}|${claveComparable(f.nombre)}'),
      codigos: sinRepetir([
        ...codigos,
        ...otra.codigos,
      ], (c) => _claveCodigo(c['centro'], c['jaula'], c['tipo'], c['parte'])),
    );
  }

  static String _claveCodigo(
    Object? centro,
    Object? jaula,
    Object? tipo,
    Object? parte,
  ) =>
      '${claveComparable('${centro ?? ''}')}|${claveComparable('${jaula ?? ''}')}|$tipo|${parte ?? ''}';

  /// Último código usado en esa jaula para ese tipo de red.
  String? codigoDe({
    required String centro,
    required String jaula,
    required String tipo,
    String? parte,
  }) {
    if (centro.trim().isEmpty || jaula.trim().isEmpty) return null;
    final clave = _claveCodigo(centro, jaula, tipo, parte);
    for (final c in codigos) {
      if (_claveCodigo(c['centro'], c['jaula'], c['tipo'], c['parte']) ==
          clave) {
        return c['codigo']?.toString();
      }
    }
    return null;
  }

  /// Quienes han firmado por ese centro.
  List<String> firmantesDe(String centro) {
    final c = claveComparable(centro);
    return [
      for (final f in firmantes)
        if (claveComparable(f.centro) == c) f.nombre,
    ];
  }

  String? nombrePorRut(String rut) {
    final n = RutUtils.normalize(rut);
    for (final p in personas) {
      if (RutUtils.normalize(p.rut) == n) return p.nombre;
    }
    return null;
  }
}
