import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:jf_innova_app/core/database/database_helper.dart';
import 'package:jf_innova_app/core/services/empresa_logo_service.dart';
import 'package:jf_innova_app/core/services/user_session.dart';
import 'package:jf_innova_app/core/utils/rut_utils.dart';
import 'package:jf_innova_app/features/inspection/domain/models/mandatory_buceo_photo_slot.dart';
import 'package:jf_innova_app/features/inspection/domain/models/pdf/inspection_report_data.dart';
import 'package:jf_innova_app/features/inspection/services/pdf_generator_service.dart';
import 'package:jf_innova_app/features/sync/services/sync_service.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:uuid/uuid.dart';
import '../../domain/formato_inspeccion.dart';
import '../../domain/resultado_pauta.dart';
import '../../domain/tipos_inspeccion.dart';
import '../../domain/models/buceo_verificacion_model.dart';
import '../../domain/models/foto_evidencia_item_id.dart';
import '../../domain/models/participante_model.dart';
import '../../domain/models/formulario_item.dart';
import '../../domain/repositories/inspection_repository.dart';
import '../../data/repositories/local_inspection_repository.dart';
import '../../data/repositories/local_nc_abiertos_repository.dart';
import '../../data/repositories/local_observaciones_pendientes_repository.dart';
import '../../../tickets/domain/ticket_reglas.dart';
import '../../../ast/domain/ast_hallazgo_vinculo.dart';
import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:jf_innova_app/shared/services/image_service.dart';
import 'package:jf_innova_app/shared/utils/debouncer.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/foundation.dart';

class InspectionFormController extends ChangeNotifier {
  final InspectionRepository _repo;
  final _syncService = SyncService();
  final _autoSaveDebouncer = Debouncer(milliseconds: 2000);
  final String activityId;
  final String tipoActividad;

  /// Formato interno del informe (preguntas y PDF); viene de la actividad,
  /// que lo hereda del módulo con que se creó. No se muestra.
  String formatoInspeccion = FormatoInspeccion.estandar;
  String? usuarioId;
  String? centroId;
  String? contratistaId;
  String? embarcacionId;
  List<FormularioItem> _items = [];
  bool _isLoading = true;
  bool _isSaving = false;
  bool pdfDiferido = false;
  bool _errorPdfNoRecuperable = false;
  bool get errorPdfNoRecuperable => _errorPdfNoRecuperable;
  String? _errorMessage;
  int _numeroSeguimiento = 0;

  /// Pre zarpe (2026-12-08): sin centro y con el servicio siempre habilitado.
  bool esPreZarpe = false;

  /// Área elegida en la configuración; se usa cuando no hay centro (pre zarpe).
  String? areaId;

  /// Columnas de la configuración que el formulario no edita. El guardado
  /// reemplaza la fila completa (`INSERT OR REPLACE`), así que se vuelven a
  /// enviar para no perderlas (antes se perdía `puerto_abierto`).
  Map<String, Object?> _columnasConfiguracion = const {};

  final Map<String, String> respuestas = {};
  final Map<String, String> observaciones = {};
  final Map<String, String> criticidades = {};
  final Map<String, File> fotosPorPregunta = {};

  final TextEditingController numeroInformeController = TextEditingController();
  final TextEditingController horaInicioController =
      TextEditingController(); // NUEVO
  final TextEditingController horaTerminoController =
      TextEditingController(); // NUEVO

  // 🟢 NUEVOS: Para capturar lo que el usuario escribe
  final TextEditingController encargadoCentroController =
      TextEditingController();
  final TextEditingController supervisorCentroController =
      TextEditingController();
  final TextEditingController supervisorNombreController =
      TextEditingController();
  final TextEditingController supervisorRutController = TextEditingController();
  final List<Map<String, dynamic>> fotosConObservacion = [];

  final TextEditingController correoEmpresaServiciosCtrl =
      TextEditingController();
  final TextEditingController numeroZarpeCtrl = TextEditingController();

  /// Quién realiza / recibe la inspección (formato Searov: el usuario de la
  /// app es general por empresa). Las firmas son PNG en el dispositivo.
  final TextEditingController inspectorNombreCtrl = TextEditingController();
  final TextEditingController recibeNombreCtrl = TextEditingController();
  String? firmaInspectorPath;
  String? firmaRecibePath;

  List<File> fotosGenerales = [];
  final Map<String, File> mandatoryPhotos = {};

  // --- VARIABLES ESPECÍFICAS DE BUCEO ---
  BuceoVerificacionModel? verificacionesBuceo;
  Map<String, dynamic>? verificacionesEmbarcacion;
  List<ParticipanteModel> participantes = [];

  // Para guardar la hora real y poder manipularla
  TimeOfDay? _timeInicio;
  TimeOfDay? _timeTermino;

  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get errorMessage => _errorMessage;
  List<FormularioItem> get items => _items;

  /// Preguntas que se responden por cada buzo de la cuadrilla.
  List<FormularioItem> get itemsPorBuzo =>
      _items.where((i) => i.aplicaPorBuzo).toList();

  /// En las pautas ponderadas la criticidad es la fija del ítem (como en el
  /// PDF diferido); en el resto, la elegida por el auditor si la hay.
  String _criticidadDe(FormularioItem item) => esPautaPonderada
      ? item.criticidad
      : (criticidades[item.id] ?? item.criticidad);

  int get totalIntolerables {
    int total = 0;
    for (final item in _items) {
      if ((respuestas[item.id] ?? 'N/A') != 'NC') continue;
      if (_criticidadDe(item) == 'Intolerable') total++;
    }
    return total;
  }

  /// Resultado por potencialidad (embarcación con formato propio); null en
  /// el resto. Es una medición distinta de la criticidad.
  ResultadoPotencialidad? get resultadoPorPotencialidad {
    if (tipoActividad != 'INSPECCION_EMBARCACION' ||
        formatoInspeccion != FormatoInspeccion.searov) {
      return null;
    }
    return FormatoInspeccion.resultadoPorPotencialidad(
      _items.map(
        (i) => (
          potencialidad: i.potencialidad,
          respuesta: respuestas[i.id] ?? 'N/A',
        ),
      ),
    );
  }

  /// Pautas de embarcación con criticidad fija (Seguridad, Habitabilidad):
  /// la criticidad no se cambia y se muestra al marcar No cumple.
  bool get esPautaPonderada =>
      tipoActividad == 'INSPECCION_EMBARCACION' &&
      FormatoInspeccion.esPautaPonderada(formatoInspeccion);

  /// Resultado ponderado de la pauta; null si no es pauta ponderada.
  CalculoPauta? get resultadoPauta {
    if (!esPautaPonderada) return null;
    return CalculoPauta.calcular(
      _items.map(
        (i) => (
          respuesta: respuestas[i.id] ?? 'N/A',
          criticidad: i.criticidad,
          peso: i.peso,
        ),
      ),
    );
  }

  /// Estado que quedará registrado en el informe, calculado antes de finalizar.
  /// En las pautas manda su resultado (también en pre zarpe: el PDF agrega
  /// "Servicio habilitado").
  ({bool aprobada, String estado}) get estadoFaenaPreview {
    final base = _estadoFaenaSinPuerto;
    final estado = estadoFaenaSegunPuerto(
      base.estado,
      puertoCerrado: puertoCerrado,
    );
    return estado == base.estado ? base : (aprobada: true, estado: estado);
  }

  /// Puerto cerrado elegido en la configuración. Solo cuenta un 0 explícito:
  /// los borradores guardados antes del arreglo de 2026-12-08 lo tienen vacío.
  bool get puertoCerrado => _columnasConfiguracion['puerto_abierto'] == 0;

  ({bool aprobada, String estado}) get _estadoFaenaSinPuerto {
    final pauta = resultadoPauta;
    if (pauta != null) {
      return (
        aprobada: pauta.resultado != ResultadoPauta.noCumple,
        estado: pauta.resultado.etiqueta,
      );
    }
    final porPotencialidad = resultadoPorPotencialidad;
    if (porPotencialidad != null) {
      return (
        aprobada: porPotencialidad.resultado != ResultadoEmbarcacion.rechazada,
        estado: porPotencialidad.resultado.etiqueta,
      );
    }
    if (esPreZarpe) return (aprobada: true, estado: 'HABILITADA');
    if (tipoActividad != 'INSPECCION_BUCEO') {
      return (aprobada: true, estado: 'REALIZADA');
    }
    final aprobada = BuceoVerificacionModel.resolverAprobacionFaena(
      verificaciones: usaVerificacionesCriticas ? verificacionesBuceo : null,
      totalIntolerables: totalIntolerables,
    );
    return (aprobada: aprobada, estado: aprobada ? 'HABILITADA' : 'SUSPENDIDA');
  }

  /// Verificaciones críticas IV–VIII, estado final manual y fotos
  /// complementarias: solo en el formato estándar. Searov no las tiene y su
  /// estado de buceo sale solo de los hallazgos intolerables.
  /// Fotos con observación con criticidad (descuenta del %): no en Searov,
  /// cuyo PDF no muestra el % de cumplimiento.
  bool get pideCriticidadFotos => formatoInspeccion != FormatoInspeccion.searov;

  bool get usaVerificacionesCriticas =>
      formatoInspeccion != FormatoInspeccion.searov;

  bool _disposed = false;

  @override
  void dispose() {
    _autoSaveDebouncer.cancel();
    numeroInformeController.dispose();
    horaInicioController.dispose(); // NUEVO
    horaTerminoController.dispose(); // NUEVO
    encargadoCentroController.dispose();
    supervisorNombreController.dispose();
    supervisorRutController.dispose(); // 🟢 Limpieza
    supervisorCentroController.dispose(); // 🟢 Limpieza
    numeroZarpeCtrl.dispose(); // 🟢 Limpieza
    correoEmpresaServiciosCtrl.dispose();
    inspectorNombreCtrl.dispose();
    recibeNombreCtrl.dispose();
    _disposed = true;
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  InspectionFormController({
    required this.activityId,
    required this.tipoActividad,
    this.centroId,
  }) : _repo = LocalInspectionRepository() {
    _init();
  }

  /// Auto-guardado silencioso con debouncer (red de seguridad contra pérdida de datos)
  void _triggerAutoSave() {
    if (_isSaving || _isLoading) return;
    _autoSaveDebouncer.run(() async {
      if (_disposed || _isSaving) return;
      try {
        await _persistirDatos(esBorrador: true);
        debugPrint("💾 Auto-guardado silencioso completado");
      } catch (e) {
        debugPrint("⚠️ Auto-guardado falló (no crítico): $e");
      }
    });
  }

  Future<void> _init() async {
    try {
      _isLoading = true;
      notifyListeners();

      // 1. Cargar Datos de la Actividad desde SQLite
      if (_repo is LocalInspectionRepository) {
        final data = await (_repo).getActividad(activityId);

        if (data != null) {
          centroId = data['centro_id']?.toString();
          usuarioId = data['usuario_id']?.toString();
          contratistaId = data['contratista_id']?.toString();
          embarcacionId = data['embarcacion_id']?.toString();
          _numeroSeguimiento = data['numero_seguimiento'] as int? ?? 0;
          esPreZarpe = (data['es_pre_zarpe'] as int? ?? 0) == 1;
          areaId = data['area_id']?.toString();
          _columnasConfiguracion = {
            for (final k in const [
              'puerto_abierto',
              'observaciones_generales',
              'app_version',
              'empresa_id',
              'area_id',
              'es_pre_zarpe',
            ])
              if (data.containsKey(k)) k: data[k],
          };
          formatoInspeccion =
              data['formato_informe']?.toString() ?? FormatoInspeccion.estandar;
          inspectorNombreCtrl.text = data['inspector_nombre']?.toString() ?? '';
          recibeNombreCtrl.text = data['recibe_nombre']?.toString() ?? '';
          firmaInspectorPath = data['firma_inspector_path']?.toString();
          firmaRecibePath = data['firma_recibe_path']?.toString();

          final numeroReal = data['numero_reporte']?.toString();

          if (numeroReal != null &&
              numeroReal.isNotEmpty &&
              numeroReal != "null") {
            numeroInformeController.text = numeroReal;
          } else {
            // Borrador sin número: estimar desde Supabase/SQLite
            _cargarNumeroEstimado();
          }
        }
      }

      // 2. Cargar Items (el banco depende del formato de la empresa)
      _items = await _repo.getItems(
        FormatoInspeccion.bancoPreguntas(tipoActividad, formatoInspeccion),
      );
      if (_items.isEmpty && esPautaPonderada) {
        // Sin el banco de la pauta no hay que caer al de la Original.
        _errorMessage =
            "No están descargadas las preguntas de esta pauta. Sincroniza con "
            "internet y vuelve a abrir la inspección.";
      } else if (_items.isEmpty &&
          formatoInspeccion != FormatoInspeccion.estandar) {
        debugPrint(
          "⚠️ Sin preguntas para el formato $formatoInspeccion; uso el banco estándar.",
        );
        _items = await _repo.getItems(tipoActividad);
      }

      // 3. Cargar Respuestas Previas
      final datos = await _repo.cargarRespuestasGuardadas(activityId);
      datos.forEach((id, val) {
        if (val['estado'] != null) respuestas[id] = val['estado'];
        if (val['observacion'] != null) observaciones[id] = val['observacion'];
        if (val['criticidad'] != null) criticidades[id] = val['criticidad'];
        _subsanaGuardado[id] = val['subsana_ticket_id'] as String?;
      });

      // 4. Cargar Fotos Previas (Solo local) - CLEAN CODE APLICADO
      if (_repo is LocalInspectionRepository) {
        final fotos = await (_repo).getFotosPendientes(activityId);
        final idsPreguntas = _items.map((p) => p.id).toSet();

        for (var f in fotos) {
          final file = File(f['local_path'] as String);

          // CORRECCIÓN CRÍTICA: Lectura de disco asíncrona para no congelar la UI
          if (await file.exists()) {
            final itemId = f['item_id'] as String?;

            switch (FotoEvidenciaItemId.clasificar(
              itemId,
              idsPreguntas: idsPreguntas,
            )) {
              case FotoEvidenciaTipo.general:
                fotosGenerales.add(file);
              case FotoEvidenciaTipo.obligatoria:
                mandatoryPhotos[FotoEvidenciaItemId.claveObligatoria(itemId)!] =
                    file;
              case FotoEvidenciaTipo.verificacion:
                // Se reasignan a su verificación en
                // _recuperarFotosVerificacionesDesdePendientes().
                break;
              case FotoEvidenciaTipo.pregunta:
                fotosPorPregunta[itemId!] = file;
              case FotoEvidenciaTipo.observacionExtra:
                fotosConObservacion.add({
                  'id': itemId, // Usamos el UUID real
                  'file': file,
                  'observacion': f['descripcion'] ?? '',
                  'criticidad': f['criticidad'],
                  'repite_ticket_id': f['repite_ticket_id'],
                  'repite_foto_id': f['repite_foto_id'],
                  'vinculo_tipo': f['vinculo_tipo'],
                  'repite_titulo': f['repite_titulo'],
                  'repite_ref': f['repite_ref'],
                });
            }
          }
        }
      }

      // 5. CARGAR DATOS ESPECÍFICOS (BUCEO)
      await cargarDatosEspecificos();
      for (final p in participantes) {
        _completarRespuestasPorBuzo(p);
      }
      await _recuperarFotosVerificacionesDesdePendientes();
      await _cargarObservacionesPendientes();
      await _cargarTicketsAbiertos();
    } catch (e) {
      _errorMessage = "Error cargando: $e";
      debugPrint("❌ Error en _init: $e");
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> cargarDatosEspecificos() async {
    try {
      participantes = await _repo.getParticipantes(activityId);

      // Bifurcación Limpia (SOLID)
      if (tipoActividad == 'INSPECCION_BUCEO') {
        final datosBuceo = await _repo.getVerificacionesBuceo(activityId);
        if (datosBuceo != null) {
          verificacionesBuceo = datosBuceo;
          encargadoCentroController.text = datosBuceo.encargadoCentro ?? '';
          supervisorCentroController.text = datosBuceo.supervisorCentro ?? '';
          supervisorNombreController.text = datosBuceo.supervisorNombre ?? '';
          supervisorRutController.text = datosBuceo.supervisorRut ?? '';
        } else {
          verificacionesBuceo = BuceoVerificacionModel(actividadId: activityId);
        }
        _manejarHoras(
          verificacionesBuceo?.horaInicio,
          verificacionesBuceo?.horaTermino,
        );
      } else if (tipoActividad == 'INSPECCION_EMBARCACION') {
        if (_repo is LocalInspectionRepository) {
          verificacionesEmbarcacion = await (_repo)
              .getVerificacionesEmbarcacion(activityId);
          if (verificacionesEmbarcacion != null) {
            correoEmpresaServiciosCtrl.text =
                verificacionesEmbarcacion!['correo_empresa'] ?? '';
            numeroZarpeCtrl.text =
                verificacionesEmbarcacion!['numero_zarpe'] ?? '';
          }
        }
        // Cargar horas guardadas de embarcación
        _manejarHoras(
          verificacionesEmbarcacion?['hora_inicio'],
          verificacionesEmbarcacion?['hora_termino'],
        );
      }
    } catch (e) {
      debugPrint("Error cargando datos específicos: $e");
    }
  }

  Future<void> _recuperarFotosVerificacionesDesdePendientes() async {
    if (tipoActividad != 'INSPECCION_BUCEO' ||
        _repo is! LocalInspectionRepository ||
        verificacionesBuceo == null) {
      return;
    }

    final fotos = await _repo.getFotosPendientes(activityId);
    for (final foto in fotos) {
      final itemId = foto['item_id']?.toString();
      final nombre = FotoEvidenciaItemId.claveVerificacion(itemId);
      if (nombre == null) continue;

      final path = foto['local_path']?.toString();
      if (path == null || path.isEmpty || !File(path).existsSync()) continue;

      switch (nombre) {
        case 'autorizacion':
          verificacionesBuceo!.imgAutorizacion ??= path;
        case 'induccion':
          verificacionesBuceo!.imgInduccion ??= path;
        case 'permiso':
          verificacionesBuceo!.imgPermiso ??= path;
        case 'plan':
          verificacionesBuceo!.imgPlan ??= path;
        case 'examenes':
          verificacionesBuceo!.imgExamenes ??= path;
      }
    }
  }

  // Refactor DRY para no repetir la lógica de horas
  void _manejarHoras(String? hInicio, String? hTermino) {
    if (hInicio != null && hInicio.isNotEmpty) {
      horaInicioController.text = hInicio;
      try {
        final parts = hInicio.split(":");
        _timeInicio = TimeOfDay(
          hour: int.parse(parts[0]),
          minute: int.parse(parts[1]),
        );
      } catch (_) {}
    } else {
      final now = TimeOfDay.now();
      _timeInicio = now;
      horaInicioController.text =
          "${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}";
    }

    if (hTermino != null && hTermino.isNotEmpty) {
      horaTerminoController.text = hTermino;
      try {
        final parts = hTermino.split(":");
        _timeTermino = TimeOfDay(
          hour: int.parse(parts[0]),
          minute: int.parse(parts[1]),
        );
      } catch (_) {}
    }
  }

  // --- NUEVA FUNCIÓN PARA ACTUALIZAR HORAS DESDE LA VISTA ---
  void actualizarHora(bool esInicio, TimeOfDay picked) {
    final formatted =
        "${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}";

    if (esInicio) {
      _timeInicio = picked;
      horaInicioController.text = formatted;
      // Solo actualizamos el modelo de buceo si corresponde
      if (tipoActividad == 'INSPECCION_BUCEO') {
        updateVerificacion((m) => m.horaInicio = formatted);
      }
    } else {
      _timeTermino = picked;
      horaTerminoController.text = formatted;
      if (tipoActividad == 'INSPECCION_BUCEO') {
        updateVerificacion((m) => m.horaTermino = formatted);
      }
    }
    // Forzamos a la UI a redibujar los relojes
    notifyListeners();
    _triggerAutoSave();
  }

  // Helper para que el widget sepa qué hora mostrar en el reloj
  TimeOfDay getHoraInicialReloj(bool esInicio) {
    if (esInicio) return _timeInicio ?? TimeOfDay.now();
    return _timeTermino ?? TimeOfDay.now();
  }

  void updateVerificacion(Function(BuceoVerificacionModel) updates) {
    verificacionesBuceo ??= BuceoVerificacionModel(actividadId: activityId);
    updates(verificacionesBuceo!);
    notifyListeners();
  }

  // // 🟢 NUEVO: Método para cambiar el estado manual de embarcación
  // void setEstadoManualEmbarcacion(String? nuevoEstado) {
  //   estadoManualEmbarcacion = nuevoEstado;
  //   notifyListeners();
  // }

  void agregarParticipante(ParticipanteModel participante) {
    if (!participantes.any((p) => p.personalId == participante.personalId)) {
      participantes.add(participante);

      // --- BLOQUE DE AUTOMATIZACIÓN ---
      // Verificamos si el cargo contiene la palabra "Supervisor" (insensible a mayúsculas)
      final cargo = participante.cargo.toLowerCase();

      if (cargo.contains('supervisor')) {
        debugPrint(
          "🤖 Auto-rellenando Supervisor Contratista: ${participante.nombreCompleto}",
        );

        // 1. Llenamos los TextFields visualmente
        supervisorNombreController.text = participante.nombreCompleto;
        supervisorRutController.text = participante.rut;

        // 2. Actualizamos el modelo de datos por debajo
        updateVerificacion((m) {
          m.supervisorNombre = participante.nombreCompleto;
          m.supervisorRut = participante.rut;
        });
      }
      // -------------------------------

      _completarRespuestasPorBuzo(participante);
      _consolidarRespuestasPorBuzo();
      notifyListeners();
      _triggerAutoSave();
    }
  }

  /// Un buzo nuevo parte con todas sus preguntas "por buzo" en Cumple;
  /// el inspector cambia solo las que fallan.
  void _completarRespuestasPorBuzo(ParticipanteModel participante) {
    for (final item in itemsPorBuzo) {
      participante.respuestasPersonal.putIfAbsent(item.id, () => 'C');
    }
  }

  void setRespuestaBuzo(String personalId, String itemId, String valor) {
    final index = participantes.indexWhere((p) => p.personalId == personalId);
    if (index == -1) return;
    participantes[index].respuestasPersonal[itemId] = valor;
    _consolidarRespuestasPorBuzo();
    notifyListeners();
    _triggerAutoSave();
  }

  /// Lleva las respuestas por buzo a la respuesta de cada pregunta, para que
  /// conteos, tickets y PDF las traten como cualquier otra pregunta.
  void _consolidarRespuestasPorBuzo() {
    for (final item in itemsPorBuzo) {
      final consolidada = FormatoInspeccion.consolidarPorBuzo(
        participantes.map((p) => p.respuestasPersonal[item.id]),
      );
      if (consolidada == null) {
        // Sin buzos: se guarda N/A para pisar respuestas anteriores.
        respuestas[item.id] = 'N/A';
        observaciones.remove(item.id);
        continue;
      }
      respuestas[item.id] = consolidada;
      final fallan = participantes
          .where((p) => p.respuestasPersonal[item.id] == 'NC')
          .map((p) => p.nombreCompleto)
          .toList();
      if (fallan.isEmpty) {
        observaciones.remove(item.id);
      } else {
        observaciones[item.id] = 'No cumple: ${fallan.join(', ')}';
      }
    }
  }

  void removerParticipante(String personalId) {
    participantes.removeWhere((p) => p.personalId == personalId);
    _consolidarRespuestasPorBuzo();
    notifyListeners();
    _triggerAutoSave();
  }

  void onFirmanteChanged() => _triggerAutoSave();

  /// Guarda la firma dibujada como PNG local y la deja asociada a la actividad.
  Future<void> guardarFirma({
    required bool inspector,
    required Uint8List png,
  }) async {
    final dir = Directory(
      '${(await getApplicationDocumentsDirectory()).path}/firmas_inspeccion',
    );
    if (!await dir.exists()) await dir.create(recursive: true);
    final rol = inspector ? 'inspector' : 'recibe';
    final file = File(
      '${dir.path}/${activityId}_${rol}_${DateTime.now().millisecondsSinceEpoch}.png',
    );
    await file.writeAsBytes(png, flush: true);
    final anterior = inspector ? firmaInspectorPath : firmaRecibePath;
    if (anterior != null) {
      try {
        await File(anterior).delete();
      } catch (_) {}
    }
    if (inspector) {
      firmaInspectorPath = file.path;
    } else {
      firmaRecibePath = file.path;
    }
    if (_disposed) return;
    notifyListeners();
    _triggerAutoSave();
  }

  void setRespuesta(String id, String val) {
    respuestas[id] = val;
    notifyListeners();
    _triggerAutoSave();
  }

  void setObservacion(String id, String val) {
    observaciones[id] = val;
    _triggerAutoSave();
  }

  void setCriticidad(String id, String val) {
    criticidades[id] = val;
    notifyListeners();
    _triggerAutoSave();
  }

  void agregarFotosConObservacion(List<File> nuevasFotos) {
    for (var f in nuevasFotos) {
      fotosConObservacion.add({
        'id': const Uuid()
            .v4(), // ID único temporal para manejar la lista en la UI
        'file': f,
        'observacion': '', // Inicia vacío
      });
    }
    notifyListeners();
    _triggerAutoSave();
  }

  void actualizarTextoFotoObservacion(String id, String texto) {
    final index = fotosConObservacion.indexWhere((e) => e['id'] == id);
    if (index != -1) {
      fotosConObservacion[index]['observacion'] = texto;
      // Nota Senior: NO llamo notifyListeners() aquí. Si lo hago, cada letra
      // que el usuario escriba redibujará toda la vista, causando lag.
      // Solo se avisa si cambia la sugerencia de vínculo.
      _actualizarSugerenciaFoto(fotosConObservacion[index]);
    }
  }

  void setCriticidadFotoObservacion(String id, String criticidad) {
    final index = fotosConObservacion.indexWhere((e) => e['id'] == id);
    if (index == -1) return;
    fotosConObservacion[index]['criticidad'] = criticidad;
    notifyListeners();
    _triggerAutoSave();
  }

  void eliminarFotoObservacion(String id) {
    fotosConObservacion.removeWhere((e) => e['id'] == id);
    _sugerenciasFoto.remove(id);
    notifyListeners();
    _triggerAutoSave();
  }

  // --- Tickets abiertos de NC por pregunta (subsanar en la inspección) ----

  /// Ticket abierto de cada pregunta (por `item_id`) en esta embarcación y
  /// tipo de inspección, desde la caché local (2026-12-17). Sin embarcación
  /// no hay (como los NC).
  Map<String, NcAbierto> ticketsAbiertos = const {};

  /// Preguntas en que el auditor apagó "Subsanar el ticket".
  final Set<String> _noSubsanar = {};

  /// `subsana_ticket_id` guardado en el borrador, para recuperar el
  /// interruptor al reabrirlo.
  final Map<String, String?> _subsanaGuardado = {};

  bool subsanarTicket(String itemId) => !_noSubsanar.contains(itemId);

  void setSubsanarTicket(String itemId, bool valor) {
    valor ? _noSubsanar.remove(itemId) : _noSubsanar.add(itemId);
    notifyListeners();
    _triggerAutoSave();
  }

  /// Ticket que subsanará la respuesta de [itemId] al sincronizar, o null.
  String? ticketASubsanar(String itemId) => TicketReglas.ticketASubsanar(
    ticketAbiertoId: ticketsAbiertos[itemId]?.ticketId,
    respuesta: respuestas[itemId],
    tieneFoto: fotosPorPregunta.containsKey(itemId),
    subsanar: subsanarTicket(itemId),
  );

  Future<void> _cargarTicketsAbiertos() async {
    final emb = embarcacionId;
    if (emb == null || emb.isEmpty) return;
    try {
      ticketsAbiertos = await LocalNcAbiertosRepository().getAbiertos(
        tipoActividad: tipoActividad,
        embarcacionId: emb,
        empresaId: UserSession().empresaId,
      );
      // Borrador: si quedó Cumple con foto pero sin ticket a subsanar, el
      // auditor había apagado el interruptor.
      for (final id in ticketsAbiertos.keys) {
        if (respuestas[id] == 'C' &&
            fotosPorPregunta.containsKey(id) &&
            _subsanaGuardado.containsKey(id) &&
            _subsanaGuardado[id] == null) {
          _noSubsanar.add(id);
        }
      }
    } catch (e) {
      debugPrint('⚠️ No se pudieron cargar los tickets abiertos: $e');
    }
  }

  // --- Observaciones que se repiten (tickets de fotos con observación) ----

  /// Observaciones pendientes de la misma embarcación y tipo de inspección
  /// (con ticket abierto o de inspecciones propias aún sin ticket). Sin
  /// embarcación no hay vínculo (como los NC).
  List<ObservacionPendiente> observacionesPendientes = const [];
  final Map<String, ObservacionPendiente> _sugerenciasFoto = {};

  Future<void> _cargarObservacionesPendientes() async {
    final emb = embarcacionId;
    if (emb == null || emb.isEmpty) return;
    try {
      final lista = await LocalObservacionesPendientesRepository()
          .getPendientes(
            tipoActividad: tipoActividad,
            embarcacionId: emb,
            empresaId: UserSession().empresaId,
            excluirActividadId: activityId,
          );
      lista.sort(
        (a, b) =>
            (b.fecha ?? DateTime(2000)).compareTo(a.fecha ?? DateTime(2000)),
      );
      observacionesPendientes = lista;
      for (final f in fotosConObservacion) {
        _actualizarSugerenciaFoto(f, notificar: false);
      }
    } catch (e) {
      debugPrint('⚠️ No se pudieron cargar observaciones pendientes: $e');
    }
  }

  String? _vinculoDe(Map<String, dynamic> f) =>
      (f['repite_ticket_id'] ?? f['repite_foto_id'])?.toString();

  /// Pendientes que aún no se usan en otra foto de esta inspección.
  List<ObservacionPendiente> observacionesDisponibles({String? paraFotoId}) {
    final usados = {
      for (final f in fotosConObservacion)
        if (f['id'] != paraFotoId && _vinculoDe(f) != null) _vinculoDe(f)!,
    };
    return observacionesPendientes
        .where((p) => !usados.contains(p.hallazgoId))
        .toList();
  }

  ObservacionPendiente? sugerenciaFoto(String id) => _sugerenciasFoto[id];

  void _actualizarSugerenciaFoto(
    Map<String, dynamic> f, {
    bool notificar = true,
  }) {
    final id = f['id'].toString();
    final antes = _sugerenciasFoto[id];
    ObservacionPendiente? nueva;
    if (_vinculoDe(f) == null &&
        f['vinculo_tipo'] != AstVinculoTipo.descartado) {
      nueva = AstVinculo.mejorCandidato<ObservacionPendiente>(
        texto: f['observacion']?.toString() ?? '',
        candidatos: observacionesDisponibles(paraFotoId: id),
        textosDe: (p) => [p.titulo, ?p.tituloUltimo],
        umbral: AstVinculo.umbralSugerencia,
      )?.candidato;
    }
    if (nueva == null) {
      _sugerenciasFoto.remove(id);
    } else {
      _sugerenciasFoto[id] = nueva;
    }
    if (notificar && antes?.hallazgoId != nueva?.hallazgoId) {
      notifyListeners();
    }
  }

  /// Vincula la foto [id] a la observación pendiente [p] (MANUAL o
  /// SUGERENCIA). Si la foto no tiene texto, toma el de la anterior.
  void vincularFotoObservacion(String id, ObservacionPendiente p, String tipo) {
    final index = fotosConObservacion.indexWhere((e) => e['id'] == id);
    if (index == -1) return;
    final f = fotosConObservacion[index];
    if ((f['observacion']?.toString().trim() ?? '').isEmpty) {
      f['observacion'] = p.titulo;
    }
    f['repite_ticket_id'] = p.local ? null : p.ticketId;
    f['repite_foto_id'] = p.local ? p.hallazgoId : null;
    f['vinculo_tipo'] = tipo;
    f['repite_titulo'] = p.tituloVisible;
    f['repite_ref'] = [
      p.referencia,
      if (p.codigoTicket != null) p.codigoTicket!,
    ].join(' · ');
    _sugerenciasFoto.remove(id);
    notifyListeners();
    _triggerAutoSave();
  }

  void quitarVinculoFotoObservacion(String id) {
    final index = fotosConObservacion.indexWhere((e) => e['id'] == id);
    if (index == -1) return;
    final f = fotosConObservacion[index];
    for (final k in [
      'repite_ticket_id',
      'repite_foto_id',
      'vinculo_tipo',
      'repite_titulo',
      'repite_ref',
    ]) {
      f[k] = null;
    }
    _actualizarSugerenciaFoto(f, notificar: false);
    notifyListeners();
    _triggerAutoSave();
  }

  /// "No es la misma": no se sugiere más y el sync no la vincula solo.
  void descartarSugerenciaFoto(String id) {
    final index = fotosConObservacion.indexWhere((e) => e['id'] == id);
    if (index == -1) return;
    fotosConObservacion[index]['vinculo_tipo'] = AstVinculoTipo.descartado;
    _sugerenciasFoto.remove(id);
    notifyListeners();
    _triggerAutoSave();
  }

  Future<void> setMandatoryPhoto(String key, File file) async {
    mandatoryPhotos[key] = file;
    notifyListeners();

    try {
      if (_repo is LocalInspectionRepository) {
        final slot = mandatoryBuceoPhotoSlots.firstWhere(
          (entry) => entry.key == key,
        );
        final rutaSegura = await (_repo).saveFoto(
          activityId: activityId,
          itemId: mandatoryPhotoItemId(key),
          file: XFile(file.path),
          descripcion: slot.title,
        );
        mandatoryPhotos[key] = File(rutaSegura);
        notifyListeners();
      }
    } catch (e) {
      debugPrint("⚠️ Error guardando foto obligatoria $key: $e");
    }
  }

  void removeMandatoryPhoto(String key) {
    mandatoryPhotos.remove(key);
    notifyListeners();
    _triggerAutoSave();
  }

  // --- MÉTODOS DE FOTO BLINDADOS (GUARDADO INMEDIATO) ---

  Future<void> setFotoPregunta(String id, File f) async {
    // 1. UI Optimista
    fotosPorPregunta[id] = f;
    notifyListeners();

    try {
      if (_repo is LocalInspectionRepository) {
        debugPrint("🛡️ Blindando foto inmediata item $id...");
        // AWAIT CRÍTICO: No dejamos que el código siga hasta que esté en disco seguro
        final rutaSegura = await (_repo).saveFoto(
          activityId: activityId,
          itemId: id,
          file: XFile(f.path),
          descripcion: 'Item $id',
        );
        // Actualizamos la referencia a la ruta segura
        fotosPorPregunta[id] = File(rutaSegura);
        debugPrint("🔒 Foto segura OK.");
      }
    } catch (e) {
      debugPrint("⚠️ Error blindando foto: $e");
    }
  }

  Future<void> setFotosGenerales(List<File> newFiles) async {
    // 1. UI Optimista
    fotosGenerales = newFiles;
    notifyListeners();

    try {
      if (_repo is LocalInspectionRepository) {
        debugPrint("🛡️ Blindando galería general...");
        List<File> listaSegura = [];

        for (var f in newFiles) {
          // Si ya es segura, la mantenemos
          if (f.path.contains("inspecciones_img")) {
            listaSegura.add(f);
            continue;
          }
          // Si es nueva, la guardamos
          // Sin descripción real: así el generador de tickets no la confunde
          // con una "foto con observación".
          final rutaSegura = await (_repo).saveFoto(
            activityId: activityId,
            itemId: null,
            file: XFile(f.path),
            descripcion: '',
          );
          listaSegura.add(File(rutaSegura));
        }
        // Actualizamos la lista con puras rutas seguras
        fotosGenerales = listaSegura;
        notifyListeners();
        debugPrint("🔒 Galería segura OK.");
      }
    } catch (e) {
      debugPrint("⚠️ Error blindando galería: $e");
    }
  }

  void clearError() {
    _errorMessage = null;
    _errorPdfNoRecuperable = false;
    notifyListeners();
  }

  /// Determina si un error es de red/conexión (diferir tiene sentido)
  /// vs un error local (diferir NO lo arreglará).
  bool _esErrorDeRed(Object e) {
    final msg = e.toString().toLowerCase();
    return msg.contains('socket') ||
        msg.contains('connection') ||
        msg.contains('timeout') ||
        msg.contains('network') ||
        msg.contains('host') ||
        msg.contains('handshake') ||
        msg.contains('certificate');
  }

  /// Convierte una excepción en un mensaje amigable para el usuario.
  String _mensajeErrorAmigable(Object e) {
    final msg = e.toString().toLowerCase();
    if (msg.contains('no space') || msg.contains('disk full')) {
      return 'No hay espacio en el dispositivo.';
    }
    if (msg.contains('permission denied') || msg.contains('access denied')) {
      return 'Sin permisos para guardar archivos.';
    }
    if (msg.contains('unique constraint') || msg.contains('duplicate')) {
      return 'Registro duplicado en la base de datos.';
    }
    if (msg.contains('database') || msg.contains('sqlite')) {
      return 'Error en la base de datos local.';
    }
    if (_esErrorDeRed(e)) {
      return 'Sin conexión a internet.';
    }
    return 'Error inesperado al guardar datos.';
  }

  Future<bool> guardarBorrador({bool silent = false}) async {
    // MUTEX: Evita que el usuario spamee el guardado
    if (_isSaving) return false;

    _isSaving = true;
    if (!silent) notifyListeners();

    try {
      // 1. Guardado Local Inmediato (Tu red de seguridad nivel 1)
      await _persistirDatos(esBorrador: true);

      // 2. Respaldo en la Nube (Tu red de seguridad nivel 2)
      // AWAIT CRÍTICO: Esperamos a que termine el sync antes de liberar el Mutex.
      // Esto previene los crasheos por Deadlock en SQLite.
      try {
        await _iniciarSincronizacionSegura();
      } catch (e) {
        debugPrint(
          "⚠️ Borrador guardado localmente, pero falló el respaldo en la nube: $e",
        );
        // No lanzamos el error hacia arriba para no arruinar la experiencia.
        // Si no hay internet, se queda en local y ya está.
      }

      return true;
    } catch (e) {
      _errorMessage = "Error guardando borrador: $e";
      return false;
    } finally {
      // 3. Liberamos el cerrojo para que la app pueda seguir funcionando
      _isSaving = false;
      if (!silent) notifyListeners();
    }
  }

  Future<void> _iniciarSincronizacionSegura() async {
    try {
      await _syncService.sincronizarTodo();
    } catch (e) {
      debugPrint("⚠️ Sync falló (offline): $e");
    }
  }

  // EN InspectionFormController

  // EN InspectionFormController.dart

  /// Carga fonts y logo para generación de PDF. Funciona offline (assets locales).
  Future<
    ({
      Uint8List fontReg,
      Uint8List fontBold,
      Uint8List fontItalic,
      Uint8List? logoBytes,
    })
  >
  _loadPdfAssets() async {
    final fontReg = await rootBundle.load("assets/fonts/OpenSans-Regular.ttf");
    final fontBold = await rootBundle.load("assets/fonts/OpenSans-Bold.ttf");
    final fontItalic = await rootBundle.load(
      "assets/fonts/OpenSans-Italic.ttf",
    );

    Uint8List? logoBytes;
    try {
      logoBytes = await EmpresaLogoService.instance.getLogoInspeccionActiva(
        formato: formatoInspeccion,
      );
    } catch (e) {
      debugPrint("⚠️ No se pudo cargar el logo: $e");
    }

    return (
      fontReg: fontReg.buffer.asUint8List(),
      fontBold: fontBold.buffer.asUint8List(),
      fontItalic: fontItalic.buffer.asUint8List(),
      logoBytes: logoBytes,
    );
  }

  String? _textoONull(TextEditingController c) {
    final t = c.text.trim();
    return t.isEmpty ? null : t;
  }

  Future<bool> finalizarInspeccion() async {
    // 1. Limpiamos errores previos
    _errorMessage = null;
    _errorPdfNoRecuperable = false;

    // Usuario general por empresa: el informe debe decir quién inspeccionó.
    if (formatoInspeccion == FormatoInspeccion.searov &&
        inspectorNombreCtrl.text.trim().isEmpty) {
      _errorMessage = "Indica quién realiza la inspección (sección Firmas).";
      notifyListeners();
      return false;
    }

    // Pauta ponderada: sin ninguna respuesta Cumple / No cumple no hay %.
    final pauta = resultadoPauta;
    if (pauta != null && !pauta.hayAplicables) {
      _errorMessage =
          "Responde al menos una pregunta con Cumple o No cumple para calcular el resultado.";
      notifyListeners();
      return false;
    }

    // La criticidad de cada foto con observación descuenta del % (2026-12-15).
    if (pideCriticidadFotos &&
        fotosConObservacion.any((f) => f['criticidad'] == null)) {
      _errorMessage =
          "Elige la criticidad de cada foto con observación (sección Fotos con observación).";
      notifyListeners();
      return false;
    }

    // 2. Validación de Negocio (Buceo necesita al menos 1 participante)
    if (tipoActividad == 'INSPECCION_BUCEO') {
      if (participantes.isEmpty) {
        _errorMessage = "Debe haber al menos 1 participante en la cuadrilla.";
        notifyListeners();
        return false;
      }
    }

    _isSaving = true;
    notifyListeners();

    try {
      debugPrint("🚀 FINALIZAR: Iniciando proceso...");

      // ---------------------------------------------------------
      // PASO 1: GUARDAR COMO BORRADOR PRIMERO (protege los datos)
      // ---------------------------------------------------------
      // Guardamos como borrador para no perder datos si falla algo después
      await _persistirDatos(esBorrador: true, pdfUrlFinal: null);

      // ---------------------------------------------------------
      // PASO 2: SINCRONIZAR PARA OBTENER NUMERO DE INFORME
      // ---------------------------------------------------------
      // Intentamos sincronizar para obtener el número de informe real.
      // Si falla (sin conexión), usamos un número provisional.
      debugPrint("🔄 Sincronizando para obtener N° de Informe...");
      try {
        await _syncService.sincronizarTodo();
        await recargarNumeroDesdeDB();
        debugPrint("✅ N° Informe obtenido: ${numeroInformeController.text}");
      } catch (e) {
        debugPrint("⚠️ Sync falló (modo offline): $e");
        // Continuamos con número provisional
      }

      // Si no hay número de informe definitivo (offline o aún no asignado),
      // diferir la generación del PDF hasta que haya conexión
      final textoNumero = numeroInformeController.text;
      final bool tieneNumeroReal =
          textoNumero.isNotEmpty &&
          !textoNumero.startsWith("PROV-") &&
          !textoNumero.startsWith("~");

      if (!tieneNumeroReal) {
        // OFFLINE: Guardar como finalizado SIN PDF
        // El PDF se generará con el número real cuando DeferredPdfService
        // lo procese después de que el trigger de Supabase asigne el número.
        debugPrint(
          "📴 Sin número real. Guardando sin PDF (se generará al reconectar).",
        );
        pdfDiferido = true;

        await _persistirDatos(
          esBorrador: false,
          pdfUrlFinal: null,
          pdfPathLocal: null,
        );

        // Sync para subir el estado "En Seguimiento" a Supabase
        // (el sync previo subió como "En Progreso", necesitamos re-sincronizar)
        _syncService
            .sincronizarTodo()
            .then((_) async {
              if (!_disposed) await recargarNumeroDesdeDB();
            })
            .catchError((e) {
              debugPrint("⚠️ Sync post-finalización offline falló: $e");
            });

        // Limpieza de memoria
        fotosPorPregunta.clear();
        fotosGenerales.clear();
        participantes.clear();

        return true;
      }

      // ONLINE: Continuar con generación de PDF (tiene número real)
      // Si falla (ej. error de PDF, fonts, etc.), fallback a modo offline
      try {
        pdfDiferido = false;

        // ---------------------------------------------------------
        // PASO 3: CARGAR ASSETS EN EL HILO PRINCIPAL (MAIN THREAD)
        // ---------------------------------------------------------
        final assets = await _loadPdfAssets();

        // ---------------------------------------------------------
        // PASO 4: PREPARAR DATOS (DTO) - ahora con número real
        // ---------------------------------------------------------
        bool esConsecutivaFinal = (_numeroSeguimiento == 1);
        final reportData = await _buildReportData(
          esConsecutiva: esConsecutivaFinal,
        );

        final params = PdfIsolateParams(
          data: reportData,
          fontRegular: assets.fontReg,
          fontBold: assets.fontBold,
          fontItalic: assets.fontItalic,
          logoBytes: assets.logoBytes,
        );

        // ---------------------------------------------------------
        // PASO 5: GENERAR PDF EN ISOLATE (OTRO HILO)
        // ---------------------------------------------------------
        debugPrint("🧵 ISOLATE: Generando PDF en segundo plano...");

        final pdfBytes = await compute(generatePdfEntryPoint, params);

        debugPrint("✅ PDF Generado (${pdfBytes.lengthInBytes / 1024} KB).");

        // ---------------------------------------------------------
        // PASO 6: GUARDAR PDF LOCALMENTE Y SUBIR A STORAGE
        // ---------------------------------------------------------
        String? pdfUrlSubido;
        String? pdfPathLocal;

        // 6.1 Guardar PDF localmente primero (siempre funciona)
        try {
          final directory = await getApplicationDocumentsDirectory();
          final nombreArchivo = "reporte_${reportData.numeroReporte}.pdf";
          final localFile = File('${directory.path}/$nombreArchivo');
          await localFile.writeAsBytes(pdfBytes);
          pdfPathLocal = localFile.path;
          debugPrint("💾 PDF guardado localmente: $pdfPathLocal");
        } catch (e) {
          debugPrint("❌ Error guardando PDF local: $e");
          final detalle = _mensajeErrorAmigable(e);
          _errorMessage = "No se pudo guardar el PDF: $detalle";
          _isSaving = false;
          notifyListeners();
          return false;
        }

        // 6.2 Intentar subir a Storage (puede fallar sin conexión)
        try {
          final supabase = Supabase.instance.client;
          final nombreArchivo = "reporte_${reportData.numeroReporte}.pdf";
          final pathStorage = "$activityId/$nombreArchivo";

          debugPrint("☁️ Subiendo PDF a Storage...");
          await supabase.storage
              .from('reportes')
              .uploadBinary(
                pathStorage,
                pdfBytes,
                fileOptions: const FileOptions(upsert: true),
              );

          pdfUrlSubido = supabase.storage
              .from('reportes')
              .getPublicUrl(pathStorage);
          debugPrint("🔗 URL PDF: $pdfUrlSubido");
        } catch (e) {
          debugPrint("⚠️ Error subiendo PDF (modo offline): $e");
          // PDF se subirá después con el sync automático
          // pdfUrlSubido queda null, pero tenemos pdfPathLocal
        }

        // ---------------------------------------------------------
        // PASO 7: MARCAR COMO FINALIZADO
        // ---------------------------------------------------------
        // Guardamos con la URL si la tenemos, o con path local si no
        await _persistirDatos(
          esBorrador: false,
          pdfUrlFinal: pdfUrlSubido,
          pdfPathLocal: pdfUrlSubido == null ? pdfPathLocal : null,
        );

        // Sync final para subir el estado finalizado a la nube
        // SIEMPRE intentar, incluso si el sync previo falló (puede haber conexión ahora)
        _syncService
            .sincronizarTodo()
            .then((_) async {
              // Después del sync, recargar el número por si Supabase lo generó
              if (!_disposed) await recargarNumeroDesdeDB();
            })
            .catchError((e) {
              debugPrint("Sync final Error: $e");
            });

        // ---------------------------------------------------------
        // PASO 8: LIMPIEZA DE MEMORIA (GARBAGE COLLECTION MANUAL)
        // ---------------------------------------------------------
        // Solo limpiamos si todo salió bien. Así liberamos RAM agresivamente.
        debugPrint("🧹 ÉXITO: Liberando memoria de fotos...");
        fotosPorPregunta.clear();
        fotosGenerales.clear();
        participantes.clear();
        // _items.clear(); // Descomenta si no vas a reusar la lista de items

        return true;
      } catch (e) {
        debugPrint("⚠️ Error en generación de PDF: $e");
        final esErrorRed = _esErrorDeRed(e);

        if (esErrorRed) {
          // Error de red: diferir PDF tiene sentido, se generará al reconectar
          pdfDiferido = true;

          await _persistirDatos(
            esBorrador: false,
            pdfUrlFinal: null,
            pdfPathLocal: null,
          );

          _syncService
              .sincronizarTodo()
              .then((_) async {
                if (!_disposed) await recargarNumeroDesdeDB();
              })
              .catchError((e) {
                debugPrint("⚠️ Sync post-finalización fallback falló: $e");
              });

          fotosPorPregunta.clear();
          fotosGenerales.clear();
          participantes.clear();

          return true;
        } else {
          // Error real (assets, isolate, etc.): diferir NO lo arreglará.
          // Guardamos finalizado sin PDF pero avisamos al usuario.
          pdfDiferido = true;
          _errorPdfNoRecuperable = true;

          await _persistirDatos(
            esBorrador: false,
            pdfUrlFinal: null,
            pdfPathLocal: null,
          );

          _syncService.sincronizarTodo().catchError((e) {
            debugPrint("⚠️ Sync post-finalización fallback falló: $e");
            return 0;
          });

          fotosPorPregunta.clear();
          fotosGenerales.clear();
          participantes.clear();

          return true;
        }
      }
    } catch (e) {
      final detalle = _mensajeErrorAmigable(e);
      _errorMessage = "Error al finalizar: $detalle";
      _isSaving = false;
      debugPrint("❌ ERROR CRÍTICO: $e");
      notifyListeners();
      return false;
    } finally {
      if (_isSaving) {
        _isSaving = false;
        notifyListeners();
      }
    }
  }

  // --- PERSISTENCIA CORREGIDA (SOURCE OF TRUTH) ---
  // EN InspectionFormController

  Future<void> _persistirDatos({
    required bool esBorrador,
    String? pdfUrlFinal,
    String? pdfPathLocal,
  }) async {
    debugPrint(
      "💾 PERSISTIR: Iniciando guardado completo (Borrador: $esBorrador)...",
    );

    _consolidarRespuestasPorBuzo();

    String? numeroFinal = numeroInformeController.text.trim();
    // No guardar estimados (~) ni legacy como numero_reporte en SQLite
    final bool esNumeroNoReal =
        numeroFinal.isEmpty ||
        numeroFinal == "Pendiente..." ||
        numeroFinal == "Pendiente" ||
        numeroFinal.startsWith("~");

    if (_repo is LocalInspectionRepository) {
      final datosActualesDB = await (_repo).getActividad(activityId);
      final numeroEnDB = datosActualesDB?['numero_reporte']?.toString();
      if (esNumeroNoReal &&
          (numeroEnDB != null &&
              numeroEnDB.isNotEmpty &&
              numeroEnDB != "null")) {
        numeroFinal = numeroEnDB;
        numeroInformeController.text = numeroFinal;
      }
    }

    // Si sigue siendo estimado o vacío, guardar null
    if (esNumeroNoReal) {
      numeroFinal = null;
    }

    // 1. Datos Actividad (AHORA INCLUYE PDF_URL y PDF_PATH_LOCAL)
    final actividadMap = {
      ..._columnasConfiguracion,
      'id': activityId,
      'tipo_actividad': tipoActividad,
      'centro_id': centroId,
      'usuario_id': usuarioId,
      'contratista_id': contratistaId,
      'embarcacion_id': embarcacionId,
      'fecha_realizacion': DateTime.now().toIso8601String(),
      'numero_reporte': (numeroFinal != null && numeroFinal.isNotEmpty)
          ? numeroFinal
          : null,
      'numero_seguimiento': _numeroSeguimiento,
      'estado_faena': estadoFaenaPreview.estado,
      'pdf_url': pdfUrlFinal,
      'pdf_path_local': pdfPathLocal, // Para sync posterior cuando no hay red
      if (formatoInspeccion != FormatoInspeccion.estandar)
        'formato_informe': formatoInspeccion,
      'inspector_nombre': _textoONull(inspectorNombreCtrl),
      'recibe_nombre': _textoONull(recibeNombreCtrl),
      'firma_inspector_path': firmaInspectorPath,
      'firma_recibe_path': firmaRecibePath,
    };

    // 2. Respuestas
    // Mapa id -> criticidad por defecto del item, para que al persistir
    // los items que el usuario no tocó conserven su criticidad original
    // (ej. 'Moderado', 'Intolerable') en vez de degradarse a 'Tolerable'.
    final Map<String, String> criticidadPorItem = {
      for (final it in _items) it.id: it.criticidad,
    };
    List<Map<String, dynamic>> loteRespuestas = [];
    respuestas.forEach((key, val) {
      loteRespuestas.add({
        'actividad_id': activityId,
        'item_id': key,
        'estado': val,
        'observacion': observaciones[key],
        // Pautas ponderadas: siempre la criticidad fija de la pregunta.
        'criticidad_registrada': esPautaPonderada
            ? criticidadPorItem[key] ?? 'Tolerable'
            : criticidades[key] ?? criticidadPorItem[key] ?? 'Tolerable',
        'subsana_ticket_id': ticketASubsanar(key),
      });
    });

    // 3. FOTOS
    List<Map<String, dynamic>> listaFotosParaRepo = [];

    // A. Fotos por pregunta
    for (var entry in fotosPorPregunta.entries) {
      final itemId = entry.key;
      var file = entry.value;
      // Aseguramiento básico
      listaFotosParaRepo.add({
        'actividad_id': activityId,
        'item_id': itemId,
        'local_path': file.path,
        'descripcion': 'Item $itemId',
        'subido': 0,
      });
    }

    // B. Fotos Generales
    // Sin descripción real (cadena vacía): así el generador de tickets no
    // las confunde con "fotos con observación" (ver _armarItemsDesdeInspeccion).
    for (var f in fotosGenerales) {
      listaFotosParaRepo.add({
        'actividad_id': activityId,
        'item_id': null,
        'local_path': f.path,
        'descripcion': '',
        'subido': 0,
      });
    }

    // C. Fotos con Observación Extra
    for (var fMap in fotosConObservacion) {
      File file = fMap['file'];
      String obs = fMap['observacion'].toString().trim();

      listaFotosParaRepo.add({
        'actividad_id': activityId,
        // CORRECCIÓN: Mandamos el UUID puro, nada de textos raros.
        'item_id': fMap['id'],
        'local_path': file.path,
        'descripcion': obs.isEmpty ? 'Fotografía anexa' : obs,
        'subido': 0,
        'criticidad': fMap['criticidad'],
        'repite_ticket_id': fMap['repite_ticket_id'],
        'repite_foto_id': fMap['repite_foto_id'],
        'vinculo_tipo': fMap['vinculo_tipo'],
        'repite_titulo': fMap['repite_titulo'],
        'repite_ref': fMap['repite_ref'],
      });
    }

    // D. Fotografias obligatorias
    for (final slot in mandatoryBuceoPhotoSlots) {
      final file = mandatoryPhotos[slot.key];
      if (file == null) continue;
      listaFotosParaRepo.add({
        'actividad_id': activityId,
        'item_id': mandatoryPhotoItemId(slot.key),
        'local_path': file.path,
        'descripcion': slot.title,
        'subido': 0,
      });
    }

    // E. Fotografias de verificaciones criticas de buceo
    final fotosVerificaciones = <String, String?>{
      'autorizacion': verificacionesBuceo?.imgAutorizacion,
      'induccion': verificacionesBuceo?.imgInduccion,
      'permiso': verificacionesBuceo?.imgPermiso,
      'plan': verificacionesBuceo?.imgPlan,
      'examenes': verificacionesBuceo?.imgExamenes,
    };
    for (final entry in fotosVerificaciones.entries) {
      final path = entry.value;
      if (path == null || path.isEmpty || !File(path).existsSync()) continue;
      listaFotosParaRepo.add({
        'actividad_id': activityId,
        'item_id': FotoEvidenciaItemId.paraVerificacion(entry.key),
        'local_path': path,
        'descripcion': FotoEvidenciaItemId.descripcionVerificacion(entry.key),
        'subido': 0,
      });
    }

    // 4. Datos Buceo & Participantes
    Map<String, dynamic>? verificacionesMap;
    Map<String, dynamic>? embarcacionMap;
    List<Map<String, dynamic>>? participantesMap;

    if (tipoActividad == 'INSPECCION_BUCEO') {
      if (verificacionesBuceo != null) {
        verificacionesBuceo!.encargadoCentro = encargadoCentroController.text
            .trim();
        verificacionesBuceo!.supervisorCentro = supervisorCentroController.text
            .trim();
        verificacionesBuceo!.supervisorNombre = supervisorNombreController.text
            .trim();
        verificacionesBuceo!.supervisorRut = supervisorRutController.text
            .trim();
        verificacionesBuceo!.horaInicio = horaInicioController.text.trim();
        verificacionesBuceo!.horaTermino = horaTerminoController.text.trim();
        verificacionesMap = verificacionesBuceo!.toMap();
      }
    } else if (tipoActividad == 'INSPECCION_EMBARCACION') {
      embarcacionMap = {
        'actividad_id': activityId,
        'correo_empresa': correoEmpresaServiciosCtrl.text.trim(),
        'numero_zarpe': numeroZarpeCtrl.text.trim(),
        'hora_inicio': horaInicioController.text.trim(),
        'hora_termino': horaTerminoController.text.trim(),
      };
    }

    // Participantes: común a BUCEO y EMBARCACIÓN. Con preguntas por buzo se
    // guarda también la lista vacía, para que quitar a todos borre la cuadrilla.
    if (participantes.isNotEmpty || itemsPorBuzo.isNotEmpty) {
      participantesMap = participantes.map((p) {
        return {
          'actividad_id': activityId,
          'personal_id': p.personalId,
          'rol_en_faena': p.cargo,
          'condiciones_optimas': p.condicionesOptimas ? 1 : 0,
          'nombre_completo': p.nombreCompleto,
          'rut': p.rut,
          'cargo': p.cargo,
          'activo': 1,
          'matricula': p.matricula,
          'contratista_id': p.contratistaId, // <--- INCLUIR CONTRATISTA_ID
          'respuestas_personal': p.respuestasPersonalJson,
        };
      }).toList();
    }

    // 5. LLAMADA MAESTRA
    if (_repo is LocalInspectionRepository) {
      await (_repo).saveInspeccionCompleta(
        actividad: actividadMap,
        respuestas: loteRespuestas,
        participantes: participantesMap,
        verificacionesBuceo: verificacionesMap,
        verificacionesEmbarcacion: embarcacionMap,
        fotos: listaFotosParaRepo,
        esBorrador: esBorrador,
      );
    }

    debugPrint(
      "✅ GUARDADO COMPLETADO. Estado: ${esBorrador ? 'Borrador' : 'Final'} | PDF: $pdfUrlFinal",
    );
  }

  void toggleCondicionesBuzo(String personalId, bool valor) {
    final index = participantes.indexWhere((p) => p.personalId == personalId);
    if (index != -1) {
      final p = participantes[index];

      // Creamos la copia actualizada
      participantes[index] = ParticipanteModel(
        personalId: p.personalId,
        nombreCompleto: p.nombreCompleto,
        rut: p.rut,
        cargo: p.cargo,

        // 🟢 ¡AQUÍ FALTABA ESTA LÍNEA!
        // Tenemos que copiar la matrícula antigua al nuevo objeto
        matricula: p.matricula,
        contratistaId: p.contratistaId, // <--- COPIAR CONTRATISTA_ID

        condicionesOptimas: valor,
        respuestasPersonal: p.respuestasPersonal,
      );

      notifyListeners();
      _triggerAutoSave();
    }
  }

  // EN InspectionFormController

  Future<void> previsualizarReporte(BuildContext context) async {
    try {
      _isLoading = true;
      notifyListeners();

      // 1. Lógica de hora (Igual que antes)
      if (horaTerminoController.text.isEmpty) {
        final now = TimeOfDay.now();
        final horaFinStr =
            "${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}";
        horaTerminoController.text = horaFinStr;
        updateVerificacion((m) => m.horaTermino = horaFinStr);
      }

      bool esConsecutivaFinal = (_numeroSeguimiento == 1);
      debugPrint(
        "📄 Previsualizando como: ${esConsecutivaFinal ? 'CONSECUTIVA' : 'INICIAL'}",
      );

      // ---------------------------------------------------------
      // PASO A: CARGAR ASSETS (Igual que en finalizarInspeccion)
      // ---------------------------------------------------------
      final fontReg = await rootBundle.load(
        "assets/fonts/OpenSans-Regular.ttf",
      );
      final fontBold = await rootBundle.load("assets/fonts/OpenSans-Bold.ttf");
      final fontItalic = await rootBundle.load(
        "assets/fonts/OpenSans-Italic.ttf",
      );
      Uint8List? logoBytes;
      try {
        logoBytes = await EmpresaLogoService.instance.getLogoInspeccionActiva(
          formato: formatoInspeccion,
        );
      } catch (_) {}

      // ---------------------------------------------------------
      // PASO B: ARMAR DATOS Y PARÁMETROS
      // ---------------------------------------------------------
      // Usamos el constructor de datos (que ya comprime las fotos)
      final reportData = await _buildReportData(
        esConsecutiva: esConsecutivaFinal,
      );

      final params = PdfIsolateParams(
        data: reportData,
        fontRegular: fontReg.buffer.asUint8List(),
        fontBold: fontBold.buffer.asUint8List(),
        fontItalic: fontItalic.buffer.asUint8List(),
        logoBytes: logoBytes,
      );

      // ---------------------------------------------------------
      // PASO C: GENERAR PDF EN ISOLATE (SIN CONGELAR UI) 🧵
      // ---------------------------------------------------------
      final pdfBytes = await compute(generatePdfEntryPoint, params);

      // ---------------------------------------------------------
      // PASO D: MOSTRAR PREVISUALIZACIÓN
      // ---------------------------------------------------------
      final estadoReporteStr = reportData.tipoInformeEtiqueta;
      final nombreFinal =
          'Informe N°${reportData.numeroReporte} $estadoReporteStr $tipoActividad.pdf';

      if (context.mounted) {
        await Printing.layoutPdf(
          onLayout: (_) async => pdfBytes,
          name: nombreFinal,
        );
      }
    } catch (e) {
      debugPrint("❌ Error PDF Preview: $e");
      _errorMessage = "Error generando PDF: $e";

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              "Error Crítico PDF: $e",
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            backgroundColor: Colors.red.shade800,
            duration: const Duration(seconds: 10),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // CLEAN CODE: El controlador solo recibe el archivo ya capturado por la UI
  Future<void> guardarFotoDetalleBuceo(
    File fotoOriginal,
    String nombreArchivoBase,
    Function(String) onFotoGuardada,
  ) async {
    try {
      // La compresión se mantiene aquí para asegurar que el archivo final sea ligero
      File fotoComprimida = await ImageService.comprimirImagen(fotoOriginal);

      if (_repo is LocalInspectionRepository) {
        final rutaSegura = await (_repo).saveFoto(
          activityId: activityId,
          itemId: FotoEvidenciaItemId.paraVerificacion(nombreArchivoBase),
          file: XFile(fotoComprimida.path),
          descripcion: FotoEvidenciaItemId.descripcionVerificacion(
            nombreArchivoBase,
          ),
        );

        onFotoGuardada(rutaSegura);
        _triggerAutoSave();
        notifyListeners();
      }
    } catch (e) {
      debugPrint("⚠️ Error guardando foto detalle: $e");
      _errorMessage = "Error al guardar la foto: $e";
      notifyListeners();
    }
  }

  // En InspectionFormController
  Future<void> recargarNumeroDesdeDB() async {
    if (_repo is LocalInspectionRepository) {
      final data = await (_repo).getActividad(activityId);
      final numDB = data?['numero_reporte']?.toString();

      if (numDB != null &&
          numDB.isNotEmpty &&
          numDB != "null" &&
          numDB != numeroInformeController.text) {
        numeroInformeController.text = numDB;
        notifyListeners(); // ¡Esto actualiza la UI automáticamente!
        debugPrint("🔄 UI Actualizada con Folio: $numDB");
      }
    }
  }

  /// Estima el siguiente número de informe desde Supabase (online) o SQLite (offline).
  /// Muestra con prefijo ~ para indicar que es estimado.
  Future<void> _cargarNumeroEstimado() async {
    if (_repo is LocalInspectionRepository) {
      try {
        final estimado = await (_repo).estimarSiguienteNumeroInforme(
          tipoActividad,
        );
        if (estimado != null && !_disposed) {
          numeroInformeController.text = "~$estimado";
          notifyListeners();
        }
      } catch (e) {
        debugPrint("⚠️ Error estimando número: $e");
      }
    }
  }

  // MÉTODO PRIVADO EN InspectionFormController
  Future<InspectionReportData> _buildReportData({
    required bool esConsecutiva,
  }) async {
    final db = await DatabaseHelper.instance.database;
    _consolidarRespuestasPorBuzo();

    String versionApp = "v1.0.0";
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      versionApp = "v${packageInfo.version}";
    } catch (e) {
      debugPrint("⚠️ No se pudo leer la versión: $e");
    }

    String nombreCliente = "S/N";
    String nombreEmpresaContratista = "S/N";
    String nombreCentro = "CENTRO S/N";
    String nombreArea = "ÁREA S/N";
    String nombreEmbarcacion = "NAVE S/N";
    String matriculaEmbarcacion = "S/N";

    // CLEAN CODE:
    // Ahora pasamos Strings (rutas de archivo) en lugar de usar readAsBytes().
    // El Isolate del PDF será el encargado de leer el disco, liberando al UI Thread.
    final String? pathIV = verificacionesBuceo?.imgAutorizacion;
    final String? pathV = verificacionesBuceo?.imgInduccion;
    final String? pathVI = verificacionesBuceo?.imgPermiso;
    final String? pathVII = verificacionesBuceo?.imgPlan;
    final String? pathVIII = verificacionesBuceo?.imgExamenes;

    String nombreProfesional = "USUARIO APP";
    final currentUser = Supabase.instance.client.auth.currentUser;

    if (currentUser != null) {
      try {
        // 1. Intento: SQLite (Tabla local 'usuarios')
        final userLocal = await db.query(
          'usuarios',
          where: 'id = ?',
          whereArgs: [currentUser.id],
          limit: 1,
        );

        if (userLocal.isNotEmpty &&
            userLocal.first['nombre_completo']?.toString().trim().isNotEmpty ==
                true) {
          nombreProfesional = userLocal.first['nombre_completo'].toString();
          debugPrint(
            "👤 [ID-INSP] Nombre recuperado de SQLite: $nombreProfesional",
          );
        } else {
          // 2. Fallback: Metadatos de Supabase
          final meta = currentUser.userMetadata;
          final String? nombreMeta =
              meta?['nombre_completo'] ??
              meta?['full_name'] ??
              meta?['display_name'] ??
              meta?['nombre'];

          if (nombreMeta != null && nombreMeta.trim().isNotEmpty) {
            nombreProfesional = nombreMeta;
            debugPrint(
              "☁️ [ID-INSP] Fallback: Nombre recuperado de Metadata: $nombreProfesional",
            );
          } else {
            // 3. Fallback: Email (Mejor que "USUARIO APP")
            nombreProfesional = currentUser.email ?? "USUARIO APP";
            debugPrint(
              "⚠️ [ID-INSP] Sin nombre en DB ni Metadata. Usando email: $nombreProfesional",
            );
          }
        }
      } catch (e) {
        debugPrint("❌ [ID-INSP] Error crítico recuperando identidad: $e");
      }
    }

    if (centroId != null) {
      final resCentro = await db.query(
        'centros',
        where: 'id = ?',
        whereArgs: [centroId],
      );
      if (resCentro.isNotEmpty) {
        nombreCentro = resCentro.first['nombre'] as String;
        final areaId = resCentro.first['area_id'] as String;
        final resArea = await db.query(
          'areas',
          where: 'id = ?',
          whereArgs: [areaId],
        );
        if (resArea.isNotEmpty) {
          nombreArea = resArea.first['nombre'] as String;
          if (resArea.first['empresa_id'] != null) {
            final resCliente = await db.query(
              'empresas',
              where: 'id = ?',
              whereArgs: [resArea.first['empresa_id']],
            );
            if (resCliente.isNotEmpty) {
              nombreCliente = resCliente.first['nombre'] as String;
            }
          }
        }
      }
    }

    // Sin centro (pre zarpe): el área y el cliente salen del área elegida.
    if (centroId == null) {
      if (esPreZarpe) nombreCentro = "SIN CENTRO (PRE ZARPE)";
      if (areaId != null) {
        final resArea = await db.query(
          'areas',
          where: 'id = ?',
          whereArgs: [areaId],
        );
        if (resArea.isNotEmpty) {
          nombreArea = resArea.first['nombre'] as String;
          final empresaArea = resArea.first['empresa_id'];
          if (empresaArea != null) {
            final resCliente = await db.query(
              'empresas',
              where: 'id = ?',
              whereArgs: [empresaArea],
            );
            if (resCliente.isNotEmpty) {
              nombreCliente = resCliente.first['nombre'] as String;
            }
          }
        }
      }
    }

    if (contratistaId != null) {
      final resContratista = await db.query(
        'contratistas',
        where: 'id = ?',
        whereArgs: [contratistaId],
      );
      if (resContratista.isNotEmpty) {
        nombreEmpresaContratista = resContratista.first['nombre'] as String;
      }
    }

    if (embarcacionId != null) {
      final resNave = await db.query(
        'embarcaciones',
        where: 'id = ?',
        whereArgs: [embarcacionId],
      );
      debugPrint(
        "🚢 [PDF] embarcacionId=$embarcacionId | resultados=${resNave.length}",
      );
      if (resNave.isNotEmpty) {
        nombreEmbarcacion = resNave.first['nombre']?.toString() ?? "NAVE S/N";
        matriculaEmbarcacion = resNave.first['matricula']?.toString() ?? "S/N";
      }
    } else {
      debugPrint("⚠️ [PDF] embarcacionId es NULL, usando fallback NAVE S/N");
    }

    int countC = 0, countNC = 0, countNA = 0, countIntolerables = 0;
    double sumPesoC = 0.0, sumPesoNC = 0.0;
    final List<InspectionItemDto> itemsProcesados = [];
    final List<ChecklistPhotoDto> checklistPhotos = [];

    int globalItemNumber = 1;
    for (var item in items) {
      final respuesta = respuestas[item.id] ?? 'N/A';
      final observacion = observaciones[item.id] ?? '';
      final criticidad = _criticidadDe(item);

      if (respuesta == 'C') {
        countC++;
        sumPesoC += item.peso;
      } else if (respuesta == 'NC') {
        countNC++;
        sumPesoNC += item.peso;
        if (criticidad == 'Intolerable') countIntolerables++;
      } else if (respuesta == 'N/A') {
        countNA++;
      }

      // CLEAN CODE:
      // Solo recolectamos las rutas absolutas de las fotos, no los bytes.
      List<String> fotosPaths = [];
      if (fotosPorPregunta.containsKey(item.id)) {
        final file = fotosPorPregunta[item.id];
        if (file != null && await file.exists()) {
          fotosPaths.add(file.path);
        }
      }

      if (fotosPaths.isNotEmpty) {
        checklistPhotos.add(
          ChecklistPhotoDto(
            numero: globalItemNumber,
            categoria: item.categoria,
            pregunta: item.pregunta,
            respuesta: respuesta,
            comentario: observacion,
            fotosPaths: fotosPaths,
          ),
        );
      }

      itemsProcesados.add(
        InspectionItemDto(
          categoria: item.categoria,
          pregunta: item.pregunta,
          respuesta: respuesta,
          criticidad: criticidad,
          comentario: observacion,
          orden: item.orden,
          fotosPaths:
              fotosPaths, // <--- CUIDADO: Tienes que actualizar el DTO en tu modelo PDF para aceptar List<String>
          potencialidad: item.potencialidad,
          aplicaPorBuzo: item.aplicaPorBuzo,
        ),
      );

      globalItemNumber++;
    }

    if (tipoActividad == 'INSPECCION_BUCEO' &&
        usaVerificacionesCriticas &&
        verificacionesBuceo != null) {
      final criticas = [
        verificacionesBuceo!.autorizacionAutoridadMaritima,
        verificacionesBuceo!.induccionCentroCultivo,
        verificacionesBuceo!.permisoBuceoCentroCorrecto,
        verificacionesBuceo!.planContingenciasCentroOk,
        verificacionesBuceo!.examenesOcupacionalesVigentes,
      ];
      for (var cumple in criticas) {
        if (cumple) {
          countC++;
          sumPesoC += 1.0;
        } else {
          countNC++;
          sumPesoNC += 1.0;
        }
      }
    }

    // CLEAN CODE: Rutas de la galería
    List<String> galeriaGeneralPaths = [];
    for (var file in fotosGenerales) {
      if (await file.exists()) {
        galeriaGeneralPaths.add(file.path);
      }
    }

    final List<PersonalDto> equipoDto = participantes.map((p) {
      String textoCondicion = p.condicionesOptimas ? "Optima" : "NO APTO";
      return PersonalDto(
        nombre: p.nombreCompleto,
        rut: p.rut,
        cargo: p.cargo,
        matricula: p.matricula.isEmpty ? "-" : p.matricula,
        rolEnFaena: textoCondicion,
        respuestasPorItem: {
          for (final item in itemsPorBuzo)
            item.id: p.respuestasPersonal[item.id] ?? 'N/A',
        },
      );
    }).toList();

    // 🟢 LÓGICA DE APROBACIÓN CON CORTAFUEGOS DE SEGURIDAD
    bool aprobadoFinal = true;
    String estadoGlobalFinal = "FINALIZADA"; // Por defecto para Embarcación

    final pautaFinal = resultadoPauta;
    if (pautaFinal != null) {
      aprobadoFinal = pautaFinal.resultado != ResultadoPauta.noCumple;
      estadoGlobalFinal = pautaFinal.resultado.etiqueta;
    } else if (esPreZarpe) {
      // Pre zarpe: el servicio siempre queda habilitado.
      aprobadoFinal = true;
      estadoGlobalFinal = "HABILITADA";
    } else if (tipoActividad == 'INSPECCION_BUCEO') {
      aprobadoFinal = BuceoVerificacionModel.resolverAprobacionFaena(
        verificaciones: usaVerificacionesCriticas ? verificacionesBuceo : null,
        totalIntolerables: countIntolerables,
      );

      estadoGlobalFinal = aprobadoFinal ? "HABILITADA" : "SUSPENDIDA";
    } else if (resultadoPorPotencialidad != null) {
      final preview = estadoFaenaPreview;
      aprobadoFinal = preview.aprobada;
      estadoGlobalFinal = preview.estado;
    } else {
      // INSPECCION_EMBARCACION: NO SE SUSPENDE
      aprobadoFinal = true;
      estadoGlobalFinal =
          "REALIZADA"; // O "FINALIZADA", elige la palabra técnica correcta para JF Innova
    }
    final conPuerto = estadoFaenaSegunPuerto(
      estadoGlobalFinal,
      puertoCerrado: puertoCerrado,
    );
    if (conPuerto != estadoGlobalFinal) {
      aprobadoFinal = true;
      estadoGlobalFinal = conPuerto;
    }

    String fmtDate(DateTime? dt) {
      if (dt == null) return "-";
      return "${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}";
    }

    List<Map<String, String>> fotosExtraPaths = [];
    for (var fMap in fotosConObservacion) {
      File file = fMap['file'];
      if (await file.exists()) {
        fotosExtraPaths.add({
          'path': file.path,
          'observacion': fMap['observacion']?.toString().trim() ?? '',
          'criticidad': fMap['criticidad']?.toString() ?? '',
        });
      }
    }

    final List<MandatoryPhotoDto> mandatoryPhotoDtos = [];
    for (final slot in mandatoryBuceoPhotoSlots) {
      final file = mandatoryPhotos[slot.key];
      if (file != null && await file.exists()) {
        mandatoryPhotoDtos.add(
          MandatoryPhotoDto(key: slot.key, title: slot.title, path: file.path),
        );
      }
    }

    return InspectionReportData(
      empresaProveedor: (UserSession().empresaNombre ?? 'JF INNOVA')
          .toUpperCase(),
      appVersion: versionApp,
      esConsecutiva: esConsecutiva,
      esPreZarpe: esPreZarpe,
      empresaContratista: nombreEmpresaContratista,
      cliente: nombreCliente,
      logoUrl: "", // No lo necesitamos, el logo pasa en PdfIsolateParams
      numeroReporte: numeroInformeController.text.isNotEmpty
          ? numeroInformeController.text
          : "S/N",
      fecha:
          "${DateTime.now().day.toString().padLeft(2, '0')}/${DateTime.now().month.toString().padLeft(2, '0')}/${DateTime.now().year}",
      centro: nombreCentro,
      area: nombreArea,
      embarcacion: nombreEmbarcacion,
      matricula: matriculaEmbarcacion,
      numeroZarpe: numeroZarpeCtrl.text.isNotEmpty
          ? numeroZarpeCtrl.text.trim()
          : "S/N",

      // Pasamos un Map<String, String?> con las RUTAS
      safetyPhotosPaths: {
        'IV': pathIV,
        'V': pathV,
        'VI': pathVI,
        'VII': pathVII,
        'VIII': pathVIII,
      },
      safetyObservations: {
        'IV': verificacionesBuceo?.obsAutorizacion,
        'V': verificacionesBuceo?.obsInduccion,
        'VI': verificacionesBuceo?.obsPermiso,
        'VII': verificacionesBuceo?.obsPlan,
        'VIII': verificacionesBuceo?.obsExamenes,
      },
      encargadoCentro: verificacionesBuceo?.encargadoCentro,
      correoEmpresaServicios: correoEmpresaServiciosCtrl.text.trim(),
      profesional: nombreProfesional,
      tipoFaena: InspectionReportData.tipoFaenaDe(
        tipoActividad,
        formatoInspeccion,
      ),
      supervisor: verificacionesBuceo?.supervisorNombre ?? "No asignado",
      horaInicio: horaInicioController.text.isNotEmpty
          ? horaInicioController.text
          : "--:--",
      horaTermino: horaTerminoController.text.isNotEmpty
          ? horaTerminoController.text
          : "--:--",
      compresor1Matricula: verificacionesBuceo?.compresor1Matricula,
      compresor1Vigencia: fmtDate(verificacionesBuceo?.compresor1Vigencia),
      compresor1PH: fmtDate(verificacionesBuceo?.compresor1VigenciaPH),
      compresor1Buzos: verificacionesBuceo?.compresor1BuzosCargo?.toString(),
      compresor2Matricula: verificacionesBuceo?.compresor2Matricula,
      compresor2Vigencia: fmtDate(verificacionesBuceo?.compresor2Vigencia),
      compresor2PH: fmtDate(verificacionesBuceo?.compresor2VigenciaPH),
      compresor2Buzos: verificacionesBuceo?.compresor2BuzosCargo?.toString(),
      estadoGlobal: estadoGlobalFinal,
      esAprobado: aprobadoFinal,
      equipo: equipoDto,
      items: itemsProcesados,
      checklistPhotos: checklistPhotos,
      mandatoryPhotos: mandatoryPhotoDtos,
      fotosGeneralesPaths:
          galeriaGeneralPaths, // <--- Asegúrate de actualizar esto en tu DTO
      fotosExtraObservaciones: fotosExtraPaths,
      totalCumple: countC,
      totalNoCumple: countNC,
      totalNoAplica: countNA,
      totalIntolerables: countIntolerables,
      sumPesoCumple: sumPesoC,
      sumPesoNoCumple: sumPesoNC,
      observacionPrevencionista:
          verificacionesBuceo?.observacionGeneral ?? "Sin observaciones.",
      formato: formatoInspeccion,
      inspectorNombre: _textoONull(inspectorNombreCtrl),
      recibeNombre: _textoONull(recibeNombreCtrl),
      firmaInspectorPath: firmaInspectorPath,
      firmaRecibePath: firmaRecibePath,
      preguntasPorBuzo: {for (final i in itemsPorBuzo) i.id: i.pregunta},
      verificacionesBuceo: {
        'IV. Autorización de la Faena':
            verificacionesBuceo?.autorizacionAutoridadMaritima ?? false,
        'V. Inducción Centro de Cultivo':
            verificacionesBuceo?.induccionCentroCultivo ?? false,
        'VI. Permiso de Buceo (Centro Correcto)':
            verificacionesBuceo?.permisoBuceoCentroCorrecto ?? false,
        'VII. Plan de Contingencias':
            verificacionesBuceo?.planContingenciasCentroOk ?? false,
        'VIII. Exámenes Ocupacionales Vigentes':
            verificacionesBuceo?.examenesOcupacionalesVigentes ?? false,
      },
    );
  }

  Future<Map<String, String>> buildEmailTemplateValues() async {
    final reportData = await _buildReportData(
      esConsecutiva: (_numeroSeguimiento == 1),
    );

    final estadoFaena = reportData.estadoGlobal.trim().isEmpty
        ? 'NO INFORMADO'
        : reportData.estadoGlobal.toUpperCase();

    final bool esSuspendida = estadoFaena == 'SUSPENDIDA';
    final String motivoSuspension = esSuspendida
        ? ((verificacionesBuceo?.observacionGeneral ?? '').trim().isEmpty
              ? 'Sin motivo informado'
              : verificacionesBuceo!.observacionGeneral!.trim())
        : '';

    return {
      'area_nombre': reportData.area,
      'centro_nombre': reportData.centro,
      'numero_informe': reportData.numeroReporte,
      'empresa_contratista': reportData.empresaContratista,
      'embarcacion_nombre': reportData.embarcacion,
      'actividad_planificada': reportData.tipoFaena,
      'estado_faena': estadoFaena,
      'motivo_suspension': motivoSuspension,

      // Compatibilidad con plantillas ya existentes.
      'empresa_nombre': reportData.cliente,
      'fecha_inspeccion': reportData.fecha,
      'hora_inspeccion': reportData.horaInicio ?? '--:--',
      'supervisor_nombre': reportData.supervisor,
      'tecnico_nombre': reportData.profesional ?? 'No informado',
      'observaciones': reportData.observacionPrevencionista,
      'modulo': tipoActividad,
      'tipo_inspeccion': reportData.tipoFaena,
    };
  }

  // Agrega esto al final de tu Controller
  Map<String, List<FormularioItem>> agruparPorCategoria() {
    final Map<String, List<FormularioItem>> map = {};
    for (var item in _items) {
      // Las preguntas por buzo se responden en la cuadrilla.
      if (item.aplicaPorBuzo) continue;
      if (!map.containsKey(item.categoria)) map[item.categoria] = [];
      map[item.categoria]!.add(item);
    }
    return map;
  }

  // Añadir dentro de InspectionFormController
  Future<ParticipanteModel?> buscarBuzoPorRut(String rut) async {
    final normalized = RutUtils.normalize(rut);
    if (normalized.isEmpty || normalized.length < 8) {
      return null; // Validación temprana
    }

    if (_repo is LocalInspectionRepository) {
      try {
        return await (_repo).getPersonalByRut(normalized);
      } catch (e) {
        debugPrint("❌ Error buscando RUT en SQLite: $e");
        return null;
      }
    }
    return null;
  }
}
