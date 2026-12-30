// Lee un Excel de programa de trabajo. Acepta dos formas:
//
// 1. MATRIZ (el PGR del tío, excel/ANALISIS_EXCEL.md): una fila con los meses
//    ENE..DIC, columnas N°/ACTIVIDAD/RESPONSABLE/EXPUESTOS/EVIDENCIA y, por
//    actividad, una fila "Planificado" y otra "Realizado". Sin esas etiquetas,
//    cada fila se lee como planificado.
// 2. FILAS (como el programa de San Agustín): una fila por actividad con su
//    FECHA PROGRAMADA (o MES), y opcionalmente FECHA REALIZADA / ESTADO.
//
// En ambas se reconocen las columnas opcionales TIPO y REGISTRO EN APP
// (MENSAJE_TIO_COLUMNAS_EXCEL.md) y, en el encabezado del documento, FECHA
// INICIO y FECHA TÉRMINO del período. El tipo y el destino que no vengan se
// proponen por palabra clave; todo queda editable en la vista previa.

import 'dart:typed_data';

import '../domain/programa.dart';
import 'lector_xlsx.dart';

/// Una acción de una fila que junta varias (se carga como subtarea del grupo).
class ParteFila {
  final String nombre;
  final TipoActividad tipo;
  final String tipoDesconocido;
  final String? destino;
  final bool destinoDelExcel;
  final String destinoDesconocido;

  /// Su línea de FRECUENCIA; null = la de la fila.
  final Frecuencia? frecuencia;

  /// Solo al agrupar por tipo: los de la medida (null = los de la fila).
  final String? expuestos;
  final String? detalle;
  final String? responsable;
  final String? evidencia;

  const ParteFila({
    required this.nombre,
    required this.tipo,
    this.tipoDesconocido = '',
    required this.destino,
    required this.destinoDelExcel,
    this.destinoDesconocido = '',
    this.frecuencia,
    this.expuestos,
    this.detalle,
    this.responsable,
    this.evidencia,
    this.revisada = false,
  });

  /// Alguien la revisó en la vista previa: ya no se muestra como dudosa.
  final bool revisada;

  /// La parte corregida en la vista previa. [destino] es un registro (nombre
  /// del campo) para poder pasar null = foto o archivo.
  ParteFila corregida({
    String? nombre,
    TipoActividad? tipo,
    (String?,)? destino,
  }) => ParteFila(
    nombre: nombre ?? this.nombre,
    tipo: tipo ?? this.tipo,
    destino: destino == null ? this.destino : destino.$1,
    destinoDelExcel: true,
    frecuencia: frecuencia,
    expuestos: expuestos,
    detalle: detalle,
    responsable: responsable,
    evidencia: evidencia,
    revisada: true,
  );
}

/// Tipo y destino de una parte. [textoTipo] y [textoDestino] son su pedazo de
/// las celdas TIPO y REGISTRO EN APP (vacío si no se pudieron repartir).
ParteFila parteDeFila(
  String nombre, {
  String textoTipo = '',
  String textoDestino = '',
  Frecuencia? frecuencia,
}) {
  final tipoExcel = tipoPorTexto(textoTipo);
  final tipo = tipoExcel ?? detectarTipo(nombre);
  final (ok, modulo) = destinoPorTexto(textoDestino);
  return ParteFila(
    nombre: nombre,
    tipo: tipo,
    tipoDesconocido: textoTipo.isNotEmpty && tipoExcel == null ? textoTipo : '',
    destino: ok ? modulo : destinoPorTipo(tipo, nombre),
    destinoDelExcel: ok,
    destinoDesconocido: textoDestino.isNotEmpty && !ok ? textoDestino : '',
    frecuencia: frecuencia,
  );
}

/// La más frecuente (Semanal antes que Mensual); en empate, la que no es
/// Mensual, que es el valor por defecto. Null si no hay ninguna.
Frecuencia? masFrecuente(Iterable<Frecuencia?> frecuencias) {
  Frecuencia? mejor;
  for (final f in frecuencias.whereType<Frecuencia>()) {
    if (mejor == null ||
        f.porMes > mejor.porMes ||
        (f.porMes == mejor.porMes && mejor == Frecuencia.mensual)) {
      mejor = f;
    }
  }
  return mejor;
}

/// Pedazos de una celda TIPO o REGISTRO EN APP con un valor por acción.
List<String> _partirCelda(String texto) => texto
    .split(RegExp(r'[\n/;+]'))
    .map((t) => t.trim())
    .where((t) => t.isNotEmpty)
    .toList();

class FilaPgr {
  /// Fila del Excel (para los avisos).
  final int fila;
  final int? numero;
  final String nombre;
  final TipoActividad tipo;

  /// Texto de la columna TIPO que no se reconoció (vacío si se reconoció o no venía).
  final String tipoDesconocido;
  final String? destino;

  /// El destino vino del Excel (REGISTRO EN APP o EVIDENCIA vieja) y no es propuesto.
  final bool destinoDelExcel;

  /// Texto de REGISTRO EN APP que no se reconoció.
  final String destinoDesconocido;
  final String responsable;
  final String expuestos;
  final String evidencia;
  final String detalle;

  /// Veces por mes calendario (enero = 0). En el formato FILAS, el mes de la fecha.
  final List<int> plan;
  final List<int> real;
  final DateTime? fechaProgramada;
  final DateTime? fechaRealizada;

  /// Mes escrito en la columna MES (formato FILAS), como clave; null si no venía.
  final int? mesTexto;

  /// Si la actividad junta varias acciones (dividirAcciones), cada una; se
  /// carga como grupo con subtareas salvo que se pida no separarla.
  final List<ParteFila> partes;

  /// Texto de la columna PELIGRO o RIESGO, para nombrar el grupo.
  final String peligro;

  /// Columna FRECUENCIA (null si no venía o no se reconoció). Si la fila no
  /// trae meses marcados, las metas se generan con ella en todo el período.
  final Frecuencia? frecuencia;

  /// Texto de FRECUENCIA que no se reconoció.
  final String frecuenciaDesconocida;

  const FilaPgr({
    required this.fila,
    required this.numero,
    required this.nombre,
    required this.tipo,
    this.tipoDesconocido = '',
    required this.destino,
    required this.destinoDelExcel,
    this.destinoDesconocido = '',
    required this.responsable,
    required this.expuestos,
    required this.evidencia,
    this.detalle = '',
    required this.plan,
    required this.real,
    this.fechaProgramada,
    this.fechaRealizada,
    this.mesTexto,
    this.partes = const [],
    this.peligro = '',
    this.frecuencia,
    this.frecuenciaDesconocida = '',
    this.mesesMarcados = false,
    this.area = '',
    this.revisada = false,
  });

  /// Alguien la revisó en la vista previa: ya no se muestra como dudosa.
  final bool revisada;

  /// La fila corregida en la vista previa ([destino]: ver [ParteFila]).
  FilaPgr corregida({
    String? nombre,
    TipoActividad? tipo,
    (String?,)? destino,
    List<ParteFila>? partes,
  }) {
    // Cambiar solo las partes no da por revisada la fila.
    final soloPartes = partes != null;
    return FilaPgr(
      fila: fila,
      numero: numero,
      nombre: nombre ?? this.nombre,
      tipo: tipo ?? this.tipo,
      tipoDesconocido: soloPartes ? tipoDesconocido : '',
      destino: destino == null ? this.destino : destino.$1,
      destinoDelExcel: soloPartes ? destinoDelExcel : true,
      destinoDesconocido: soloPartes ? destinoDesconocido : '',
      responsable: responsable,
      expuestos: expuestos,
      evidencia: evidencia,
      detalle: detalle,
      plan: plan,
      real: real,
      fechaProgramada: fechaProgramada,
      fechaRealizada: fechaRealizada,
      mesTexto: mesTexto,
      partes: partes ?? this.partes,
      peligro: peligro,
      frecuencia: frecuencia,
      frecuenciaDesconocida: frecuenciaDesconocida,
      mesesMarcados: mesesMarcados,
      area: area,
      revisada: soloPartes ? revisada : true,
    );
  }

  /// Formato MATRIZ con algún mes marcado: mandan los meses, no la frecuencia.
  final bool mesesMarcados;

  /// Columna ÁREA (matriz IPER); en celdas combinadas, la de la fila de arriba.
  final String area;

  /// Las metas se generan con la frecuencia en todo el período.
  bool get metasPorFrecuencia => frecuencia != null && !mesesMarcados;

  /// Nombre del grupo cuando la fila se separa en subtareas: el área y el
  /// peligro o riesgo si el Excel los trae; si no, la primera acción
  /// "(+N acciones)".
  String get nombreGrupo => peligro.isNotEmpty
      ? (area.isEmpty ? peligro : '${comoTitulo(area)} · $peligro')
      : partes.isEmpty
      ? nombre
      : '${partes.first.nombre} (+${partes.length - 1} '
            '${partes.length == 2 ? 'acción' : 'acciones'})';

  /// La fila como una de sus partes (subtarea): su nombre, tipo, destino y
  /// frecuencia; los meses y lo realizado, los de la fila. [suelta]: ya no va
  /// en un grupo, así que conserva el detalle de la fila.
  FilaPgr paraParte(ParteFila pt, {bool suelta = false}) => FilaPgr(
    fila: fila,
    numero: numero,
    nombre: pt.nombre,
    tipo: pt.tipo,
    tipoDesconocido: pt.tipoDesconocido,
    destino: pt.destino,
    destinoDelExcel: pt.destinoDelExcel,
    destinoDesconocido: pt.destinoDesconocido,
    responsable: pt.responsable ?? responsable,
    expuestos: pt.expuestos ?? expuestos,
    evidencia: pt.evidencia ?? evidencia,
    detalle: pt.detalle ?? (suelta ? detalle : ''),
    plan: plan,
    real: real,
    fechaProgramada: fechaProgramada,
    fechaRealizada: fechaRealizada,
    mesTexto: mesTexto,
    frecuencia: mesesMarcados ? null : (pt.frecuencia ?? frecuencia),
    mesesMarcados: mesesMarcados,
    area: area,
    revisada: pt.revisada,
  );

  int get totalPlan => plan.fold(0, (a, b) => a + b);
  int get totalReal => real.fold(0, (a, b) => a + b);
}

enum FormatoHoja { matriz, filas }

class HojaPgr {
  final String hoja;
  final FormatoHoja formato;
  final String titulo;
  final String codigo;
  final String version;
  final DateTime? fecha;
  final String elaboradoPor;

  /// Período escrito en el encabezado (FECHA INICIO / FECHA TÉRMINO).
  final DateTime? fechaInicio;
  final DateTime? fechaFin;
  final List<FilaPgr> filas;
  final int omitidas;
  final List<String> avisos;

  /// La actividad sale de la columna MEDIDA DE CONTROL (matriz IPER): una
  /// fila por peligro, con medidas que se repiten entre filas.
  final bool esIper;
  const HojaPgr({
    required this.hoja,
    this.formato = FormatoHoja.matriz,
    required this.titulo,
    required this.codigo,
    required this.version,
    required this.fecha,
    required this.elaboradoPor,
    this.fechaInicio,
    this.fechaFin,
    required this.filas,
    required this.omitidas,
    required this.avisos,
    this.esIper = false,
  });

  /// La misma hoja con otras filas (una forma de carga) y avisos extra.
  HojaPgr conFilas(List<FilaPgr> nuevas, {List<String> masAvisos = const []}) =>
      HojaPgr(
        hoja: hoja,
        formato: formato,
        titulo: titulo,
        codigo: codigo,
        version: version,
        fecha: fecha,
        elaboradoPor: elaboradoPor,
        fechaInicio: fechaInicio,
        fechaFin: fechaFin,
        filas: nuevas,
        omitidas: omitidas,
        avisos: [...avisos, ...masAvisos],
        esIper: esIper,
      );

  int get totalPlan => filas.fold(0, (s, f) => s + f.totalPlan);
  int get totalReal => filas.fold(0, (s, f) => s + f.totalReal);

  /// "Programa de Gestión de Riesgos" (sin el año del título).
  String get nombreSinAnio {
    final t = titulo
        .replaceAll(
          RegExp(r'\s*\b(19|20)\d{2}\b(\s*[-–/]\s*(19|20)\d{2})?\s*'),
          ' ',
        )
        .trim();
    if (t.isEmpty) return 'Programa de trabajo';
    return t[0].toUpperCase() + t.substring(1).toLowerCase();
  }

  /// El período está escrito en el Excel (FECHA INICIO y FECHA TÉRMINO); si
  /// no, [periodo] es una suposición que hay que confirmar.
  bool get periodoEscrito =>
      fechaInicio != null &&
      fechaFin != null &&
      validarPeriodo(fechaInicio!, fechaFin!) == null;

  /// Período que propone el Excel: el del encabezado; si no, el de las fechas
  /// programadas (formato FILAS); si no, el año del título o de la fecha del
  /// documento (formato MATRIZ, año calendario). Null si no hay pistas.
  (DateTime, DateTime)? get periodo {
    if (periodoEscrito) return (fechaInicio!, fechaFin!);
    if (formato == FormatoHoja.filas) {
      final fechas = filas
          .map((f) => f.fechaProgramada)
          .whereType<DateTime>()
          .toList();
      if (fechas.isEmpty) return null;
      fechas.sort();
      final a = DateTime(fechas.first.year, fechas.first.month, 1);
      final b = DateTime(fechas.last.year, fechas.last.month + 1, 0);
      return validarPeriodo(a, b) == null ? (a, b) : null;
    }
    final m = RegExp(r'\b(20\d{2})\b').firstMatch(titulo);
    final anio = m != null ? int.parse(m.group(1)!) : fecha?.year;
    if (anio == null) return null;
    return (DateTime(anio, 1, 1), DateTime(anio, 12, 31));
  }
}

class LecturaExcel {
  final String archivo;
  final List<HojaPgr> hojas;
  final List<String> hojasIgnoradas;
  const LecturaExcel({
    required this.archivo,
    required this.hojas,
    required this.hojasIgnoradas,
  });

  /// La hoja con más actividades con nombre.
  HojaPgr? get mejor {
    if (hojas.isEmpty) return null;
    return hojas.reduce((a, b) => b.filas.length > a.filas.length ? b : a);
  }
}

const _meses = [
  'ENE',
  'FEB',
  'MAR',
  'ABR',
  'MAY',
  'JUN',
  'JUL',
  'AGO',
  'SEP',
  'OCT',
  'NOV',
  'DIC',
];

String _norm(String s) => s
    .trim()
    .toUpperCase()
    .replaceAll('Á', 'A')
    .replaceAll('É', 'E')
    .replaceAll('Í', 'I')
    .replaceAll('Ó', 'O')
    .replaceAll('Ú', 'U')
    .replaceAll('º', '°')
    .replaceAll(RegExp(r'\s+'), ' ');

/// "BODEGA INTERNA" → "Bodega interna"; un texto que no va todo en
/// mayúsculas queda igual.
String comoTitulo(String s) {
  final t = s.trim();
  if (t.isEmpty || t != t.toUpperCase()) return t;
  return t[0] + t.substring(1).toLowerCase();
}

/// Columnas que se reconocen en la fila de encabezado de la tabla.
enum _Col {
  numero,
  actividad,
  tipo,
  destino,
  responsable,
  expuestos,
  evidencia,
  fechaProgramada,
  fechaRealizada,
  mes,
  veces,
  frecuencia,
  estado,
  detalle,

  /// MEDIDA DE CONTROL (matriz IPER): manda sobre ACTIVIDAD/TAREA.
  medida,
  area,
}

_Col? _columna(String t) {
  if (t.isEmpty) return null;
  if (t == 'N°' ||
      t == 'N' ||
      t == 'NRO' ||
      t == 'NO' ||
      t == '#' ||
      t == 'ID') {
    return _Col.numero;
  }
  // "Tipo Medida de Control" no: empieza con TIPO.
  if (t.startsWith('MEDIDA DE CONTROL') || t.startsWith('MEDIDAS DE CONTROL')) {
    return _Col.medida;
  }
  if (t == 'AREA' || t == 'AREAS' || t.startsWith('AREA ')) return _Col.area;
  if (t.startsWith('ACTIVIDAD') ||
      t == 'TAREA' ||
      t == 'TAREAS' ||
      t == 'TEMA' ||
      t.startsWith('ACCION')) {
    return _Col.actividad;
  }
  if (t == 'TIPO' ||
      t.startsWith('TIPO ACTIVIDAD') ||
      t.startsWith('TIPO DE ACTIVIDAD')) {
    return _Col.tipo;
  }
  if (t.startsWith('REGISTRO EN APP') ||
      t.startsWith('REGISTRO APP') ||
      t == 'MODULO' ||
      t.startsWith('MODULO APP')) {
    return _Col.destino;
  }
  if (t.startsWith('RESPONSABLE')) return _Col.responsable;
  if (t.startsWith('EXPUESTO') || t.startsWith('DIRIGIDO')) {
    return _Col.expuestos;
  }
  if (t.startsWith('EVIDENCIA')) return _Col.evidencia;
  if (t.startsWith('FECHA PROGRAMADA') || t.startsWith('FECHA PLANIFICADA')) {
    return _Col.fechaProgramada;
  }
  if (t.startsWith('FECHA REALIZ') ||
      t == 'FECHA REAL' ||
      t.startsWith('FECHA EJECUCION')) {
    return _Col.fechaRealizada;
  }
  if (t == 'MES') return _Col.mes;
  if (t == 'VECES' || t.startsWith('VECES ')) return _Col.veces;
  if (t == 'ESTADO') return _Col.estado;
  // No "FRECUENCIA DE EXPOSICIÓN" ni similares de una matriz de riesgos.
  if (t == 'FRECUENCIA' ||
      t.startsWith('FRECUENCIA DE LA ACTIVIDAD') ||
      t.startsWith('FRECUENCIA ACTIVIDAD') ||
      t == 'PERIODICIDAD') {
    return _Col.frecuencia;
  }
  if (t.startsWith('LINEA') ||
      t.startsWith('MODALIDAD') ||
      t.startsWith('DURACION') ||
      t.startsWith('PELIGRO') ||
      t.startsWith('RIESGO')) {
    return _Col.detalle;
  }
  return null;
}

LecturaExcel leerExcelPgr(Uint8List bytes, String archivo) {
  final hojas = <HojaPgr>[];
  final ignoradas = <String>[];
  for (final h in leerXlsx(bytes)) {
    final pgr = _leerHoja(h);
    if (pgr == null) {
      ignoradas.add(h.nombre);
    } else {
      hojas.add(pgr);
    }
  }
  return LecturaExcel(
    archivo: archivo,
    hojas: hojas,
    hojasIgnoradas: ignoradas,
  );
}

/// Lee una hoja ya abierta (para tests); null si no es un programa.
HojaPgr? leerHojaPgr(HojaXlsx h) => _leerHoja(h);

HojaPgr? _leerHoja(HojaXlsx h) {
  // 1. Fila de meses (formato MATRIZ).
  int? filaMeses;
  final colMes = List<int?>.filled(12, null);
  for (var r = 1; r <= h.maxFila && filaMeses == null; r++) {
    final encontrados = List<int?>.filled(12, null);
    for (var c = 1; c <= h.maxColumna; c++) {
      final t = _norm(h.texto(r, c));
      if (t.isEmpty) continue;
      for (var m = 0; m < 12; m++) {
        if (t == _meses[m] || (t.length > 3 && t.startsWith(_meses[m]))) {
          encontrados[m] ??= c;
        }
      }
    }
    if (encontrados.where((c) => c != null).length >= 10) {
      filaMeses = r;
      for (var m = 0; m < 12; m++) {
        colMes[m] = encontrados[m];
      }
    }
  }

  // 2. Columnas de la tabla.
  final cols = <_Col, int>{};
  final colsDetalle = <int, String>{};
  int filaEncabezado;
  if (filaMeses != null) {
    filaEncabezado = filaMeses;
    for (var r = 1; r <= filaMeses; r++) {
      for (var c = 1; c <= h.maxColumna; c++) {
        final raw = h.texto(r, c);
        final col = _columna(_norm(raw));
        if (col == null) continue;
        if (col == _Col.detalle) {
          colsDetalle[c] = raw.trim();
        } else {
          cols[col] = c;
        }
        if (col == _Col.actividad || col == _Col.medida) filaEncabezado = r;
      }
    }
  } else {
    // Formato FILAS: una fila con ACTIVIDAD/TEMA y FECHA PROGRAMADA o MES.
    int? encontrada;
    for (var r = 1; r <= h.maxFila && encontrada == null; r++) {
      final enFila = <_Col, int>{};
      final detalle = <int, String>{};
      for (var c = 1; c <= h.maxColumna; c++) {
        final raw = h.texto(r, c);
        final col = _columna(_norm(raw));
        if (col == null) continue;
        if (col == _Col.detalle) {
          detalle[c] = raw.trim();
        } else {
          enFila[col] ??= c;
        }
      }
      if (enFila.containsKey(_Col.medida) ||
          (enFila.containsKey(_Col.actividad) &&
              (enFila.containsKey(_Col.fechaProgramada) ||
                  enFila.containsKey(_Col.mes) ||
                  enFila.containsKey(_Col.frecuencia)))) {
        encontrada = r;
        cols.addAll(enFila);
        colsDetalle.addAll(detalle);
      }
    }
    if (encontrada == null) return null;
    filaEncabezado = encontrada;
  }
  // Matriz IPER: la actividad es la medida de control (la TAREA es el
  // trabajo que se hace, no la actividad del programa). Su puesto de trabajo
  // va al lado del ÁREA, sin título: se lee como DIRIGIDO A.
  final esIper = cols.containsKey(_Col.medida);
  if (esIper) {
    cols[_Col.actividad] = cols[_Col.medida]!;
    final ca = cols[_Col.area];
    if (ca != null &&
        !cols.containsKey(_Col.expuestos) &&
        h.texto(filaEncabezado, ca + 1).trim().isEmpty) {
      cols[_Col.expuestos] = ca + 1;
    }
  }
  final colAct = cols[_Col.actividad];
  if (colAct == null) return null;
  final formato = filaMeses == null ? FormatoHoja.filas : FormatoHoja.matriz;

  // 3. Columna con "Planificado"/"Realizado" (solo MATRIZ).
  int? colEtiqueta;
  if (filaMeses != null) {
    for (var r = filaMeses + 1; r <= h.maxFila && colEtiqueta == null; r++) {
      for (var c = 1; c <= h.maxColumna; c++) {
        if (_norm(h.texto(r, c)).startsWith('PLANIFICAD')) {
          colEtiqueta = c;
          break;
        }
      }
    }
  }

  // 4. Encabezado del documento.
  String titulo = '', codigo = '', version = '', elaborado = '';
  DateTime? fecha, fechaInicio, fechaFin;
  String derecha(int r, int c) {
    for (var cc = c + 1; cc <= h.maxColumna; cc++) {
      final t = h.texto(r, cc);
      if (t.isNotEmpty) return t;
    }
    return '';
  }

  for (var r = 1; r <= h.maxFila; r++) {
    for (var c = 1; c <= h.maxColumna; c++) {
      final raw = h.texto(r, c);
      final t = _norm(raw);
      if (t.isEmpty) continue;
      final arriba = r < filaEncabezado;
      if (arriba && titulo.isEmpty && t.contains('PROGRAMA')) {
        titulo = raw;
      } else if (t == 'CODIGO' && codigo.isEmpty) {
        codigo = derecha(r, c);
      } else if (t == 'VERSION' && version.isEmpty) {
        version = derecha(r, c);
      } else if (arriba &&
          (t.startsWith('FECHA INICIO') || t.startsWith('FECHA DE INICIO')) &&
          fechaInicio == null) {
        fechaInicio = leerFecha(derecha(r, c));
      } else if (arriba &&
          (t.startsWith('FECHA TERMINO') ||
              t.startsWith('FECHA DE TERMINO') ||
              t.startsWith('FECHA FIN')) &&
          fechaFin == null) {
        fechaFin = leerFecha(derecha(r, c));
      } else if (arriba && t == 'FECHA' && fecha == null) {
        fecha = leerFecha(derecha(r, c));
      } else if (t.startsWith('ELABORADO POR') && elaborado.isEmpty) {
        elaborado = derecha(r, c);
      }
    }
  }

  // 5. Actividades.
  final filas = <FilaPgr>[];
  var omitidas = 0;
  final avisos = <String>[];
  var recortados = 0;
  List<int> leerMeses(int r) => [
    for (var m = 0; m < 12; m++)
      if (colMes[m] == null)
        0
      else
        () {
          final v = vecesEnMes(h.texto(r, colMes[m]!));
          if (v < 0 || v > maxVecesMes) recortados++;
          return v.clamp(0, maxVecesMes);
        }(),
  ];
  String celda(_Col col, int r) {
    final c = cols[col];
    return c == null ? '' : h.texto(r, c).trim();
  }

  // ÁREA en celdas combinadas: solo la primera fila trae el texto.
  var areaActual = '';
  // Filas de la matriz IPER sin FRECUENCIA (quedan Mensual).
  var sinFrecuencia = 0;
  for (var r = filaEncabezado + 1; r <= h.maxFila; r++) {
    if (filaMeses != null && r <= filaMeses) continue;
    final primera = _norm(h.texto(r, 1));
    if (primera.startsWith('CUMPLIMIENTO GENERAL') ||
        primera.startsWith('ELABORADO')) {
      break;
    }
    final textoArea = celda(_Col.area, r);
    if (textoArea.isNotEmpty) areaActual = textoArea;

    var plan = List<int>.filled(12, 0);
    var real = List<int>.filled(12, 0);
    DateTime? fechaProg, fechaReal;
    int? mesTexto;
    if (formato == FormatoHoja.matriz) {
      final etiqueta = colEtiqueta == null
          ? ''
          : _norm(h.texto(r, colEtiqueta));
      final esPlan = colEtiqueta == null
          ? h.texto(r, colAct).isNotEmpty || leerMeses(r).any((v) => v > 0)
          : etiqueta.startsWith('PLANIFICAD');
      if (!esPlan) continue;
      plan = leerMeses(r);
      if (colEtiqueta != null &&
          r + 1 <= h.maxFila &&
          _norm(h.texto(r + 1, colEtiqueta)).startsWith('REALIZAD')) {
        real = leerMeses(r + 1);
      }
    } else {
      final nombre = h.texto(r, colAct).trim();
      final textoFecha = celda(_Col.fechaProgramada, r);
      final textoMes = celda(_Col.mes, r);
      if (nombre.isEmpty &&
          textoFecha.isEmpty &&
          textoMes.isEmpty &&
          celda(_Col.frecuencia, r).isEmpty) {
        continue;
      }
      fechaProg = leerFecha(textoFecha);
      mesTexto = leerMes(textoMes);
      final textoReal = celda(_Col.fechaRealizada, r);
      fechaReal = leerFecha(textoReal);
      final veces = cols.containsKey(_Col.veces)
          ? _entero(celda(_Col.veces, r)).clamp(0, maxVecesMes)
          : 1;
      final mes =
          fechaProg?.month ?? (mesTexto == null ? null : mesDe(mesTexto));
      if (mes != null) {
        plan[mes - 1] = veces == 0 ? 1 : veces;
        final estado = _norm(celda(_Col.estado, r));
        if (fechaReal != null || estado.startsWith('REALIZAD')) {
          real[mes - 1] = 1;
        }
      }
    }

    final nombre = h.texto(r, colAct).trim();
    final numero = _enteroONull(celda(_Col.numero, r));
    if (nombre.isEmpty) {
      omitidas++;
      continue;
    }
    final evidencia = celda(_Col.evidencia, r);
    final textoFrecuencia = celda(_Col.frecuencia, r);
    // En MATRIZ con meses marcados mandan los meses: no se guarda una
    // etiqueta que no calce con ellos.
    final marcados = formato == FormatoHoja.matriz && plan.any((v) => v > 0);
    // Matriz IPER sin FRECUENCIA: 1 vez al mes, lo normal en un programa.
    final porDefecto = esIper && !marcados ? Frecuencia.mensual : null;
    if (porDefecto != null && textoFrecuencia.isEmpty) sinFrecuencia++;
    final textoTipo = celda(_Col.tipo, r);
    final tipoExcel = tipoPorTexto(textoTipo);
    final tipo = tipoExcel ?? detectarTipo(nombre, evidencia);
    final textoDestino = celda(_Col.destino, r);
    var (destinoOk, destino) = destinoPorTexto(textoDestino);
    var delExcel = destinoOk;
    if (!destinoOk) {
      // Compatibilidad: la columna EVIDENCIA vieja ("Registro de Actividad").
      final (porEvidencia, modulo) = destinoPorTexto(evidencia);
      if (porEvidencia && modulo == moduloRegistroActividad) {
        destino = modulo;
        delExcel = true;
      } else {
        destino = destinoPorTipo(tipo, nombre);
      }
    }
    final acciones = dividirAcciones(nombre);
    final tiposCelda = _partirCelda(textoTipo);
    final destinosCelda = _partirCelda(textoDestino);
    // FRECUENCIA: una línea por acción, en el mismo orden, o una para todas.
    final frecCelda = textoFrecuencia
        .split(RegExp(r'[\n;]'))
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toList();
    final desconocidas = <String>[];
    Frecuencia? frecuenciaParte(int i, int n) {
      final t = frecCelda.length == n
          ? frecCelda[i]
          : frecCelda.length == 1
          ? frecCelda.first
          : '';
      final f = frecuenciaPorTexto(t);
      if (t.isNotEmpty && f == null && !desconocidas.contains(t)) {
        desconocidas.add(t);
      }
      return f;
    }

    final nAcciones = acciones?.length ?? 1;
    if (frecCelda.length > 1 && frecCelda.length != nAcciones) {
      avisos.add(
        'Fila $r: FRECUENCIA tiene ${frecCelda.length} líneas y la actividad '
        '$nAcciones ${nAcciones == 1 ? 'acción' : 'acciones'}. Va una línea '
        'por acción, en el mismo orden; se usa '
        '${porDefecto?.etiqueta ?? 'la fecha o los meses'}.',
      );
    }
    final partes = acciones == null
        ? const <ParteFila>[]
        : [
            for (var i = 0; i < acciones.length; i++)
              parteDeFila(
                acciones[i],
                textoTipo: tiposCelda.length == acciones.length
                    ? tiposCelda[i]
                    : '',
                textoDestino: destinosCelda.length == acciones.length
                    ? destinosCelda[i]
                    : '',
                frecuencia: marcados
                    ? null
                    : frecuenciaParte(i, acciones.length) ?? porDefecto,
              ),
          ];
    // La de la fila: la de la celda; con varias acciones, la más frecuente
    // (se usa si la fila se carga como una sola actividad).
    var frecuencia = acciones == null
        ? (frecCelda.length > 1 ? null : frecuenciaParte(0, 1))
        : masFrecuente(partes.map((pt) => pt.frecuencia));
    if (marcados) frecuencia = null;
    frecuencia ??= porDefecto;
    final peligro = [
      for (final e in colsDetalle.entries)
        if (RegExp(r'^(PELIGRO|RIESGO)').hasMatch(_norm(e.value)) &&
            h.texto(r, e.key).trim().isNotEmpty)
          h.texto(r, e.key).trim().replaceAll(RegExp(r'\s*\n\s*'), ' / '),
    ].firstOrNull;
    final detalle = [
      if (areaActual.isNotEmpty && cols.containsKey(_Col.area))
        'Área: ${comoTitulo(areaActual)}',
      for (final e in colsDetalle.entries)
        if (h.texto(r, e.key).trim().isNotEmpty)
          '${e.value}: ${h.texto(r, e.key).trim()}',
    ].join(' · ');

    filas.add(
      FilaPgr(
        fila: r,
        numero: numero,
        nombre: nombre,
        tipo: tipo,
        tipoDesconocido: textoTipo.isNotEmpty && tipoExcel == null
            ? textoTipo
            : '',
        destino: destino,
        destinoDelExcel: delExcel,
        destinoDesconocido: textoDestino.isNotEmpty && !destinoOk
            ? textoDestino
            : '',
        responsable: celda(_Col.responsable, r),
        expuestos: celda(_Col.expuestos, r),
        evidencia: evidencia,
        detalle: detalle,
        plan: plan,
        real: real,
        fechaProgramada: fechaProg,
        fechaRealizada: fechaReal,
        mesTexto: mesTexto,
        partes: partes,
        peligro: peligro ?? '',
        frecuencia: frecuencia,
        frecuenciaDesconocida: desconocidas.join(', '),
        mesesMarcados: marcados,
        area: cols.containsKey(_Col.area) ? areaActual : '',
      ),
    );
  }

  if (filas.isEmpty && omitidas == 0) return null;

  if (omitidas > 0) {
    avisos.add(
      '$omitidas actividades no tienen nombre y no se cargan. '
      'Complétalas en el Excel o agrégalas a mano después.',
    );
  }
  final sinMeses = filas
      .where((f) => f.totalPlan == 0 && !f.metasPorFrecuencia)
      .length;
  if (sinMeses > 0) {
    avisos.add(
      formato == FormatoHoja.filas
          ? '$sinMeses actividades no tienen fecha, mes ni frecuencia: se '
                'cargan sin meta.'
          : '$sinMeses actividades no tienen ningún mes planificado.',
    );
  }
  if (sinFrecuencia > 0) {
    avisos.add(
      '$sinFrecuencia filas no tienen FRECUENCIA: sus medidas quedan Mensual '
      '(1 vez al mes). Se cambia en el Excel o después en cada actividad.',
    );
  }
  if (recortados > 0) {
    avisos.add(
      'Algunas celdas de meses tenían valores fuera de rango (negativos o '
      'sobre $maxVecesMes) y se ajustaron.',
    );
  }
  final aviso = _avisoPromedio(h, filas.length + omitidas);
  if (aviso != null) avisos.add(aviso);

  return HojaPgr(
    hoja: h.nombre,
    formato: formato,
    titulo: titulo,
    codigo: codigo,
    version: version,
    fecha: fecha,
    elaboradoPor: elaborado,
    fechaInicio: fechaInicio,
    fechaFin: fechaFin,
    filas: filas,
    omitidas: omitidas,
    avisos: avisos,
    esIper: esIper,
  );
}

/// Detecta el "CUMPLIMIENTO GENERAL" que promedia menos actividades de las
/// que tiene la hoja (como =AVERAGE(S7:S28) con 34 actividades).
String? _avisoPromedio(HojaXlsx h, int actividades) {
  for (var r = 1; r <= h.maxFila; r++) {
    if (!_norm(h.texto(r, 1)).startsWith('CUMPLIMIENTO GENERAL')) continue;
    for (var c = 1; c <= h.maxColumna; c++) {
      final f = h.formula(r, c);
      if (f == null) continue;
      final m = RegExp(
        r'(AVERAGE|PROMEDIO)\(\$?[A-Z]+\$?(\d+):\$?[A-Z]+\$?(\d+)\)',
        caseSensitive: false,
      ).firstMatch(f);
      if (m == null) continue;
      final filas = int.parse(m.group(3)!) - int.parse(m.group(2)!) + 1;
      final cubiertas = (filas / 2).ceil();
      if (cubiertas < actividades) {
        return 'El cumplimiento general del Excel promedia solo $cubiertas '
            'de $actividades actividades; la app lo calcula con todas.';
      }
    }
  }
  return null;
}

/// Máximo de veces por mes (igual que el formulario manual y el check).
const maxVecesMes = 31;

/// Para `compute`: lee el Excel fuera del hilo de la UI.
LecturaExcel leerExcelPgrAislado((Uint8List, String) datos) =>
    leerExcelPgr(datos.$1, datos.$2);

int _entero(String s) => _enteroONull(s) ?? 0;

/// Veces de un mes en la matriz: un número, o una marca ("X", "✓", "P"…)
/// que cuenta como 1 ("XX" = 2). Vacío, "-" o texto = 0.
int vecesEnMes(String s) {
  final n = _enteroONull(s);
  if (n != null) return n;
  final t = s.trim().toUpperCase();
  if (t.isEmpty) return 0;
  if (RegExp(r'^X+$').hasMatch(t)) return t.length;
  const marcas = {'✓', '✔', '•', '●', '*', 'P', 'SI', 'SÍ'};
  return marcas.contains(t) ? 1 : 0;
}

int? _enteroONull(String s) {
  final v = double.tryParse(s.replaceAll(',', '.').trim());
  return v?.round();
}

/// Fecha desde un número de serie de Excel, AAAA-MM-DD, DD-MM-AAAA o
/// DD/MM/AAAA (también con año de 2 dígitos).
DateTime? leerFecha(String s) {
  final t = s.trim();
  if (t.isEmpty) return null;
  final n = double.tryParse(t);
  if (n != null) {
    if (n > 20000 && n < 80000) {
      // En UTC: con hora local, un cambio de horario corre la fecha.
      final u = DateTime.utc(1899, 12, 30).add(Duration(days: n.floor()));
      return DateTime(u.year, u.month, u.day);
    }
    return null;
  }
  final m = RegExp(
    r'^(\d{1,2})[-/.](\d{1,2})[-/.](\d{4}|\d{2})(?!\d)',
  ).firstMatch(t);
  if (m != null) {
    final d = int.parse(m.group(1)!), mes = int.parse(m.group(2)!);
    var a = int.parse(m.group(3)!);
    if (a < 100) a += 2000;
    return _fechaValida(a, mes, d);
  }
  final ymd = RegExp(
    r'^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})(?!\d)',
  ).firstMatch(t);
  if (ymd != null) {
    return _fechaValida(
      int.parse(ymd.group(1)!),
      int.parse(ymd.group(2)!),
      int.parse(ymd.group(3)!),
    );
  }
  final iso = DateTime.tryParse(t);
  return iso == null ? null : DateTime(iso.year, iso.month, iso.day);
}

/// null si el día no existe en ese mes (31-09 no pasa a octubre).
DateTime? _fechaValida(int a, int mes, int d) {
  if (mes < 1 || mes > 12 || d < 1) return null;
  final f = DateTime(a, mes, d);
  return f.month == mes ? f : null;
}

/// Mes escrito como "Febrero 2027", "Sept-26", "feb 2027" o una fecha.
/// Devuelve la clave del mes, o null.
int? leerMes(String s) {
  final t = _norm(s);
  if (t.isEmpty) return null;
  final m = RegExp(r'^([A-Z]{3,})\.?[\s\-/]*(\d{2}|\d{4})$').firstMatch(t);
  if (m != null) {
    final palabra = m.group(1)!;
    final i = _meses.indexWhere((p) => palabra.startsWith(p));
    if (i >= 0) {
      var a = int.parse(m.group(2)!);
      if (a < 100) a += 2000;
      return claveMes(a, i + 1);
    }
  }
  final f = leerFecha(s);
  return f == null ? null : claveDe(f);
}

// ------------------------------------------------- Llevar al programa

/// Metas y realizado de una fila, ubicados en los meses del programa.
class FilaUbicada {
  final Map<int, int> metas;
  final Map<int, int> real;
  const FilaUbicada(this.metas, this.real);
}

/// Ubica una fila en el período [claveInicio]..[claveInicio]+[nMeses]-1:
/// con fecha programada dentro del período, en su mes; si no, cada mes
/// calendario va a su primera aparición en el período.
FilaUbicada ubicarFila(FilaPgr f, int claveInicio, int nMeses) {
  int? primera(int mes0) {
    for (var i = 0; i < nMeses; i++) {
      if ((claveInicio + i) % 12 == mes0) return claveInicio + i;
    }
    return null;
  }

  final fin = claveInicio + nMeses - 1;
  int? destino(int mes0) {
    final conAnio = f.fechaProgramada != null
        ? claveDe(f.fechaProgramada!)
        : f.mesTexto;
    if (conAnio != null &&
        conAnio % 12 == mes0 &&
        conAnio >= claveInicio &&
        conAnio <= fin) {
      return conAnio;
    }
    return primera(mes0);
  }

  final metas = <int, int>{}, real = <int, int>{};
  for (var m = 0; m < 12; m++) {
    final c = destino(m);
    if (c == null) continue;
    if (f.plan[m] > 0 && !f.metasPorFrecuencia) {
      metas[c] = (metas[c] ?? 0) + f.plan[m];
    }
    if (f.real[m] > 0) real[c] = (real[c] ?? 0) + f.real[m];
  }
  if (f.metasPorFrecuencia) {
    // Desde el mes de la fecha (o del MES) si cae en el período; si no, el
    // primero. Recorre el período real, aunque dure más de 12 meses.
    final conAnio = f.fechaProgramada != null
        ? claveDe(f.fechaProgramada!)
        : f.mesTexto;
    final desde = conAnio != null && conAnio >= claveInicio && conAnio <= fin
        ? conAnio - claveInicio
        : 0;
    final plan = f.frecuencia!.generarPlan(nMeses, desde: desde);
    for (var i = 0; i < nMeses; i++) {
      if (plan[i] > 0) metas[claveInicio + i] = plan[i];
    }
    // Lo realizado que cae en un mes sin meta (ej. MES sin año) suma su meta,
    // para que cuente en el %.
    for (final e in real.entries) {
      if ((metas[e.key] ?? 0) < e.value) metas[e.key] = e.value;
    }
  }
  return FilaUbicada(metas, real);
}

/// Avisos de la carga completa (no de una fila) en el período.
List<String> avisosGenerales(HojaPgr h, DateTime inicio, DateTime fin) {
  final avisos = <String>[];
  final a = claveDe(inicio), b = claveDe(fin);
  final n = b - a + 1;

  if (h.formato == FormatoHoja.matriz && n < 12) {
    final presentes = {for (var i = 0; i < n; i++) (a + i) % 12};
    final fuera = <String>{
      for (final f in h.filas)
        for (var m = 0; m < 12; m++)
          if (f.plan[m] > 0 && !presentes.contains(m)) mesesLargos[m],
    };
    if (fuera.isNotEmpty) {
      avisos.add(
        'El período dura $n meses: las metas de ${fuera.join(', ')} '
        'no tienen dónde ir y no se cargan.',
      );
    }
  } else if (h.formato == FormatoHoja.matriz && (a % 12 != 0 || n != 12)) {
    avisos.add(
      'El Excel tiene los meses ENE…DIC sin año: cada mes se ubica en su '
      'primera aparición entre ${nombreMes(a)} y ${nombreMes(b)}.',
    );
  }

  final porMes = <int, int>{};
  if (h.formato == FormatoHoja.filas) {
    for (final f in h.filas) {
      final fp = f.fechaProgramada;
      if (fp != null) porMes[claveDe(fp)] = (porMes[claveDe(fp)] ?? 0) + 1;
    }
    for (final e in porMes.entries) {
      if (e.value >= 3) {
        avisos.add(
          '${nombreMes(e.key)} tiene ${e.value} actividades programadas.',
        );
      }
    }
  }
  return avisos;
}

/// Por qué conviene mirar una actividad antes de cargarla, o null si está
/// clara. Si hay varios motivos van todos, uno por línea: al darla por
/// revisada ya no se vuelve a preguntar. [f] es una fila o una subtarea
/// ([FilaPgr.paraParte]).
String? dudaDe(
  FilaPgr f,
  DateTime inicio,
  DateTime fin, {
  Set<String>? habilitados,
}) {
  if (f.revisada) return null;
  final a = claveDe(inicio);
  final fp = f.fechaProgramada;
  final fr = f.fechaRealizada;
  final destino = f.destino;
  final motivos = <String>[];
  if (f.destinoDesconocido.isNotEmpty) {
    motivos.add(
      'El Excel dice "${f.destinoDesconocido}" y la app no tiene ese registro.',
    );
  } else if (destino != null &&
      habilitados != null &&
      !habilitados.contains(destino)) {
    motivos.add('Tu empresa no tiene ${nombreRegistro(destino)}.');
  }
  if (f.tipoDesconocido.isNotEmpty) {
    motivos.add('No conocemos el tipo "${f.tipoDesconocido}".');
  } else if (f.tipo == TipoActividad.otro && !f.destinoDelExcel) {
    motivos.add('No supimos qué tipo de actividad es.');
  }
  if (ubicarFila(f, a, claveDe(fin) - a + 1).metas.isEmpty) {
    motivos.add(
      'No tiene meses: la app no la va a pedir hasta que se los pongas.',
    );
  }
  if (fp != null && (fp.isBefore(inicio) || fp.isAfter(fin))) {
    motivos.add(
      'Su fecha, ${fechaCorta(fp)}, está fuera de las fechas del programa.',
    );
  }
  if (fp != null && f.mesTexto != null && f.mesTexto != claveDe(fp)) {
    motivos.add(
      'Dice ${nombreMes(f.mesTexto!)}, pero su fecha es ${fechaCorta(fp)}. '
      'Se usa la fecha.',
    );
  }
  if (f.frecuenciaDesconocida.isNotEmpty) {
    motivos.add('No conocemos la frecuencia "${f.frecuenciaDesconocida}".');
  }
  if (fr != null && fr.isBefore(inicio)) {
    motivos.add(
      'Figura hecha el ${fechaCorta(fr)}, antes de que empiece el programa.',
    );
  }
  return motivos.isEmpty ? null : motivos.join('\n');
}

/// Avisos de la carga en el período [inicio]..[fin]. [habilitados] = módulos
/// de la empresa del usuario (null = no se sabe; no avisa).
List<String> validarCarga(
  HojaPgr h,
  DateTime inicio,
  DateTime fin, {
  Set<String>? habilitados,
  Set<int> sinSeparar = const {},
}) {
  final avisos = avisosGenerales(h, inicio, fin);
  String quien(FilaPgr f) => 'Fila ${f.fila} "${f.nombre}"';

  for (final f in h.filas) {
    final fp = f.fechaProgramada;
    if (fp != null && (fp.isBefore(inicio) || fp.isAfter(fin))) {
      avisos.add(
        '${quien(f)}: la fecha ${fechaCorta(fp)} está fuera del período; '
        'se ubica en ${mesesLargos[fp.month - 1].toLowerCase()} dentro del período.',
      );
    }
    if (fp != null && f.mesTexto != null && f.mesTexto != claveDe(fp)) {
      avisos.add(
        '${quien(f)}: dice ${nombreMes(f.mesTexto!)} pero la fecha es '
        '${fechaCorta(fp)}. Se usa la fecha.',
      );
    }
    if (f.frecuenciaDesconocida.isNotEmpty) {
      avisos.add(
        '${quien(f)}: la frecuencia "${f.frecuenciaDesconocida}" no se reconoce; '
        '${h.esIper ? 'queda Mensual' : 'se usan los meses o la fecha de la fila'}.',
      );
    }
    final fr = f.fechaRealizada;
    if (fr != null && fr.isBefore(inicio)) {
      avisos.add(
        '${quien(f)}: figura realizada el ${fechaCorta(fr)}, antes del inicio '
        'del programa. Revisa si es correcto.',
      );
    }
    final separada = f.partes.isNotEmpty && !sinSeparar.contains(f.fila);
    final revisar = separada
        ? [
            for (final pt in f.partes)
              (
                '${quien(f)}, subtarea "${pt.nombre}"',
                pt.tipo,
                pt.tipoDesconocido,
                pt.destino,
                pt.destinoDesconocido,
              ),
          ]
        : [
            (
              quien(f),
              f.tipo,
              f.tipoDesconocido,
              f.destino,
              f.destinoDesconocido,
            ),
          ];
    if (separada) {
      for (final pt in f.partes.skip(1)) {
        if (pt.tipo == TipoActividad.otro && pt.tipoDesconocido.isEmpty) {
          avisos.add(
            '${quien(f)}: la subtarea "${pt.nombre}" no parece una acción (queda '
            'como Otro). Si es continuación de la línea anterior, cárgala como '
            'una sola actividad.',
          );
        }
      }
    }
    for (final (q, tipo, tipoMal, destino, destinoMal) in revisar) {
      if (tipoMal.isNotEmpty) {
        avisos.add(
          '$q: el tipo "$tipoMal" no se reconoce; queda como ${tipo.etiqueta}.',
        );
      }
      if (destinoMal.isNotEmpty) {
        avisos.add(
          '$q: "$destinoMal" no es un registro de la app; se propone '
          '${destino == null ? 'Evidencia' : destinosPrograma[destino]}.',
        );
      }
      if (habilitados != null &&
          destino != null &&
          !habilitados.contains(destino)) {
        avisos.add(
          '$q: se registra en ${destinosPrograma[destino] ?? destino}, que tu '
          'empresa no tiene habilitado. Quien no lo tenga la cerrará con evidencia.',
        );
      }
    }
  }

  return avisos;
}

// ------------------------------------------------- Formas de cargar

/// Cómo se arman las actividades cuando el Excel junta varias acciones por
/// fila o repite acciones entre filas (típico de una matriz IPER, donde cada
/// fila es un peligro y la misma charla sirve para varios).
enum ModoCarga { porFila, porMedida, porTipo }

/// Una forma de cargar, con lo que deja y por qué conviene (vista previa).
class OpcionCarga {
  final ModoCarga modo;
  final String titulo;
  final String queQueda;
  final String porQue;
  final int actividades;
  final int grupos;
  final bool recomendada;
  const OpcionCarga({
    required this.modo,
    required this.titulo,
    required this.queQueda,
    required this.porQue,
    required this.actividades,
    required this.grupos,
    required this.recomendada,
  });
}

/// Una acción de la hoja: una fila, o una parte de una fila con varias.
typedef _Accion = (FilaPgr fila, ParteFila? parte);

List<_Accion> _acciones(HojaPgr h) => [
  for (final f in h.filas)
    if (f.partes.isEmpty)
      (f, null)
    else ...[
      for (final pt in f.partes) (f, pt),
    ],
];

String _clave(String nombre) =>
    _norm(nombre).replaceAll(RegExp(r'[\s.,;:]+$'), '');

/// Las formas de cargar la hoja, o null si no hay nada que elegir (ninguna
/// fila junta acciones ni hay acciones repetidas) o si las filas traen fecha,
/// mes o meses marcados (juntar filas mezclaría sus fechas).
List<OpcionCarga>? opcionesDeCarga(HojaPgr h) {
  if (h.filas.any(
    (f) => f.fechaProgramada != null || f.mesTexto != null || f.mesesMarcados,
  )) {
    return null;
  }
  final acciones = _acciones(h);
  final porNombre = <String, int>{};
  final nombres = <String, String>{};
  for (final (f, pt) in acciones) {
    final n = pt?.nombre ?? f.nombre;
    porNombre[_clave(n)] = (porNombre[_clave(n)] ?? 0) + 1;
    nombres.putIfAbsent(_clave(n), () => n);
  }
  final unicas = porNombre.length;
  final repetidas = acciones.length - unicas;
  final gruposFila = h.filas.where((f) => f.partes.isNotEmpty).length;
  if (repetidas == 0 && gruposFila == 0) return null;

  final porTipo = cargarComo(h, ModoCarga.porTipo).filas;
  final gruposTipo = porTipo.where((f) => f.partes.isNotEmpty).toList();
  final masRepetida = porNombre.entries.reduce(
    (a, b) => b.value > a.value ? b : a,
  );
  final recomendada = repetidas == 0
      ? ModoCarga.porFila
      : unicas >= 12 && gruposTipo.length >= 2
      ? ModoCarga.porTipo
      : ModoCarga.porMedida;
  String plural(int n, String uno, String varios) =>
      '$n ${n == 1 ? uno : varios}';

  return [
    OpcionCarga(
      modo: ModoCarga.porMedida,
      titulo: 'Una actividad por medida',
      queQueda:
          '${plural(unicas, 'actividad', 'actividades')}, sin repetir. Cada una '
          'guarda las áreas, puestos y peligros donde aparece.',
      porQue: repetidas == 0
          ? 'Cada acción queda suelta, sin grupos.'
          : 'Es como se arma un programa desde una matriz IPER: la lista única '
                'de medidas de control. Cada medida se pide según su frecuencia, '
                'aparezca en una fila o en muchas.',
      actividades: unicas,
      grupos: 0,
      recomendada: recomendada == ModoCarga.porMedida,
    ),
    OpcionCarga(
      modo: ModoCarga.porTipo,
      titulo: 'Una por medida, agrupadas por tipo',
      queQueda:
          '${plural(unicas, 'actividad', 'actividades')} en '
          '${plural(gruposTipo.length, 'grupo', 'grupos')}'
          '${gruposTipo.isEmpty ? '' : ': ${gruposTipo.map((g) => g.nombre).join(', ')}'}.',
      porQue:
          'Lo mismo que la anterior, pero ordenado: una lista larga se recorre '
          'mejor y cada grupo muestra su avance.',
      actividades: unicas,
      grupos: gruposTipo.length,
      recomendada: recomendada == ModoCarga.porTipo,
    ),
    OpcionCarga(
      modo: ModoCarga.porFila,
      titulo: 'Como está el Excel (una fila, un grupo)',
      queQueda:
          '${plural(acciones.length, 'actividad', 'actividades')}'
          '${gruposFila == 0 ? '' : ' en ${plural(gruposFila, 'grupo', 'grupos')} (uno por fila con varias medidas)'}.',
      porQue: repetidas == 0
          ? 'No hay medidas repetidas: cada fila es un trabajo distinto.'
          : 'Las medidas repetidas se cargan cada vez que aparecen: '
                '"${nombres[masRepetida.key]}" quedaría ${masRepetida.value} '
                'veces y se pediría ${masRepetida.value} veces cada vez que '
                'toque, lo que baja el % del programa.',
      actividades: acciones.length,
      grupos: gruposFila,
      recomendada: recomendada == ModoCarga.porFila,
    ),
  ];
}

/// "Jefe de planta / Operarios" + "Todo el personal" → "Todo el personal".
String _juntarExpuestos(Iterable<String> textos) {
  final vistos = <String, String>{};
  for (final t in textos) {
    for (final p in t.split(RegExp(r'\s*[/,]\s*|\n'))) {
      final q = p.trim();
      if (q.isNotEmpty) vistos.putIfAbsent(_norm(q), () => q);
    }
  }
  if (vistos.containsKey('TODO EL PERSONAL')) return 'Todo el personal';
  return vistos.values.join(' / ');
}

/// La hoja cargada según [modo]. Por fila es la lectura tal cual.
HojaPgr cargarComo(HojaPgr h, ModoCarga modo) {
  if (modo == ModoCarga.porFila) return h;

  // Cada acción distinta, con todas las filas donde aparece.
  final orden = <String>[];
  final apariciones = <String, List<_Accion>>{};
  for (final a in _acciones(h)) {
    final k = _clave(a.$2?.nombre ?? a.$1.nombre);
    if (!apariciones.containsKey(k)) orden.add(k);
    (apariciones[k] ??= []).add(a);
  }
  final avisos = <String>[];
  final unicas = <FilaPgr>[];
  for (final k in orden) {
    final lista = apariciones[k]!;
    final (f0, p0) = lista.first;
    final base = p0 == null ? f0 : f0.paraParte(p0);
    final todas = [
      for (final (f, pt) in lista) pt == null ? f : f.paraParte(pt),
    ];
    final frecuencias = {for (final t in todas) ?t.frecuencia};
    final frecuencia = masFrecuente(todas.map((t) => t.frecuencia));
    if (frecuencias.length > 1) {
      avisos.add(
        '"${base.nombre}" tiene frecuencias distintas según la fila '
        '(${frecuencias.map((f) => f.etiqueta).join(', ')}): se usa '
        '${frecuencia!.etiqueta}, la más frecuente.',
      );
    }
    final delExcel = todas.where((t) => t.destinoDelExcel).toList();
    final elegido = delExcel.isNotEmpty ? delExcel.first : base;
    final destinosExcel = {for (final t in delExcel) t.destino};
    if (destinosExcel.length > 1) {
      avisos.add(
        '"${base.nombre}" dice REGISTRO EN APP distinto según la fila: se usa '
        '${elegido.destino == null ? 'Evidencia' : destinosPrograma[elegido.destino] ?? elegido.destino}.',
      );
    }
    final areas = <String>{
      for (final (f, _) in lista)
        if (f.area.isNotEmpty) comoTitulo(f.area),
    };
    final peligros = <String>{
      for (final (f, _) in lista)
        if (f.peligro.isNotEmpty) f.peligro,
    };
    unicas.add(
      FilaPgr(
        fila: f0.fila,
        numero: null,
        nombre: base.nombre,
        // Tipo y destino de la misma aparición (la del REGISTRO EN APP).
        tipo: elegido.tipo,
        tipoDesconocido: elegido.tipoDesconocido,
        destino: elegido.destino,
        destinoDelExcel: elegido.destinoDelExcel,
        destinoDesconocido: elegido.destinoDesconocido,
        responsable: base.responsable,
        expuestos: _juntarExpuestos(todas.map((t) => t.expuestos)),
        evidencia: base.evidencia,
        detalle: [
          if (areas.isNotEmpty)
            '${areas.length == 1 ? 'Área' : 'Áreas (${areas.length})'}: '
                '${areas.join(', ')}',
          if (peligros.isNotEmpty) 'Peligros: ${peligros.join('; ')}',
          if (areas.isEmpty && peligros.isEmpty && base.detalle.isNotEmpty)
            base.detalle,
        ].join(' · '),
        plan: base.plan,
        real: base.real,
        frecuencia: frecuencia,
        frecuenciaDesconocida: base.frecuenciaDesconocida,
      ),
    );
  }
  if (modo == ModoCarga.porMedida) return h.conFilas(unicas, masAvisos: avisos);

  // Por tipo: un grupo por tipo de actividad (en el orden del enum); un tipo
  // con una sola medida queda suelto.
  const nombresGrupo = {
    TipoActividad.charla: 'Charlas',
    TipoActividad.capacitacion: 'Capacitaciones',
    TipoActividad.inspeccion: 'Inspecciones',
    TipoActividad.protocolo: 'Protocolos',
    TipoActividad.chequeo: 'Chequeos',
    TipoActividad.medida: 'Medidas',
    TipoActividad.otro: 'Otras',
  };
  final filas = <FilaPgr>[];
  for (final tipo in TipoActividad.values) {
    final delTipo = unicas.where((f) => f.tipo == tipo).toList();
    if (delTipo.isEmpty) continue;
    if (delTipo.length == 1) {
      filas.add(delTipo.single);
      continue;
    }
    final nombre = nombresGrupo[tipo]!;
    filas.add(
      FilaPgr(
        fila: delTipo.first.fila,
        numero: null,
        nombre: nombre,
        tipo: tipo,
        destino: null,
        destinoDelExcel: false,
        responsable: '',
        expuestos: '',
        evidencia: '',
        plan: List.filled(12, 0),
        real: List.filled(12, 0),
        peligro: nombre,
        frecuencia: masFrecuente(delTipo.map((f) => f.frecuencia)),
        partes: [
          for (final f in delTipo)
            ParteFila(
              nombre: f.nombre,
              tipo: f.tipo,
              tipoDesconocido: f.tipoDesconocido,
              destino: f.destino,
              destinoDelExcel: f.destinoDelExcel,
              destinoDesconocido: f.destinoDesconocido,
              frecuencia: f.frecuencia,
              expuestos: f.expuestos,
              detalle: f.detalle,
              responsable: f.responsable,
              evidencia: f.evidencia,
            ),
        ],
      ),
    );
  }
  return h.conFilas(filas, masAvisos: avisos);
}
