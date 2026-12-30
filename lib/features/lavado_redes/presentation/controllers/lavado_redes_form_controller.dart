import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/services/user_session.dart';
import '../../../../core/utils/nombres_parecidos.dart';
import '../../../../core/utils/rut_utils.dart';
import '../../../../shared/utils/debouncer.dart';
import '../../../../shared/widgets/selector_hora.dart' show horaTexto;
import '../../../inspection/data/repositories/local_inspection_repository.dart';
import '../../data/lavado_redes_repository.dart';
import '../../domain/lavado_redes_models.dart';
import '../../domain/sugerencias_lavado.dart';
import '../../services/lavado_redes_sync.dart';

/// Formulario de la ficha de lavado de redes: nueva (sin [fichaId]) o un
/// borrador que se reabre.
class LavadoRedesFormController extends ChangeNotifier {
  final String? fichaId;
  final LavadoRedesRepository _repo;
  final Future<int> Function() _sincronizar;
  final DateTime Function() _ahora;
  final _uuid = const Uuid();

  LavadoRedesFormController({
    this.fichaId,
    LavadoRedesRepository? repo,
    Future<int> Function()? sincronizar,
    DateTime Function()? ahora,
  }) : _repo = repo ?? LavadoRedesRepository(),
       _sincronizar = sincronizar ?? (() => LavadoRedesSync().sincronizar()),
       _ahora = ahora ?? DateTime.now;

  bool _disposed = false;
  bool isLoading = true;
  bool finalizando = false;
  String? errorMessage;

  late FichaLavado ficha;
  bool cargada = false;
  SugerenciasLavado sugerencias = const SugerenciasLavado();

  Timer? _autoGuardado;
  final _pausa = Debouncer(milliseconds: 1500);
  Future<void> _cola = Future.value();
  final _centrosConfirmados = <String>{};

  bool get editable =>
      cargada && !finalizando && ficha.estadoFinal == LavadoEstado.borrador;

  Future<void> init() async {
    // La hora de ingreso es la de abrir el módulo, no la de terminar de cargar.
    final entrada = _ahora();
    try {
      final guardada = fichaId == null ? null : await _repo.getFicha(fichaId!);
      if (fichaId != null && guardada == null) {
        errorMessage = 'La ficha ya no está en este teléfono.';
        return;
      }
      ficha =
          guardada ??
          FichaLavado(
            id: _uuid.v4(),
            empresaId: UserSession().empresaId,
            usuarioId: UserSession().userId,
            fecha: DateTime(entrada.year, entrada.month, entrada.day),
            horaIngreso: horaTexto(entrada),
            createdAt: entrada.toUtc().toIso8601String(),
            redes: [RedLavada(id: _uuid.v4())],
          );
      cargada = true;
      try {
        sugerencias = await _repo.getSugerencias(ficha.empresaId);
        // En un borrador reabierto no se sabe quién puso el código: si es el
        // de esa jaula, sigue contando como sugerido.
        for (final r in ficha.redes) {
          r.codigoSugerido =
              r.codigo.isNotEmpty && r.codigo == _codigoConocido(r);
        }
      } catch (e) {
        debugPrint('⚠️ Sin sugerencias de lavado de redes: $e');
      }
      if (!_disposed) {
        _autoGuardado = Timer.periodic(
          const Duration(seconds: 20),
          (_) => guardarBorrador(),
        );
      }
    } catch (e, st) {
      errorMessage = 'No se pudo abrir la ficha: $e';
      debugPrint('❌ $errorMessage\n$st');
    } finally {
      isLoading = false;
      _safeNotify();
    }
  }

  /// Aplica un cambio, refresca la pantalla y guarda tras una pausa.
  void editar(VoidCallback cambio) {
    if (!editable) return;
    cambio();
    _pausa.run(guardarBorrador);
    _safeNotify();
  }

  /// Guarda el borrador, uno a la vez. Una ficha sin nada escrito no se guarda
  /// (y si ya estaba guardada, se borra).
  Future<bool> guardarBorrador() async {
    if (!editable) return true;
    var ok = true;
    _cola = _cola.then((_) async {
      if (!editable) return;
      try {
        if (ficha.estaVacia) {
          await _repo.eliminarBorrador(ficha.id);
        } else {
          await _repo.guardar(ficha);
        }
      } catch (e) {
        ok = false;
        debugPrint('❌ No se guardó el borrador de lavado de redes: $e');
      }
    });
    await _cola;
    return ok;
  }

  // --- Datos -----------------------------------------------------------------

  void setCentro(String v) => editar(() {
    ficha.centro = v;
    for (final r in ficha.redes) {
      _sugerirCodigo(r);
    }
  });

  /// Centro ya usado que se parece al escrito, si falta aclararlo.
  String? get centroParecido =>
      _centrosConfirmados.contains(claveComparable(ficha.centro))
      ? null
      : quisisteDecir(ficha.centro, sugerencias.centros);

  void confirmarCentro() {
    _centrosConfirmados.add(claveComparable(ficha.centro));
    _safeNotify();
  }

  // --- Personal --------------------------------------------------------------

  bool tienePersona(String rut) =>
      ficha.operarios.any((o) => o.rut == RutUtils.normalize(rut));

  /// Personas de fichas anteriores que todavía no están en esta.
  List<PersonaSugerida> get personasRapidas =>
      sugerencias.personas.where((p) => !tienePersona(p.rut)).take(6).toList();

  Future<String?> nombrePorRut(String rut) async {
    final conocido = sugerencias.nombrePorRut(rut);
    if (conocido != null) return conocido;
    try {
      return (await LocalInspectionRepository().getPersonalByRut(
        rut,
      ))?.nombreCompleto;
    } catch (e) {
      debugPrint('⚠️ Error buscando RUT: $e');
      return null;
    }
  }

  void agregarPersona(PersonaSugerida p) {
    if (tienePersona(p.rut)) return;
    editar(() {
      ficha.operarios.add(
        OperarioLavado(
          id: _uuid.v4(),
          rut: RutUtils.normalize(p.rut),
          nombre: p.nombre.trim(),
        ),
      );
      // Quien llena la ficha suele ser quien firma por el servicio.
      if (ficha.firmaServicioNombre.trim().isEmpty) {
        ficha.firmaServicioNombre = p.nombre.trim();
      }
    });
  }

  void quitarPersona(OperarioLavado o) => editar(() {
    ficha.operarios.remove(o);
    if (ficha.firmaServicioNombre == o.nombre && ficha.firmaServicio == null) {
      ficha.firmaServicioNombre = ficha.operarios.firstOrNull?.nombre ?? '';
    }
  });

  // --- Redes -----------------------------------------------------------------

  /// La red nueva sale igual a la última: solo faltan la jaula y el código.
  void agregarRed() => editar(() {
    final id = _uuid.v4();
    ficha.redes.add(
      ficha.redes.isEmpty
          ? RedLavada(id: id)
          : RedLavada.igualA(ficha.redes.last, id),
    );
  });

  void quitarRed(RedLavada r) => editar(() => ficha.redes.remove(r));

  /// Cambia una red. [cambiaRed]: cambió la jaula, el tipo o la parte, así que
  /// puede corresponder otro código.
  void editarRed(RedLavada r, VoidCallback cambio, {bool cambiaRed = false}) =>
      editar(() {
        cambio();
        if (cambiaRed) _sugerirCodigo(r);
      });

  String? _codigoConocido(RedLavada r) => sugerencias.codigoDe(
    centro: ficha.centro,
    jaula: r.jaula,
    tipo: r.tipo,
    parte: r.parte,
  );

  /// Pone el último código usado en esa jaula, sin tocar uno escrito a mano.
  void _sugerirCodigo(RedLavada r) {
    if (r.codigo.trim().isNotEmpty && !r.codigoSugerido) return;
    final c = _codigoConocido(r);
    r.codigo = c ?? '';
    r.codigoSugerido = c != null;
  }

  /// Posiciones (desde 1) de una red anotada dos veces, o null.
  (int, int)? get redRepetida {
    final vistas = <String, int>{};
    for (var i = 0; i < ficha.redes.length; i++) {
      final clave = ficha.redes[i].claveRepetida;
      if (clave == null) continue;
      final antes = vistas[clave];
      if (antes != null) return (antes, i + 1);
      vistas[clave] = i + 1;
    }
    return null;
  }

  // --- Finalizar -------------------------------------------------------------

  static int _minutos(String hora) {
    final p = hora.split(':');
    return int.parse(p[0]) * 60 + int.parse(p[1]);
  }

  /// Hora de salida que quedará: la escrita o la de ahora.
  String get salidaPrevista => ficha.horaSalida ?? horaTexto(_ahora());

  /// Lo que impide finalizar, o null.
  String? validar() {
    final falta = ficha.falta;
    if (falta != null) return falta;
    final hoy = _ahora();
    if (ficha.horaSalida == null &&
        FichaLavado.fechaIso(ficha.fecha) != FichaLavado.fechaIso(hoy)) {
      return 'La ficha es de otro día: indica la hora de salida.';
    }
    return null;
  }

  /// Cosas raras que se muestran al confirmar, sin impedir finalizar.
  List<String> get avisos {
    final dur = _minutos(salidaPrevista) - _minutos(ficha.horaIngreso);
    final rep = redRepetida;
    return [
      if (dur < 0)
        'La salida es antes que el ingreso.'
      else if (dur < 30)
        'La jornada dura menos de 30 minutos. ¿Está bien la hora de ingreso?',
      if (rep != null) 'Las redes ${rep.$1} y ${rep.$2} parecen la misma.',
    ];
  }

  /// Cierra la ficha en el teléfono. No depende de la conexión.
  Future<bool> finalizar() async {
    if (!editable) return false;
    finalizando = true;
    _pausa.cancel();
    _safeNotify();
    await _cola;
    final salidaAntes = ficha.horaSalida;
    try {
      ficha
        ..horaSalida = salidaPrevista
        ..estadoFinal = LavadoEstado.finalizado;
      await _repo.guardar(ficha);
      _autoGuardado?.cancel();
      return true;
    } catch (e, st) {
      debugPrint('❌ Error finalizando lavado de redes: $e\n$st');
      ficha
        ..horaSalida = salidaAntes
        ..estadoFinal = LavadoEstado.borrador;
      errorMessage = 'No se pudo guardar la ficha. Inténtalo de nuevo.';
      return false;
    } finally {
      finalizando = false;
      _safeNotify();
    }
  }

  /// Intenta subir ahora la ficha finalizada. Retorna la ficha con número y
  /// PDF, o null si no se pudo (queda pendiente para la sincronización).
  Future<FichaLavado?> subirAhora() async {
    try {
      await _sincronizar().timeout(const Duration(seconds: 30));
    } catch (e) {
      debugPrint('⚠️ Lavado de redes queda pendiente de subir: $e');
    }
    final f = await _repo.getFicha(ficha.id);
    return (f?.correlativo ?? '').isEmpty || (f?.pdfUrl ?? '').isEmpty
        ? null
        : f;
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _autoGuardado?.cancel();
    _pausa.cancel();
    super.dispose();
  }
}
