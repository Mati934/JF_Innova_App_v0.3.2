// Modelos del módulo Programa de trabajo (clave CRONOGRAMA_EMPRESAS). Tablas
// Supabase: cronogramas, cronograma_tareas, cronograma_tarea_metas,
// cronograma_cumplimientos, cronograma_importaciones.
// Plan: docs/planificacion/02_en_progreso/cronograma/PLAN.md
//
// El período del programa es libre (fecha_inicio..fecha_fin, ej. sept 2026 a
// oct 2027). Cada mes del período se identifica con una "clave de mes":
// anio * 12 + (mes - 1). Las listas por mes (plan, real) van de 0 a
// [Programa.nMeses] - 1, donde 0 es el mes de fecha_inicio.

/// Dónde se registra una actividad.
/// - [modulo]: con un registro de un módulo de la app.
/// - [evidencia]: cierre general (foto o archivo + comentario).
enum TipoCierre {
  evidencia('EVIDENCIA'),
  modulo('MODULO');

  final String valor;
  const TipoCierre(this.valor);
  static TipoCierre de(String? v) => v == 'MODULO' ? modulo : evidencia;
}

/// Qué es la actividad. Mismos valores que el check de
/// `cronograma_tareas.tipo_actividad` y que `docs/glosario.md`.
enum TipoActividad {
  charla('CHARLA', 'Charla'),
  capacitacion('CAPACITACION', 'Capacitación'),
  inspeccion('INSPECCION', 'Inspección'),
  protocolo('PROTOCOLO', 'Protocolo'),
  chequeo('CHEQUEO', 'Chequeo'),
  medida('MEDIDA', 'Medida'),
  otro('OTRO', 'Otro');

  final String valor;
  final String etiqueta;
  const TipoActividad(this.valor, this.etiqueta);

  static TipoActividad de(String? v) =>
      values.firstWhere((t) => t.valor == v, orElse: () => otro);

  /// Lo que se pide como evidencia en el cierre general, según el tipo.
  String get pistaEvidencia => switch (this) {
    charla || capacitacion => 'Lista de asistencia, foto de la actividad…',
    inspeccion => 'Qué se encontró en la inspección (opcional).',
    protocolo => 'Acta, informe o resultado del protocolo aplicado.',
    chequeo => 'Foto del documento o equipo revisado y el resultado.',
    medida => 'Foto de lo instalado, demarcado o corregido.',
    otro => 'Qué se hizo, con quién, observaciones…',
  };
}

/// Cada cuánto se hace una actividad. Mismos valores que el check de
/// `cronograma_tareas.frecuencia` (v3) y que `docs/glosario.md`. Es una
/// etiqueta: las metas por mes se generan desde ella ([generarPlan]) y se
/// guardan igual que siempre. Null en la actividad = meses puestos a mano.
///
/// Diaria guarda **1 meta al mes** y se cumple en proporción a los días hechos
/// ([TareaPrograma.realEn]): con 22 metas al mes una sola actividad diaria se
/// comería el % de todo el programa, que es Σ realizado ÷ Σ planificado.
/// Semanal y Quincenal cuentan 1 registro por tramo del mes ([tramoDelMes]).
enum Frecuencia {
  diaria('DIARIA', 'Diaria', 1, 1),
  semanal('SEMANAL', 'Semanal', 1, 4),
  quincenal('QUINCENAL', 'Quincenal', 1, 2),
  mensual('MENSUAL', 'Mensual', 1, 1),
  bimestral('BIMESTRAL', 'Bimestral', 2, 1),
  trimestral('TRIMESTRAL', 'Trimestral', 3, 1),
  cuatrimestral('CUATRIMESTRAL', 'Cuatrimestral', 4, 1),
  semestral('SEMESTRAL', 'Semestral', 6, 1),
  anual('ANUAL', 'Anual', 12, 1),
  unica('UNICA', 'Una vez', 0, 1);

  final String valor;
  final String etiqueta;

  /// Cada cuántos meses toca (0 = una sola vez).
  final int cadaMeses;

  /// Registros que se piden en cada mes que toca.
  final int vecesMes;
  const Frecuencia(this.valor, this.etiqueta, this.cadaMeses, this.vecesMes);

  /// Registros por mes en promedio, para comparar frecuencias (Una vez = 0).
  double get porMes => cadaMeses == 0 ? 0 : vecesMes / cadaMeses;

  static Frecuencia? de(String? v) {
    for (final f in values) {
      if (f.valor == v) return f;
    }
    return null;
  }

  /// Qué se pide registrar, en palabras.
  String get explicacion => switch (this) {
    diaria =>
      'Se registra cada día que corresponde. En el % del programa pesa como '
          '1 vez al mes, cumplida según los días hechos (ej. 18 de 22 días = 0,8).',
    semanal =>
      'Se registra 1 vez por semana: días 1–7, 8–14, 15–21 y 22 a fin de mes. '
          'Dos registros en la misma semana no cubren otra.',
    quincenal => 'Se registra 1 vez por quincena: días 1–15 y 16 a fin de mes.',
    mensual => 'Se registra 1 vez al mes.',
    unica => 'Se registra 1 sola vez, en el mes de su fecha o en el primero.',
    _ => 'Se registra 1 vez cada $cadaMeses meses, desde el mes de inicio.',
  };

  /// Metas para [nMeses] meses, empezando en el índice [desde] (el mes de la
  /// fecha programada o el primero del período). Antes de [desde], 0.
  List<int> generarPlan(int nMeses, {int desde = 0}) {
    final d = desde.clamp(0, nMeses > 0 ? nMeses - 1 : 0);
    return [
      for (var i = 0; i < nMeses; i++)
        i < d
            ? 0
            : cadaMeses == 0
            ? (i == d ? vecesMes : 0)
            : ((i - d) % cadaMeses == 0 ? vecesMes : 0),
    ];
  }
}

/// Tramo del mes (0..[tramos]-1) del día [dia]: semanas 1–7, 8–14, 15–21 y
/// 22–fin; quincenas 1–15 y 16–fin. Tramos de al menos 7 días: una actividad
/// fija de cada lunes (o cada viernes) cae siempre en todos.
int tramoDelMes(int dia, int tramos) {
  if (tramos <= 1) return 0;
  final largo = tramos == 2 ? 15 : 7;
  final t = (dia - 1) ~/ largo;
  return t >= tramos ? tramos - 1 : t;
}

/// Días de la semana que cuentan en una actividad diaria
/// (`cronograma_tareas.dias_semana`, migración v4). Null en la base = L a V.
enum DiasSemana {
  lunesViernes(5, 'Lunes a viernes'),
  lunesSabado(6, 'Lunes a sábado'),
  todos(7, 'Todos los días');

  final int valor;
  final String etiqueta;
  const DiasSemana(this.valor, this.etiqueta);

  static DiasSemana de(int? v) => switch (v) {
    6 => lunesSabado,
    7 => todos,
    _ => lunesViernes,
  };

  /// Si [d] es un día que corresponde (lunes = 1 … domingo = 7).
  bool incluye(DateTime d) => d.weekday <= valor;

  /// Días que corresponden en el mes de clave [clave].
  int enMes(int clave) {
    final anio = anioDe(clave);
    final mes = clave % 12 + 1;
    final dias = DateTime(anio, mes + 1, 0).day;
    var n = 0;
    for (var d = 1; d <= dias; d++) {
      if (incluye(DateTime(anio, mes, d))) n++;
    }
    return n;
  }
}

/// Frecuencia según el texto de la columna FRECUENCIA ("Diaria", "Cada 3
/// meses", "1 vez al año", "Única"…). Null si viene vacío o no se reconoce.
Frecuencia? frecuenciaPorTexto(String texto) {
  final t = _sinTildes(texto).replaceAll('.', '');
  if (t.isEmpty) return null;
  for (final f in Frecuencia.values) {
    if (t == f.valor || t == _sinTildes(f.etiqueta)) return f;
  }
  if (RegExp(r'^(DIARI|TODOS LOS DIAS|CADA DIA|PERMANENTE)').hasMatch(t)) {
    return Frecuencia.diaria;
  }
  if (RegExp(r'^(SEMANAL|CADA SEMANA|1 VEZ (A LA|POR) SEMANA)').hasMatch(t)) {
    return Frecuencia.semanal;
  }
  if (RegExp(
    r'^(QUINCENAL|CADA (15|QUINCE) DIAS|2 VECES (AL|POR) MES)',
  ).hasMatch(t)) {
    return Frecuencia.quincenal;
  }
  if (RegExp(r'^(MENSUAL|CADA MES|1 VEZ (AL|POR) MES)').hasMatch(t)) {
    return Frecuencia.mensual;
  }
  if (RegExp(r'^(UNICA|UNA VEZ|1 VEZ$|UNA SOLA VEZ|1 SOLA VEZ)').hasMatch(t)) {
    return Frecuencia.unica;
  }
  if (RegExp(
    r'^(ANUAL|CADA ANO|CADA AÑO|1 VEZ (AL|POR) AN|1 VEZ (AL|POR) AÑ)',
  ).hasMatch(t)) {
    return Frecuencia.anual;
  }
  final cada = RegExp(r'^CADA (\d+) MESES').firstMatch(t);
  if (cada != null) {
    final n = int.parse(cada.group(1)!);
    for (final f in Frecuencia.values) {
      if (f.cadaMeses == n && f.vecesMes == 1 && f != Frecuencia.diaria) {
        return f;
      }
    }
  }
  if (t.startsWith('BIMESTRAL')) return Frecuencia.bimestral;
  if (t.startsWith('TRIMESTRAL')) return Frecuencia.trimestral;
  if (t.startsWith('CUATRIMESTRAL')) return Frecuencia.cuatrimestral;
  if (t.startsWith('SEMESTRAL')) return Frecuencia.semestral;
  return null;
}

/// Clave del módulo Registro de Actividad (charlas y capacitaciones).
const moduloRegistroActividad = 'ACTIVIDADES_FORMATIVAS';

/// Módulos a los que puede ir una actividad del programa, con el nombre que
/// se escribe en la columna "REGISTRO EN APP" del Excel. Solo los que calzan
/// con un programa de trabajo (no buceo, embarcaciones ni clientes puntuales).
const destinosPrograma = <String, String>{
  moduloRegistroActividad: 'Registro de Actividad',
  'VISITA_R003': 'Registro de Visita',
  'VISITA_R004': 'Inspección Extintores',
  'VISITA_ACTIVIDADES_VEHICULOS': 'Checklist Vehículos',
  'AST': 'AST',
};

String _sinTildes(String s) => s
    .trim()
    .toUpperCase()
    .replaceAll('Á', 'A')
    .replaceAll('É', 'E')
    .replaceAll('Í', 'I')
    .replaceAll('Ó', 'O')
    .replaceAll('Ú', 'U')
    .replaceAll('Ü', 'U')
    .replaceAll(RegExp(r'\s+'), ' ');

/// Tipo según el texto de la columna TIPO. Null si no se reconoce.
TipoActividad? tipoPorTexto(String texto) {
  final t = _sinTildes(texto);
  if (t.isEmpty) return null;
  for (final tipo in TipoActividad.values) {
    if (t == tipo.valor || t == _sinTildes(tipo.etiqueta)) return tipo;
  }
  if (t.startsWith('CHARLA')) return TipoActividad.charla;
  if (t.startsWith('CAPACITA')) return TipoActividad.capacitacion;
  if (t.startsWith('INSPECC')) return TipoActividad.inspeccion;
  if (t.startsWith('PROTOCOLO')) return TipoActividad.protocolo;
  if (t.startsWith('CHEQUEO') || t.startsWith('VERIFICA')) {
    return TipoActividad.chequeo;
  }
  if (t.startsWith('MEDIDA')) return TipoActividad.medida;
  return null;
}

/// Propone el tipo a partir del nombre de la actividad (por palabra clave al
/// inicio) y, si no basta, de la evidencia. Es solo una propuesta editable.
TipoActividad detectarTipo(String nombre, [String evidencia = '']) {
  final n = _sinTildes(nombre);
  if (n.startsWith('CHARLA') || n.contains('CHARLA ')) {
    return TipoActividad.charla;
  }
  if (RegExp(
    r'^(CAPACITA|CURSO|INDUCCION|ENTRENAMIENTO|FORMACION|TALLER)',
  ).hasMatch(n)) {
    return TipoActividad.capacitacion;
  }
  if (RegExp(r'^(INSPECC|REVISION|OBSERVACION)').hasMatch(n)) {
    return TipoActividad.inspeccion;
  }
  if (RegExp(r'^(APLICAR )?PROTOCOLO').hasMatch(n) ||
      n.contains('PROTOCOLO ')) {
    return TipoActividad.protocolo;
  }
  if (RegExp(r'^(CHEQUEO|VERIFICA|CONTROL|EXAMEN)').hasMatch(n)) {
    return TipoActividad.chequeo;
  }
  if (RegExp(r'^(DEMARCA|INSTALA|SENALIZA|SEÑALIZA|IMPLEMENTA)').hasMatch(n)) {
    return TipoActividad.medida;
  }
  final e = _sinTildes(evidencia);
  if (e.contains('INSPECCION') || e.contains('LISTA')) {
    return TipoActividad.inspeccion;
  }
  return TipoActividad.otro;
}

/// Destino propuesto para un tipo: charlas y capacitaciones a Registro de
/// Actividad; inspecciones de extintores o vehículos a su módulo y el resto
/// de inspecciones a Registro de Visita; lo demás, evidencia (null).
String? destinoPorTipo(TipoActividad tipo, String nombre) {
  switch (tipo) {
    case TipoActividad.charla:
    case TipoActividad.capacitacion:
      return moduloRegistroActividad;
    case TipoActividad.inspeccion:
      final n = _sinTildes(nombre);
      if (n.contains('EXTINTOR')) return 'VISITA_R004';
      if (n.contains('VEHICULO')) return 'VISITA_ACTIVIDADES_VEHICULOS';
      // Inspección sin módulo propio: check + evidencia (decisión de Mati,
      // 2026-12-07). Registro de Visita se puede elegir a mano.
      return null;
    default:
      return null;
  }
}

/// Destino según el texto de "REGISTRO EN APP" (o la columna EVIDENCIA vieja
/// del PGR). Devuelve (reconocido, módulo); módulo null = evidencia.
(bool, String?) destinoPorTexto(String texto) {
  final t = _sinTildes(texto).replaceAll('-', ' ').replaceAll('  ', ' ');
  if (t.isEmpty) return (false, null);
  if (t == 'EVIDENCIA' || t.startsWith('EVIDENCIA ')) return (true, null);
  if (t.contains('REGISTRO DE ACTIVIDAD') || t == 'ACTIVIDAD FORMATIVA') {
    return (true, moduloRegistroActividad);
  }
  if (t.contains('EXTINTOR') || t.contains('R004')) {
    return (true, 'VISITA_R004');
  }
  if (t.contains('VEHICULO')) return (true, 'VISITA_ACTIVIDADES_VEHICULOS');
  if (t.contains('VISITA') || t.contains('R003')) return (true, 'VISITA_R003');
  if (t == 'AST' || t.startsWith('AST ') || t.contains('ANALISIS SEGURO')) {
    return (true, 'AST');
  }
  for (final e in destinosPrograma.entries) {
    if (t == e.key || t == _sinTildes(e.value)) return (true, e.key);
  }
  return (false, null);
}

/// Separa un texto con varias acciones en sus partes, para cargarlas como
/// subtareas de un grupo. El salto de línea siempre separa (así vienen las
/// medidas de control de una matriz IPER). "/", "+" o ";" con un espacio al
/// lado separan solo si lo que sigue empieza con una acción reconocida
/// ("Charla X / Inspección Y" sí; "calzado de seguridad / calzado adecuado" o
/// "acta/registro" no). null si no hay al menos 2 partes.
List<String>? dividirAcciones(String texto) {
  final sep = RegExp(r'\s+[/+;]\s*|\s*[/+;]\s+');
  final partes = <String>[];
  for (final linea in texto.split(RegExp(r'\r?\n'))) {
    var actual = '';
    var desde = 0;
    void cortar(int hasta, String separador) {
      final trozo = linea.substring(desde, hasta).trim();
      if (trozo.isEmpty) return;
      if (actual.isEmpty) {
        actual = trozo;
      } else if (detectarTipo(trozo) != TipoActividad.otro) {
        partes.add(actual);
        actual = trozo;
      } else {
        actual = '$actual$separador$trozo';
      }
    }

    var separador = '';
    for (final m in sep.allMatches(linea)) {
      cortar(m.start, separador);
      separador = m.group(0)!;
      desde = m.end;
    }
    cortar(linea.length, separador);
    if (actual.isNotEmpty) partes.add(actual);
  }
  if (partes.length < 2) return null;
  return [for (final p in partes) p[0].toUpperCase() + p.substring(1)];
}

/// Si el texto junta varias acciones de tipos distintos ("Charla X /
/// Inspección Y"), devuelve las partes; si no, null.
List<String>? variasAcciones(String texto) {
  final partes = texto
      .split(RegExp(r'\s[/+;]\s|\n'))
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toList();
  if (partes.length < 2) return null;
  final tipos = partes.map((p) => detectarTipo(p)).toSet();
  if (tipos.length < 2) return null;
  return partes;
}

// --------------------------------------------------------------------- Meses

/// Clave de un mes: anio * 12 + (mes - 1), con mes 1–12.
int claveMes(int anio, int mes) => anio * 12 + mes - 1;
int claveDe(DateTime d) => claveMes(d.year, d.month);
int anioDe(int clave) => clave ~/ 12;

/// Cifra para mostrar: entera si lo es, si no con un decimal ("12,6").
String cifra(num v) {
  final r = (v * 10).round() / 10;
  return r == r.roundToDouble()
      ? r.toInt().toString()
      : r.toStringAsFixed(1).replaceAll('.', ',');
}

int mesDe(int clave) => clave % 12 + 1;

/// "Septiembre 2026".
String nombreMes(int clave) => '${mesesLargos[clave % 12]} ${anioDe(clave)}';

/// "Sep 26".
String mesCorto(int clave) =>
    '${mesesCortos[clave % 12]} ${(anioDe(clave) % 100).toString().padLeft(2, '0')}';

/// Período propuesto al crear un programa: 12 meses completos, desde el
/// primer día del mes actual hasta el último día del mes 12 (dic 2026 ->
/// 30 nov 2027). Así no queda un mes 13 de pocos días.
(DateTime, DateTime) periodoPropuesto([DateTime? hoy]) {
  final h = hoy ?? DateTime.now();
  final inicio = DateTime(h.year, h.month, 1);
  final fin = DateTime(h.year, h.month + 12, 0);
  return (inicio, fin);
}

/// Máximo de meses de un programa (igual que el check de la base).
const maxMesesPrograma = 24;

/// Null si el período es válido; si no, el motivo.
String? validarPeriodo(DateTime inicio, DateTime fin) {
  if (!fin.isAfter(inicio)) return 'La fecha de término debe ser posterior.';
  // Igual que Postgres (fecha + interval '24 months'): si el día no existe en
  // ese mes, queda el último día del mes (29-feb + 24 meses = 28-feb).
  final ultimoDia = DateTime(
    inicio.year,
    inicio.month + maxMesesPrograma + 1,
    0,
  ).day;
  final limite = DateTime(
    inicio.year,
    inicio.month + maxMesesPrograma,
    inicio.day > ultimoDia ? ultimoDia : inicio.day,
  );
  if (!fin.isBefore(limite)) {
    return 'El período puede durar como máximo $maxMesesPrograma meses.';
  }
  return null;
}

// ------------------------------------------------------------------- Modelos

/// Tipo de un cumplimiento registrado.
enum TipoCumplimiento {
  evidencia('EVIDENCIA'),
  modulo('MODULO'),
  importado('IMPORTADO');

  final String valor;
  const TipoCumplimiento(this.valor);
  static TipoCumplimiento de(String? v) => switch (v) {
    'MODULO' => modulo,
    'IMPORTADO' => importado,
    _ => evidencia,
  };
}

class Cumplimiento {
  final String id;
  final String tareaId;

  /// Clave del mes en que cuenta ([claveMes]).
  final int clave;
  final TipoCumplimiento tipo;
  final String? comentario;
  final String? archivoUrl;
  final String? archivoNombre;
  final String? archivoMime;
  final String? moduloKey;
  final String? registroId;
  final String? usuarioId;
  final DateTime realizadoAt;
  String? usuarioNombre;

  Cumplimiento({
    required this.id,
    required this.tareaId,
    required this.clave,
    required this.tipo,
    required this.comentario,
    required this.archivoUrl,
    required this.archivoNombre,
    required this.archivoMime,
    required this.moduloKey,
    this.registroId,
    required this.usuarioId,
    required this.realizadoAt,
  });

  bool get esImagen =>
      (archivoMime ?? '').startsWith('image/') ||
      RegExp(
        r'\.(jpe?g|png|webp|heic|gif)$',
        caseSensitive: false,
      ).hasMatch(archivoNombre ?? '');

  factory Cumplimiento.fromMap(Map<String, dynamic> m) => Cumplimiento(
    id: m['id'] as String,
    tareaId: m['tarea_id'] as String,
    clave: claveMes((m['anio'] as num).toInt(), (m['mes'] as num).toInt()),
    tipo: TipoCumplimiento.de(m['tipo'] as String?),
    comentario: m['comentario'] as String?,
    archivoUrl: m['archivo_url'] as String?,
    archivoNombre: m['archivo_nombre'] as String?,
    archivoMime: m['archivo_mime'] as String?,
    moduloKey: m['modulo_key'] as String?,
    registroId: m['registro_id'] as String?,
    usuarioId: m['usuario_id'] as String?,
    realizadoAt:
        DateTime.tryParse(m['realizado_at'] as String? ?? '')?.toLocal() ??
        DateTime.now(),
  );
}

class TareaPrograma {
  final String? id;
  final String? cronogramaId;
  int? numero;
  String nombre;
  TipoActividad tipo;
  String responsable;
  String expuestos;
  String evidencia;
  DateTime? fechaProgramada;
  String detalle;

  /// Cada cuánto se hace (null = meses puestos a mano).
  Frecuencia? frecuencia;

  /// Días que cuentan si es diaria (null = sin elegir: lunes a viernes).
  DiasSemana? diasSemana;
  TipoCierre tipoCierre;
  String? moduloKey;
  int orden;
  String origen;

  /// Grupo: agrupa subtareas (ej. una medida de control de la IPER con varias
  /// acciones). No tiene metas ni cumplimientos propios.
  bool esGrupo;

  /// Grupo al que pertenece esta subtarea (null = actividad suelta o grupo).
  String? padreId;

  /// Clave del primer mes del programa (índice 0 de [plan]).
  final int claveInicio;

  /// Veces planificadas por mes del programa (índice 0 = mes de inicio).
  final List<int> plan;

  /// Metas guardadas fuera del período actual (no cuentan; no se borran).
  final Map<int, int> metasFuera;

  /// Cumplimientos válidos de la actividad dentro del período.
  final List<Cumplimiento> cumplimientos;

  TareaPrograma({
    this.id,
    this.cronogramaId,
    this.numero,
    required this.nombre,
    this.tipo = TipoActividad.otro,
    this.responsable = '',
    this.expuestos = '',
    this.evidencia = '',
    this.fechaProgramada,
    this.detalle = '',
    this.frecuencia,
    this.diasSemana,
    this.tipoCierre = TipoCierre.evidencia,
    this.moduloKey,
    this.orden = 0,
    this.origen = 'MANUAL',
    this.esGrupo = false,
    this.padreId,
    required this.claveInicio,
    required int nMeses,
    List<int>? plan,
    Map<int, int>? metasFuera,
    List<Cumplimiento>? cumplimientos,
  }) : plan = plan ?? List<int>.filled(nMeses, 0),
       metasFuera = metasFuera ?? {},
       cumplimientos = cumplimientos ?? [];

  int get nMeses => plan.length;
  int clave(int i) => claveInicio + i;

  bool get esDiaria => frecuencia == Frecuencia.diaria;

  /// Semanal o quincenal: cuenta 1 registro por tramo del mes.
  bool get porTramos =>
      frecuencia == Frecuencia.semanal || frecuencia == Frecuencia.quincenal;

  DiasSemana get dias => diasSemana ?? DiasSemana.lunesViernes;

  List<Cumplimiento> _de(int i) =>
      cumplimientos.where((c) => c.clave == claveInicio + i).toList();

  /// Registros del mes [i], sin importar cómo cuentan.
  int registrosEn(int i) => _de(i).length;

  /// Días distintos con registro en el mes [i] (lo importado del Excel no
  /// trae día). Un registro en un día que no corresponde igual suma.
  Set<int> diasHechosEn(int i) => {
    for (final c in _de(i))
      if (c.tipo != TipoCumplimiento.importado) c.realizadoAt.day,
  };

  /// Días hechos que se muestran ("14 de 22 días"): sin pasar del total,
  /// aunque se haya registrado algún día que no correspondía.
  int diasContadosEn(int i) {
    final h = diasHechosEn(i).length, e = diasExigiblesEn(i);
    return h > e ? e : h;
  }

  /// Días que corresponden en el mes [i] (según [dias]).
  int diasExigiblesEn(int i) => dias.enMes(claveInicio + i);

  /// Tramos (semanas o quincenas) del mes [i] con registro.
  Set<int> tramosHechosEn(int i) => {
    for (final c in _de(i))
      if (c.tipo != TipoCumplimiento.importado)
        tramoDelMes(c.realizadoAt.day, frecuencia!.vecesMes),
  };

  /// Lo realizado en el mes [i], en metas:
  /// - Diaria: su meta × días hechos ÷ días que corresponden (fracción; lo
  ///   importado del Excel cubre el mes, porque el Excel marca por mes).
  /// - Semanal / Quincenal (con sus 4 o 2 metas): tramos con registro + lo
  ///   importado.
  /// - Lo demás: cantidad de registros.
  num realEn(int i) {
    final regs = _de(i);
    final p = plan[i];
    if (esDiaria && p > 0) {
      if (regs.any((c) => c.tipo == TipoCumplimiento.importado)) return p;
      final exig = diasExigiblesEn(i);
      if (exig == 0) return p;
      final hechos = diasHechosEn(i).length;
      return hechos >= exig ? p : p * hechos / exig;
    }
    if (porTramos && p == frecuencia!.vecesMes) {
      final imp = regs
          .where((c) => c.tipo == TipoCumplimiento.importado)
          .length;
      return tramosHechosEn(i).length + imp;
    }
    return regs.length;
  }

  num _realTope(int i) {
    final r = realEn(i);
    return r > plan[i] ? plan[i] : r;
  }

  List<num> get real => [for (var i = 0; i < nMeses; i++) realEn(i)];

  /// Si en el mes [i] no queda nada por hacer **ahora**. En el mes en curso
  /// una diaria mira solo hoy (hecha, o hoy no corresponde) y una semanal o
  /// quincenal solo su tramo actual: así mañana (o la semana que viene)
  /// vuelve a pendientes. En otros meses, el mes completo.
  bool hechaAhora(int i, int mesActual, {DateTime? hoy}) {
    final p = plan[i];
    if (p == 0) return true;
    final h = hoy ?? DateTime.now();
    if (i == mesActual && claveDe(h) == claveInicio + i) {
      if (esDiaria) {
        return hechaHoy(i, hoy: h) || !dias.incluye(h) || realEn(i) >= p;
      }
      if (porTramos && p == frecuencia!.vecesMes) {
        return realEn(i) >= p ||
            tramosHechosEn(i).contains(tramoDelMes(h.day, p));
      }
    }
    return realEn(i) >= p;
  }

  /// Diaria: si tiene registro hoy (solo en el mes de hoy).
  bool hechaHoy(int i, {DateTime? hoy}) {
    final h = hoy ?? DateTime.now();
    return claveDe(h) == claveInicio + i && diasHechosEn(i).contains(h.day);
  }

  int get totalPlan => plan.fold(0, (a, b) => a + b);

  int planHasta(int i) {
    var t = 0;
    for (var k = 0; k <= i && k < nMeses; k++) {
      t += plan[k];
    }
    return t;
  }

  num realHasta(int i) {
    num t = 0;
    for (var k = 0; k <= i && k < nMeses; k++) {
      t += _realTope(k);
    }
    return t;
  }

  bool atrasadaEn(int i, int mesActual) =>
      i >= 0 && i < mesActual && plan[i] > 0 && realEn(i) < plan[i];

  int atrasadas(int mesActual) {
    var n = 0;
    for (var i = 0; i < mesActual && i < nMeses; i++) {
      if (atrasadaEn(i, mesActual)) n++;
    }
    return n;
  }

  /// Meses pasados que quedaron sin completar.
  List<int> mesesAtrasados(int mesActual) => [
    for (var i = 0; i < nMeses; i++)
      if (atrasadaEn(i, mesActual)) i,
  ];

  /// Primer mes después del actual que toca y no está completo.
  int? proximoMes(int mesActual) {
    for (var i = mesActual + 1; i < nMeses; i++) {
      if (plan[i] > 0 && realEn(i) < plan[i]) return i;
    }
    return null;
  }

  List<Cumplimiento> cumplimientosDe(int i) =>
      cumplimientos.where((c) => c.clave == claveInicio + i).toList()
        ..sort((a, b) => b.realizadoAt.compareTo(a.realizadoAt));

  TareaPrograma copia() => TareaPrograma(
    id: id,
    cronogramaId: cronogramaId,
    numero: numero,
    nombre: nombre,
    tipo: tipo,
    responsable: responsable,
    expuestos: expuestos,
    evidencia: evidencia,
    fechaProgramada: fechaProgramada,
    detalle: detalle,
    frecuencia: frecuencia,
    diasSemana: diasSemana,
    tipoCierre: tipoCierre,
    moduloKey: moduloKey,
    orden: orden,
    origen: origen,
    esGrupo: esGrupo,
    padreId: padreId,
    claveInicio: claveInicio,
    nMeses: nMeses,
    plan: List.of(plan),
    metasFuera: Map.of(metasFuera),
    cumplimientos: cumplimientos,
  );

  /// La misma actividad (todavía sin guardar) en otro período: con
  /// frecuencia se generan los meses de nuevo; si no, cada mes conserva su
  /// lugar y los que quedan fuera se pierden.
  TareaPrograma enPeriodo(int inicio, int meses) {
    if (inicio == claveInicio && meses == nMeses) return this;
    final fecha = fechaProgramada == null
        ? null
        : claveDe(fechaProgramada!) - inicio;
    final desde = fecha != null && fecha >= 0 && fecha < meses ? fecha : 0;
    final movida = TareaPrograma(
      numero: numero,
      nombre: nombre,
      tipo: tipo,
      responsable: responsable,
      expuestos: expuestos,
      evidencia: evidencia,
      fechaProgramada: fechaProgramada,
      detalle: detalle,
      frecuencia: frecuencia,
      diasSemana: diasSemana,
      tipoCierre: tipoCierre,
      moduloKey: moduloKey,
      orden: orden,
      claveInicio: inicio,
      nMeses: meses,
      plan: frecuencia?.generarPlan(meses, desde: desde),
    );
    if (frecuencia == null) {
      for (var i = 0; i < nMeses; i++) {
        final k = clave(i) - inicio;
        if (k >= 0 && k < meses) movida.plan[k] = plan[i];
      }
    }
    return movida;
  }

  factory TareaPrograma.fromMap(
    Map<String, dynamic> m, {
    required int claveInicio,
    required int nMeses,
  }) {
    final plan = List<int>.filled(nMeses, 0);
    final fuera = <int, int>{};
    for (final meta in (m['cronograma_tarea_metas'] as List? ?? const [])) {
      final mm = meta as Map;
      final c = claveMes(
        (mm['anio'] as num).toInt(),
        (mm['mes'] as num).toInt(),
      );
      final v = (mm['veces'] as num).toInt();
      final i = c - claveInicio;
      if (i >= 0 && i < nMeses) {
        plan[i] = v;
      } else if (v > 0) {
        fuera[c] = v;
      }
    }
    return TareaPrograma(
      id: m['id'] as String,
      cronogramaId: m['cronograma_id'] as String?,
      numero: (m['numero'] as num?)?.toInt(),
      nombre: m['nombre'] as String? ?? '',
      tipo: TipoActividad.de(m['tipo_actividad'] as String?),
      responsable: m['responsable_texto'] as String? ?? '',
      expuestos: m['expuestos'] as String? ?? '',
      evidencia: m['evidencia_esperada'] as String? ?? '',
      fechaProgramada: DateTime.tryParse(
        m['fecha_programada'] as String? ?? '',
      ),
      detalle: m['detalle'] as String? ?? '',
      frecuencia: Frecuencia.de(m['frecuencia'] as String?),
      diasSemana: m['dias_semana'] == null
          ? null
          : DiasSemana.de((m['dias_semana'] as num).toInt()),
      tipoCierre: TipoCierre.de(m['tipo_cierre'] as String?),
      moduloKey: m['modulo_key'] as String?,
      orden: (m['orden'] as num?)?.toInt() ?? 0,
      origen: m['origen'] as String? ?? 'MANUAL',
      esGrupo: m['es_grupo'] as bool? ?? false,
      padreId: m['tarea_padre_id'] as String?,
      claveInicio: claveInicio,
      nMeses: nMeses,
      plan: plan,
      metasFuera: fuera,
    );
  }
}

class Importacion {
  final String archivoNombre;
  final String? hoja;
  final int filasOk;
  final int filasOmitidas;
  final bool conRealizado;
  final DateTime fecha;
  final String? usuarioId;
  String? usuarioNombre;

  Importacion({
    required this.archivoNombre,
    required this.hoja,
    required this.filasOk,
    required this.filasOmitidas,
    required this.conRealizado,
    required this.fecha,
    required this.usuarioId,
  });

  factory Importacion.fromMap(Map<String, dynamic> m) => Importacion(
    archivoNombre: m['archivo_nombre'] as String? ?? '',
    hoja: m['hoja'] as String?,
    filasOk: (m['filas_ok'] as num?)?.toInt() ?? 0,
    filasOmitidas: (m['filas_omitidas'] as num?)?.toInt() ?? 0,
    conRealizado: m['con_realizado'] as bool? ?? false,
    fecha:
        DateTime.tryParse(m['created_at'] as String? ?? '')?.toLocal() ??
        DateTime.now(),
    usuarioId: m['usuario_id'] as String?,
  );
}

/// Cómo se llama en pantalla el cierre sin módulo (en el Excel se escribe
/// "Evidencia").
const fotoOArchivo = 'Foto o archivo';

/// Nombre de dónde se registra una actividad (null = foto o archivo).
String nombreRegistro(String? modulo) =>
    modulo == null ? fotoOArchivo : destinosPrograma[modulo] ?? modulo;

/// Para qué sirve cada registro, en una frase.
String paraQueSirve(String? modulo) => switch (modulo) {
  null => 'Subes una foto o archivo y un comentario. Sirve para todo.',
  moduloRegistroActividad =>
    'Charlas y capacitaciones, con asistentes y firma.',
  'VISITA_R003' => 'Visita técnica completa, con observaciones y fotos.',
  'VISITA_R004' => 'Revisión de extintores.',
  'VISITA_ACTIVIDADES_VEHICULOS' => 'Revisión de vehículos livianos.',
  'AST' => 'Análisis Seguro de Trabajo.',
  _ => '',
};

/// Cuándo toca, en palabras: "Todos los meses", "En mar, jun, sep y dic",
/// "Trimestral, desde mar 2027".
String cuandoToca(List<int> plan, int claveInicio, [Frecuencia? f]) {
  final meses = [
    for (var i = 0; i < plan.length; i++)
      if (plan[i] > 0) i,
  ];
  if (meses.isEmpty) return 'Sin meses asignados';
  String corto(int i) => mesesCortos[(claveInicio + i) % 12].toLowerCase();
  String conAnio(int i) => '${corto(i)} ${anioDe(claveInicio + i)}';
  if (f == Frecuencia.unica) return 'Una vez, en ${conAnio(meses.first)}';
  if (f != null) {
    return f.cadaMeses > 1
        ? '${f.etiqueta}, desde ${conAnio(meses.first)}'
        : f.etiqueta;
  }
  final veces = {for (final i in meses) plan[i]};
  final n = veces.length > 1
      ? ' (${meses.fold(0, (s, i) => s + plan[i])} veces en total)'
      : veces.first > 1
      ? ' (${veces.first} veces al mes)'
      : '';
  if (meses.length == plan.length && meses.length > 1) {
    return 'Todos los meses$n';
  }
  if (meses.length == 1) return 'En ${conAnio(meses.first)}$n';
  if (meses.length > 6) return 'En ${meses.length} meses$n';
  final l = [for (final i in meses) corto(i)];
  return 'En ${l.sublist(0, l.length - 1).join(', ')} y ${l.last}$n';
}

/// Actividades según lo que hay que hacer, cada una con el mes que se abre.
typedef PorHacer = ({
  List<(TareaPrograma, int)> atrasadas,
  List<(TareaPrograma, int)> ahora,
  List<(TareaPrograma, int)> despues,
  List<(TareaPrograma, int)> hechas,
});

/// Si [texto] contiene [busqueda], sin importar tildes ni mayúsculas.
bool contieneTexto(String texto, String busqueda) =>
    _sinTildes(texto).contains(_sinTildes(busqueda.trim()));

class Programa {
  final String id;
  final String clienteNombre;
  final String? clienteEmpresaId;
  final DateTime fechaInicio;
  final DateTime fechaFin;
  final String nombre;
  final String codigo;
  final String version;
  final DateTime? fechaDocumento;
  final String elaboradoPor;
  final String origen;
  final String visibilidad;
  final String? createdBy;
  final String? updatedBy;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<TareaPrograma> tareas;
  String? creadoPorNombre;
  String? modificadoPorNombre;
  String? clienteEmpresaNombre;
  Importacion? ultimaImportacion;
  int cargasExcel = 0;

  /// Para pruebas: fija "hoy".
  final DateTime? hoyFijo;

  Programa({
    required this.id,
    required this.clienteNombre,
    required this.clienteEmpresaId,
    required this.fechaInicio,
    required this.fechaFin,
    required this.nombre,
    required this.codigo,
    required this.version,
    required this.fechaDocumento,
    required this.elaboradoPor,
    required this.origen,
    required this.visibilidad,
    required this.createdBy,
    this.updatedBy,
    required this.createdAt,
    required this.updatedAt,
    required this.tareas,
    this.hoyFijo,
  });

  /// Programa todavía sin guardar, para armar sus actividades.
  factory Programa.borrador({
    required String cliente,
    required DateTime inicio,
    required DateTime fin,
    List<TareaPrograma>? tareas,
  }) => Programa(
    id: '',
    clienteNombre: cliente,
    clienteEmpresaId: null,
    fechaInicio: inicio,
    fechaFin: fin,
    nombre: '',
    codigo: '',
    version: '',
    fechaDocumento: null,
    elaboradoPor: '',
    origen: 'MANUAL',
    visibilidad: 'TODAS',
    createdBy: null,
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
    tareas: tareas ?? [],
  );

  factory Programa.fromMap(Map<String, dynamic> m, {DateTime? hoy}) {
    final inicio = DateTime.parse(m['fecha_inicio'] as String);
    final fin = DateTime.parse(m['fecha_fin'] as String);
    final claveInicio = claveDe(inicio);
    final n = claveDe(fin) - claveInicio + 1;
    final tareas = [
      for (final t in (m['cronograma_tareas'] as List? ?? const []))
        TareaPrograma.fromMap(
          Map<String, dynamic>.from(t as Map),
          claveInicio: claveInicio,
          nMeses: n < 1 ? 1 : n,
        ),
    ]..sort((a, b) => a.orden.compareTo(b.orden));
    return Programa(
      id: m['id'] as String,
      clienteNombre: m['cliente_nombre'] as String? ?? '',
      clienteEmpresaId: m['cliente_empresa_id'] as String?,
      fechaInicio: inicio,
      fechaFin: fin,
      nombre: m['nombre'] as String? ?? 'Programa de trabajo',
      codigo: m['codigo'] as String? ?? '',
      version: m['version'] as String? ?? '',
      fechaDocumento: DateTime.tryParse(m['fecha_documento'] as String? ?? ''),
      elaboradoPor: m['elaborado_por'] as String? ?? '',
      origen: m['origen'] as String? ?? 'MANUAL',
      visibilidad: m['visibilidad'] as String? ?? 'TODAS',
      createdBy: m['created_by'] as String?,
      updatedBy: m['updated_by'] as String?,
      createdAt:
          DateTime.tryParse(m['created_at'] as String? ?? '')?.toLocal() ??
          DateTime.now(),
      updatedAt:
          DateTime.tryParse(m['updated_at'] as String? ?? '')?.toLocal() ??
          DateTime.now(),
      tareas: tareas,
      hoyFijo: hoy,
    );
  }

  int get claveInicio => claveDe(fechaInicio);
  int get claveFin => claveDe(fechaFin);
  int get nMeses {
    final n = claveFin - claveInicio + 1;
    return n < 1 ? 1 : n;
  }

  /// Clave del mes [i] del programa.
  int clave(int i) => claveInicio + i;

  /// Claves de todos los meses del período.
  List<int> get claves => [for (var i = 0; i < nMeses; i++) clave(i)];

  /// "Sep 2026 – Oct 2027".
  String get periodo =>
      '${mesesCortos[claveInicio % 12]} ${anioDe(claveInicio)} – '
      '${mesesCortos[claveFin % 12]} ${anioDe(claveFin)}';

  DateTime get _hoy => hoyFijo ?? DateTime.now();

  bool get terminado => _hoy.isAfter(fechaFin.add(const Duration(days: 1)));
  bool get porComenzar => _hoy.isBefore(fechaInicio);

  String get iniciales {
    final partes = clienteNombre
        .split(' ')
        .where((p) => p.isNotEmpty && p.toLowerCase() != 'empresa')
        .toList();
    if (partes.isEmpty) return '?';
    if (partes.length == 1) {
      final w = partes.first;
      return w.substring(0, w.length < 2 ? w.length : 2).toUpperCase();
    }
    return (partes[0][0] + partes[1][0]).toUpperCase();
  }

  /// Mes "en curso" (índice en el período): -1 si el programa todavía no
  /// empieza (nada vencido) y [nMeses] si ya pasó el último mes (todos los
  /// meses vencieron).
  int get mesActual {
    final i = claveDe(_hoy) - claveInicio;
    if (i < 0) return -1;
    if (i >= nMeses) return nMeses;
    return i;
  }

  /// Mes que se muestra por defecto.
  int get mesVista => mesActual.clamp(0, nMeses - 1);

  int planMes(int i) =>
      i < 0 || i >= nMeses ? 0 : tareas.fold(0, (s, t) => s + t.plan[i]);
  num realMes(int i) => i < 0 || i >= nMeses
      ? 0
      : tareas.fold<num>(0, (s, t) => s + t._realTope(i));
  int planHasta(int i) => tareas.fold(0, (s, t) => s + t.planHasta(i));
  num realHasta(int i) => tareas.fold<num>(0, (s, t) => s + t.realHasta(i));

  /// Planificado y realizado del mes con clave [c] (0 fuera del período).
  int planClave(int c) => planMes(c - claveInicio);
  num realClave(int c) => realMes(c - claveInicio);

  List<int> get planPorMes => [for (var i = 0; i < nMeses; i++) planMes(i)];
  List<num> get realPorMes => [for (var i = 0; i < nMeses; i++) realMes(i)];

  /// Cumplimiento a la fecha: realizado ÷ planificado hasta el mes actual
  /// (incluido). Null si todavía no vence nada. Forma "total"; la del Excel
  /// promedia por actividad (pregunta abierta para el tío).
  double? get cumplimiento {
    final p = planHasta(mesActual);
    return p == 0 ? null : realHasta(mesActual) / p;
  }

  /// Actividades con algún mes pasado sin completar (cada una cuenta 1,
  /// aunque le falten varios meses).
  int get atrasadas =>
      actividades.where((t) => t.atrasadas(mesActual) > 0).length;

  /// Las actividades ordenadas por lo que hay que hacer hoy. Una actividad
  /// puede estar atrasada y además tocar ahora: son dos cosas por hacer y
  /// sale en las dos listas. Una sin nada pendiente ni por venir no sale.
  PorHacer get porHacer {
    final m = mesActual;
    final atrasadas = <(TareaPrograma, int)>[];
    final ahora = <(TareaPrograma, int)>[];
    final despues = <(TareaPrograma, int)>[];
    final hechas = <(TareaPrograma, int)>[];
    for (final t in actividades) {
      final faltan = t.mesesAtrasados(m);
      if (faltan.isNotEmpty) atrasadas.add((t, faltan.first));
      if (m >= 0 && m < nMeses && t.plan[m] > 0) {
        if (!t.hechaAhora(m, m, hoy: _hoy)) {
          ahora.add((t, m));
        } else if (t.esDiaria &&
            !t.hechaHoy(m, hoy: _hoy) &&
            t.realEn(m) < t.plan[m]) {
          despues.add((t, m)); // Hoy no corresponde: no es "hecha".
        } else {
          hechas.add((t, m));
        }
      } else if (faltan.isEmpty) {
        final prox = t.proximoMes(m);
        if (prox != null) despues.add((t, prox));
      }
    }
    // Por mes; a igual mes, el orden del programa (List.sort no es estable).
    List<(TareaPrograma, int)> porMes(List<(TareaPrograma, int)> l) => [
      for (var i = 0; i < nMeses; i++) ...l.where((x) => x.$2 == i),
    ];
    return (
      atrasadas: porMes(atrasadas),
      ahora: ahora,
      despues: porMes(despues),
      hechas: hechas,
    );
  }

  /// "31 de diciembre": último día para lo que toca en el mes [i].
  String limiteDe(int i) {
    final c = clave(i);
    final finMes = DateTime(anioDe(c), mesDe(c) + 1, 0);
    final d = fechaFin.isBefore(finMes) ? fechaFin : finMes;
    return '${d.day} de ${mesesLargos[d.month - 1].toLowerCase()}';
  }

  /// "marzo", o "marzo de 2027" si no es de este año.
  String mesEnFrase(int i) {
    final c = clave(i);
    final mes = mesesLargos[c % 12].toLowerCase();
    return anioDe(c) == _hoy.year ? mes : '$mes de ${anioDe(c)}';
  }

  /// "septiembre, octubre y diciembre"; con más de 3, "… y 2 más".
  String mesesEnFrase(List<int> meses) {
    final n = [for (final i in meses.take(3)) mesEnFrase(i)];
    if (meses.length > 3) return '${n.join(', ')} y ${meses.length - 3} más';
    if (n.length < 2) return n.join();
    return '${n.sublist(0, n.length - 1).join(', ')} y ${n.last}';
  }

  /// Una actividad en palabras: "Cada 3 meses · 2 de 4 hechas".
  String resumenDe(TareaPrograma t) {
    if (t.totalPlan == 0) return 'Sin meses asignados';
    final f = t.frecuencia;
    final m = mesActual;
    final String avance;
    if (!t.esDiaria) {
      final hechas = t.realHasta(t.nMeses - 1);
      avance = t.totalPlan == 1
          ? (hechas >= 1 ? 'Hecha' : 'Sin hacer')
          : '${cifra(hechas)} de ${t.totalPlan} hechas';
    } else if (m >= 0 && m < nMeses && t.plan[m] > 0) {
      avance =
          '${t.diasContadosEn(m)} de ${t.diasExigiblesEn(m)} días este mes';
    } else {
      avance = '';
    }
    return [
      if (f != null)
        f.cadaMeses > 1 && f.cadaMeses < 12
            ? 'Cada ${f.cadaMeses} meses'
            : f.etiqueta,
      if (avance.isNotEmpty) avance,
    ].join(' · ');
  }

  /// Actividades que se realizan (sin los grupos, que solo agrupan).
  List<TareaPrograma> get actividades =>
      tareas.where((t) => !t.esGrupo).toList();
  List<TareaPrograma> get grupos => tareas.where((t) => t.esGrupo).toList();

  /// Subtareas de un grupo, en orden.
  List<TareaPrograma> subtareasDe(String? grupoId) => grupoId == null
      ? const []
      : tareas.where((t) => t.padreId == grupoId && !t.esGrupo).toList();

  /// Planificado y realizado por mes de un grupo: suma de sus subtareas (lo
  /// realizado de más en una subtarea no compensa a otra).
  (List<int> plan, List<num> real) avanceGrupo(String? grupoId) {
    final subs = subtareasDe(grupoId);
    return (
      [for (var i = 0; i < nMeses; i++) subs.fold(0, (s, t) => s + t.plan[i])],
      [
        for (var i = 0; i < nMeses; i++)
          subs.fold<num>(0, (s, t) => s + t._realTope(i)),
      ],
    );
  }

  /// Grupo de una subtarea (null si es suelta o el grupo ya no existe).
  TareaPrograma? grupoDe(TareaPrograma t) {
    if (t.padreId == null) return null;
    for (final g in tareas) {
      if (g.id == t.padreId && g.esGrupo) return g;
    }
    return null;
  }

  int get totalCumplimientos =>
      tareas.fold(0, (s, t) => s + t.cumplimientos.length);

  int get totalPlan => tareas.fold(0, (s, t) => s + t.totalPlan);

  (TareaPrograma, int)? get proxima {
    for (var i = mesActual + 1; i < nMeses; i++) {
      for (final t in tareas) {
        if (t.plan[i] > 0) return (t, i);
      }
    }
    return null;
  }

  /// Cuántas metas y registros quedarían fuera si el período cambia a
  /// [inicio]..[fin] (no se borran: dejan de contar).
  (int metas, int registros) fueraDe(DateTime inicio, DateTime fin) {
    final a = claveDe(inicio), b = claveDe(fin);
    var metas = 0, registros = 0;
    for (final t in tareas) {
      for (var i = 0; i < t.nMeses; i++) {
        final c = t.clave(i);
        if (t.plan[i] > 0 && (c < a || c > b)) metas++;
      }
      for (final c in t.cumplimientos) {
        if (c.clave < a || c.clave > b) registros++;
      }
    }
    return (metas, registros);
  }
}

const mesesCortos = [
  'Ene',
  'Feb',
  'Mar',
  'Abr',
  'May',
  'Jun',
  'Jul',
  'Ago',
  'Sep',
  'Oct',
  'Nov',
  'Dic',
];

const mesesLargos = [
  'Enero',
  'Febrero',
  'Marzo',
  'Abril',
  'Mayo',
  'Junio',
  'Julio',
  'Agosto',
  'Septiembre',
  'Octubre',
  'Noviembre',
  'Diciembre',
];

String fechaCorta(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}-${d.month.toString().padLeft(2, '0')}-${d.year}';

String fechaHora(DateTime d) =>
    '${fechaCorta(d)} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// AAAA-MM-DD para Supabase (columnas date).
String fechaIso(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

// ------------------------------------------------------------------ Historial

/// Una fila de `cronograma_cambios` (la escriben triggers de Supabase).
class CambioPrograma {
  final String accion;
  final Map<String, dynamic> detalle;
  final String? usuarioId;
  final DateTime fecha;
  String? usuarioNombre;

  CambioPrograma({
    required this.accion,
    required this.detalle,
    required this.usuarioId,
    required this.fecha,
    this.usuarioNombre,
  });

  factory CambioPrograma.fromMap(Map<String, dynamic> m) => CambioPrograma(
    accion: m['accion'] as String? ?? '',
    detalle: (m['detalle'] as Map?)?.cast<String, dynamic>() ?? const {},
    usuarioId: m['usuario_id'] as String?,
    fecha: DateTime.parse(m['created_at'] as String).toLocal(),
  );

  String get descripcion => describirCambio(accion, detalle);
}

const _camposCambio = <String, String>{
  'cliente_nombre': 'cliente',
  'cliente_empresa_id': 'empresa vinculada',
  'fecha_inicio': 'inicio',
  'fecha_fin': 'término',
  'nombre': 'nombre',
  'codigo': 'código',
  'version': 'versión',
  'fecha_documento': 'fecha del documento',
  'elaborado_por': 'elaborado por',
  'visibilidad': 'quién lo ve',
  'numero': 'N°',
  'tipo_actividad': 'tipo',
  'tipo_cierre': 'dónde se registra',
  'modulo_key': 'módulo',
  'responsable_texto': 'responsable',
  'expuestos': 'dirigido a',
  'evidencia_esperada': 'evidencia esperada',
  'fecha_programada': 'fecha programada',
  'detalle': 'detalle',
  'tarea_padre_id': 'grupo',
  'frecuencia': 'frecuencia',
  'dias_semana': 'días que corresponden',
};

String _valorCambio(String campo, dynamic v) {
  if (v == null || (v is String && v.trim().isEmpty)) return '(vacío)';
  final s = '$v';
  switch (campo) {
    case 'fecha_inicio':
    case 'fecha_fin':
    case 'fecha_documento':
    case 'fecha_programada':
      final d = DateTime.tryParse(s);
      return d == null ? s : fechaCorta(d);
    case 'tipo_actividad':
      return TipoActividad.de(s).etiqueta;
    case 'tipo_cierre':
      return s == TipoCierre.modulo.valor ? 'Módulo' : 'Evidencia';
    case 'modulo_key':
      return destinosPrograma[s] ?? s;
    case 'frecuencia':
      return Frecuencia.de(s)?.etiqueta ?? s;
    case 'dias_semana':
      return DiasSemana.de(int.tryParse(s)).etiqueta;
    case 'visibilidad':
      return s == 'RESTRINGIDA' ? 'Restringido' : 'Todas';
    default:
      return s.length > 40 ? '${s.substring(0, 40)}…' : s;
  }
}

/// Lista legible de campos cambiados: "inicio: 1 sep 2026 → 1 oct 2026".
String _camposCambiados(Map<String, dynamic> d) {
  final partes = <String>[];
  for (final e in d.entries) {
    final etiqueta = _camposCambio[e.key] ?? e.key;
    final v = (e.value as Map?) ?? const {};
    // Ids y textos largos: solo se nombra el campo.
    if (e.key == 'cliente_empresa_id' ||
        e.key == 'detalle' ||
        e.key == 'tarea_padre_id') {
      partes.add(etiqueta);
    } else {
      partes.add(
        '$etiqueta: ${_valorCambio(e.key, v['antes'])} → '
        '${_valorCambio(e.key, v['despues'])}',
      );
    }
  }
  return partes.join(' · ');
}

/// Texto para el historial a partir de la acción y su detalle.
String describirCambio(String accion, Map<String, dynamic> d) {
  final actividad = '«${d['actividad'] ?? 'actividad'}»';
  switch (accion) {
    case 'PROGRAMA_CREADO':
      final i = DateTime.tryParse('${d['fecha_inicio']}');
      final f = DateTime.tryParse('${d['fecha_fin']}');
      return i == null || f == null
          ? 'Creó el programa'
          : 'Creó el programa (${fechaCorta(i)} – ${fechaCorta(f)})';
    case 'PROGRAMA_MODIFICADO':
      return 'Modificó el programa: ${_camposCambiados(d)}';
    case 'PROGRAMA_ELIMINADO':
      return 'Eliminó el programa';
    case 'ACTIVIDAD_AGREGADA':
      return 'Agregó la actividad $actividad';
    case 'ACTIVIDAD_MODIFICADA':
      final campos = (d['campos'] as Map?)?.cast<String, dynamic>() ?? const {};
      return 'Modificó $actividad: ${_camposCambiados(campos)}';
    case 'ACTIVIDAD_ELIMINADA':
      return 'Eliminó la actividad $actividad';
    case 'META_CAMBIADA':
      final anio = (d['anio'] as num?)?.toInt();
      final mes = (d['mes'] as num?)?.toInt();
      final cuando = anio == null || mes == null
          ? ''
          : ' en ${nombreMes(claveMes(anio, mes))}';
      return '$actividad$cuando: de ${d['antes']} a ${d['despues']} veces';
    case 'EXCEL_CARGADO':
      final reemplazo = d['reemplazo'] == true
          ? ' y reemplazó las actividades anteriores'
          : '';
      return 'Cargó el Excel ${d['archivo'] ?? ''} '
          '(${d['filas'] ?? 0} actividades)$reemplazo';
    default:
      return accion;
  }
}

/// Una parte del detalle de una actividad: "Áreas (3): a, b, c" →
/// etiqueta "Áreas" y valores [a, b, c]. Etiqueta vacía = texto libre.
class SeccionDetalle {
  final String etiqueta;
  final List<String> valores;
  const SeccionDetalle(this.etiqueta, this.valores);

  bool get esArea => _sinTildes(etiqueta).startsWith('AREA');
  bool get esPeligro =>
      RegExp(r'^(PELIGRO|RIESGO)').hasMatch(_sinTildes(etiqueta));
}

/// Separa el detalle que arma la carga del Excel ("Área: X · Peligros: a; b ·
/// Línea: L1") en secciones, para mostrarlo ordenado. Las áreas vienen
/// separadas por ", " y los peligros por "; " (ver `lector_pgr.dart`). Un
/// detalle escrito a mano sin "Etiqueta:" queda como texto libre.
List<SeccionDetalle> seccionesDetalle(String detalle) {
  // Etiqueta: sin dígitos, hasta 5 palabras y ": " con espacio después, para
  // no confundir "a las 10:30" o "http://..." con una etiqueta.
  final etiquetado = RegExp(
    r'^([^:\d\n]{1,40}?)(?:\s*\(\d+\))?\s*:\s+(.+)$',
    dotAll: true,
  );
  final secciones = <SeccionDetalle>[];
  for (final parte in detalle.split(' · ')) {
    final t = parte.trim();
    if (t.isEmpty) continue;
    final m = etiquetado.firstMatch(t);
    if (m == null || m.group(1)!.trim().split(RegExp(r'\s+')).length > 5) {
      secciones.add(SeccionDetalle('', [t]));
      continue;
    }
    var etiqueta = m.group(1)!.trim();
    // Encabezados del Excel en mayúsculas ("TIPO DE ACCIDENTE") → "Tipo de accidente".
    if (etiqueta == etiqueta.toUpperCase()) {
      etiqueta = etiqueta[0] + etiqueta.substring(1).toLowerCase();
    }
    final valor = m.group(2)!.trim();
    final s = SeccionDetalle(etiqueta, const []);
    final valores = s.esArea
        ? valor.split(', ')
        : s.esPeligro
        ? valor.split('; ')
        : [valor];
    secciones.add(
      SeccionDetalle(etiqueta, [
        for (final v in valores)
          if (v.trim().isNotEmpty) v.trim(),
      ]),
    );
  }
  return secciones;
}
