/// Resultado de las pautas de embarcación con criticidad fija (Seguridad,
/// Habitabilidad), 2026-12-08. Reglas y ejemplos:
/// docs/planificacion/02_en_progreso/embarcaciones/PESOS_Y_RESULTADO.md
///
/// - % = peso de las que cumplen ÷ peso de las que aplican (C + NC) × 100.
///   El peso viene de la pregunta (`formulario_items.peso`: Tolerable 1,
///   Moderado 2, Importante 3, Intolerable 4). Las No aplica no cuentan.
/// - No cumple: algún NC Intolerable, o % < 80.
/// - Cumple con observaciones: algún NC Moderado o Importante (y % ≥ 80).
/// - Cumple conforme: sin NC o solo NC Tolerables.
library;

enum ResultadoPauta {
  conforme('CUMPLE CONFORME'),
  conObservaciones('CUMPLE CON OBSERVACIONES'),
  noCumple('NO CUMPLE');

  const ResultadoPauta(this.etiqueta);

  /// Texto guardado en `actividades.estado_faena` y mostrado en el PDF.
  final String etiqueta;
}

class CalculoPauta {
  static const double umbral = 80;

  final ResultadoPauta resultado;

  /// Null si ninguna pregunta aplica (todas N/A o sin responder).
  final double? porcentaje;
  final int noCumple;
  final int noCumpleIntolerables;

  const CalculoPauta._(
    this.resultado,
    this.porcentaje,
    this.noCumple,
    this.noCumpleIntolerables,
  );

  bool get hayAplicables => porcentaje != null;

  /// [respuesta]: `C`, `NC`, `N/A` o null (sin responder = No aplica).
  static CalculoPauta calcular(
    Iterable<({String respuesta, String criticidad, double peso})> items,
  ) {
    var pesoCumple = 0.0;
    var pesoAplica = 0.0;
    var nc = 0;
    var intolerables = 0;
    var observaciones = false;
    for (final i in items) {
      if (i.respuesta == 'C') {
        pesoCumple += i.peso;
        pesoAplica += i.peso;
      } else if (i.respuesta == 'NC') {
        pesoAplica += i.peso;
        nc++;
        final c = i.criticidad.toLowerCase();
        if (c == 'intolerable') {
          intolerables++;
        } else if (c != 'tolerable') {
          observaciones = true; // Moderado, Importante u otra no tolerable
        }
      }
    }
    final pct = pesoAplica == 0 ? null : pesoCumple / pesoAplica * 100;
    final ResultadoPauta r;
    if (intolerables > 0 || (pct != null && pct < umbral)) {
      r = ResultadoPauta.noCumple;
    } else if (observaciones) {
      r = ResultadoPauta.conObservaciones;
    } else {
      r = ResultadoPauta.conforme;
    }
    return CalculoPauta._(r, pct, nc, intolerables);
  }
}
