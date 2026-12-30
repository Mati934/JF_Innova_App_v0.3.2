import 'formato_inspeccion.dart';

/// Nombres para mostrar de los tipos de inspección del módulo `INSPECCION`.
/// El código (`tipo_actividad`) no cambia: es el que usan Supabase, la
/// numeración, los tickets y el dashboard. Solo cambia el texto en pantalla.
class TipoInspeccion {
  static const buceo = 'INSPECCION_BUCEO';
  static const embarcacion = 'INSPECCION_EMBARCACION';

  /// Opciones de "Tipo de inspección" en el módulo estándar, en orden.
  /// Las pautas Seguridad y Habitabilidad son formatos de embarcación
  /// (misma numeración, tickets y dashboard que la Original).
  static const opciones = [
    OpcionInspeccion(
      tipoActividad: buceo,
      formato: FormatoInspeccion.estandar,
      etiqueta: 'Inspección de buceo',
      descripcion: 'Faena de buceo, cuadrilla y verificaciones críticas',
    ),
    OpcionInspeccion(
      tipoActividad: embarcacion,
      formato: FormatoInspeccion.estandar,
      etiqueta: 'Embarcación · Original',
      descripcion: 'Pauta de embarcaciones de siempre',
    ),
    OpcionInspeccion(
      tipoActividad: embarcacion,
      formato: FormatoInspeccion.seguridad,
      etiqueta: 'Embarcación · Seguridad',
      descripcion: 'Puente, cubierta, sala de máquinas y brazo hidráulico',
    ),
    OpcionInspeccion(
      tipoActividad: embarcacion,
      formato: FormatoInspeccion.habitabilidad,
      etiqueta: 'Embarcación · Habitabilidad',
      descripcion: 'Documentos, cocina, servicios higiénicos y camarotes',
    ),
  ];

  static OpcionInspeccion? opcion(String? clave) {
    for (final o in opciones) {
      if (o.clave == clave) return o;
    }
    return null;
  }

  /// Nombre visible de una actividad según su tipo y formato.
  static String etiqueta(String? tipoActividad, [String? formato]) {
    if (tipoActividad == null) return '';
    final f = formato ?? FormatoInspeccion.estandar;
    for (final o in opciones) {
      if (o.tipoActividad == tipoActividad && o.formato == f) return o.etiqueta;
    }
    if (f == FormatoInspeccion.searov) {
      return tipoActividad == buceo
          ? 'Inspección de buceo (Searov)'
          : 'Embarcación (Searov)';
    }
    return tipoActividad;
  }
}

class OpcionInspeccion {
  final String tipoActividad;
  final String formato;
  final String etiqueta;
  final String descripcion;

  const OpcionInspeccion({
    required this.tipoActividad,
    required this.formato,
    required this.etiqueta,
    required this.descripcion,
  });

  /// Identificador de la opción en el selector.
  String get clave => '$tipoActividad|$formato';
}

/// Tipo de informe que se elige al comenzar.
/// Se guarda en `numero_seguimiento` (0 inicial, 1 consecutiva) y
/// `es_pre_zarpe` (1 pre zarpe, con `numero_seguimiento` = 0).
enum TipoInforme {
  inicial('Inicial'),
  consecutiva('Consecutiva'),
  preZarpe('Pre zarpe');

  final String etiqueta;
  const TipoInforme(this.etiqueta);
}

/// Filtro "Tipo de informe" de Tickets e Historial (2026-12-08).
/// Valores: `INICIAL`, `CONSECUTIVA`, `PRE_ZARPE`. Pre zarpe manda sobre
/// `numero_seguimiento` (un pre zarpe se guarda con 0).
class TipoInformeFiltro {
  static const inicial = 'INICIAL';
  static const consecutiva = 'CONSECUTIVA';
  static const preZarpe = 'PRE_ZARPE';

  static const _etiquetas = {
    inicial: 'Inicial',
    consecutiva: 'Consecutiva',
    preZarpe: 'Pre zarpe',
  };

  static List<String> get etiquetas => _etiquetas.values.toList();

  static String valorDe(String etiqueta) =>
      _etiquetas.entries
          .where((e) => e.value == etiqueta)
          .map((e) => e.key)
          .firstOrNull ??
      etiqueta;

  static String etiquetaDe(String valor) => _etiquetas[valor] ?? valor;

  /// Tipo de informe de una fila del historial (local: `es_pre_zarpe` 0/1;
  /// nube: bool). Null si no es inspección de buceo o embarcación.
  static String? deFila(Map<String, dynamic> row) {
    final tipo = row['tipo_registro']?.toString();
    if (tipo != TipoInspeccion.buceo && tipo != TipoInspeccion.embarcacion) {
      return null;
    }
    final pz = row['es_pre_zarpe'];
    if (pz == true || pz == 1) return preZarpe;
    final seg = int.tryParse(row['numero_seguimiento']?.toString() ?? '') ?? 0;
    return seg > 0 ? consecutiva : inicial;
  }
}

/// Actividades con puerto cerrado. El código se guarda tal cual.
/// Desde 2026-12-08 solo estas tres (se quitaron Charlas de seguridad y
/// Limpieza de playa; los registros viejos conservan su texto en
/// `observaciones_generales`).
const actividadesPuertoCerrado = {
  'PRE_INSPECCION': 'Pre inspección',
  'SIN_ACTIVIDAD': 'Sin actividad',
  'OTRAS_LABORES': 'Otras labores',
};

/// Estado de faena con el puerto cerrado (2026-12-08): no se habilita ni se
/// suspende.
const estadoFaenaNoAplica = 'NO APLICA';

/// Con el puerto cerrado, HABILITADA / SUSPENDIDA pasan a [estadoFaenaNoAplica].
/// Los resultados de pauta (Cumple…) y de Searov embarcación no cambian.
String estadoFaenaSegunPuerto(String estado, {required bool puertoCerrado}) =>
    puertoCerrado && (estado == 'HABILITADA' || estado == 'SUSPENDIDA')
    ? estadoFaenaNoAplica
    : estado;
