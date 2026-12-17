// Controllers del módulo Programa de trabajo (CRONOGRAMA_EMPRESAS). 100% online:
// sin internet, [isBlocked] queda en true y la UI muestra el bloqueo.

import 'package:flutter/foundation.dart';

import '../../../../../core/services/connectivity_service.dart';
import '../../data/programas_repository.dart';
import '../../domain/programa.dart';

String mensajeError(Object e) {
  final t = e.toString();
  if (e is SinPermiso) return e.toString();
  if (t.contains('cronograma') &&
      (t.contains('does not exist') ||
          t.contains('PGRST205') ||
          t.contains('schema cache') ||
          t.contains('42P01'))) {
    return 'Faltan las tablas del programa de trabajo en la base de datos '
        '(supabase_migration_cronograma_programas_v1.sql).';
  }
  if (t.contains('cronogramas_periodo_chk')) {
    return 'El período no es válido (máximo $maxMesesPrograma meses).';
  }
  if (t.contains('CRONO_CUMPLIMIENTO_SOLO_ANULAR')) {
    return 'Solo se puede anular el registro.';
  }
  if (t.contains('uq_cronograma_cumpl_registro')) {
    return 'Ese registro ya cuenta para otra actividad.';
  }
  if (t.contains('row-level security') || t.contains('42501')) {
    return 'No tienes permiso para esta acción.';
  }
  if (t.contains('SocketException') || t.contains('Failed host lookup')) {
    return 'Sin conexión a internet.';
  }
  return 'Ocurrió un error: $t';
}

class ProgramasController extends ChangeNotifier {
  final ProgramasRepository repo;
  final _connectivity = ConnectivityService();

  bool _disposed = false;
  bool cargando = true;
  String? error;
  List<Programa> programas = [];

  ProgramasController({ProgramasRepository? repo})
    : repo = repo ?? ProgramasRepository() {
    _connectivity.onReconnect(_alReconectar);
    cargar();
  }

  bool get isBlocked => !_connectivity.isOnline;

  void _alReconectar() {
    if (!_disposed) cargar();
  }

  Future<void> cargar() async {
    if (isBlocked) {
      cargando = false;
      _safeNotify();
      return;
    }
    cargando = programas.isEmpty;
    error = null;
    _safeNotify();
    try {
      programas = await repo.listar();
    } catch (e) {
      error = mensajeError(e);
    }
    cargando = false;
    _safeNotify();
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _connectivity.removeOnReconnect(_alReconectar);
    super.dispose();
  }
}

class ProgramaDetalleController extends ChangeNotifier {
  final ProgramasRepository repo;
  final String programaId;

  bool _disposed = false;
  bool cargando = true;
  bool guardando = false;
  String? error;
  Programa? programa;

  /// Se marca al cambiar algo, para que la lista recargue al volver.
  bool huboCambios = false;

  /// Módulos habilitados para la empresa del usuario (null = no se sabe).
  Set<String>? habilitados;

  ProgramaDetalleController(
    this.programaId, {
    ProgramasRepository? repo,
    Programa? inicial,
  }) : repo = repo ?? ProgramasRepository() {
    programa = inicial;
    cargando = inicial == null;
    cargar();
    this.repo.modulosHabilitados().then((h) {
      habilitados = h;
      _safeNotify();
    });
  }

  /// El destino [moduloKey] se puede abrir con la empresa del usuario.
  bool puedeAbrir(String? moduloKey) =>
      moduloKey != null && (habilitados?.contains(moduloKey) ?? true);

  Future<void> cargar() async {
    error = null;
    _safeNotify();
    try {
      programa = await repo.obtener(programaId);
      if (programa == null) error = 'El programa ya no existe.';
    } catch (e) {
      error = mensajeError(e);
    }
    cargando = false;
    _safeNotify();
  }

  /// Ejecuta una acción que escribe y recarga. Devuelve el error o null.
  Future<String?> ejecutar(Future<void> Function() accion) async {
    guardando = true;
    _safeNotify();
    try {
      await accion();
      huboCambios = true;
      await cargar();
      return null;
    } catch (e) {
      return mensajeError(e);
    } finally {
      guardando = false;
      _safeNotify();
    }
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
