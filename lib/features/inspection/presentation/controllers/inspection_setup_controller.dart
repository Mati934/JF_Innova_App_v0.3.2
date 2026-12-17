import '../../domain/formato_inspeccion.dart';
import '../../domain/tipos_inspeccion.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/database/database_helper.dart';
import '../../../../core/services/user_session.dart';
import '../../../sync/services/sync_service.dart';
import '../../data/repositories/local_inspection_repository.dart';
import 'package:package_info_plus/package_info_plus.dart';

class InspectionSetupController extends ChangeNotifier {
  final _dbHelper = DatabaseHelper.instance;
  final _syncService = SyncService();
  final _localRepo = LocalInspectionRepository();

  // Estados de carga
  bool _isLoading = true;
  bool _isSaving = false;
  String? _errorMessage;

  // Listas de datos
  List<Map<String, dynamic>> _areas = [];
  List<Map<String, dynamic>> _centros = [];
  List<Map<String, dynamic>> _contratistas = [];
  List<Map<String, dynamic>> _embarcaciones = [];

  // Selecciones del usuario
  String? areaId;
  String? centroId;
  String? estadoPuerto = 'ABIERTO';
  String? actividadPuertoCerrado;
  String? tipoActividad;
  String? contratistaId;
  String? embarcacionId;

  /// Inicial, consecutiva o pre zarpe (Searov solo usa inicial).
  TipoInforme _tipoInforme = TipoInforme.inicial;

  final TextEditingController numeroInformeController = TextEditingController();

  // Datos calculados para la navegación posterior
  String? createdActivityId;
  String? finalActivityType;
  String? finalCentroNombre;
  bool esInspeccionCompleta = false;

  // Constantes de UI
  /// Opciones de "Tipo de inspección". El módulo Searov solo tiene buceo y
  /// embarcación en su formato; el estándar suma las pautas de embarcación.
  List<OpcionInspeccion> get opcionesTipo =>
      formato == FormatoInspeccion.estandar
      ? TipoInspeccion.opciones
      : [
          for (final t in [TipoInspeccion.buceo, TipoInspeccion.embarcacion])
            OpcionInspeccion(
              tipoActividad: t,
              formato: formato,
              etiqueta: TipoInspeccion.etiqueta(t, formato),
              descripcion: '',
            ),
        ];

  /// Formato elegido con el tipo (pautas de embarcación); si no, el del módulo.
  String _formatoElegido = FormatoInspeccion.estandar;

  /// Formato que queda guardado en `actividades.formato_informe`.
  String get formatoFinal =>
      formato == FormatoInspeccion.estandar ? _formatoElegido : formato;

  /// Clave de la opción elegida en "Tipo de inspección".
  String? get opcionTipo =>
      tipoActividad == null ? null : '$tipoActividad|$formatoFinal';

  // Getters
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get errorMessage => _errorMessage;
  TipoInforme get tipoInforme => _tipoInforme;

  /// Inspección completa (no bitácora): puerto abierto, o cerrado con
  /// pre inspección.
  bool get requiereInspeccion =>
      estadoPuerto == 'ABIERTO' ||
      (estadoPuerto == 'CERRADO' && actividadPuertoCerrado == 'PRE_INSPECCION');

  /// Searov no distingue inicial / consecutiva / pre zarpe.
  bool get eligeTipoInforme => formato == FormatoInspeccion.estandar;

  /// Pre zarpe: sin centro y con el servicio siempre habilitado.
  bool get esPreZarpe =>
      requiereInspeccion && _tipoInforme == TipoInforme.preZarpe;

  List<Map<String, dynamic>> get areas => _areas;
  List<Map<String, dynamic>> get centros => _centros;
  List<Map<String, dynamic>> get contratistas => _contratistas;
  List<Map<String, dynamic>> get embarcaciones => _embarcaciones;

  /// Formato interno del informe; queda guardado en la actividad.
  final String formato;

  InspectionSetupController({this.formato = FormatoInspeccion.estandar}) {
    _cargarListasIniciales();
  }

  Future<void> _cargarListasIniciales() async {
    try {
      _isLoading = true;
      notifyListeners();

      final empresaId = UserSession().empresaId;
      final areasResult = empresaId != null
          ? await _dbHelper.getAreasByEmpresa(empresaId)
          : await _dbHelper.getAreas();
      // Fallback si empresa_areas no tiene datos aún
      final areasData = areasResult.isNotEmpty
          ? areasResult
          : await _dbHelper.getAreas();
      final contratistasData = await _dbHelper.getContratistas();

      _areas = areasData;
      _contratistas = contratistasData;
    } catch (e) {
      _errorMessage = "Error cargando listas: $e";
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // --- MÉTODOS DE SELECCIÓN ---

  /// Al elegir pre zarpe se quita el centro si ya se había elegido.
  void setTipoInforme(TipoInforme valor) {
    _tipoInforme = valor;
    if (valor == TipoInforme.preZarpe) centroId = null;
    notifyListeners();
  }

  void limpiarError() => _errorMessage = null;

  void setArea(String? v) {
    areaId = v;
    _cargarCentros(v);
    notifyListeners();
  }

  Future<void> _cargarCentros(String? areaId) async {
    if (areaId == null) {
      _centros = [];
      centroId = null;
    } else {
      final centrosData = await _dbHelper.getCentros(areaId);
      _centros = centrosData;
      centroId = null; // Reseteamos selección
    }
    notifyListeners();
  }

  void setCentro(String? v) {
    centroId = v;
    notifyListeners();
  }

  void setEstadoPuerto(String? v) {
    estadoPuerto = v;
    actividadPuertoCerrado = null; // Limpiamos al cambiar estado
    notifyListeners();
  }

  void setActividadPuertoCerrado(String? v) {
    actividadPuertoCerrado = v;
    notifyListeners();
  }

  /// Elige tipo y formato. Entre pautas de embarcación se conservan el
  /// servicio y la embarcación ya elegidos.
  void setOpcionTipo(String clave) {
    final o = opcionesTipo.where((x) => x.clave == clave).firstOrNull;
    if (o == null) return;
    _formatoElegido = formato == FormatoInspeccion.estandar
        ? o.formato
        : FormatoInspeccion.estandar;
    if (o.tipoActividad == tipoActividad) {
      notifyListeners();
    } else {
      setTipoActividad(o.tipoActividad);
    }
  }

  void setTipoActividad(String? v) {
    tipoActividad = v;
    // Reseteamos dependencias
    contratistaId = null;
    embarcacionId = null;
    _embarcaciones = [];
    _cargaEmbarcaciones++; // descarta una carga de embarcaciones en curso
    notifyListeners();

    // Estimar número de informe cuando se selecciona tipo
    if (v != null) {
      _cargarNumeroEstimado(v);
    }
  }

  Future<void> _cargarNumeroEstimado(String tipoActividad) async {
    try {
      final estimado = await _localRepo.estimarSiguienteNumeroInforme(
        tipoActividad,
      );
      if (estimado != null) {
        numeroInformeController.text = "~$estimado";
      }
      notifyListeners();
    } catch (e) {
      debugPrint("⚠️ Error estimando número: $e");
    }
  }

  void setContratista(String? v) {
    contratistaId = v;
    embarcacionId = null;
    _embarcaciones = [];
    _cargarEmbarcaciones(v);
    notifyListeners();
  }

  /// Solo las embarcaciones del servicio contratista elegido (decisión del usuario 2026-11-24: se vuelve a la
  /// lista vinculada al servicio; la lista con todas, `getEmbarcacionesParaSelector`, queda solo en AST).
  Future<void> _cargarEmbarcaciones(String? contratistaId) async {
    final carga = ++_cargaEmbarcaciones;
    final lista = contratistaId == null
        ? <Map<String, dynamic>>[]
        : await _dbHelper.getEmbarcaciones(contratistaId);
    if (carga != _cargaEmbarcaciones) return; // llegó otra carga más nueva
    _embarcaciones = lista;
    notifyListeners();
  }

  int _cargaEmbarcaciones = 0;

  void setEmbarcacion(String? v) {
    embarcacionId = v?.toString();
    notifyListeners();
  }

  // --- LÓGICA DE GUARDADO ---
  // Retorna true si todo salió bien
  Future<bool> guardarActividad() async {
    if (_isSaving) return false;
    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    try {
      // <--- 1. OBTENEMOS LA VERSIÓN AQUÍ AL PRINCIPIO
      final packageInfo = await PackageInfo.fromPlatform();
      final versionActual = "v${packageInfo.version}";
      // ----------------------------------------------

      final userId = Supabase.instance.client.auth.currentUser?.id;
      createdActivityId ??= const Uuid().v4();

      // Regla de Negocio: ¿Es inspección completa o solo bitácora?
      esInspeccionCompleta = requiereInspeccion;
      final preZarpe = esPreZarpe;
      final centroFinal = preZarpe ? null : centroId;

      finalActivityType = esInspeccionCompleta ? tipoActividad! : 'BITACORA';

      String? obs = estadoPuerto == 'CERRADO'
          ? 'Puerto Cerrado: $actividadPuertoCerrado'
          : null;

      // Obtener nombre del centro para la UI
      finalCentroNombre = preZarpe
          ? 'Sin centro (pre zarpe)'
          : _centros.firstWhere(
              (c) => c['id'] == centroId,
              orElse: () => {'nombre': 'Centro Desconocido'},
            )['nombre'];

      final datosActividad = {
        'id': createdActivityId,
        'usuario_id': userId,
        'centro_id': centroFinal,
        'area_id': areaId,
        'es_pre_zarpe': preZarpe ? 1 : 0,
        'fecha_realizacion': DateTime.now().toIso8601String(),
        'puerto_abierto': estadoPuerto == 'ABIERTO' ? 1 : 0,
        'tipo_actividad': finalActivityType,
        'observaciones_generales': obs,
        'contratista_id': esInspeccionCompleta ? contratistaId : null,
        'embarcacion_id': esInspeccionCompleta ? embarcacionId : null,

        // <--- 2. AGREGAMOS LA VERSIÓN AL MAPA
        'app_version': versionActual,

        // -----------------------------------
        'estado_final': 'En Progreso',
        'numero_seguimiento':
            esInspeccionCompleta && _tipoInforme == TipoInforme.consecutiva
            ? 1
            : 0,
        'subido': 0,
        'numero_reporte': _obtenerNumeroParaGuardar(),
        if (esInspeccionCompleta && formatoFinal != FormatoInspeccion.estandar)
          'formato_informe': formatoFinal,
      };

      await _dbHelper.saveActividadOffline(datosActividad);

      // Sincronización en segundo plano (Fire & Forget)
      _syncService
          .sincronizarTodo()
          .then((cantidad) {
            debugPrint("Sincronización background: $cantidad subidos");
          })
          .catchError((e) {
            debugPrint("Error sync background: $e");
          });

      return true;
    } catch (e) {
      _errorMessage = "Error guardando actividad: $e";
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  /// Retorna null si el número es estimado (~) o vacío.
  /// Solo guarda números reales en SQLite.
  String? _obtenerNumeroParaGuardar() {
    final texto = numeroInformeController.text.trim();
    if (texto.isEmpty || texto.startsWith("~")) return null;
    return texto;
  }

  // Validador manual simple para usar en el Controller
  bool validarFormulario() {
    if (areaId == null) return false;
    // Pre zarpe no lleva centro.
    if (centroId == null && !esPreZarpe) return false;
    if (estadoPuerto == 'CERRADO' && actividadPuertoCerrado == null) {
      return false;
    }

    if (requiereInspeccion) {
      if (tipoActividad == null) return false;
      if (contratistaId == null) return false;
      // Embarcación puede ser opcional dependiendo de tu lógica, asumo que no por el código original
    }

    return true;
  }
}
