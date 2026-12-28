// Ficha de una actividad: elegir el mes, ver su estado y registros, y
// realizarla (con su módulo o con evidencia + comentario). El admin además
// la puede modificar. Si es un grupo, muestra sus subtareas (al tocar una se
// abre su ficha en la misma hoja, con un enlace de vuelta al grupo).

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show Uint8List, kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '../../../../../core/modules/module_registry.dart';
import '../../../../../core/services/user_session.dart';
import '../../../../formative_activities/presentation/screens/formative_activity_form_screen.dart';
import '../../domain/programa.dart';
import '../controllers/programas_controllers.dart';
import '../widgets/widgets_programa.dart';
import 'programa_detalle_screen.dart'
    show FilaSubtarea, IconoCierre, IconoGrupo, tituloTarea;

Future<void> mostrarFichaTarea(
  BuildContext context, {
  required ProgramaDetalleController ctrl,
  required String tareaId,
  required int mesInicial,
  required bool esAdmin,
  required void Function(TareaPrograma) onEditar,
  required void Function(TareaPrograma grupo) onAgregarSubtarea,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: const Color(0xFFF7F8FA),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _FichaTarea(
      ctrl: ctrl,
      tareaId: tareaId,
      mesInicial: mesInicial,
      esAdmin: esAdmin,
      onEditar: onEditar,
      onAgregarSubtarea: onAgregarSubtarea,
    ),
  );
}

class _FichaTarea extends StatefulWidget {
  final ProgramaDetalleController ctrl;
  final String tareaId;
  final int mesInicial;
  final bool esAdmin;
  final void Function(TareaPrograma) onEditar;
  final void Function(TareaPrograma grupo) onAgregarSubtarea;
  const _FichaTarea({
    required this.ctrl,
    required this.tareaId,
    required this.mesInicial,
    required this.esAdmin,
    required this.onEditar,
    required this.onAgregarSubtarea,
  });

  @override
  State<_FichaTarea> createState() => _FichaTareaState();
}

class _FichaTareaState extends State<_FichaTarea> {
  late int _mes = widget.mesInicial;

  /// Actividad o grupo que se muestra (cambia al pasar de grupo a subtarea).
  late String _id = widget.tareaId;

  ProgramaDetalleController get _ctrl => widget.ctrl;

  TareaPrograma? _tarea(Programa? p) {
    if (p == null) return null;
    for (final t in p.tareas) {
      if (t.id == _id) return t;
    }
    return null;
  }

  void _ver(TareaPrograma t) => setState(() => _id = t.id!);

  void _editar(TareaPrograma t) {
    Navigator.pop(context);
    widget.onEditar(t);
  }

  Future<void> _registrarEvidencia(Programa p, TareaPrograma t) async {
    final datos = await mostrarFormularioEvidencia(
      context,
      tarea: t,
      nombreMes: nombreMes(p.clave(_mes)),
    );
    if (datos == null || !mounted) return;
    final error = await _ctrl.ejecutar(
      () => _ctrl.repo.registrarCumplimiento(
        programa: p,
        tarea: t,
        mes: _mes,
        tipo: TipoCumplimiento.evidencia,
        comentario: datos.comentario,
        archivo: datos.bytes,
        archivoNombre: datos.nombre,
        archivoMime: datos.mime,
      ),
    );
    if (mounted) {
      mostrarMensaje(
        context,
        error ?? 'Registro guardado.',
        error: error != null,
      );
    }
  }

  Future<void> _irAModulo(
    Programa p,
    TareaPrograma t,
    ModuleDefinition modulo,
  ) async {
    if (modulo.moduleKey == moduloRegistroActividad) {
      await _irARegistroActividad(p, t, modulo);
      return;
    }
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: modulo.screenBuilder));
    if (!mounted) return;
    final comentario = await showDialog<String>(
      context: context,
      builder: (_) =>
          _ConfirmarModulo(modulo: modulo.title, mes: nombreMes(p.clave(_mes))),
    );
    if (comentario == null || !mounted) return;
    final error = await _ctrl.ejecutar(
      () => _ctrl.repo.registrarCumplimiento(
        programa: p,
        tarea: t,
        mes: _mes,
        tipo: TipoCumplimiento.modulo,
        comentario: comentario,
        moduloKey: modulo.moduleKey,
      ),
    );
    if (mounted) {
      mostrarMensaje(
        context,
        error ?? 'Actividad marcada como realizada.',
        error: error != null,
      );
    }
  }

  /// Abre Registro de Actividad con el tipo y el tema ya puestos. Si se
  /// finaliza, el cumplimiento queda vinculado a ese registro (registro_id),
  /// sin preguntar.
  Future<void> _irARegistroActividad(
    Programa p,
    TareaPrograma t,
    ModuleDefinition modulo,
  ) async {
    final registroId = const Uuid().v4();
    final finalizado = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => FormativeActivityFormScreen(
          idNuevo: registroId,
          tipoInicial: tipoRegistroActividad(t.tipo),
          descripcionInicial: t.nombre,
        ),
      ),
    );
    if (!mounted) return;
    if (finalizado != true) {
      mostrarMensaje(
        context,
        'No se finalizó el registro: la actividad sigue pendiente.',
      );
      return;
    }
    Future<void> vincular() async {
      final error = await _ctrl.ejecutar(
        () => _ctrl.repo.registrarCumplimiento(
          programa: p,
          tarea: t,
          mes: _mes,
          tipo: TipoCumplimiento.modulo,
          moduloKey: modulo.moduleKey,
          registroId: registroId,
        ),
      );
      if (!mounted) return;
      if (error == null) {
        mostrarMensaje(
          context,
          'Realizada: cuenta para ${nombreMes(p.clave(_mes)).toLowerCase()}.',
        );
        return;
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'El registro quedó guardado, pero no se pudo marcar la '
              'actividad: $error',
            ),
            duration: const Duration(seconds: 12),
            behavior: SnackBarBehavior.floating,
            action: SnackBarAction(label: 'Reintentar', onPressed: vincular),
          ),
        );
    }

    await vincular();
  }

  Future<void> _anular(Cumplimiento c) async {
    final motivo = await showDialog<String>(
      context: context,
      builder: (_) => const _MotivoAnulacion(),
    );
    if (motivo == null || !mounted) return;
    final error = await _ctrl.ejecutar(
      () => _ctrl.repo.anularCumplimiento(c.id, motivo),
    );
    if (mounted) {
      mostrarMensaje(
        context,
        error ?? 'Registro anulado.',
        error: error != null,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _ctrl,
      builder: (context, _) {
        final p = _ctrl.programa;
        final t = _tarea(p);
        if (p == null || t == null) {
          return const SizedBox(
            height: 200,
            child: Center(
              child: Text(
                'La actividad ya no existe.',
                style: TextStyle(color: tintaSuave),
              ),
            ),
          );
        }
        final alto = MediaQuery.of(context).size.height;
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: alto * 0.92),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const _Asa(),
              if (_ctrl.guardando) const LinearProgressIndicator(minHeight: 2),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                  child: t.esGrupo ? _contenidoGrupo(p, t) : _contenido(p, t),
                ),
              ),
              if (!t.esGrupo)
                _barraAcciones(p, t)
              else if (widget.esAdmin)
                _barraGrupo(t),
            ],
          ),
        );
      },
    );
  }

  Widget _contenido(Programa p, TareaPrograma t) {
    final plan = t.plan[_mes];
    final registros = t.cumplimientosDe(_mes);
    final yo = UserSession().userId;
    final grupo = p.grupoDe(t);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (grupo != null)
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => _ver(grupo),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  const Icon(
                    Icons.arrow_back_rounded,
                    size: 16,
                    color: tintaSuave,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Parte de: ${grupo.nombre}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: tintaSuave,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        // Encabezado
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconoCierre(tarea: t, tamano: 48),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tituloTarea(t),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: tinta,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _textoCierre(t),
                    style: const TextStyle(fontSize: 12.5, color: tintaSuave),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _Etiqueta(Icons.label_outline_rounded, t.tipo.etiqueta),
            if (t.fechaProgramada != null)
              _Etiqueta(
                Icons.event_outlined,
                'Programada: ${fechaCorta(t.fechaProgramada!)}',
              ),
            if (t.responsable.isNotEmpty)
              _Etiqueta(Icons.badge_outlined, t.responsable),
            if (t.expuestos.isNotEmpty)
              _Etiqueta(Icons.groups_outlined, t.expuestos),
            if (t.evidencia.isNotEmpty)
              _Etiqueta(
                Icons.inventory_2_outlined,
                'Evidencia: ${t.evidencia}',
              ),
            _Etiqueta(
              Icons.repeat_rounded,
              t.frecuencia == null
                  ? '${t.totalPlan} veces en el período'
                  : '${t.frecuencia!.etiqueta} · ${t.totalPlan} veces en el período',
            ),
          ],
        ),
        if (t.detalle.isNotEmpty) ...[
          const SizedBox(height: 12),
          DetalleActividad(detalle: t.detalle),
        ],
        const SizedBox(height: 18),
        // Selector de mes
        Row(
          children: [
            const Text(
              'Mes',
              style: TextStyle(fontWeight: FontWeight.w700, color: tinta),
            ),
            const Spacer(),
            Text(
              'Toca un mes para verlo',
              style: TextStyle(
                fontSize: 11.5,
                color: tintaTenue.withValues(alpha: 0.9),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        TiraMeses(
          plan: t.plan,
          real: t.real,
          mesActual: p.mesActual,
          claveInicio: p.claveInicio,
          alto: 18,
          seleccionado: _mes,
          onTap: (m) => setState(() => _mes = m),
        ),
        const SizedBox(height: 8),
        const LeyendaMeses(),
        const SizedBox(height: 16),
        _TarjetaEstado(tarea: t, mes: _mes, mesActual: p.mesActual),
        const SizedBox(height: 18),
        // Registros
        Row(
          children: [
            Text(
              'Registros de ${nombreMes(p.clave(_mes)).toLowerCase()}',
              style: const TextStyle(fontWeight: FontWeight.w700, color: tinta),
            ),
            const SizedBox(width: 6),
            if (registros.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                decoration: BoxDecoration(
                  color: pista,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${registros.length}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (registros.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE6E8EE)),
            ),
            child: Text(
              plan == 0
                  ? 'Este mes no estaba planificada. Igual puedes registrarla si se hizo.'
                  : 'Todavía no hay registros. Cada registro suma 1 al cumplimiento del mes.',
              style: const TextStyle(color: tintaSuave, height: 1.35),
            ),
          )
        else
          for (final c in registros)
            _TarjetaRegistro(
              cumplimiento: c,
              puedeAnular: widget.esAdmin || (yo != null && c.usuarioId == yo),
              onAnular: () => _anular(c),
            ),
      ],
    );
  }

  /// Ficha de un grupo: sus datos, el avance por mes y sus subtareas.
  Widget _contenidoGrupo(Programa p, TareaPrograma g) {
    final subs = p.subtareasDe(g.id);
    final (plan, real) = p.avanceGrupo(g.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const IconoGrupo(tamano: 48),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tituloTarea(g),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: tinta,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subs.isEmpty
                        ? 'Grupo sin subtareas'
                        : 'Grupo de ${subs.length} subtareas: cada una se realiza por separado',
                    style: const TextStyle(fontSize: 12.5, color: tintaSuave),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (g.responsable.isNotEmpty ||
            g.expuestos.isNotEmpty ||
            g.evidencia.isNotEmpty) ...[
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (g.responsable.isNotEmpty)
                _Etiqueta(Icons.badge_outlined, g.responsable),
              if (g.expuestos.isNotEmpty)
                _Etiqueta(Icons.groups_outlined, g.expuestos),
              if (g.evidencia.isNotEmpty)
                _Etiqueta(
                  Icons.inventory_2_outlined,
                  'Evidencia: ${g.evidencia}',
                ),
            ],
          ),
        ],
        if (g.detalle.isNotEmpty) ...[
          const SizedBox(height: 12),
          DetalleActividad(detalle: g.detalle),
        ],
        if (subs.isNotEmpty) ...[
          const SizedBox(height: 18),
          const Text(
            'Mes',
            style: TextStyle(fontWeight: FontWeight.w700, color: tinta),
          ),
          const SizedBox(height: 6),
          TiraMeses(
            plan: plan,
            real: real,
            mesActual: p.mesActual,
            claveInicio: p.claveInicio,
            alto: 18,
            seleccionado: _mes,
            onTap: (m) => setState(() => _mes = m),
          ),
        ],
        const SizedBox(height: 18),
        Text(
          subs.isEmpty
              ? 'Subtareas'
              : 'Subtareas en ${nombreMes(p.clave(_mes)).toLowerCase()}',
          style: const TextStyle(fontWeight: FontWeight.w700, color: tinta),
        ),
        const SizedBox(height: 8),
        if (subs.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE6E8EE)),
            ),
            child: Text(
              widget.esAdmin
                  ? 'Todavía no tiene subtareas. Agrega una por cada acción.'
                  : 'Todavía no tiene subtareas.',
              style: const TextStyle(color: tintaSuave, height: 1.35),
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            clipBehavior: Clip.antiAlias,
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (final t in subs)
                  FilaSubtarea(
                    tarea: t,
                    mes: _mes,
                    mesActual: p.mesActual,
                    onTap: () => _ver(t),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _barraGrupo(TareaPrograma g) {
    final ocupado = _ctrl.guardando;
    return Material(
      color: Colors.white,
      elevation: 8,
      shadowColor: const Color(0x3310172D),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: ocupado
                      ? null
                      : () {
                          Navigator.pop(context);
                          widget.onAgregarSubtarea(g);
                        },
                  icon: const Icon(Icons.add_task_rounded),
                  label: const Text('Agregar subtarea'),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    vertical: 14,
                    horizontal: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: ocupado ? null : () => _editar(g),
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Modificar'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _textoCierre(TareaPrograma t) {
    if (t.tipoCierre == TipoCierre.modulo) {
      final m = ModuleRegistry.byKey(t.moduloKey ?? '');
      final nombre = m?.title ?? t.moduloKey ?? '—';
      if (m != null && !_ctrl.puedeAbrir(t.moduloKey)) {
        return 'Va a $nombre, que tu empresa no tiene: se registra con foto o archivo';
      }
      return 'Se registra en $nombre';
    }
    return 'Se registra con una foto o archivo y un comentario';
  }

  Widget _barraAcciones(Programa p, TareaPrograma t) {
    final plan = t.plan[_mes];
    final completa = plan > 0 && t.hechaAhora(_mes, p.mesActual);
    final completo = _mes == p.mesActual && t.realEn(_mes) < plan
        ? t.esDiaria
              ? (t.hechaHoy(_mes) ? 'Hoy cumplido' : 'Hoy no corresponde')
              : t.frecuencia == Frecuencia.semanal
              ? 'Esta semana cumplida'
              : 'Esta quincena cumplida'
        : '${mesesLargos[t.clave(_mes) % 12]} cumplido';
    final configurado = t.tipoCierre == TipoCierre.modulo
        ? ModuleRegistry.byKey(t.moduloKey ?? '')
        : null;
    final modulo = configurado != null && _ctrl.puedeAbrir(t.moduloKey)
        ? configurado
        : null;
    final ocupado = _ctrl.guardando;

    final principal = modulo != null
        ? (
            Icons.open_in_new_rounded,
            'Realizar en ${modulo.title}',
            () => _irAModulo(p, t, modulo),
          )
        : (
            Icons.add_a_photo_outlined,
            'Realizar: subir foto o archivo',
            () => _registrarEvidencia(p, t),
          );
    final modificar = widget.esAdmin
        ? OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: ocupado ? null : () => _editar(t),
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: const Text('Modificar'),
          )
        : null;

    return Material(
      color: Colors.white,
      elevation: 8,
      shadowColor: const Color(0x3310172D),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: completa
              ? Row(
                  children: [
                    Icon(
                      Icons.verified_rounded,
                      color: EstadoCumplimiento.alDia.color,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        completo,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: EstadoCumplimiento.alDia.color,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: ocupado ? null : principal.$3,
                      icon: Icon(principal.$1, size: 18),
                      label: const Text('Agregar otro'),
                    ),
                    if (widget.esAdmin)
                      IconButton(
                        tooltip: 'Modificar actividad',
                        onPressed: ocupado ? null : () => _editar(t),
                        icon: const Icon(Icons.edit_outlined),
                      ),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: ocupado ? null : principal.$3,
                            icon: Icon(principal.$1),
                            label: Text(
                              principal.$2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        if (modificar != null) ...[
                          const SizedBox(width: 8),
                          modificar,
                        ],
                      ],
                    ),
                    if (modulo != null)
                      TextButton.icon(
                        onPressed: ocupado
                            ? null
                            : () => _registrarEvidencia(p, t),
                        icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                        label: const Text(
                          'Se hizo de otra forma: subir foto o archivo',
                        ),
                      ),
                    if (t.tipoCierre == TipoCierre.modulo && modulo == null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          configurado == null
                              ? 'El módulo configurado no existe en esta versión: se registra con foto o archivo.'
                              : 'Tu empresa no tiene ${configurado.title}: se registra con foto o archivo.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            color: tintaSuave,
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _Asa extends StatelessWidget {
  const _Asa();
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10, bottom: 8),
    child: Container(
      width: 40,
      height: 4,
      decoration: BoxDecoration(
        color: const Color(0xFFCDD1DA),
        borderRadius: BorderRadius.circular(2),
      ),
    ),
  );
}

/// Estado del mes elegido: círculos por vez planificada y un mensaje claro.
/// Al completarse cambia a verde con una animación.
class _TarjetaEstado extends StatelessWidget {
  final TareaPrograma tarea;
  final int mes;
  final int mesActual;
  const _TarjetaEstado({
    required this.tarea,
    required this.mes,
    required this.mesActual,
  });

  @override
  Widget build(BuildContext context) {
    final plan = tarea.plan[mes];
    final real = tarea.realEn(mes);
    final estado = EstadoMes.de(plan, real, mes, mesActual);
    final nombre = nombreMes(tarea.clave(mes));
    final mesTexto = mesesLargos[tarea.clave(mes) % 12].toLowerCase();
    final verde = EstadoCumplimiento.alDia.color;
    final rojo = EstadoCumplimiento.atrasado.color;
    const azul = Color(0xFF2E6DB4);

    var (color, icono, titulo, texto) = switch (estado) {
      EstadoMes.cumplido => (
        verde,
        Icons.check_circle_rounded,
        '¡Cumplida!',
        real > plan
            ? '$real registros (se pedían $plan).'
            : 'Se hizo lo planificado para $mesTexto.',
      ),
      EstadoMes.atrasado || EstadoMes.parcial => (
        rojo,
        Icons.error_rounded,
        'Atrasada',
        'Faltan ${plan - real} de $plan. Sigue abierta: se puede hacer igual.',
      ),
      EstadoMes.enCurso => (
        azul,
        Icons.timelapse_rounded,
        real == 0 ? 'Pendiente este mes' : 'En progreso',
        'Faltan ${plan - real} de $plan antes de que termine $mesTexto.',
      ),
      EstadoMes.futuro => (
        tintaTenue,
        Icons.schedule_rounded,
        'Por venir',
        'Planificada $plan ${plan == 1 ? 'vez' : 'veces'} en ${nombre.toLowerCase()}.',
      ),
      EstadoMes.sinActividades => (
        tintaTenue,
        Icons.event_busy_outlined,
        'No planificada',
        real > 0
            ? 'Tiene $real registros aunque no estaba planificada.'
            : 'No toca en $mesTexto.',
      ),
    };

    // Diaria: el texto va en días (lo realizado es una fracción de su meta).
    final diaria = tarea.esDiaria && plan > 0;
    if (diaria) {
      final hechos = tarea.diasContadosEn(mes);
      final exig = tarea.diasExigiblesEn(mes);
      final dias = tarea.dias.etiqueta.toLowerCase();
      final hoy = DateTime.now();
      texto = switch (estado) {
        EstadoMes.cumplido =>
          'Se registró los $exig días que correspondían ($dias).',
        EstadoMes.futuro => 'Corresponden $exig días en $mesTexto ($dias).',
        EstadoMes.enCurso =>
          '$hechos de $exig días hechos ($dias). '
              '${tarea.hechaHoy(mes)
                  ? 'Hoy ya está registrada.'
                  : tarea.dias.incluye(hoy)
                  ? 'Falta registrar hoy.'
                  : 'Hoy no corresponde.'}',
        _ =>
          '$hechos de $exig días hechos ($dias). En el % cuenta '
              '${cifra(real)} de 1.',
      };
      if (estado == EstadoMes.enCurso) {
        titulo = tarea.hechaHoy(mes) ? 'Hecha hoy' : 'Pendiente hoy';
      }
    }
    final porTramos =
        tarea.porTramos && plan == tarea.frecuencia!.vecesMes && !diaria;
    if (porTramos) {
      texto += tarea.frecuencia == Frecuencia.semanal
          ? ' Cuenta 1 por semana: S1 días 1–7, S2 8–14, S3 15–21, S4 22 a fin de mes.'
          : ' Cuenta 1 por quincena: Q1 días 1–15, Q2 16 a fin de mes.';
    }
    final tramos = porTramos ? tarea.tramosHechosEn(mes) : const <int>{};

    return AnimatedContainer(
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(
          alpha: estado == EstadoMes.cumplido ? 0.12 : 0.07,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 400),
            transitionBuilder: (child, a) => ScaleTransition(
              scale: CurvedAnimation(parent: a, curve: Curves.elasticOut),
              child: child,
            ),
            child: Icon(icono, key: ValueKey(estado), color: color, size: 40),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$titulo · $nombre',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  texto,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: tinta,
                    height: 1.3,
                  ),
                ),
                if (diaria) ...[
                  const SizedBox(height: 10),
                  _DiasDelMes(tarea: tarea, mes: mes),
                ] else if (plan > 0) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (var i = 0; i < plan; i++)
                        _Circulo(
                          i: i,
                          hecho: porTramos
                              ? tramos.contains(i) || real >= plan
                              : i < real,
                          texto: porTramos
                              ? '${tarea.frecuencia == Frecuencia.semanal ? 'S' : 'Q'}${i + 1}'
                              : null,
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TarjetaRegistro extends StatelessWidget {
  final Cumplimiento cumplimiento;
  final bool puedeAnular;
  final VoidCallback onAnular;
  const _TarjetaRegistro({
    required this.cumplimiento,
    required this.puedeAnular,
    required this.onAnular,
  });

  @override
  Widget build(BuildContext context) {
    final c = cumplimiento;
    final (icono, etiqueta, color) = switch (c.tipo) {
      TipoCumplimiento.modulo => (
        Icons.fact_check_outlined,
        'Módulo ${ModuleRegistry.byKey(c.moduloKey ?? '')?.title ?? c.moduloKey ?? ''}',
        const Color(0xFF2E6DB4),
      ),
      TipoCumplimiento.importado => (
        Icons.upload_file_outlined,
        'Importado del Excel',
        const Color(0xFF7A4FB3),
      ),
      TipoCumplimiento.evidencia => (
        Icons.add_a_photo_outlined,
        fotoOArchivo,
        const Color(0xFF00897B),
      ),
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE6E8EE)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Miniatura(cumplimiento: c, icono: icono, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  etiqueta,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  (c.comentario ?? '').isEmpty
                      ? 'Sin comentario'
                      : c.comentario!,
                  style: TextStyle(
                    color: (c.comentario ?? '').isEmpty ? tintaTenue : tinta,
                    fontStyle: (c.comentario ?? '').isEmpty
                        ? FontStyle.italic
                        : null,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${c.usuarioNombre ?? 'Usuario'} · ${fechaHora(c.realizadoAt)}',
                  style: const TextStyle(fontSize: 11.5, color: tintaSuave),
                ),
                if (c.archivoNombre != null && !c.esImagen)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.attach_file_rounded,
                          size: 14,
                          color: tintaSuave,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            c.archivoNombre!,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: tintaSuave,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (puedeAnular)
            PopupMenuButton<String>(
              tooltip: 'Opciones',
              icon: const Icon(
                Icons.more_vert_rounded,
                size: 20,
                color: tintaTenue,
              ),
              onSelected: (_) => onAnular(),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'anular', child: Text('Anular registro')),
              ],
            ),
        ],
      ),
    );
  }
}

class _Miniatura extends StatelessWidget {
  final Cumplimiento cumplimiento;
  final IconData icono;
  final Color color;
  const _Miniatura({
    required this.cumplimiento,
    required this.icono,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = cumplimiento;
    final caja = Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icono, color: color),
    );
    if (c.archivoUrl == null || !c.esImagen) return caja;
    return GestureDetector(
      onTap: () => showDialog<void>(
        context: context,
        builder: (_) => Dialog(
          clipBehavior: Clip.antiAlias,
          child: InteractiveViewer(
            child: Image.network(c.archivoUrl!, fit: BoxFit.contain),
          ),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.network(
          c.archivoUrl!,
          width: 52,
          height: 52,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => caja,
        ),
      ),
    );
  }
}

class _Etiqueta extends StatelessWidget {
  final IconData icono;
  final String texto;
  const _Etiqueta(this.icono, this.texto);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: const Color(0xFFE6E8EE)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icono, size: 14, color: tintaSuave),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            texto,
            style: const TextStyle(fontSize: 12, color: tinta),
          ),
        ),
      ],
    ),
  );
}

class _ConfirmarModulo extends StatefulWidget {
  final String modulo;

  /// "Septiembre 2026".
  final String mes;
  const _ConfirmarModulo({required this.modulo, required this.mes});

  @override
  State<_ConfirmarModulo> createState() => _ConfirmarModuloState();
}

class _ConfirmarModuloState extends State<_ConfirmarModulo> {
  final _comentario = TextEditingController();

  @override
  void dispose() {
    _comentario.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('¿Quedó registrada?'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Si hiciste el registro en ${widget.modulo}, márcala como realizada en '
            '${widget.mes.toLowerCase()}.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _comentario,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Comentario (opcional)',
              isDense: true,
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Todavía no'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _comentario.text.trim()),
        child: const Text('Sí, marcar realizada'),
      ),
    ],
  );
}

class _MotivoAnulacion extends StatefulWidget {
  const _MotivoAnulacion();

  @override
  State<_MotivoAnulacion> createState() => _MotivoAnulacionState();
}

class _MotivoAnulacionState extends State<_MotivoAnulacion> {
  final _motivo = TextEditingController();

  @override
  void dispose() {
    _motivo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Anular registro'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Deja de contar para el cumplimiento. Queda guardado como anulado.',
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _motivo,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Motivo', isDense: true),
          onChanged: (_) => setState(() {}),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: _motivo.text.trim().isEmpty
            ? null
            : () => Navigator.pop(context, _motivo.text.trim()),
        child: const Text('Anular'),
      ),
    ],
  );
}

// --------------------------------------------------------------------------- Evidencia

class DatosEvidencia {
  final String comentario;
  final Uint8List? bytes;
  final String? nombre;
  final String? mime;
  const DatosEvidencia(this.comentario, this.bytes, this.nombre, this.mime);
}

/// Cierre general: una foto o archivo y un comentario.
Future<DatosEvidencia?> mostrarFormularioEvidencia(
  BuildContext context, {
  required TareaPrograma tarea,
  required String nombreMes,
}) {
  return showModalBottomSheet<DatosEvidencia>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _FormularioEvidencia(tarea: tarea, mes: nombreMes),
  );
}

class _FormularioEvidencia extends StatefulWidget {
  final TareaPrograma tarea;
  final String mes;
  const _FormularioEvidencia({required this.tarea, required this.mes});

  @override
  State<_FormularioEvidencia> createState() => _FormularioEvidenciaState();
}

class _FormularioEvidenciaState extends State<_FormularioEvidencia> {
  final _comentario = TextEditingController();
  bool _confirmado = false;
  Uint8List? _bytes;
  String? _nombre;
  String? _mime;

  @override
  void dispose() {
    _comentario.dispose();
    super.dispose();
  }

  bool get _esImagen => (_mime ?? '').startsWith('image/');

  /// Inspección sin módulo propio: check "se realizó" + foto o archivo.
  bool get _esInspeccion => widget.tarea.tipo == TipoActividad.inspeccion;

  Future<void> _foto(ImageSource origen) async {
    try {
      final f = await ImagePicker().pickImage(
        source: origen,
        imageQuality: 70,
        maxWidth: 1920,
      );
      if (f == null || !mounted) return;
      final bytes = await f.readAsBytes();
      if (!mounted) return;
      final ext = f.name.split('.').last.toLowerCase();
      setState(() {
        _bytes = bytes;
        _nombre = f.name;
        _mime = f.mimeType ?? (ext == 'png' ? 'image/png' : 'image/jpeg');
      });
    } catch (_) {
      if (mounted) {
        mostrarMensaje(
          context,
          'No se pudo abrir la cámara o la galería.',
          error: true,
        );
      }
    }
  }

  Future<void> _archivo() async {
    try {
      final r = await FilePicker.pickFiles(withData: true);
      final f = r?.files.single;
      if (f == null || f.bytes == null || !mounted) return;
      if (f.size > 15 * 1024 * 1024) {
        if (mounted) {
          mostrarMensaje(context, 'El archivo pesa más de 15 MB.', error: true);
        }
        return;
      }
      setState(() {
        _bytes = f.bytes;
        _nombre = f.name;
        _mime = _mimeDe(f.extension);
      });
    } catch (_) {
      if (mounted) {
        mostrarMensaje(context, 'No se pudo abrir el archivo.', error: true);
      }
    }
  }

  static String _mimeDe(String? ext) => switch ((ext ?? '').toLowerCase()) {
    'jpg' || 'jpeg' => 'image/jpeg',
    'png' => 'image/png',
    'webp' => 'image/webp',
    'pdf' => 'application/pdf',
    'doc' => 'application/msword',
    'docx' =>
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'xls' => 'application/vnd.ms-excel',
    'xlsx' =>
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    _ => 'application/octet-stream',
  };

  @override
  Widget build(BuildContext context) {
    final puedeGuardar = _esInspeccion
        ? _confirmado && _bytes != null
        : _bytes != null || _comentario.text.trim().isNotEmpty;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Subir foto o archivo',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: tinta,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${tituloTarea(widget.tarea)} · ${widget.mes}',
                style: const TextStyle(color: tintaSuave),
              ),
              const SizedBox(height: 16),
              if (_esInspeccion) ...[
                CheckboxListTile(
                  value: _confirmado,
                  onChanged: (v) => setState(() => _confirmado = v ?? false),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text('Se realizó: ${widget.tarea.nombre}'),
                  subtitle: const Text('Adjunta una foto o el checklist.'),
                ),
                const SizedBox(height: 8),
              ],
              if (_bytes == null)
                Row(
                  children: [
                    if (!kIsWeb) ...[
                      Expanded(
                        child: _BotonOrigen(
                          icono: Icons.photo_camera_outlined,
                          texto: 'Cámara',
                          onTap: () => _foto(ImageSource.camera),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: _BotonOrigen(
                        icono: Icons.photo_library_outlined,
                        texto: 'Galería',
                        onTap: () => _foto(ImageSource.gallery),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _BotonOrigen(
                        icono: Icons.attach_file_rounded,
                        texto: 'Archivo',
                        onTap: _archivo,
                      ),
                    ),
                  ],
                )
              else
                Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F3F7),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      if (_esImagen)
                        Image.memory(
                          _bytes!,
                          height: 180,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
                        child: Row(
                          children: [
                            Icon(
                              _esImagen
                                  ? Icons.image_outlined
                                  : Icons.insert_drive_file_outlined,
                              color: tintaSuave,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _nombre ?? '',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Quitar',
                              onPressed: () => setState(() {
                                _bytes = null;
                                _nombre = null;
                                _mime = null;
                              }),
                              icon: const Icon(Icons.close_rounded),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 14),
              TextField(
                controller: _comentario,
                minLines: 2,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: 'Comentario',
                  hintText: widget.tarea.tipo.pistaEvidencia,
                  alignLabelWithHint: true,
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 6),
              Text(
                _esInspeccion
                    ? 'Necesitas marcar el check y adjuntar una foto o archivo.'
                    : 'Necesitas al menos una foto/archivo o un comentario.',
                style: const TextStyle(fontSize: 11.5, color: tintaTenue),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: puedeGuardar
                    ? () => Navigator.pop(
                        context,
                        DatosEvidencia(
                          _esInspeccion
                              ? [
                                  'Inspección realizada.',
                                  _comentario.text.trim(),
                                ].where((s) => s.isNotEmpty).join(' ')
                              : _comentario.text.trim(),
                          _bytes,
                          _nombre,
                          _mime,
                        ),
                      )
                    : null,
                icon: const Icon(Icons.check_rounded),
                label: const Text('Guardar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BotonOrigen extends StatelessWidget {
  final IconData icono;
  final String texto;
  final VoidCallback onTap;
  const _BotonOrigen({
    required this.icono,
    required this.texto,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xFFF1F3F7),
    borderRadius: BorderRadius.circular(16),
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Column(
          children: [
            Icon(icono, color: tinta),
            const SizedBox(height: 6),
            Text(
              texto,
              style: const TextStyle(fontWeight: FontWeight.w600, color: tinta),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Tipo con que se abre Registro de Actividad según el tipo de la actividad.
String? tipoRegistroActividad(TipoActividad t) => switch (t) {
  TipoActividad.charla => 'CHARLA',
  TipoActividad.capacitacion => 'CAPACITACION',
  _ => null,
};

/// Un círculo de lo planificado en el mes (con su texto: S1, Q2…).
class _Circulo extends StatelessWidget {
  final int i;
  final bool hecho;
  final String? texto;
  const _Circulo({required this.i, required this.hecho, this.texto});

  @override
  Widget build(BuildContext context) {
    final verde = EstadoCumplimiento.alDia.color;
    final ancho = texto == null ? 22.0 : 30.0;
    return AnimatedContainer(
      duration: Duration(milliseconds: 250 + i * 60),
      width: ancho,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(11),
        color: hecho ? verde : Colors.white,
        border: Border.all(
          color: hecho ? verde : const Color(0xFFC5CAD6),
          width: 2,
        ),
      ),
      child: texto != null
          ? Text(
              texto!,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: hecho ? Colors.white : tintaSuave,
              ),
            )
          : hecho
          ? const Icon(Icons.check_rounded, size: 14, color: Colors.white)
          : null,
    );
  }
}

/// Días del mes de una actividad diaria: verde = registrado; borde rojo = día
/// que correspondía y ya pasó sin registro; tenue = día que no corresponde.
class _DiasDelMes extends StatelessWidget {
  final TareaPrograma tarea;
  final int mes;
  const _DiasDelMes({required this.tarea, required this.mes});

  @override
  Widget build(BuildContext context) {
    final clave = tarea.clave(mes);
    final anio = anioDe(clave);
    final m = clave % 12 + 1;
    final n = DateTime(anio, m + 1, 0).day;
    final hechos = tarea.diasHechosEn(mes);
    final hoy = DateTime.now();
    final hoySinHora = DateTime(hoy.year, hoy.month, hoy.day);
    final verde = EstadoCumplimiento.alDia.color;
    final rojo = EstadoCumplimiento.atrasado.color;
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        for (var d = 1; d <= n; d++)
          Builder(
            builder: (_) {
              final fecha = DateTime(anio, m, d);
              final hecho = hechos.contains(d);
              final corresponde = tarea.dias.incluye(fecha);
              final paso = fecha.isBefore(hoySinHora);
              final esHoy = fecha == hoySinHora;
              final borde = hecho
                  ? verde
                  : !corresponde
                  ? Colors.transparent
                  : paso
                  ? rojo.withValues(alpha: 0.6)
                  : esHoy
                  ? const Color(0xFF2E6DB4)
                  : const Color(0xFFC5CAD6);
              return Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: hecho ? verde : Colors.white,
                  border: Border.all(color: borde, width: esHoy ? 2.5 : 1.5),
                ),
                child: Text(
                  '$d',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: hecho
                        ? Colors.white
                        : corresponde
                        ? tinta
                        : tintaTenue,
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}
