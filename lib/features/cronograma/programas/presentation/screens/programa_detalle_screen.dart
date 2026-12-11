// Detalle de un programa de trabajo. Pestañas: Mes (lo que toca y lo
// atrasado), Período (matriz como el Excel) e Info (todos los datos del
// programa y "Modificar programa" para el admin). Tocar una actividad abre su
// ficha.

import 'package:flutter/material.dart';

import '../../../../../core/services/user_session.dart';
import '../../../../../core/theme/app_theme.dart';
import '../../../../../shared/widgets/gradient_app_bar.dart';
import '../../data/programas_repository.dart';
import '../../domain/programa.dart';
import '../controllers/programas_controllers.dart';
import '../widgets/widgets_programa.dart';
import 'cargar_excel_screen.dart';
import 'ficha_tarea_sheet.dart';
import 'tarea_form_screen.dart';

class ProgramaDetalleScreen extends StatefulWidget {
  final String programaId;
  final Programa? inicial;
  final ProgramasRepository? repo;
  const ProgramaDetalleScreen({
    super.key,
    required this.programaId,
    this.repo,
    this.inicial,
  });

  @override
  State<ProgramaDetalleScreen> createState() => _ProgramaDetalleScreenState();
}

class _ProgramaDetalleScreenState extends State<ProgramaDetalleScreen> {
  late final ProgramaDetalleController _ctrl = ProgramaDetalleController(
    widget.programaId,
    inicial: widget.inicial,
    repo: widget.repo,
  );

  bool get _esAdmin => UserSession().esAdmin;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _salir() => Navigator.of(context).pop(_ctrl.huboCambios);

  Future<void> _abrirFicha(TareaPrograma t, int mes) async {
    final p = _ctrl.programa;
    if (p == null) return;
    await mostrarFichaTarea(
      context,
      ctrl: _ctrl,
      tareaId: t.id!,
      mesInicial: mes,
      esAdmin: _esAdmin,
      onEditar: _editarTarea,
      onAgregarSubtarea: (g) => _editarTarea(null, grupo: g),
    );
  }

  /// Crea ([t] null) o modifica una actividad. [grupo]: la nueva es subtarea
  /// de ese grupo; [nuevoGrupo]: se crea un grupo.
  Future<void> _editarTarea(
    TareaPrograma? t, {
    TareaPrograma? grupo,
    bool nuevoGrupo = false,
  }) async {
    final p = _ctrl.programa;
    if (p == null) return;
    final cambio = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => TareaFormScreen(
          ctrl: _ctrl,
          tarea: t,
          grupo: grupo,
          nuevoGrupo: nuevoGrupo,
        ),
      ),
    );
    if (cambio == true && mounted) {
      mostrarMensaje(
        context,
        t != null
            ? 'Cambios guardados.'
            : nuevoGrupo
            ? 'Grupo creado. Agrégale subtareas desde su ficha.'
            : grupo != null
            ? 'Subtarea agregada.'
            : 'Actividad agregada.',
      );
    }
  }

  Future<void> _cargarExcel() async {
    final p = _ctrl.programa;
    if (p == null) return;
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CargarExcelScreen(programa: p, repo: _ctrl.repo),
      ),
    );
    if (ok == true) {
      _ctrl.huboCambios = true;
      await _ctrl.cargar();
      if (mounted) mostrarMensaje(context, 'Excel cargado.');
    }
  }

  void _verHistorial(Programa p) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _HistorialSheet(repo: _ctrl.repo, programaId: p.id),
    );
  }

  Future<void> _editarDatos() async {
    final p = _ctrl.programa;
    if (p == null) return;
    final datos = await showModalBottomSheet<_DatosPrograma>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _EditarProgramaSheet(programa: p),
    );
    if (datos == null || !mounted) return;
    final error = await _ctrl.ejecutar(
      () => _ctrl.repo.actualizarPrograma(
        p.id,
        cliente: datos.cliente,
        clienteEmpresaId: p.clienteEmpresaId,
        nombre: datos.nombre,
        codigo: datos.codigo,
        version: datos.version,
        elaboradoPor: datos.elaboradoPor,
        fechaInicio: datos.inicio,
        fechaFin: datos.fin,
      ),
    );
    if (mounted) {
      mostrarMensaje(
        context,
        error ?? 'Programa actualizado.',
        error: error != null,
      );
    }
  }

  Future<void> _eliminar() async {
    final p = _ctrl.programa;
    if (p == null) return;
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (_) => _ConfirmarEliminar(programa: p),
    );
    if (confirmado != true || !mounted) return;
    final error = await _ctrl.ejecutar(() => _ctrl.repo.eliminarPrograma(p.id));
    if (!mounted) return;
    if (error != null) {
      mostrarMensaje(context, error, error: true);
      return;
    }
    mostrarMensaje(context, 'Programa eliminado.');
    Navigator.of(context).pop(true);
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
        builder: (context, _) {
          final p = _ctrl.programa;
          return DefaultTabController(
            length: 3,
            child: Scaffold(
              backgroundColor: const Color(0xFFF4F6F8),
              appBar: GradientAppBar(
                title: Text(p?.clienteNombre ?? 'Programa'),
                leading: BackButton(onPressed: _salir),
                actions: [
                  if (_esAdmin && p != null)
                    PopupMenuButton<String>(
                      tooltip: 'Opciones',
                      onSelected: (v) => switch (v) {
                        'editar' => _editarDatos(),
                        'excel' => _cargarExcel(),
                        'tarea' => _editarTarea(null),
                        'grupo' => _editarTarea(null, nuevoGrupo: true),
                        'eliminar' => _eliminar(),
                        _ => null,
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(
                          value: 'editar',
                          child: ListTile(
                            leading: Icon(Icons.edit_outlined),
                            title: Text('Modificar programa'),
                          ),
                        ),
                        PopupMenuItem(
                          value: 'excel',
                          child: ListTile(
                            leading: const Icon(Icons.upload_file_outlined),
                            title: Text(
                              p.tareas.isEmpty
                                  ? 'Cargar Excel'
                                  : 'Cargar nueva versión del Excel',
                            ),
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'tarea',
                          child: ListTile(
                            leading: Icon(Icons.add_task_rounded),
                            title: Text('Agregar actividad'),
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'grupo',
                          child: ListTile(
                            leading: Icon(Icons.create_new_folder_outlined),
                            title: Text('Agregar grupo'),
                            subtitle: Text(
                              'Varias acciones bajo un mismo tema',
                            ),
                          ),
                        ),
                        const PopupMenuDivider(),
                        PopupMenuItem(
                          value: 'eliminar',
                          child: ListTile(
                            leading: Icon(
                              Icons.delete_outline_rounded,
                              color: EstadoCumplimiento.atrasado.color,
                            ),
                            title: Text(
                              'Eliminar programa',
                              style: TextStyle(
                                color: EstadoCumplimiento.atrasado.color,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
                bottom: const TabBar(
                  labelColor: Colors.white,
                  unselectedLabelColor: Colors.white70,
                  indicatorColor: AppTheme.logoYellow,
                  indicatorWeight: 3,
                  tabs: [
                    Tab(text: 'Mes'),
                    Tab(text: 'Período'),
                    Tab(text: 'Info'),
                  ],
                ),
              ),
              body: SafeArea(top: false, child: _cuerpo(p)),
            ),
          );
        },
      ),
    );
  }

  Widget _cuerpo(Programa? p) {
    if (p == null) {
      if (_ctrl.cargando) {
        return const Center(child: CircularProgressIndicator());
      }
      return ErrorCarga(
        mensaje: _ctrl.error ?? 'No se pudo cargar el programa.',
        onReintentar: _ctrl.cargar,
      );
    }
    return Column(
      children: [
        if (_ctrl.guardando) const LinearProgressIndicator(minHeight: 2),
        _Cabecera(programa: p),
        Expanded(
          child: TabBarView(
            children: [
              p.tareas.isEmpty
                  ? _SinActividades(
                      esAdmin: _esAdmin,
                      onExcel: _cargarExcel,
                      onAgregar: () => _editarTarea(null),
                    )
                  : _PestanaMes(programa: p, onAbrir: _abrirFicha),
              p.tareas.isEmpty
                  ? _SinActividades(
                      esAdmin: _esAdmin,
                      onExcel: _cargarExcel,
                      onAgregar: () => _editarTarea(null),
                    )
                  : _PestanaPeriodo(programa: p, onAbrir: _abrirFicha),
              _PestanaInfo(
                programa: p,
                esAdmin: _esAdmin,
                onHistorial: () => _verHistorial(p),
                onEditar: _editarDatos,
                onExcel: _cargarExcel,
                onAgregar: () => _editarTarea(null),
                onEliminar: _eliminar,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Cabecera extends StatelessWidget {
  final Programa programa;
  const _Cabecera({required this.programa});

  @override
  Widget build(BuildContext context) {
    final p = programa;
    final c = p.cumplimiento;
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        children: [
          Hero(
            tag: 'avatar-${p.id}',
            child: AvatarCliente(programa: p, tamano: 48),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.nombre,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: tinta,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    EstadoChip(
                      estado: EstadoCumplimiento.de(c),
                      compacto: true,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        p.mesActual < 0
                            ? 'Comienza en ${nombreMes(p.claveInicio).toLowerCase()}'
                            : '${cifra(p.realHasta(p.mesActual))} de ${p.planHasta(p.mesActual)} a la fecha · ${p.periodo}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: tintaSuave),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          AnilloCumplimiento(valor: c, tamano: 58, grosor: 6),
        ],
      ),
    );
  }
}

// --------------------------------------------------------------------------- Mes

class _PestanaMes extends StatefulWidget {
  final Programa programa;
  final void Function(TareaPrograma, int) onAbrir;
  const _PestanaMes({required this.programa, required this.onAbrir});

  @override
  State<_PestanaMes> createState() => _PestanaMesState();
}

class _PestanaMesState extends State<_PestanaMes> {
  late int _mes = widget.programa.mesVista;

  @override
  Widget build(BuildContext context) {
    final p = widget.programa;
    final mesActual = p.mesActual;
    final tareas = p.tareasDelMes(_mes);
    final n = p.nMeses;
    if (_mes >= n) _mes = n - 1;
    final atrasadas = _mes == mesActual
        ? [
            for (final t in p.actividades)
              for (var m = 0; m < mesActual && m < n; m++)
                if (t.atrasadaEn(m, mesActual)) (t, m),
          ]
        : <(TareaPrograma, int)>[];
    final planMes = p.planMes(_mes);
    final realMes = p.realMes(_mes);
    // Las subtareas del mes van juntas en la tarjeta de su grupo.
    final items = itemsDelMes(p, tareas);
    bool cumplida(TareaPrograma t) => t.hechaAhora(_mes, mesActual);
    final pendientes = items.where((it) => !it.$2.every(cumplida)).toList();
    final cumplidas = items.where((it) => it.$2.every(cumplida)).toList();
    Widget tarjeta((TareaPrograma?, List<TareaPrograma>) it) {
      final (g, subs) = it;
      if (g == null) {
        return TarjetaTarea(
          tarea: subs.first,
          mes: _mes,
          mesActual: mesActual,
          onTap: () => widget.onAbrir(subs.first, _mes),
        );
      }
      return TarjetaGrupo(
        grupo: g,
        subtareas: subs,
        mes: _mes,
        mesActual: mesActual,
        onAbrir: widget.onAbrir,
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        Row(
          children: [
            IconButton(
              onPressed: _mes > 0 ? () => setState(() => _mes--) : null,
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            Expanded(
              child: Column(
                children: [
                  Text(
                    nombreMes(p.clave(_mes)),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: tinta,
                    ),
                  ),
                  Text(
                    planMes == 0
                        ? 'Sin actividades'
                        : '$realMes de $planMes realizadas${_mes == mesActual ? ' · mes en curso' : ''}',
                    style: const TextStyle(fontSize: 12, color: tintaSuave),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: _mes < n - 1 ? () => setState(() => _mes++) : null,
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
        const SizedBox(height: 4),
        TiraMeses(
          plan: p.planPorMes,
          real: p.realPorMes,
          mesActual: mesActual,
          claveInicio: p.claveInicio,
          alto: 14,
          seleccionado: _mes,
          onTap: (m) => setState(() => _mes = m),
        ),
        if (planMes > 0) ...[
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: realMes / planMes,
              minHeight: 8,
              backgroundColor: pista,
              valueColor: AlwaysStoppedAnimation(
                realMes >= planMes
                    ? EstadoCumplimiento.alDia.color
                    : const Color(0xFF2E6DB4),
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        if (tareas.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: Text(
                'Este mes no tiene actividades planificadas.',
                style: TextStyle(color: tintaSuave),
              ),
            ),
          ),
        for (final it in pendientes) tarjeta(it),
        if (cumplidas.isNotEmpty && pendientes.isNotEmpty)
          _Subtitulo(
            icono: Icons.check_circle_rounded,
            color: EstadoCumplimiento.alDia.color,
            texto: 'Cumplidas (${cumplidas.length})',
          ),
        for (final it in cumplidas) tarjeta(it),
        if (atrasadas.isNotEmpty) ...[
          const SizedBox(height: 4),
          _Subtitulo(
            icono: Icons.history_rounded,
            color: EstadoCumplimiento.atrasado.color,
            texto: 'Atrasadas de meses anteriores (${atrasadas.length})',
          ),
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: Text(
              'Siguen abiertas: se pueden hacer igual.',
              style: TextStyle(fontSize: 12, color: tintaSuave),
            ),
          ),
          for (final (t, m) in atrasadas)
            TarjetaTarea(
              tarea: t,
              mes: m,
              mesActual: mesActual,
              grupo: p.grupoDe(t)?.nombre,
              onTap: () => widget.onAbrir(t, m),
            ),
        ],
      ],
    );
  }
}

class _Subtitulo extends StatelessWidget {
  final IconData icono;
  final Color color;
  final String texto;
  const _Subtitulo({
    required this.icono,
    required this.color,
    required this.texto,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 8),
    child: Row(
      children: [
        Icon(icono, size: 18, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            texto,
            style: const TextStyle(fontWeight: FontWeight.w700, color: tinta),
          ),
        ),
      ],
    ),
  );
}

/// Tarjeta de una actividad en un mes: estado, cierre y avance.
class TarjetaTarea extends StatelessWidget {
  final TareaPrograma tarea;
  final int mes;
  final int mesActual;
  final VoidCallback onTap;

  /// Nombre del grupo, si es una subtarea que se muestra suelta.
  final String? grupo;
  const TarjetaTarea({
    super.key,
    required this.tarea,
    required this.mes,
    required this.mesActual,
    required this.onTap,
    this.grupo,
  });

  @override
  Widget build(BuildContext context) {
    final t = tarea;
    final (etiqueta, color, icono) = estadoEnMes(t, mes, mesActual);
    final detalle = [
      t.tipo.etiqueta,
      if (t.frecuencia != null) t.frecuencia!.etiqueta,
      t.expuestos,
      if (t.fechaProgramada != null) fechaCorta(t.fechaProgramada!),
    ].where((s) => s.isNotEmpty).join(' · ');
    final cumplida = t.hechaAhora(mes, mesActual);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Pulsable(
        fondo: cumplida ? const Color(0xFFF6FBF8) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        color: color,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border(left: BorderSide(color: color, width: 4)),
          ),
          child: Row(
            children: [
              IconoCierre(tarea: t),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (grupo != null)
                      Text(
                        grupo!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: tintaTenue,
                        ),
                      ),
                    Text(
                      tituloTarea(t),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: cumplida ? tintaSuave : tinta,
                      ),
                    ),
                    if (detalle.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        detalle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: tintaSuave),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(icono, size: 14, color: color),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            etiqueta,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: color,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              RanurasTarea(tarea: t, mes: mes, mesActual: mesActual),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tarjetas del mes en orden: (null, [actividad]) para una actividad suelta
/// y (grupo, subtareas del mes) para un grupo.
List<(TareaPrograma?, List<TareaPrograma>)> itemsDelMes(
  Programa p,
  List<TareaPrograma> delMes,
) {
  final items = <(TareaPrograma?, List<TareaPrograma>)>[];
  final porGrupo = <String, List<TareaPrograma>>{};
  for (final t in delMes) {
    final g = p.grupoDe(t);
    if (g == null) {
      items.add((null, [t]));
    } else if (porGrupo[g.id!] == null) {
      final subs = [t];
      porGrupo[g.id!] = subs;
      items.add((g, subs));
    } else {
      porGrupo[g.id!]!.add(t);
    }
  }
  // Orden estable: a igual `orden`, se mantiene el de llegada.
  final pos = {for (var i = 0; i < items.length; i++) items[i]: i};
  items.sort((a, b) {
    final d = (a.$1 ?? a.$2.first).orden - (b.$1 ?? b.$2.first).orden;
    return d != 0 ? d : pos[a]! - pos[b]!;
  });
  return items;
}

/// Etiqueta, color e ícono del estado de una actividad en un mes.
(String, Color, IconData) estadoEnMes(TareaPrograma t, int mes, int mesActual) {
  final ahora = _estadoAhora(t, mes, mesActual);
  if (ahora != null) return ahora;
  final estado = EstadoMes.de(t.plan[mes], t.realEn(mes), mes, mesActual);
  final dias = t.esDiaria && t.plan[mes] > 0
      ? ' (${t.diasContadosEn(mes)} de ${t.diasExigiblesEn(mes)} días)'
      : '';
  return switch (estado) {
    EstadoMes.cumplido => (
      'Cumplida',
      EstadoCumplimiento.alDia.color,
      Icons.check_circle_rounded,
    ),
    EstadoMes.atrasado || EstadoMes.parcial => (
      'Atrasada · ${mesCorto(t.clave(mes))}$dias',
      EstadoCumplimiento.atrasado.color,
      Icons.error_rounded,
    ),
    EstadoMes.futuro => ('Por venir', tintaTenue, Icons.schedule_rounded),
    EstadoMes.sinActividades => (
      'No toca este mes',
      tintaTenue,
      Icons.remove_circle_outline_rounded,
    ),
    _ => (
      'Pendiente',
      const Color(0xFF2E6DB4),
      Icons.radio_button_unchecked_rounded,
    ),
  };
}

/// En el mes en curso una diaria se ve por día ("Hecha hoy · 14 de 22 días")
/// y una semanal o quincenal por tramo ("Pendiente esta semana · 2 de 4
/// semanas"). Null en los demás casos.
(String, Color, IconData)? _estadoAhora(
  TareaPrograma t,
  int mes,
  int mesActual,
) {
  final hoy = DateTime.now();
  final n = t.plan[mes];
  if (mes != mesActual || n == 0 || t.clave(mes) != claveDe(hoy)) return null;
  final verde = EstadoCumplimiento.alDia.color;
  const azul = Color(0xFF2E6DB4);
  if (t.esDiaria) {
    final cuenta = '${t.diasContadosEn(mes)} de ${t.diasExigiblesEn(mes)} días';
    if (t.hechaHoy(mes)) {
      return ('Hecha hoy · $cuenta', verde, Icons.check_circle_rounded);
    }
    if (t.realEn(mes) >= n) {
      return ('Cumplida · $cuenta', verde, Icons.check_circle_rounded);
    }
    if (!t.dias.incluye(hoy)) {
      return ('Hoy no corresponde · $cuenta', tintaTenue, Icons.event_busy);
    }
    return (
      'Pendiente hoy · $cuenta',
      azul,
      Icons.radio_button_unchecked_rounded,
    );
  }
  if (t.porTramos && n == t.frecuencia!.vecesMes) {
    final semana = t.frecuencia == Frecuencia.semanal;
    final cuenta =
        '${cifra(t.realEn(mes).clamp(0, n))} de $n ${semana ? 'semanas' : 'quincenas'}';
    final tramo = semana ? 'esta semana' : 'esta quincena';
    if (t.hechaAhora(mes, mesActual, hoy: hoy)) {
      return ('Hecha $tramo · $cuenta', verde, Icons.check_circle_rounded);
    }
    return (
      'Pendiente $tramo · $cuenta',
      azul,
      Icons.radio_button_unchecked_rounded,
    );
  }
  return null;
}

/// Ranuras de una actividad en un mes. Una diaria, en el mes en curso, muestra
/// solo la de hoy (0/1, mañana vuelve a 0/1); en otros meses, "días hechos /
/// días que corresponden".
class RanurasTarea extends StatelessWidget {
  final TareaPrograma tarea;
  final int mes;
  final int mesActual;
  const RanurasTarea({
    super.key,
    required this.tarea,
    required this.mes,
    required this.mesActual,
  });

  @override
  Widget build(BuildContext context) {
    final t = tarea;
    if (t.esDiaria && t.plan[mes] > 0) {
      final hoy = DateTime.now();
      if (mes == mesActual && t.clave(mes) == claveDe(hoy)) {
        return _Ranuras(plan: 1, real: t.hechaHoy(mes) ? 1 : 0);
      }
      return Text(
        '${t.diasContadosEn(mes)}/${t.diasExigiblesEn(mes)}',
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w800,
          color: tinta,
        ),
      );
    }
    return _Ranuras(plan: t.plan[mes], real: t.realEn(mes));
  }
}

/// Tarjeta de un grupo en un mes: el tema y sus subtareas de ese mes.
class TarjetaGrupo extends StatelessWidget {
  final TareaPrograma grupo;
  final List<TareaPrograma> subtareas;
  final int mes;
  final int mesActual;
  final void Function(TareaPrograma, int) onAbrir;
  const TarjetaGrupo({
    super.key,
    required this.grupo,
    required this.subtareas,
    required this.mes,
    required this.mesActual,
    required this.onAbrir,
  });

  @override
  Widget build(BuildContext context) {
    final hechas = subtareas.where((t) => t.hechaAhora(mes, mesActual)).length;
    final todas = hechas == subtareas.length;
    final atrasada = subtareas.any((t) {
      final e = EstadoMes.de(t.plan[mes], t.realEn(mes), mes, mesActual);
      return e == EstadoMes.atrasado || e == EstadoMes.parcial;
    });
    final color = todas
        ? EstadoCumplimiento.alDia.color
        : atrasada
        ? EstadoCumplimiento.atrasado.color
        : mes > mesActual
        ? tintaTenue
        : const Color(0xFF2E6DB4);
    final todasTxt = todas ? tintaSuave : tinta;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: todas ? const Color(0xFFF6FBF8) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: Container(
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: color, width: 4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Cabecera del grupo: banda teñida del color de su estado.
              Pulsable(
                fondo: color.withValues(alpha: 0.08),
                color: color,
                escala: 0.985,
                onTap: () => onAbrir(grupo, mes),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
                  child: Row(
                    children: [
                      IconoGrupo(color: color),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tituloTarea(grupo),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: todasTxt,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(3),
                                    child: LinearProgressIndicator(
                                      value: subtareas.isEmpty
                                          ? 0
                                          : hechas / subtareas.length,
                                      minHeight: 5,
                                      color: color,
                                      backgroundColor: color.withValues(
                                        alpha: 0.15,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '$hechas de ${subtareas.length}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: color,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.chevron_right_rounded, color: color),
                    ],
                  ),
                ),
              ),
              // Subtareas: con sangría y una línea guía que las cuelga del
              // grupo.
              Padding(
                padding: const EdgeInsets.fromLTRB(31, 6, 6, 8),
                child: Container(
                  decoration: BoxDecoration(
                    border: Border(
                      left: BorderSide(
                        color: color.withValues(alpha: 0.25),
                        width: 2,
                      ),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final t in subtareas)
                        FilaSubtarea(
                          tarea: t,
                          mes: mes,
                          mesActual: mesActual,
                          sangria: 10,
                          onTap: () => onAbrir(t, mes),
                        ),
                    ],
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

/// Fila compacta de una subtarea: cómo se registra, nombre, estado y avance.
class FilaSubtarea extends StatelessWidget {
  final TareaPrograma tarea;
  final int mes;
  final int mesActual;
  final VoidCallback onTap;

  /// Espacio a la izquierda (menor cuando ya cuelga de la línea del grupo).
  final double sangria;
  const FilaSubtarea({
    super.key,
    required this.tarea,
    required this.mes,
    required this.mesActual,
    required this.onTap,
    this.sangria = 20,
  });

  @override
  Widget build(BuildContext context) {
    final t = tarea;
    final (etiqueta, color, icono) = estadoEnMes(t, mes, mesActual);
    final cumplida = t.plan[mes] > 0 && t.hechaAhora(mes, mesActual);
    return Pulsable(
      color: color,
      escala: 0.98,
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.fromLTRB(sangria, 7, 12, 7),
        child: Row(
          children: [
            IconoCierre(tarea: t, tamano: 30),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.nombre,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: cumplida ? tintaSuave : tinta,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(icono, size: 12, color: color),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          '$etiqueta · ${t.tipo.etiqueta}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, color: color),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            RanurasTarea(tarea: t, mes: mes, mesActual: mesActual),
          ],
        ),
      ),
    );
  }
}

/// Ícono de un grupo de actividades.
class IconoGrupo extends StatelessWidget {
  final double tamano;
  final Color color;
  const IconoGrupo({
    super.key,
    this.tamano = 40,
    this.color = const Color(0xFF5B6475),
  });

  @override
  Widget build(BuildContext context) => Container(
    width: tamano,
    height: tamano,
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(tamano * 0.3),
    ),
    child: Icon(Icons.folder_open_rounded, color: color, size: tamano * 0.55),
  );
}

/// Círculos: uno por vez planificada, llenos los realizados.
class _Ranuras extends StatelessWidget {
  final int plan;
  final num real;
  const _Ranuras({required this.plan, required this.real});

  @override
  Widget build(BuildContext context) {
    final hechas = real > plan ? plan : real.floor();
    if (plan > 4) {
      return Text(
        '$hechas/$plan',
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w800,
          color: tinta,
        ),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < plan; i++)
          Container(
            margin: const EdgeInsets.only(left: 3),
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < hechas
                  ? EstadoCumplimiento.alDia.color
                  : Colors.transparent,
              border: Border.all(
                color: i < hechas
                    ? EstadoCumplimiento.alDia.color
                    : const Color(0xFFC5CAD6),
                width: 2,
              ),
            ),
          ),
      ],
    );
  }
}

String tituloTarea(TareaPrograma t) =>
    t.numero == null ? t.nombre : '${t.numero}. ${t.nombre}';

/// Ícono según cómo se cierra la actividad.
class IconoCierre extends StatelessWidget {
  final TareaPrograma tarea;
  final double tamano;
  const IconoCierre({super.key, required this.tarea, this.tamano = 40});

  @override
  Widget build(BuildContext context) {
    final (icono, color) = estiloCierre(tarea);
    return Container(
      width: tamano,
      height: tamano,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(tamano * 0.3),
      ),
      child: Icon(icono, color: color, size: tamano * 0.55),
    );
  }
}

(IconData, Color) estiloCierre(TareaPrograma t) {
  if (t.tipoCierre == TipoCierre.evidencia) {
    return (Icons.add_a_photo_outlined, const Color(0xFF00897B));
  }
  if (t.moduloKey == moduloRegistroActividad) {
    return (Icons.groups_2_outlined, const Color(0xFF7A4FB3));
  }
  return (Icons.fact_check_outlined, AppTheme.primaryBlue);
}

// --------------------------------------------------------------------------- Período

class _PestanaPeriodo extends StatelessWidget {
  final Programa programa;
  final void Function(TareaPrograma, int) onAbrir;
  const _PestanaPeriodo({required this.programa, required this.onAbrir});

  @override
  Widget build(BuildContext context) {
    final p = programa;
    final mesActual = p.mesActual;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Planificado vs realizado',
                style: TextStyle(fontWeight: FontWeight.w700, color: tinta),
              ),
              const SizedBox(height: 10),
              BarrasMensuales(
                plan: p.planPorMes,
                real: p.realPorMes,
                mesActual: mesActual,
                claveInicio: p.claveInicio,
              ),
              const SizedBox(height: 8),
              const LeyendaBarras(),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          '${p.periodo} · actividades por mes',
          style: TextStyle(fontWeight: FontWeight.w700, color: tinta),
        ),
        const SizedBox(height: 6),
        const LeyendaMeses(),
        const SizedBox(height: 10),
        for (final t in p.tareas)
          if (t.esGrupo) ...[
            _CabeceraGrupo(
              grupo: t,
              programa: p,
              onTap: () => onAbrir(t, mesActual.clamp(0, p.nMeses - 1)),
            ),
            // Subtareas colgando de una línea guía, con sangría.
            Container(
              margin: const EdgeInsets.only(left: 14, bottom: 4),
              padding: const EdgeInsets.only(left: 10),
              decoration: BoxDecoration(
                border: Border(
                  left: BorderSide(
                    color: _acentoGrupo.withValues(alpha: 0.25),
                    width: 2,
                  ),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final s in p.subtareasDe(t.id))
                    _tarjeta(p, s, mesActual),
                ],
              ),
            ),
            const SizedBox(height: 6),
          ] else if (p.grupoDe(t) == null)
            _tarjeta(p, t, mesActual),
      ],
    );
  }

  Widget _tarjeta(Programa p, TareaPrograma t, int mesActual) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Pulsable(
      fondo: Colors.white,
      borderRadius: BorderRadius.circular(14),
      color: _acentoGrupo,
      onTap: () => onAbrir(t, _mesParaFicha(t, mesActual)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconoCierre(tarea: t, tamano: 26),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    tituloTarea(t),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: tinta,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${cifra(t.realHasta(t.nMeses - 1))}/${t.totalPlan}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                    color: tintaSuave,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TiraMeses(
              plan: t.plan,
              real: t.real,
              mesActual: mesActual,
              claveInicio: p.claveInicio,
              alto: 14,
              onTap: (m) => onAbrir(t, m),
            ),
          ],
        ),
      ),
    ),
  );

  /// Abre la ficha en el primer mes atrasado, o en el actual / el próximo.
  static int _mesParaFicha(TareaPrograma t, int mesActual) {
    for (var m = 0; m < mesActual; m++) {
      if (t.atrasadaEn(m, mesActual)) return m;
    }
    final desde = mesActual.clamp(0, t.nMeses - 1);
    for (var m = desde; m < t.nMeses; m++) {
      if (t.plan[m] > 0) return m;
    }
    return desde;
  }
}

/// Color de los grupos en la vista del período (ahí no hay un estado del mes).
const _acentoGrupo = Color(0xFF2E6DB4);

/// Encabezado de un grupo en la vista del período, con el avance de sus subtareas.
class _CabeceraGrupo extends StatelessWidget {
  final TareaPrograma grupo;
  final Programa programa;
  final VoidCallback onTap;
  const _CabeceraGrupo({
    required this.grupo,
    required this.programa,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final (plan, real) = programa.avanceGrupo(grupo.id);
    final n = programa.subtareasDe(grupo.id).length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Pulsable(
        fondo: _acentoGrupo.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        color: _acentoGrupo,
        escala: 0.985,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
          child: Row(
            children: [
              const IconoGrupo(tamano: 30, color: _acentoGrupo),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  tituloTarea(grupo),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    color: tinta,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                n == 0
                    ? 'Sin subtareas'
                    : '${cifra(real.fold<num>(0, (a, b) => a + b))}/${plan.fold(0, (a, b) => a + b)}',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12.5,
                  color: _acentoGrupo,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// --------------------------------------------------------------------------- Info

class _PestanaInfo extends StatelessWidget {
  final Programa programa;
  final bool esAdmin;
  final VoidCallback onHistorial;
  final VoidCallback onEditar;
  final VoidCallback onExcel;
  final VoidCallback onAgregar;
  final VoidCallback onEliminar;
  const _PestanaInfo({
    required this.programa,
    required this.esAdmin,
    required this.onHistorial,
    required this.onEditar,
    required this.onExcel,
    required this.onAgregar,
    required this.onEliminar,
  });

  @override
  Widget build(BuildContext context) {
    final p = programa;
    final imp = p.ultimaImportacion;
    final actividades = p.actividades;
    final nGrupos = p.grupos.length;
    final porModulo = actividades
        .where((t) => t.tipoCierre == TipoCierre.modulo)
        .length;
    final vecesAnio = p.totalPlan;
    final realAnio = p.realHasta(p.nMeses - 1);
    final cumplimientoAnio = vecesAnio == 0 ? null : realAnio / vecesAnio;
    final porTipo = <TipoActividad, int>{};
    for (final t in actividades) {
      porTipo[t.tipo] = (porTipo[t.tipo] ?? 0) + 1;
    }
    final importados = p.tareas.fold(
      0,
      (s, t) =>
          s +
          t.cumplimientos
              .where((c) => c.tipo == TipoCumplimiento.importado)
              .length,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
      children: [
        // Cifras clave
        Row(
          children: [
            Expanded(
              child: _Cifra(
                valor: '${actividades.length}',
                texto: 'Actividades',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Cifra(valor: '$vecesAnio', texto: 'Veces en total'),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Cifra(
                valor: cumplimientoAnio == null
                    ? '—'
                    : '${(cumplimientoAnio * 100).round()}%',
                texto: 'Avance total',
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _Seccion(
          titulo: 'Cliente',
          icono: Icons.business_outlined,
          accion: esAdmin
              ? IconButton(
                  onPressed: onEditar,
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  tooltip: 'Editar',
                )
              : null,
          filas: [
            ('Nombre', p.clienteNombre),
            (
              'Empresa del sistema',
              p.clienteEmpresaId == null
                  ? 'No vinculada'
                  : (p.clienteEmpresaNombre ?? 'Vinculada'),
            ),
          ],
        ),
        _Seccion(
          titulo: 'Documento',
          icono: Icons.description_outlined,
          filas: [
            ('Programa', p.nombre),
            (
              'Período',
              '${fechaCorta(p.fechaInicio)} a ${fechaCorta(p.fechaFin)}',
            ),
            ('Meses', '${p.nMeses}'),
            ('Código', _o(p.codigo)),
            ('Versión', _o(p.version)),
            (
              'Fecha del documento',
              p.fechaDocumento == null ? '—' : fechaCorta(p.fechaDocumento!),
            ),
            ('Elaborado por', _o(p.elaboradoPor)),
          ],
        ),
        _Seccion(
          titulo: 'Actividades',
          icono: Icons.checklist_rounded,
          filas: [
            ('Total', '${actividades.length}'),
            if (nGrupos > 0) ('…agrupadas en', '$nGrupos grupos'),
            for (final tipo in TipoActividad.values)
              if ((porTipo[tipo] ?? 0) > 0)
                ('· ${tipo.etiqueta}', '${porTipo[tipo]}'),
            ('Se cierran con un módulo', '$porModulo'),
            ('Se cierran con evidencia', '${actividades.length - porModulo}'),
            ('Cumplimientos registrados', '${p.totalCumplimientos}'),
            if (importados > 0)
              ('…de ellos importados del Excel', '$importados'),
            ('Atrasadas hoy', '${p.atrasadas}'),
          ],
        ),
        _Seccion(
          titulo: 'Carga desde Excel',
          icono: Icons.upload_file_outlined,
          filas: imp == null
              ? [('Origen', p.origen == 'EXCEL' ? 'Excel' : 'Creado a mano')]
              : [
                  ('Archivo', imp.archivoNombre),
                  ('Hoja', _o(imp.hoja ?? '')),
                  ('Cargado por', imp.usuarioNombre ?? '—'),
                  ('Fecha', fechaHora(imp.fecha)),
                  ('Filas cargadas', '${imp.filasOk}'),
                  if (imp.filasOmitidas > 0)
                    ('Filas omitidas (sin nombre)', '${imp.filasOmitidas}'),
                  ('Incluyó lo realizado', imp.conRealizado ? 'Sí' : 'No'),
                  if (p.cargasExcel > 1) ('Veces cargado', '${p.cargasExcel}'),
                ],
        ),
        _Seccion(
          titulo: 'Registro',
          icono: Icons.history_rounded,
          filas: [
            ('Creado por', p.creadoPorNombre ?? '—'),
            ('Creado el', fechaHora(p.createdAt)),
            ('Última modificación', fechaHora(p.updatedAt)),
            if (p.modificadoPorNombre != null)
              ('Modificado por', p.modificadoPorNombre!),
            (
              'Quién lo ve',
              p.visibilidad == 'RESTRINGIDA'
                  ? 'Solo empresas o personas elegidas'
                  : 'Todas las empresas con el módulo',
            ),
          ],
        ),
        Container(
          margin: const EdgeInsets.only(bottom: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
          ),
          child: ListTile(
            leading: const Icon(Icons.manage_history_rounded),
            title: const Text('Historial de cambios'),
            subtitle: const Text('Qué se modificó, quién y cuándo'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: onHistorial,
          ),
        ),
        if (esAdmin) ...[
          const SizedBox(height: 6),
          const Padding(
            padding: EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              'Administrar',
              style: TextStyle(fontWeight: FontWeight.w700, color: tintaSuave),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.edit_calendar_outlined),
                  title: const Text('Modificar programa'),
                  subtitle: const Text(
                    'Cliente, período y datos del documento',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: onEditar,
                ),
                ListTile(
                  leading: const Icon(Icons.upload_file_outlined),
                  title: Text(
                    p.tareas.isEmpty
                        ? 'Cargar Excel'
                        : 'Cargar nueva versión del Excel',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: onExcel,
                ),
                ListTile(
                  leading: const Icon(Icons.add_task_rounded),
                  title: const Text('Agregar actividad'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: onAgregar,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(
                    Icons.delete_outline_rounded,
                    color: EstadoCumplimiento.atrasado.color,
                  ),
                  title: Text(
                    'Eliminar programa',
                    style: TextStyle(color: EstadoCumplimiento.atrasado.color),
                  ),
                  onTap: onEliminar,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  static String _o(String v) => v.trim().isEmpty ? '—' : v;
}

class _Cifra extends StatelessWidget {
  final String valor;
  final String texto;
  const _Cifra({required this.valor, required this.texto});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      children: [
        Text(
          valor,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: tinta,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          texto,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11.5, color: tintaSuave),
        ),
      ],
    ),
  );
}

class _Seccion extends StatelessWidget {
  final String titulo;
  final IconData icono;
  final List<(String, String)> filas;
  final Widget? accion;
  const _Seccion({
    required this.titulo,
    required this.icono,
    required this.filas,
    this.accion,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icono, size: 18, color: AppTheme.primaryBlue),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  titulo,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: tinta,
                  ),
                ),
              ),
              ?accion,
              if (accion == null) const SizedBox(height: 40),
            ],
          ),
          for (final (k, v) in filas)
            Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 6, right: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 5,
                    child: Text(
                      k,
                      style: const TextStyle(fontSize: 13, color: tintaSuave),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 6,
                    child: Text(
                      v,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: tinta,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Programa sin actividades.
class _SinActividades extends StatelessWidget {
  final bool esAdmin;
  final VoidCallback onExcel;
  final VoidCallback onAgregar;
  const _SinActividades({
    required this.esAdmin,
    required this.onExcel,
    required this.onAgregar,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
      children: [
        const Icon(Icons.playlist_add_rounded, size: 56, color: tintaTenue),
        const SizedBox(height: 12),
        const Text(
          'Este programa no tiene actividades',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: tinta,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          esAdmin
              ? 'Cárgalas desde el Excel del programa o agrégalas a mano.'
              : 'Un administrador debe cargar sus actividades.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: tintaSuave),
        ),
        if (esAdmin) ...[
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: onExcel,
            icon: const Icon(Icons.upload_file_outlined),
            label: const Text('Cargar Excel'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: onAgregar,
            icon: const Icon(Icons.add),
            label: const Text('Agregar actividad a mano'),
          ),
        ],
      ],
    );
  }
}

// --------------------------------------------------------------------------- Editar / eliminar

class _DatosPrograma {
  final String cliente, nombre, codigo, version, elaboradoPor;
  final DateTime inicio, fin;
  const _DatosPrograma(
    this.cliente,
    this.nombre,
    this.codigo,
    this.version,
    this.elaboradoPor,
    this.inicio,
    this.fin,
  );
}

/// "Modificar programa": cliente, período y datos del documento.
class _EditarProgramaSheet extends StatefulWidget {
  final Programa programa;
  const _EditarProgramaSheet({required this.programa});

  @override
  State<_EditarProgramaSheet> createState() => _EditarProgramaSheetState();
}

class _EditarProgramaSheetState extends State<_EditarProgramaSheet> {
  late final _cliente = TextEditingController(
    text: widget.programa.clienteNombre,
  );
  late final _nombre = TextEditingController(text: widget.programa.nombre);
  late final _codigo = TextEditingController(text: widget.programa.codigo);
  late final _version = TextEditingController(text: widget.programa.version);
  late final _elaborado = TextEditingController(
    text: widget.programa.elaboradoPor,
  );
  late DateTime _inicio = widget.programa.fechaInicio;
  late DateTime _fin = widget.programa.fechaFin;

  @override
  void dispose() {
    for (final c in [_cliente, _nombre, _codigo, _version, _elaborado]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (metasFuera, registrosFuera) = widget.programa.fueraDe(_inicio, _fin);
    final valido =
        _cliente.text.trim().isNotEmpty &&
        validarPeriodo(_inicio, _fin) == null;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          16 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Modificar programa',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: tinta,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _cliente,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Cliente',
                  prefixIcon: Icon(Icons.business_outlined),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 16),
              const Text(
                'Período',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: tintaSuave,
                ),
              ),
              const SizedBox(height: 8),
              SelectorPeriodo(
                inicio: _inicio,
                fin: _fin,
                onCambio: (a, b) => setState(() {
                  _inicio = a;
                  _fin = b;
                }),
              ),
              if (metasFuera > 0 || registrosFuera > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Con este período quedan fuera $metasFuera metas y '
                    '$registrosFuera registros: no se borran, pero dejan de '
                    'contar mientras estén fuera.',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFFB7791F),
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              TextField(
                controller: _nombre,
                decoration: const InputDecoration(
                  labelText: 'Nombre del programa',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _codigo,
                      decoration: const InputDecoration(labelText: 'Código'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _version,
                      decoration: const InputDecoration(labelText: 'Versión'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _elaborado,
                decoration: const InputDecoration(labelText: 'Elaborado por'),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: !valido
                    ? null
                    : () => Navigator.pop(
                        context,
                        _DatosPrograma(
                          _cliente.text,
                          _nombre.text,
                          _codigo.text,
                          _version.text,
                          _elaborado.text,
                          _inicio,
                          _fin,
                        ),
                      ),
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

/// Doble confirmación: se escribe el nombre del cliente para habilitar.
class _ConfirmarEliminar extends StatefulWidget {
  final Programa programa;
  const _ConfirmarEliminar({required this.programa});

  @override
  State<_ConfirmarEliminar> createState() => _ConfirmarEliminarState();
}

class _ConfirmarEliminarState extends State<_ConfirmarEliminar> {
  final _texto = TextEditingController();

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  bool get _coincide =>
      _texto.text.trim().toLowerCase() ==
      widget.programa.clienteNombre.trim().toLowerCase();

  @override
  Widget build(BuildContext context) {
    final p = widget.programa;
    final rojo = EstadoCumplimiento.atrasado.color;
    return AlertDialog(
      icon: Icon(Icons.delete_forever_rounded, color: rojo, size: 36),
      title: const Text('¿Eliminar este programa?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${p.clienteNombre} · ${p.periodo}\n'
              '${p.actividades.length} actividades y ${p.totalCumplimientos} cumplimientos registrados.',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            const Text(
              'Dejará de verse en la app para todos. Los datos no se borran de la base: '
              'quedan guardados y se pueden recuperar si fue un error.',
              style: TextStyle(color: tintaSuave),
            ),
            const SizedBox(height: 14),
            Text(
              'Para confirmar, escribe el nombre del cliente:',
              style: TextStyle(
                fontSize: 13,
                color: tinta.withValues(alpha: 0.8),
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _texto,
              autofocus: true,
              decoration: InputDecoration(
                hintText: p.clienteNombre,
                isDense: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: rojo),
          onPressed: _coincide ? () => Navigator.pop(context, true) : null,
          child: const Text('Eliminar'),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- Historial

class _HistorialSheet extends StatefulWidget {
  final ProgramasRepository repo;
  final String programaId;
  const _HistorialSheet({required this.repo, required this.programaId});

  @override
  State<_HistorialSheet> createState() => _HistorialSheetState();
}

class _HistorialSheetState extends State<_HistorialSheet> {
  late Future<List<CambioPrograma>> _futuro = widget.repo.historial(
    widget.programaId,
  );

  @override
  Widget build(BuildContext context) {
    final alto = MediaQuery.of(context).size.height;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: alto * 0.85),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              'Historial de cambios',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: tinta,
              ),
            ),
          ),
          Flexible(
            child: FutureBuilder<List<CambioPrograma>>(
              future: _futuro,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snap.hasError) {
                  return Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(mensajeError(snap.error!)),
                        const SizedBox(height: 8),
                        OutlinedButton(
                          onPressed: () => setState(() {
                            _futuro = widget.repo.historial(widget.programaId);
                          }),
                          child: const Text('Reintentar'),
                        ),
                      ],
                    ),
                  );
                }
                final lista = snap.data ?? const [];
                if (lista.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.all(20),
                    child: Text(
                      'Todavía no hay cambios registrados.',
                      style: TextStyle(color: tintaSuave),
                    ),
                  );
                }
                return ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                  itemCount: lista.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final c = lista[i];
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(c.descripcion),
                          const SizedBox(height: 2),
                          Text(
                            '${c.usuarioNombre ?? 'Usuario'} · ${fechaHora(c.fecha)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: tintaTenue,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
