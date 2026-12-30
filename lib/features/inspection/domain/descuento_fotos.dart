/// Descuento del % de cumplimiento por las fotos con observación (buceo y
/// embarcación), 2026-12-15. Reglas y datos que las respaldan:
/// docs/decisiones/fotos-observacion-cumplimiento.md
///
/// - Cada foto resta puntos fijos según la criticidad que elige el auditor:
///   Tolerable 0,5 · Moderado 1 · Importante 1,5 · Intolerable 2.
/// - Entre todas restan como máximo [tope] puntos.
/// - Si el % de las preguntas era ≥ 80, las fotos no lo bajan de 80: así no
///   cambian el resultado de las pautas (que usa < 80) ni el estado de faena.
library;

class DescuentoFotos {
  static const double tope = 10;
  static const double piso = 80;

  static const criticidades = [
    'Tolerable',
    'Moderado',
    'Importante',
    'Intolerable',
  ];

  static const Map<String, double> puntos = {
    'tolerable': 0.5,
    'moderado': 1,
    'importante': 1.5,
    'intolerable': 2,
  };

  /// Puntos que restan las fotos (sin criticidad = 0, como las anteriores
  /// a esta regla).
  static double puntosDe(Iterable<String?> criticidadesFotos) {
    var total = 0.0;
    for (final c in criticidadesFotos) {
      total += puntos[(c ?? '').trim().toLowerCase()] ?? 0;
    }
    return total > tope ? tope : total;
  }

  /// % final (0–100) a partir del % de las preguntas. Null si no hay preguntas
  /// que apliquen.
  static double? aplicar(
    double? pctPreguntas,
    Iterable<String?> criticidadesFotos,
  ) {
    if (pctPreguntas == null) return null;
    final r = pctPreguntas - puntosDe(criticidadesFotos);
    if (pctPreguntas >= piso && r < piso) return piso;
    return r < 0 ? 0 : r;
  }
}
