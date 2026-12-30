import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';

import '../../../../core/utils/rut_utils.dart';
import '../../../../shared/utils/compartir_pdf.dart';
import '../../../../shared/widgets/campo_seleccion.dart';
import '../../../../shared/widgets/campo_sugerencias.dart';
import '../../../../shared/widgets/formulario_ui.dart';
import '../../../../shared/widgets/selector_hora.dart';
import '../../../../shared/widgets/tap_to_sign_field.dart';
import '../../domain/lavado_redes_models.dart';
import '../../services/lavado_redes_pdf_service.dart';
import '../controllers/lavado_redes_form_controller.dart';
import '../widgets/hoja_persona.dart';
import '../widgets/tarjeta_red.dart';

const _color = kLavadoRedesColor;

/// Ficha diaria de lavado de redes en una sola pantalla. Sin [fichaId] parte
/// una nueva, con la hora de ingreso en el momento de abrirla.
class LavadoRedesFormScreen extends StatefulWidget {
  final String? fichaId;

  /// Solo para tests.
  final LavadoRedesFormController? controller;

  const LavadoRedesFormScreen({super.key, this.fichaId, this.controller});

  @override
  State<LavadoRedesFormScreen> createState() => _LavadoRedesFormScreenState();
}

class _LavadoRedesFormScreenState extends State<LavadoRedesFormScreen>
    with WidgetsBindingObserver {
  late final LavadoRedesFormController _ctrl;
  final _centro = TextEditingController();
  final _firmaServicio = TextEditingController();
  final _firmaCentro = TextEditingController();
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ctrl =
        widget.controller ?? LavadoRedesFormController(fichaId: widget.fichaId);
    _ctrl.init().then((_) {
      if (!mounted || !_ctrl.cargada) return;
      _centro.text = _ctrl.ficha.centro;
      _firmaCentro.text = _ctrl.ficha.firmaCentroNombre;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ctrl.dispose();
    _centro.dispose();
    _firmaServicio.dispose();
    _firmaCentro.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Android puede cerrar la app en segundo plano: guardar antes.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _ctrl.guardarBorrador();
    }
  }

  void _snack(String texto, Color color) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(texto), backgroundColor: color));

  Future<void> _salir() async {
    if (_ocupado) return;
    _ocupado = true;
    FocusScope.of(context).unfocus();
    final ok = await _ctrl.guardarBorrador();
    if (!mounted) return;
    if (!ok) {
      final salir = await _confirmar(
        titulo: 'No se pudo guardar',
        texto: 'Si sales ahora puedes perder los últimos cambios.',
        si: 'Salir igual',
        no: 'Seguir aquí',
      );
      if (!mounted) return;
      if (!salir) {
        _ocupado = false;
        return;
      }
    }
    Navigator.of(context).pop();
  }

  Future<bool> _confirmar({
    required String titulo,
    required String texto,
    required String si,
    String no = 'Cancelar',
  }) async =>
      await _preguntar(titulo: titulo, texto: texto, si: si, no: no) ?? false;

  /// Null si se cierra sin responder.
  Future<bool?> _preguntar({
    required String titulo,
    required String texto,
    required String si,
    required String no,
  }) => showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(titulo),
      content: Text(texto),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(no)),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: _color),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(si),
        ),
      ],
    ),
  );

  Future<void> _elegirFecha() async {
    final hoy = DateTime.now();
    final f = await showDatePicker(
      context: context,
      initialDate: _ctrl.ficha.fecha,
      firstDate: DateTime(hoy.year - 1),
      lastDate: DateTime(hoy.year, hoy.month, hoy.day),
    );
    if (f != null) _ctrl.editar(() => _ctrl.ficha.fecha = f);
  }

  Future<void> _elegirIngreso() async {
    final h = await elegirHora(
      context,
      titulo: 'Hora de ingreso',
      inicial: _ctrl.ficha.horaIngreso,
      color: _color,
    );
    if (h == null || h == _ctrl.ficha.horaIngreso) return;
    _ctrl.editar(
      () => _ctrl.ficha
        ..horaIngreso = h
        ..horaIngresoEditada = true,
    );
  }

  Future<void> _elegirSalida() async {
    final h = await elegirHora(
      context,
      titulo: 'Hora de salida',
      inicial: _ctrl.ficha.horaSalida,
      color: _color,
    );
    if (h == null) return;
    _ctrl.editar(
      () => _ctrl.ficha
        ..horaSalida = h
        ..horaSalidaEditada = true,
    );
  }

  Future<void> _agregarPersona() async {
    final p = await pedirPersona(
      context,
      buscarNombre: _ctrl.nombrePorRut,
      yaEsta: _ctrl.tienePersona,
    );
    if (p != null) _ctrl.agregarPersona(p);
  }

  Future<void> _quitarRed(RedLavada r, int numero) async {
    final escrita = r.jaula.trim().isNotEmpty || r.codigo.trim().isNotEmpty;
    if (escrita &&
        !await _confirmar(
          titulo: 'Quitar la red $numero',
          texto: 'Se borra lo que escribiste de esta red.',
          si: 'Quitar',
        )) {
      return;
    }
    _ctrl.quitarRed(r);
  }

  Future<void> _vistaPrevia() async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    FocusScope.of(context).unfocus();
    try {
      final bytes = await const LavadoRedesPdfService().generar(_ctrl.ficha);
      await Printing.layoutPdf(
        onLayout: (_) => bytes,
        name: 'Lavado de redes (vista previa)',
      );
    } catch (e, st) {
      debugPrint('❌ Vista previa de lavado de redes: $e\n$st');
      if (mounted) {
        _snack('No se pudo crear la vista previa.', Colors.red.shade700);
      }
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _finalizar() async {
    if (_ocupado) return;
    FocusScope.of(context).unfocus();
    // El campo Centro toma el nombre ya usado al perder el foco.
    await Future<void>.delayed(Duration.zero);
    if (!mounted) return;

    final parecido = _ctrl.centroParecido;
    if (parecido != null) {
      final usar = await _preguntar(
        titulo: '¿Quisiste decir $parecido?',
        texto:
            'Escribiste "${_ctrl.ficha.centro.trim()}" y ya hay fichas de '
            '"$parecido".',
        si: 'Sí, $parecido',
        no: 'No, es otro',
      );
      if (!mounted || usar == null) return;
      if (usar) {
        _centro.text = parecido;
        _ctrl.setCentro(parecido);
      } else {
        _ctrl.confirmarCentro();
      }
    }

    final falta = _ctrl.validar();
    if (falta != null) {
      _snack(falta, Colors.orange.shade900);
      return;
    }
    final f = _ctrl.ficha;
    final n = f.redes.length;
    final ok = await _confirmar(
      titulo: 'Finalizar ficha',
      texto: [
        '${f.centro.trim()}, de ${f.horaIngreso} a ${_ctrl.salidaPrevista}.',
        '${n == 1 ? '1 red' : '$n redes'}, ${formatoNumero(f.totalM2)} m².',
        for (final a in _ctrl.avisos) '\nOjo: $a',
        '\nDespués no se puede modificar.',
      ].join('\n'),
      si: 'Finalizar',
      no: 'Revisar',
    );
    if (!ok || !mounted) return;
    setState(() => _ocupado = true);
    if (!await _ctrl.finalizar()) {
      if (!mounted) return;
      setState(() => _ocupado = false);
      _snack(
        _ctrl.errorMessage ?? 'No se pudo guardar la ficha.',
        Colors.red.shade700,
      );
      return;
    }
    if (!mounted) return;
    // Fuera del builder: Flutter puede repetirlo (ej. al girar el teléfono).
    final subida = _ctrl.subirAhora();
    await showModalBottomSheet<void>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _HojaResultado(subida: subida),
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _salir();
      },
      child: ListenableBuilder(
        listenable: _ctrl,
        builder: (context, _) => Scaffold(
          backgroundColor: const Color(0xFFF5F7F8),
          appBar: AppBar(
            backgroundColor: _color,
            foregroundColor: Colors.white,
            title: const Text('Lavado de redes'),
            actions: [
              if (_ctrl.cargada)
                IconButton(
                  tooltip: 'Vista previa del PDF',
                  onPressed: _ocupado ? null : _vistaPrevia,
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                ),
            ],
          ),
          body: _ctrl.isLoading
              ? const Center(child: CircularProgressIndicator())
              : !_ctrl.cargada
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      _ctrl.errorMessage ?? 'No se pudo abrir la ficha.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _jornada(),
                          _personal(),
                          _redes(),
                          _observaciones(),
                          _firmas(),
                        ],
                      ),
                    ),
                  ),
                ),
          bottomNavigationBar: _ctrl.cargada ? _barraTotal() : null,
        ),
      ),
    );
  }

  Widget _jornada() {
    final f = _ctrl.ficha;
    return SeccionFormulario(
      titulo: 'Jornada',
      icono: Icons.event_note_outlined,
      color: _color,
      children: [
        CampoSugerencias(
          etiqueta: 'Centro',
          icono: Icons.place_outlined,
          controller: _centro,
          sugerencias: _ctrl.sugerencias.centros,
          color: _color,
          parecido: _ctrl.centroParecido,
          onEsOtro: _ctrl.confirmarCentro,
          onChanged: _ctrl.setCentro,
        ),
        const SizedBox(height: 12),
        CampoToque(
          etiqueta: 'Fecha',
          icono: Icons.calendar_today_outlined,
          color: _color,
          valor: DateFormat('dd/MM/yyyy').format(f.fecha),
          onTap: _elegirFecha,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: CampoToque(
                etiqueta: 'Ingreso',
                icono: Icons.login_rounded,
                color: _color,
                valor: f.horaIngreso,
                onTap: _elegirIngreso,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: CampoToque(
                etiqueta: 'Salida',
                icono: Icons.logout_rounded,
                color: _color,
                valor: f.horaSalida,
                vacio: 'Al finalizar',
                onTap: _elegirSalida,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        CampoSeleccion<String>(
          etiqueta: 'Estado del puerto',
          icono: Icons.anchor_outlined,
          color: _color,
          valor: f.estadoPuerto,
          opciones: [
            for (final e in EstadoPuerto.nombres.entries)
              OpcionSeleccion(valor: e.key, titulo: e.value),
          ],
          onChanged: (v) => _ctrl.editar(() => f.estadoPuerto = v),
        ),
        if (f.estadoPuerto == EstadoPuerto.otro) ...[
          const SizedBox(height: 12),
          CampoTexto(
            etiqueta: '¿Cómo está el puerto?',
            valorInicial: f.estadoPuertoOtro,
            color: _color,
            mayusculas: TextCapitalization.sentences,
            onChanged: (v) => _ctrl.editar(() => f.estadoPuertoOtro = v),
          ),
        ],
        const SizedBox(height: 12),
        CampoTexto(
          etiqueta: 'N° de talonario',
          icono: Icons.tag,
          opcional: true,
          valorInicial: f.numeroTalonario,
          color: _color,
          teclado: TextInputType.number,
          onChanged: (v) => _ctrl.editar(() => f.numeroTalonario = v),
        ),
      ],
    );
  }

  Widget _personal() {
    final personas = _ctrl.ficha.operarios;
    final rapidas = _ctrl.personasRapidas;
    return SeccionFormulario(
      titulo: 'Personal',
      icono: Icons.groups_outlined,
      color: _color,
      subtitulo: personas.isEmpty
          ? 'Quienes trabajaron en esta jornada'
          : '${personas.length} ${personas.length == 1 ? 'persona' : 'personas'}',
      children: [
        for (final o in personas)
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      o.nombre,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      RutUtils.format(o.rut),
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Quitar a ${o.nombre}',
                onPressed: () => _ctrl.quitarPersona(o),
                icon: Icon(Icons.close_rounded, color: Colors.grey.shade600),
              ),
            ],
          ),
        if (rapidas.isNotEmpty) ...[
          const SizedBox(height: 4),
          const RotuloFormulario('Toca para agregar'),
          Wrap(
            spacing: 8,
            children: [
              for (final p in rapidas)
                ActionChip(
                  backgroundColor: Colors.white,
                  side: BorderSide(color: _color.withValues(alpha: 0.45)),
                  avatar: const Icon(Icons.add, size: 18, color: _color),
                  label: Text(p.nombre),
                  onPressed: () => _ctrl.agregarPersona(p),
                ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        _botonAgregar(
          'Agregar persona',
          Icons.person_add_alt_1,
          _agregarPersona,
        ),
      ],
    );
  }

  Widget _botonAgregar(String texto, IconData icono, VoidCallback onTap) =>
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          foregroundColor: _color,
          side: BorderSide(color: _color.withValues(alpha: 0.45)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        onPressed: onTap,
        icon: Icon(icono),
        label: Text(texto),
      );

  Widget _redes() {
    final redes = _ctrl.ficha.redes;
    return SeccionFormulario(
      titulo: 'Redes lavadas',
      icono: Icons.grid_on_rounded,
      color: _color,
      children: [
        for (var i = 0; i < redes.length; i++)
          TarjetaRed(
            key: ValueKey(redes[i].id),
            ctrl: _ctrl,
            red: redes[i],
            numero: i + 1,
            // La primera muestra todo; las demás salen iguales a la anterior.
            detalleAbierto: i == 0 && widget.fichaId == null,
            onQuitar: () => _quitarRed(redes[i], i + 1),
          ),
        _botonAgregar(
          redes.isEmpty ? 'Agregar red' : 'Agregar otra igual',
          Icons.add,
          _ctrl.agregarRed,
        ),
      ],
    );
  }

  Widget _observaciones() => SeccionFormulario(
    titulo: 'Observaciones',
    icono: Icons.notes_rounded,
    color: _color,
    children: [
      CampoTexto(
        etiqueta: 'Observaciones',
        opcional: true,
        valorInicial: _ctrl.ficha.observaciones,
        color: _color,
        minLines: 2,
        maxLines: 6,
        mayusculas: TextCapitalization.sentences,
        onChanged: (v) => _ctrl.editar(() => _ctrl.ficha.observaciones = v),
      ),
    ],
  );

  Widget _firmas() {
    final f = _ctrl.ficha;
    // El nombre del servicio lo puede poner la app con la primera persona.
    if (_firmaServicio.text != f.firmaServicioNombre) {
      _firmaServicio.text = f.firmaServicioNombre;
    }
    return SeccionFormulario(
      titulo: 'Firmas',
      icono: Icons.draw_outlined,
      color: _color,
      children: [
        CampoSugerencias(
          etiqueta: 'Quién firma por el servicio',
          icono: Icons.person_outline,
          controller: _firmaServicio,
          sugerencias: [for (final o in f.operarios) o.nombre],
          color: _color,
          onChanged: (v) => _ctrl.editar(() => f.firmaServicioNombre = v),
        ),
        const SizedBox(height: 10),
        TapToSignField(
          titulo: 'Firma del servicio',
          imagen: f.firmaServicio,
          color: _color,
          onFirmado: (b) => _ctrl.editar(() => f.firmaServicio = b),
        ),
        const SizedBox(height: 20),
        CampoSugerencias(
          etiqueta: 'Quién firma por el centro',
          icono: Icons.person_outline,
          controller: _firmaCentro,
          sugerencias: _ctrl.sugerencias.firmantesDe(f.centro),
          color: _color,
          onChanged: (v) => _ctrl.editar(() => f.firmaCentroNombre = v),
        ),
        const SizedBox(height: 10),
        TapToSignField(
          titulo: 'Firma del centro',
          imagen: f.firmaCentro,
          color: _color,
          onFirmado: (b) => _ctrl.editar(() => f.firmaCentro = b),
        ),
      ],
    );
  }

  Widget _barraTotal() {
    final f = _ctrl.ficha;
    final n = f.redes.length;
    return Material(
      color: Colors.white,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 14, 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${formatoNumero(f.totalM2)} m²',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: _color,
                        ),
                      ),
                    ),
                    Text(
                      n == 1 ? '1 red' : '$n redes',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _color,
                  minimumSize: const Size(140, 50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _ocupado ? null : _finalizar,
                child: const Text(
                  'Finalizar',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Después de finalizar: espera la subida y ofrece compartir el PDF.
class _HojaResultado extends StatefulWidget {
  final Future<FichaLavado?> subida;
  const _HojaResultado({required this.subida});

  @override
  State<_HojaResultado> createState() => _HojaResultadoState();
}

class _HojaResultadoState extends State<_HojaResultado> {
  bool _compartiendo = false;
  String? _error;

  Future<void> _compartir(FichaLavado f) async {
    setState(() {
      _compartiendo = true;
      _error = null;
    });
    try {
      await compartirPdf(f.pdfUrl!, 'LavadoRedes_${f.correlativo}.pdf');
    } catch (e) {
      debugPrint('⚠️ No se pudo compartir el PDF: $e');
      _error = 'No se pudo abrir el PDF. También está en el Historial.';
    } finally {
      if (mounted) setState(() => _compartiendo = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 16),
          child: FutureBuilder<FichaLavado?>(
            future: widget.subida,
            builder: (context, snap) {
              final esperando = snap.connectionState != ConnectionState.done;
              final f = snap.data;
              final (titulo, texto) = esperando
                  ? ('Creando el PDF…', 'La ficha ya quedó guardada.')
                  : f == null
                  ? (
                      'Ficha guardada en el teléfono',
                      'No se pudo subir todavía. Cuando haya internet, el '
                          'número y el PDF se crean solos y quedan en el '
                          'Historial.',
                    )
                  : (
                      'Ficha ${f.correlativo} lista',
                      '${f.centro}, ${formatoNumero(f.totalM2)} m².',
                    );
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: esperando
                        ? const SizedBox(
                            width: 44,
                            height: 44,
                            child: CircularProgressIndicator(color: _color),
                          )
                        : Icon(
                            f == null
                                ? Icons.cloud_off_outlined
                                : Icons.check_circle_rounded,
                            size: 48,
                            color: f == null
                                ? Colors.orange.shade800
                                : Colors.green.shade700,
                          ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    titulo,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(texto, textAlign: TextAlign.center),
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.red.shade700),
                    ),
                  ],
                  const SizedBox(height: 20),
                  if (f != null)
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        backgroundColor: _color,
                      ),
                      onPressed: _compartiendo ? null : () => _compartir(f),
                      icon: const Icon(Icons.share_outlined),
                      label: const Text('Compartir PDF'),
                    ),
                  if (!esperando)
                    TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        foregroundColor: _color,
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: Text(f == null ? 'Entendido' : 'Cerrar'),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
