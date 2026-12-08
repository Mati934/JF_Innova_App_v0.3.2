/// Nombres para mostrar de los tipos de inspección del módulo `INSPECCION`.
/// El código (`tipo_actividad`) no cambia: es el que usan Supabase, la
/// numeración, los tickets y el dashboard. Solo cambia el texto en pantalla.
class TipoInspeccion {
  static const buceo = 'INSPECCION_BUCEO';
  static const embarcacion = 'INSPECCION_EMBARCACION';

  /// Tipos que se pueden elegir hoy, en orden. Las pautas de embarcación
  /// Seguridad y Habitabilidad se agregan cuando estén cargadas
  /// (docs/planificacion/02_en_progreso/embarcaciones/).
  static const disponibles = [buceo, embarcacion];

  static String etiqueta(String? codigo) => switch (codigo) {
    buceo => 'Inspección de buceo',
    embarcacion => 'Embarcación · Original',
    null => '',
    _ => codigo,
  };

  static String? descripcion(String codigo) => switch (codigo) {
    buceo => 'Faena de buceo, cuadrilla y verificaciones críticas',
    embarcacion => 'Pauta actual de embarcaciones',
    _ => null,
  };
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

/// Actividades con puerto cerrado. El código se guarda tal cual.
const actividadesPuertoCerrado = {
  'PRE_INSPECCION': 'Pre inspección',
  'CHARLAS_SEGURIDAD': 'Charlas de seguridad',
  'LIMPIEZA_PLAYA': 'Limpieza de playa',
  'SIN_ACTIVIDAD': 'Sin actividad',
  'OTRAS_LABORES': 'Otras labores',
};
