// Modelos del módulo Lavado de redes: una ficha por jornada, con sus operarios
// y una fila por red lavada. Los códigos son los mismos de Supabase (checks)
// y de docs/glosario.md.

import 'dart:typed_data';

import 'package:flutter/material.dart' show Color;

import '../../../core/utils/rut_utils.dart';

const Color kLavadoRedesColor = Color(0xFF00697A);
const String kLavadoRedesModulo = 'LAVADO_REDES';

class LavadoEstado {
  static const borrador = 'Borrador';
  static const finalizado = 'Finalizado';
  static const eliminada = 'Eliminada';
}

class TipoRed {
  static const pecera = 'PECERA';
  static const lobera = 'LOBERA';
  static const otra = 'OTRA';
  static const nombres = {
    pecera: 'Red pecera',
    lobera: 'Red lobera',
    otra: 'Otra',
  };
}

class ParteRed {
  static const lateral = 'LATERAL';
  static const otra = 'OTRA';
  static const nombres = {
    lateral: 'Lateral',
    'TAPA_FRONTAL': 'Tapa frontal',
    'CIELO': 'Cielo',
    otra: 'Otra',
  };
}

class MetodoLavado {
  static const disco = 'DISCO';
  static const otro = 'OTRO';
  static const nombres = {disco: 'Disco', 'LANZA': 'Lanza', otro: 'Otro'};
}

class EstadoPuerto {
  static const normal = 'NORMAL';
  static const otro = 'OTRO';
  static const nombres = {normal: 'Normal', 'CERRADO': 'Cerrado', otro: 'Otro'};
}

final _conMiles = RegExp(r'^[1-9]\d{0,2}(\.\d{3})+(,\d+)?$');

/// Número escrito a mano, con 2 decimales: acepta coma o punto decimal y punto
/// de miles ("1.600" es mil seiscientos). Null si está vacío, no es un número
/// o no cabe en las columnas de Supabase (mayor que 0 y menor que un millón).
double? parseNumero(String texto) {
  var t = texto.trim();
  if (_conMiles.hasMatch(t)) t = t.replaceAll('.', '');
  final v = double.tryParse(t.replaceAll(',', '.'));
  if (v == null || !v.isFinite) return null;
  final r = _redondear2(v);
  return r <= 0 || r >= 1000000 ? null : r;
}

/// `1600` → "1.600"; `12.5` → "12,5" (máximo 2 decimales, sin ceros sobrantes).
String formatoNumero(num? v) {
  if (v == null) return '';
  final partes = v.toStringAsFixed(2).split('.');
  final miles = partes[0].replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (m) => '${m[1]}.',
  );
  final dec = partes[1].replaceAll(RegExp(r'0+$'), '');
  return dec.isEmpty ? miles : '$miles,$dec';
}

/// Para llenar un campo editable: sin separador de miles.
String numeroEditable(num? v) =>
    v == null ? '' : formatoNumero(v).replaceAll('.', '');

double _redondear2(double v) => (v * 100).roundToDouble() / 100;

String? _texto(Object? v) {
  final s = v?.toString().trim() ?? '';
  return s.isEmpty ? null : s;
}

class OperarioLavado {
  final String id;
  final String rut; // normalizado
  final String nombre;

  const OperarioLavado({
    required this.id,
    required this.rut,
    required this.nombre,
  });

  Map<String, dynamic> toRow(String fichaId, int orden) => {
    'id': id,
    'ficha_id': fichaId,
    'orden': orden,
    'rut': RutUtils.normalize(rut),
    'nombre': nombre.trim(),
  };

  factory OperarioLavado.fromRow(Map<String, dynamic> r) => OperarioLavado(
    id: r['id'].toString(),
    rut: r['rut'].toString(),
    nombre: r['nombre'].toString(),
  );
}

/// Una red lavada. `m² = ancho × paredes × profundidad`, salvo que se escriban
/// a mano ([m2Manual]).
class RedLavada {
  static const anchoEstandar = 40.0;
  static const profundidadEstandar = 10.0;

  final String id;
  String tipo;
  String tipoOtro;
  String? parte; // solo red lobera
  String parteOtra;
  String jaula;
  String codigo;

  /// true: el código lo puso la app (se puede reemplazar al cambiar la jaula).
  bool codigoSugerido = false;
  String metodo;
  String metodoOtro;
  double? ancho;
  int? paredes;
  double? profundidad;

  /// Los m² se escriben en vez de calcularse. Si [aMano] y [m2Manual] es null,
  /// la red queda incompleta: no se usa el cálculo sin avisar.
  bool aMano;
  double? m2Manual;

  RedLavada({
    required this.id,
    this.tipo = TipoRed.pecera,
    this.tipoOtro = '',
    this.parte,
    this.parteOtra = '',
    this.jaula = '',
    this.codigo = '',
    this.metodo = MetodoLavado.disco,
    this.metodoOtro = '',
    this.ancho = anchoEstandar,
    this.paredes = 4,
    this.profundidad = profundidadEstandar,
    this.m2Manual,
    bool? aMano,
  }) : aMano = aMano ?? m2Manual != null;

  /// Red nueva igual a [anterior]: mismo tipo, lavado y medidas. Quedan por
  /// llenar solo la jaula y el código.
  factory RedLavada.igualA(RedLavada anterior, String id) => RedLavada(
    id: id,
    tipo: anterior.tipo,
    tipoOtro: anterior.tipoOtro,
    parte: anterior.parte,
    parteOtra: anterior.parteOtra,
    metodo: anterior.metodo,
    metodoOtro: anterior.metodoOtro,
    ancho: anterior.ancho,
    paredes: anterior.paredes,
    profundidad: anterior.profundidad,
    m2Manual: anterior.m2Manual,
    aMano: anterior.aMano,
  );

  /// Cambia el tipo y pone sus medidas habituales: pecera 40 m × 4 paredes,
  /// lobera 40 m × 1 pared. En "Otra" no se supone nada.
  void cambiarTipo(String nuevo) {
    if (nuevo == tipo) return;
    tipo = nuevo;
    m2Manual = null;
    aMano = false;
    parte = nuevo == TipoRed.lobera ? ParteRed.lateral : null;
    parteOtra = '';
    tipoOtro = '';
    ancho = nuevo == TipoRed.otra ? null : anchoEstandar;
    paredes = switch (nuevo) {
      TipoRed.pecera => 4,
      TipoRed.lobera => 1,
      _ => null,
    };
    profundidad ??= nuevo == TipoRed.otra ? null : profundidadEstandar;
  }

  double? get m2Calculado =>
      ancho == null || paredes == null || profundidad == null
      ? null
      : _redondear2(ancho! * paredes! * profundidad!);

  double? get m2 => aMano ? m2Manual : m2Calculado;

  String get nombreTipo => tipo == TipoRed.otra
      ? (_texto(tipoOtro) ?? 'Otra')
      : TipoRed.nombres[tipo]!;

  /// "Red lobera · Tapa frontal".
  String get nombreCompleto {
    final p = parte == ParteRed.otra
        ? _texto(parteOtra)
        : ParteRed.nombres[parte];
    return p == null ? nombreTipo : '$nombreTipo · $p';
  }

  String get nombreMetodo => metodo == MetodoLavado.otro
      ? (_texto(metodoOtro) ?? 'Otro')
      : MetodoLavado.nombres[metodo]!;

  /// "40 × 4 × 10 m"; vacío si los m² se escribieron a mano o falta un dato.
  String get medidas => aMano || m2Calculado == null
      ? ''
      : '${formatoNumero(ancho)} × $paredes × ${formatoNumero(profundidad)} m';

  /// Tal como la deja la app en una ficha nueva.
  bool get sinTocar =>
      jaula.trim().isEmpty &&
      codigo.trim().isEmpty &&
      tipo == TipoRed.pecera &&
      metodo == MetodoLavado.disco &&
      !aMano &&
      ancho == anchoEstandar &&
      paredes == 4 &&
      profundidad == profundidadEstandar;

  /// Clave para detectar la misma red dos veces en la ficha.
  String? get claveRepetida => jaula.trim().isEmpty
      ? null
      : [
          jaula.trim().toLowerCase(),
          tipo,
          tipoOtro.trim().toLowerCase(),
          parte,
          parteOtra.trim().toLowerCase(),
        ].join('|');

  /// Lo que falta en esta red, o null si está completa.
  String? get falta {
    if (tipo == TipoRed.otra && tipoOtro.trim().isEmpty) {
      return 'escribe qué tipo de red es';
    }
    if (parte == ParteRed.otra && parteOtra.trim().isEmpty) {
      return 'escribe qué parte se lavó';
    }
    if (tipo != TipoRed.otra && jaula.trim().isEmpty) return 'falta la jaula';
    if (metodo == MetodoLavado.otro && metodoOtro.trim().isEmpty) {
      return 'escribe el método de lavado';
    }
    if (m2 == null || m2! <= 0) {
      return aMano ? 'escribe los m²' : 'faltan las medidas o los m²';
    }
    if (m2! >= 1000000) return 'revisa las medidas';
    return null;
  }

  /// [m2] puede ser null en un borrador; Supabase solo recibe fichas completas.
  Map<String, dynamic> toRow(String fichaId, int orden) => {
    'id': id,
    'ficha_id': fichaId,
    'orden': orden,
    'tipo_red': tipo,
    'tipo_red_otro': tipo == TipoRed.otra ? _texto(tipoOtro) : null,
    'parte': tipo == TipoRed.lobera ? parte : null,
    'parte_otra': parte == ParteRed.otra ? _texto(parteOtra) : null,
    'jaula': _texto(jaula),
    'codigo_red': _texto(codigo),
    'metodo': metodo,
    'metodo_otro': metodo == MetodoLavado.otro ? _texto(metodoOtro) : null,
    'ancho_m': ancho,
    'paredes': paredes,
    'profundidad_m': profundidad,
    'm2': m2,
    'm2_manual': aMano ? 1 : 0,
  };

  factory RedLavada.fromRow(Map<String, dynamic> r) => RedLavada(
    id: r['id'].toString(),
    tipo: r['tipo_red'].toString(),
    tipoOtro: r['tipo_red_otro']?.toString() ?? '',
    parte: r['parte']?.toString(),
    parteOtra: r['parte_otra']?.toString() ?? '',
    jaula: r['jaula']?.toString() ?? '',
    codigo: r['codigo_red']?.toString() ?? '',
    metodo: r['metodo'].toString(),
    metodoOtro: r['metodo_otro']?.toString() ?? '',
    ancho: (r['ancho_m'] as num?)?.toDouble(),
    paredes: (r['paredes'] as num?)?.toInt(),
    profundidad: (r['profundidad_m'] as num?)?.toDouble(),
    m2Manual: r['m2_manual'] == 1 ? (r['m2'] as num?)?.toDouble() : null,
    aMano: r['m2_manual'] == 1,
  );
}

class FichaLavado {
  final String id;
  String? empresaId;
  String? usuarioId;
  DateTime fecha;
  String centro;
  String estadoPuerto;
  String estadoPuertoOtro;
  String numeroTalonario;
  String horaIngreso; // 'HH:mm'
  bool horaIngresoEditada;

  /// Null hasta finalizar, salvo que la escriban antes.
  String? horaSalida;
  bool horaSalidaEditada;
  String observaciones;
  String firmaServicioNombre;
  String firmaCentroNombre;
  Uint8List? firmaServicio; // PNG, solo en el teléfono
  Uint8List? firmaCentro;
  String estadoFinal;
  String? correlativo;
  String? pdfUrl;
  String createdAt;
  List<OperarioLavado> operarios;
  List<RedLavada> redes;

  FichaLavado({
    required this.id,
    required this.fecha,
    required this.horaIngreso,
    required this.createdAt,
    this.empresaId,
    this.usuarioId,
    this.centro = '',
    this.estadoPuerto = EstadoPuerto.normal,
    this.estadoPuertoOtro = '',
    this.numeroTalonario = '',
    this.horaIngresoEditada = false,
    this.horaSalida,
    this.horaSalidaEditada = false,
    this.observaciones = '',
    this.firmaServicioNombre = '',
    this.firmaCentroNombre = '',
    this.firmaServicio,
    this.firmaCentro,
    this.estadoFinal = LavadoEstado.borrador,
    this.correlativo,
    this.pdfUrl,
    List<OperarioLavado>? operarios,
    List<RedLavada>? redes,
  }) : operarios = operarios ?? [],
       redes = redes ?? [];

  double get totalM2 => _redondear2(redes.fold(0.0, (a, r) => a + (r.m2 ?? 0)));

  /// m² por método, en el orden en que aparecen: {'Disco': 3200, 'Lanza': 385}.
  Map<String, double> get m2PorMetodo {
    final out = <String, double>{};
    for (final r in redes) {
      out[r.nombreMetodo] = _redondear2(
        (out[r.nombreMetodo] ?? 0) + (r.m2 ?? 0),
      );
    }
    return out;
  }

  String get nombrePuerto => estadoPuerto == EstadoPuerto.otro
      ? (_texto(estadoPuertoOtro) ?? 'Otro')
      : EstadoPuerto.nombres[estadoPuerto]!;

  /// Mismo contenido que la columna `detalle` del Historial en Supabase.
  Map<String, dynamic> get detalleHistorial => {
    'total_m2': totalM2,
    'peceras': redes.where((r) => r.tipo == TipoRed.pecera).length,
    'loberas': redes.where((r) => r.tipo == TipoRed.lobera).length,
    'otras': redes.where((r) => r.tipo == TipoRed.otra).length,
    'grupos': _gruposHistorial,
  };

  /// Cuántas redes hay de cada tipo y lavado, en el orden de la ficha.
  List<Map<String, dynamic>> get _gruposHistorial {
    final out = <String, Map<String, dynamic>>{};
    for (final r in redes) {
      final g = out.putIfAbsent(
        '${r.tipo}|${r.nombreMetodo}',
        () => {'tipo': r.tipo, 'metodo': r.nombreMetodo, 'n': 0},
      );
      g['n'] = (g['n'] as int) + 1;
    }
    return out.values.toList();
  }

  /// Nadie ha escrito nada: al salir no queda como borrador.
  bool get estaVacia =>
      centro.trim().isEmpty &&
      !horaIngresoEditada &&
      horaSalida == null &&
      estadoPuerto == EstadoPuerto.normal &&
      operarios.isEmpty &&
      numeroTalonario.trim().isEmpty &&
      observaciones.trim().isEmpty &&
      firmaServicioNombre.trim().isEmpty &&
      firmaCentroNombre.trim().isEmpty &&
      firmaServicio == null &&
      firmaCentro == null &&
      redes.length <= 1 &&
      redes.every((r) => r.sinTocar);

  /// Lo primero que falta para finalizar, o null si está completa.
  String? get falta {
    if (centro.trim().isEmpty) return 'Falta el centro.';
    if (estadoPuerto == EstadoPuerto.otro && estadoPuertoOtro.trim().isEmpty) {
      return 'Escribe el estado del puerto.';
    }
    if (operarios.isEmpty) return 'Agrega al menos una persona.';
    if (redes.isEmpty) return 'Agrega al menos una red.';
    for (var i = 0; i < redes.length; i++) {
      final f = redes[i].falta;
      if (f != null) return 'Red ${i + 1}: $f.';
    }
    if (firmaServicioNombre.trim().isEmpty) {
      return 'Falta el nombre de quien firma por el servicio.';
    }
    if (firmaServicio == null) return 'Falta la firma del servicio.';
    if (firmaCentroNombre.trim().isEmpty) {
      return 'Falta el nombre de quien firma por el centro.';
    }
    if (firmaCentro == null) return 'Falta la firma del centro.';
    return null;
  }

  static String fechaIso(DateTime f) =>
      '${f.year.toString().padLeft(4, '0')}-'
      '${f.month.toString().padLeft(2, '0')}-${f.day.toString().padLeft(2, '0')}';

  /// Fila de SQLite (`lavado_redes_fichas_pendientes`).
  Map<String, dynamic> toRow() => {
    'id': id,
    'empresa_id': empresaId,
    'usuario_id': usuarioId,
    'fecha_realizacion': fechaIso(fecha),
    'centro_nombre': centro.trim(),
    'estado_puerto': estadoPuerto,
    'estado_puerto_otro': estadoPuerto == EstadoPuerto.otro
        ? _texto(estadoPuertoOtro)
        : null,
    'numero_talonario': _texto(numeroTalonario),
    'hora_ingreso': horaIngreso,
    'hora_ingreso_editada': horaIngresoEditada ? 1 : 0,
    'hora_salida': horaSalida,
    'hora_salida_editada': horaSalidaEditada ? 1 : 0,
    'observaciones': _texto(observaciones),
    'firma_servicio_nombre': _texto(firmaServicioNombre),
    'firma_centro_nombre': _texto(firmaCentroNombre),
    'firma_servicio_image': firmaServicio,
    'firma_centro_image': firmaCentro,
    'total_m2': totalM2,
    'estado_final': estadoFinal,
    'correlativo': correlativo,
    'pdf_url': pdfUrl,
    'created_at': createdAt,
  };

  factory FichaLavado.fromRow(
    Map<String, dynamic> r, {
    List<OperarioLavado> operarios = const [],
    List<RedLavada> redes = const [],
  }) => FichaLavado(
    id: r['id'].toString(),
    empresaId: r['empresa_id']?.toString(),
    usuarioId: r['usuario_id']?.toString(),
    fecha: DateTime.parse(r['fecha_realizacion'].toString()),
    centro: r['centro_nombre']?.toString() ?? '',
    estadoPuerto: r['estado_puerto']?.toString() ?? EstadoPuerto.normal,
    estadoPuertoOtro: r['estado_puerto_otro']?.toString() ?? '',
    numeroTalonario: r['numero_talonario']?.toString() ?? '',
    horaIngreso: r['hora_ingreso'].toString(),
    horaIngresoEditada: r['hora_ingreso_editada'] == 1,
    horaSalida: r['hora_salida']?.toString(),
    horaSalidaEditada: r['hora_salida_editada'] == 1,
    observaciones: r['observaciones']?.toString() ?? '',
    firmaServicioNombre: r['firma_servicio_nombre']?.toString() ?? '',
    firmaCentroNombre: r['firma_centro_nombre']?.toString() ?? '',
    firmaServicio: r['firma_servicio_image'] as Uint8List?,
    firmaCentro: r['firma_centro_image'] as Uint8List?,
    estadoFinal: r['estado_final']?.toString() ?? LavadoEstado.borrador,
    correlativo: r['correlativo']?.toString(),
    pdfUrl: r['pdf_url']?.toString(),
    createdAt: r['created_at'].toString(),
    operarios: List.of(operarios),
    redes: List.of(redes),
  );
}

/// Para el Historial, una línea por tipo y lavado: "2 peceras con disco". Si el
/// registro no trae `grupos`, solo los tipos: "2 peceras · 1 lobera".
String textoRedes(Map<String, dynamic> detalle) {
  int n(String k) => (detalle[k] as num?)?.toInt() ?? 0;
  String parte(int c, String uno, String varios) =>
      '$c ${c == 1 ? uno : varios}';
  final grupos = detalle['grupos'];
  if (grupos is List && grupos.isNotEmpty) {
    return [
      for (final g in grupos.whereType<Map>())
        [
          switch (g['tipo']) {
            TipoRed.pecera => parte(
              (g['n'] as num).toInt(),
              'pecera',
              'peceras',
            ),
            TipoRed.lobera => parte(
              (g['n'] as num).toInt(),
              'lobera',
              'loberas',
            ),
            _ => parte((g['n'] as num).toInt(), 'otra red', 'otras redes'),
          },
          'con ${g['metodo'].toString().toLowerCase()}',
        ].join(' '),
    ].join('\n');
  }
  return [
    if (n('peceras') > 0) parte(n('peceras'), 'pecera', 'peceras'),
    if (n('loberas') > 0) parte(n('loberas'), 'lobera', 'loberas'),
    if (n('otras') > 0) parte(n('otras'), 'otra red', 'otras redes'),
  ].join(' · ');
}
