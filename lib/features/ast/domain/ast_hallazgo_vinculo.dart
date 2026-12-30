/// Vínculo entre hallazgos AST: un mismo hallazgo real que se repite en varios
/// AST (otros días) debe quedar en UN solo ticket, como los no cumple de las
/// inspecciones. Como el hallazgo AST es texto libre, el vínculo lo marca el
/// auditor ("Repetir hallazgo pendiente"), la app se lo sugiere si escribe algo
/// muy parecido y, si igual se le olvida, el sync lo vincula solo cuando el
/// título es casi idéntico. Plan: docs/planificacion/02_en_progreso/PLAN_TICKETS_POR_HALLAZGO_AST.md
library;

/// Valores de `ast_hallazgos.vinculo_tipo` (mismo valor en el check de
/// Supabase y en el glosario).
abstract final class AstVinculoTipo {
  /// Eligió el hallazgo en "Repetir hallazgo pendiente" o "Vincular".
  static const manual = 'MANUAL';

  /// Aceptó la sugerencia por texto parecido.
  static const sugerencia = 'SUGERENCIA';

  /// Lo vinculó el sync por título casi idéntico (se le olvidó vincular).
  static const automatico = 'AUTOMATICO';

  /// Dijo "No es el mismo": no se sugiere ni se vincula solo.
  static const descartado = 'DESCARTADO';
}

/// Un hallazgo AST pendiente (con ticket abierto o de un AST propio aún sin
/// ticket) que se puede elegir como "el mismo" al registrar un AST.
class AstHallazgoAbierto {
  /// `ast_hallazgos.id` al que se vincula (el primero del ticket).
  final String hallazgoId;
  final String? ticketId;
  final String? codigoTicket;
  final String? contratistaId;
  final String? embarcacionId;
  final String titulo;
  final String detalle;

  /// Título de la última ocurrencia (puede estar escrito distinto).
  final String? tituloUltimo;
  final String? fotoUrl;
  final String? correlativo;
  final DateTime? fecha;
  final int ocurrencias;

  /// Viene de un AST de este teléfono que aún no tiene ticket.
  final bool local;

  const AstHallazgoAbierto({
    required this.hallazgoId,
    this.ticketId,
    this.codigoTicket,
    this.contratistaId,
    this.embarcacionId,
    required this.titulo,
    this.detalle = '',
    this.tituloUltimo,
    this.fotoUrl,
    this.correlativo,
    this.fecha,
    this.ocurrencias = 1,
    this.local = false,
  });

  /// Título para mostrar (si no tiene, el detalle).
  String get tituloVisible {
    final t = titulo.trim();
    if (t.isNotEmpty) return t;
    final d = detalle.trim();
    return d.isEmpty ? 'Hallazgo sin título' : d;
  }

  /// "AST-2026-0655 · 29 oct" para identificarlo (también offline).
  String get referencia {
    final partes = <String>[
      if (correlativo != null && correlativo!.isNotEmpty) correlativo!,
      if (fecha != null) AstVinculo.fechaCorta(fecha!),
    ];
    return partes.isEmpty ? 'AST sin número aún' : partes.join(' · ');
  }
}

abstract final class AstVinculo {
  /// Desde este puntaje la app sugiere vincular (no bloquea).
  static const umbralSugerencia = 0.6;

  /// Desde este puntaje el sync vincula solo si el auditor no vinculó.
  /// Alto a propósito: con texto libre, un falso positivo junta dos
  /// hallazgos distintos en un ticket.
  static const umbralAutomatico = 0.85;

  static const _meses = [
    'ene',
    'feb',
    'mar',
    'abr',
    'may',
    'jun',
    'jul',
    'ago',
    'sep',
    'oct',
    'nov',
    'dic',
  ];

  static String fechaCorta(DateTime d) => '${d.day} ${_meses[d.month - 1]}';

  /// Palabras que no ayudan a distinguir un hallazgo de otro. Se dejan
  /// "no" y "sin" porque cambian el sentido.
  static const _vacias = {
    'a', 'al', 'con', 'de', 'del', 'el', 'en', 'es', 'la', 'las', 'lo', //
    'los', 'o', 'para', 'por', 'que', 'se', 'su', 'sus', 'un', 'una', //
    'y', 'e', 'u', 'le', 'les', 'mi', 'muy', 'evidencia', 'evidencian', //
    'evidencio', 'observa', 'observan', 'observo', 'detecta', 'detecto', //
    'cuenta', 'cuentan', 'encuentra', 'encuentran', 'presenta', //
  };

  /// Minúsculas, sin tildes ni puntuación, espacios simples.
  static String normalizar(String texto) {
    const con = 'áàäâéèëêíìïîóòöôúùüûñ';
    const sin = 'aaaaeeeeiiiioooouuuun';
    final b = StringBuffer();
    for (final ch in texto.toLowerCase().split('')) {
      final i = con.indexOf(ch);
      b.write(i >= 0 ? sin[i] : ch);
    }
    return b
        .toString()
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .trim()
        .replaceAll(RegExp(r'\s+'), ' ');
  }

  static Set<String> _palabras(String texto) {
    final out = <String>{};
    for (final p in normalizar(texto).split(' ')) {
      if (p.isEmpty || _vacias.contains(p)) continue;
      // Plural simple: "eslingas" ~ "eslinga".
      out.add(
        p.length > 4 && p.endsWith('s') ? p.substring(0, p.length - 1) : p,
      );
    }
    return out;
  }

  /// Parecido entre dos textos de 0 a 1 (Dice sobre palabras útiles).
  /// 1 si son iguales una vez normalizados.
  static double parecido(String a, String b) {
    final na = normalizar(a);
    final nb = normalizar(b);
    if (na.isEmpty || nb.isEmpty) return 0;
    if (na == nb) return 1;
    final pa = _palabras(a);
    final pb = _palabras(b);
    if (pa.isEmpty || pb.isEmpty) return 0;
    final comunes = pa.intersection(pb).length;
    return 2 * comunes / (pa.length + pb.length);
  }

  /// Texto con el que se compara un hallazgo: el título; si no tiene, el
  /// detalle.
  static String textoComparable(String titulo, String detalle) =>
      titulo.trim().isNotEmpty ? titulo : detalle;

  /// Un hallazgo vacío (sin título ni detalle) no genera ticket.
  static bool esVacio(String? titulo, String? detalle) =>
      (titulo ?? '').trim().isEmpty && (detalle ?? '').trim().isEmpty;

  /// Mejor candidato por parecido de texto entre [candidatos] (el llamador ya
  /// los filtró por contexto), o null si ninguno llega a [umbral].
  ///
  /// [textosDe] da los textos con que comparar cada candidato (título del
  /// primero y de la última ocurrencia).
  static ({T candidato, double puntaje})? mejorCandidato<T>({
    required String texto,
    required Iterable<T> candidatos,
    required Iterable<String> Function(T) textosDe,
    required double umbral,
  }) {
    if (normalizar(texto).isEmpty) return null;
    ({T candidato, double puntaje})? mejor;
    for (final c in candidatos) {
      var p = 0.0;
      for (final t in textosDe(c)) {
        final x = parecido(texto, t);
        if (x > p) p = x;
      }
      if (p >= umbral && (mejor == null || p > mejor.puntaje)) {
        mejor = (candidato: c, puntaje: p);
      }
    }
    return mejor;
  }

  /// ¿Puede el sync vincular solo? Exige el umbral alto y, salvo que el texto
  /// sea idéntico, al menos 2 palabras útiles (un título de una palabra como
  /// "Escala" es muy ambiguo).
  static bool sirveParaAutomatico(String texto, double puntaje) {
    if (puntaje >= 1) return true;
    return puntaje >= umbralAutomatico && _palabras(texto).length >= 2;
  }

  /// Contexto compatible para vincular: mismo servicio y misma embarcación
  /// (o ambos sin embarcación).
  static bool mismoContexto({
    required String? contratistaA,
    required String? embarcacionA,
    required String? contratistaB,
    required String? embarcacionB,
  }) {
    if (contratistaA == null || contratistaA != contratistaB) return false;
    return (embarcacionA ?? '') == (embarcacionB ?? '');
  }
}
