import '../../descuento_fotos.dart';

class InspectionReportData {
  /// Texto de `tipoFaena` para cada tipo de actividad. El generador PDF elige
  /// el diseño con `tipoFaena.contains('EMBARCACIÓN')`, así que el controller y
  /// DeferredPdfService deben usar siempre esta función (no escribir el texto a mano).
  /// Las pautas de embarcación agregan su nombre ("· SEGURIDAD").
  static String tipoFaenaDe(String tipoActividad, [String? formato]) {
    if (tipoActividad != 'INSPECCION_EMBARCACION') return 'INSPECCIÓN DE BUCEO';
    return switch (formato) {
      'SEGURIDAD' => 'INSPECCIÓN DE EMBARCACIÓN · SEGURIDAD',
      'HABITABILIDAD' => 'INSPECCIÓN DE EMBARCACIÓN · HABITABILIDAD',
      _ => 'INSPECCIÓN DE EMBARCACIÓN',
    };
  }

  /// Texto del tipo de informe en el PDF.
  String get tipoInformeEtiqueta => esPreZarpe
      ? 'PRE ZARPE'
      : esConsecutiva
      ? 'CONSECUTIVA'
      : 'INICIAL';

  /// Estado que se muestra en el PDF. En pre zarpe el servicio siempre está
  /// habilitado; el dato guardado (`estado_faena`) sigue siendo `HABILITADA`.
  /// En las pautas ponderadas manda su resultado, también en pre zarpe.
  String get estadoParaMostrar =>
      esPreZarpe && estadoGlobal.toUpperCase() == 'HABILITADA'
      ? 'SERVICIO HABILITADO'
      : estadoGlobal;

  /// Pauta de embarcación con criticidad fija (Seguridad, Habitabilidad).
  bool get esPautaPonderada =>
      formato == 'SEGURIDAD' || formato == 'HABITABILIDAD';

  final String empresaProveedor;
  final String empresaContratista;
  final String cliente;
  final String logoUrl;
  final String numeroReporte;
  final String fecha;

  final String centro;
  final String area;
  final String embarcacion;
  final String matricula;
  final String? numeroZarpe;

  final bool esConsecutiva;

  /// Pre zarpe (2026-12-08): inspección antes de zarpar, sin centro y con el
  /// servicio siempre habilitado. Tiene prioridad sobre [esConsecutiva].
  final bool esPreZarpe;
  final String appVersion;

  final String? encargadoCentro;
  final String? supervisorCentro;
  final String? profesional;

  final String tipoFaena;
  final String supervisor;
  final String estadoGlobal;

  // CLEAN CODE: Ahora son mapas de Strings (rutas absolutas)
  final Map<String, String?> safetyPhotosPaths;
  final Map<String, String?> safetyObservations;

  final String observacionPrevencionista;
  final Map<String, dynamic> verificacionesBuceo;
  final bool esAprobado;

  final String? horaInicio;
  final String? horaTermino;

  final String? compresor1Matricula;
  final String? compresor1Vigencia;
  final String? compresor1PH;
  final String? compresor1Buzos;

  final String? compresor2Matricula;
  final String? compresor2Vigencia;
  final String? compresor2PH;
  final String? compresor2Buzos;

  final List<PersonalDto> equipo;
  final List<InspectionItemDto> items;
  final List<ChecklistPhotoDto> checklistPhotos;
  final List<MandatoryPhotoDto> mandatoryPhotos;

  // CLEAN CODE: Lista de rutas
  final List<String> fotosGeneralesPaths;
  final List<Map<String, String>> fotosExtraObservaciones;

  final int totalCumple;
  final int totalNoCumple;
  final int totalNoAplica;
  final int totalIntolerables;
  final double sumPesoCumple;
  final double sumPesoNoCumple;

  final String? correoEmpresaServicios;

  /// Formato interno (`FormatoInspeccion`): elige el diseño del PDF.
  final String formato;

  /// Quién realiza / recibe la inspección y sus firmas (formato Searov:
  /// usuario general por empresa). Firmas: rutas PNG locales.
  final String? inspectorNombre;
  final String? recibeNombre;
  final String? firmaInspectorPath;
  final String? firmaRecibePath;

  /// Preguntas "por buzo" en orden (item_id -> texto), para la matriz de la cuadrilla.
  final Map<String, String> preguntasPorBuzo;

  InspectionReportData({
    this.empresaProveedor = 'JF INNOVA',
    required this.empresaContratista,
    required this.cliente,
    required this.logoUrl,
    required this.numeroReporte,
    required this.fecha,
    required this.centro,
    required this.area,
    required this.embarcacion,
    required this.matricula,
    this.numeroZarpe,

    // Inicializamos con mapas/listas vacías para evitar nulls
    this.safetyPhotosPaths = const {},
    this.safetyObservations = const {},
    this.esConsecutiva = false,
    this.esPreZarpe = false,
    required this.appVersion,
    this.encargadoCentro,
    this.supervisorCentro,
    this.profesional,
    required this.tipoFaena,
    required this.supervisor,
    required this.estadoGlobal,
    required this.esAprobado,
    required this.equipo,
    required this.items,
    this.checklistPhotos = const [],
    this.mandatoryPhotos = const [],
    required this.fotosGeneralesPaths, // Actualizado
    required this.fotosExtraObservaciones,
    required this.totalCumple,
    required this.totalNoCumple,
    required this.totalNoAplica,
    required this.totalIntolerables,
    required this.sumPesoCumple,
    required this.sumPesoNoCumple,
    required this.observacionPrevencionista,
    required this.verificacionesBuceo,
    this.horaInicio,
    this.horaTermino,
    this.compresor1Matricula,
    this.compresor1Vigencia,
    this.compresor1PH,
    this.compresor1Buzos,
    this.compresor2Matricula,
    this.compresor2Vigencia,
    this.compresor2PH,
    this.compresor2Buzos,

    this.correoEmpresaServicios,
    this.formato = 'ESTANDAR',
    this.inspectorNombre,
    this.recibeNombre,
    this.firmaInspectorPath,
    this.firmaRecibePath,
    this.preguntasPorBuzo = const {},
  });

  /// % de cumplimiento (0–100): pesos de las preguntas menos el descuento de
  /// las fotos con observación. Null si ninguna pregunta aplica.
  double? get porcentajeCumplimiento {
    final aplica = sumPesoCumple + sumPesoNoCumple;
    return DescuentoFotos.aplicar(
      aplica == 0 ? null : sumPesoCumple / aplica * 100,
      fotosExtraObservaciones.map((f) => f['criticidad']),
    );
  }
}

class PersonalDto {
  final String nombre;
  final String rut;
  final String cargo;
  final String matricula;
  final String rolEnFaena;

  /// Respuestas de las preguntas "por buzo": item_id -> `C` / `NC` / `N/A`.
  final Map<String, String> respuestasPorItem;

  PersonalDto({
    required this.nombre,
    required this.rut,
    this.cargo = '',
    this.matricula = '',
    required this.rolEnFaena,
    this.respuestasPorItem = const {},
  });
}

class InspectionItemDto {
  final String categoria;
  final String pregunta;
  final String respuesta;
  final String criticidad;
  final String? comentario;
  final int orden;

  // CLEAN CODE: Lista de rutas de disco, no binarios
  final List<String> fotosPaths;

  /// `ALTA` / `MEDIA` (formato Searov de embarcación); null en el resto.
  final String? potencialidad;

  /// Pregunta respondida por buzo; su respuesta aquí es la consolidada.
  final bool aplicaPorBuzo;

  InspectionItemDto({
    required this.categoria,
    required this.pregunta,
    required this.respuesta,
    required this.criticidad,
    this.comentario,
    this.orden = 0,
    this.fotosPaths = const [],
    this.potencialidad,
    this.aplicaPorBuzo = false,
  });
}

class ChecklistPhotoDto {
  final int numero;
  final String categoria;
  final String pregunta;
  final String respuesta;
  final String? comentario;
  final List<String> fotosPaths;

  ChecklistPhotoDto({
    required this.numero,
    required this.categoria,
    required this.pregunta,
    required this.respuesta,
    this.comentario,
    this.fotosPaths = const [],
  });
}

class MandatoryPhotoDto {
  final String key;
  final String title;
  final String path;

  MandatoryPhotoDto({
    required this.key,
    required this.title,
    required this.path,
  });
}
