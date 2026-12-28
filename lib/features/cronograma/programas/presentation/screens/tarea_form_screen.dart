// Crear o modificar una actividad del programa. Tres preguntas: qué se hace
// (el tipo se propone según el nombre), cada cuánto y cómo se registra (se
// propone según el tipo). Lo demás va en "Más opciones". Con [borrador] la
// actividad no se guarda: se devuelve a quien está creando el programa. Un grupo solo tiene
// nombre y datos generales: sus subtareas son las que se realizan.

import 'package:flutter/material.dart';

import '../../../../../core/modules/module_registry.dart';
import '../../../../../shared/widgets/gradient_app_bar.dart';
import '../../domain/programa.dart';
import '../controllers/programas_controllers.dart';
import '../widgets/widgets_programa.dart';

class TareaFormScreen extends StatefulWidget {
  /// Null solo si se arma un programa que todavía no existe ([borrador]).
  final ProgramaDetalleController? ctrl;
  final Programa? borrador;

  /// Módulos de la empresa, solo con [borrador] (null = no se sabe).
  final Set<String>? habilitados;
  final TareaPrograma? tarea;

  /// Para una actividad nueva: el grupo al que pertenece (subtarea).
  final TareaPrograma? grupo;

  /// Crear un grupo nuevo (en vez de una actividad).
  final bool nuevoGrupo;
  const TareaFormScreen({
    super.key,
    this.ctrl,
    this.borrador,
    this.habilitados,
    this.tarea,
    this.grupo,
    this.nuevoGrupo = false,
  }) : assert(ctrl != null || borrador != null);

  @override
  State<TareaFormScreen> createState() => _TareaFormScreenState();
}

int _siguienteOrden(Programa? p) =>
    (p?.tareas ?? const <TareaPrograma>[]).fold<int>(
      -1,
      (m, t) => t.orden > m ? t.orden : m,
    ) +
    1;

class _TareaFormScreenState extends State<TareaFormScreen> {
  late final Programa _p = widget.borrador ?? widget.ctrl!.programa!;

  bool _puedeAbrir(String? k) => widget.ctrl != null
      ? widget.ctrl!.puedeAbrir(k)
      : k != null && (widget.habilitados?.contains(k) ?? true);

  late final TareaPrograma _t =
      widget.tarea?.copia() ??
      TareaPrograma(
        nombre: '',
        orden: _siguienteOrden(_p),
        claveInicio: _p.claveInicio,
        nMeses: _p.nMeses,
        esGrupo: widget.nuevoGrupo,
        padreId: widget.grupo?.id,
        responsable: widget.grupo?.responsable ?? '',
        expuestos: widget.grupo?.expuestos ?? '',
      );
  late final _nombre = TextEditingController(text: _t.nombre);
  late final _numero = TextEditingController(text: _t.numero?.toString() ?? '');
  late final _responsable = TextEditingController(text: _t.responsable);
  late final _expuestos = TextEditingController(text: _t.expuestos);
  late final _evidencia = TextEditingController(text: _t.evidencia);
  late final _detalle = TextEditingController(text: _t.detalle);
  bool _guardando = false;
  bool _verTipos = false;

  @override
  void initState() {
    super.initState();
    // Lo más común en un programa; sin esto la actividad no tocaría nunca.
    if (_nueva && !_esGrupo) {
      _t.frecuencia = Frecuencia.mensual;
      _t.plan.setAll(0, Frecuencia.mensual.generarPlan(_t.nMeses));
    }
  }

  /// Mientras el usuario no elija a mano, el tipo sigue al nombre y el
  /// destino sigue al tipo.
  late bool _tipoManual = !_nueva;
  late bool _destinoManual = !_nueva;

  bool get _nueva => widget.tarea == null;
  bool get _esGrupo => _t.esGrupo;

  String get _que => _esGrupo
      ? 'grupo'
      : _t.padreId != null
      ? 'subtarea'
      : 'actividad';

  /// Destinos que se ofrecen: los habilitados para la empresa del usuario,
  /// más el que ya tenga la actividad (aunque no esté habilitado).
  List<String> get _destinos => [
    for (final k in destinosPrograma.keys)
      if (ModuleRegistry.byKey(k) != null &&
          (_puedeAbrir(k) || k == _t.moduloKey))
        k,
  ];

  @override
  void dispose() {
    for (final c in [
      _nombre,
      _numero,
      _responsable,
      _expuestos,
      _evidencia,
      _detalle,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _valida =>
      _nombre.text.trim().isNotEmpty &&
      (_esGrupo || (!_nueva && widget.borrador == null) || _t.totalPlan > 0) &&
      (_esGrupo ||
          _t.tipoCierre == TipoCierre.evidencia ||
          _t.moduloKey != null);

  void _alEscribirNombre(String v) {
    setState(() {
      if (!_tipoManual) _ponerTipo(detectarTipo(v), manual: false);
    });
  }

  void _ponerTipo(TipoActividad tipo, {required bool manual}) {
    _t.tipo = tipo;
    if (manual) _tipoManual = true;
    if (!_destinoManual) {
      final d = destinoPorTipo(tipo, _nombre.text);
      _ponerDestino(d != null && _puedeAbrir(d) ? d : null, manual: false);
    }
  }

  void _ponerDestino(String? modulo, {required bool manual}) {
    _t.tipoCierre = modulo == null ? TipoCierre.evidencia : TipoCierre.modulo;
    _t.moduloKey = modulo;
    if (manual) _destinoManual = true;
  }

  Future<void> _guardar() async {
    if (!_valida) return;
    _t
      ..nombre = _nombre.text.trim()
      ..numero = int.tryParse(_numero.text.trim())
      ..responsable = _responsable.text
      ..expuestos = _expuestos.text
      ..evidencia = _evidencia.text
      ..detalle = _detalle.text;
    // Grupo que ya no existe (eliminado): la actividad queda suelta.
    if (_t.padreId != null && !_p.grupos.any((g) => g.id == _t.padreId)) {
      _t.padreId = null;
    }
    final ctrl = widget.ctrl;
    if (ctrl == null) {
      Navigator.pop(context, _t);
      return;
    }
    setState(() => _guardando = true);
    final error = await ctrl.ejecutar(() => ctrl.repo.guardarTarea(_p, _t));
    if (!mounted) return;
    setState(() => _guardando = false);
    if (error != null) {
      mostrarMensaje(context, error, error: true);
      return;
    }
    Navigator.pop(context, true);
  }

  Future<void> _eliminar() async {
    final t = widget.tarea;
    final ctrl = widget.ctrl;
    if (t?.id == null || ctrl == null) return;
    final subtareas = t!.esGrupo ? _p.subtareasDe(t.id) : const [];
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('¿Eliminar ${_esGrupo ? 'este' : 'esta'} $_que?'),
        content: Text(
          '"${t.nombre}" deja de verse en el programa'
          '${subtareas.isEmpty ? '' : ' junto con sus ${subtareas.length} subtareas'}'
          '${t.cumplimientos.isEmpty ? '' : ' junto con sus ${t.cumplimientos.length} registros'}. '
          'No se borra de la base de datos.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: EstadoCumplimiento.atrasado.color,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _guardando = true);
    final error = await ctrl.ejecutar(
      () =>
          ctrl.repo.eliminarTarea(t.id!, programaId: _p.id, esGrupo: t.esGrupo),
    );
    if (!mounted) return;
    setState(() => _guardando = false);
    if (error != null) {
      mostrarMensaje(context, error, error: true);
      return;
    }
    mostrarMensaje(context, switch (_que) {
      'grupo' => 'Grupo eliminado.',
      'subtarea' => 'Subtarea eliminada.',
      _ => 'Actividad eliminada.',
    });
    Navigator.pop(context, false);
  }

  /// Índice del mes de la fecha programada dentro del período (0 si no hay).
  int get _mesDesde {
    final f = _t.fechaProgramada;
    if (f == null) return 0;
    final i = claveDe(f) - _t.claveInicio;
    return i >= 0 && i < _t.nMeses ? i : 0;
  }

  /// Elige la frecuencia y llena los meses con ella (null = a mano).
  void _ponerFrecuencia(Frecuencia? f) => setState(() {
    _t.frecuencia = f;
    if (f == null) return;
    final plan = f.generarPlan(_t.nMeses, desde: _mesDesde);
    for (var i = 0; i < _t.nMeses; i++) {
      _t.plan[i] = plan[i];
    }
  });

  Future<void> _elegirFecha() async {
    final d = await showDatePicker(
      context: context,
      initialDate:
          _t.fechaProgramada ??
          (DateTime.now().isBefore(_p.fechaInicio)
              ? _p.fechaInicio
              : DateTime.now()),
      firstDate: _p.fechaInicio,
      lastDate: _p.fechaFin,
      helpText: 'Fecha programada',
    );
    if (d == null) return;
    setState(() {
      _t.fechaProgramada = d;
      final f = _t.frecuencia;
      if (f != null) {
        // Con frecuencia, la fecha marca desde qué mes se repite.
        final plan = f.generarPlan(_t.nMeses, desde: _mesDesde);
        for (var i = 0; i < _t.nMeses; i++) {
          _t.plan[i] = plan[i];
        }
        return;
      }
      // Sin metas todavía: la fecha define el mes (1 vez).
      final i = claveDe(d) - _t.claveInicio;
      if (_t.totalPlan == 0 && i >= 0 && i < _t.nMeses) _t.plan[i] = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final destinos = _destinos;
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F8),
      appBar: GradientAppBar(
        title: Text(
          _nueva
              ? (_esGrupo
                    ? 'Nuevo grupo'
                    : _t.padreId != null
                    ? 'Nueva subtarea'
                    : 'Nueva actividad')
              : 'Modificar $_que',
        ),
        actions: [
          if (!_nueva && widget.ctrl != null)
            IconButton(
              tooltip: 'Eliminar $_que',
              onPressed: _guardando ? null : _eliminar,
              icon: const Icon(Icons.delete_outline_rounded),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: _guardando || !_valida ? null : _guardar,
            icon: _guardando
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check_rounded),
            label: Text(_nueva ? 'Agregar $_que' : 'Guardar cambios'),
          ),
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            if (widget.grupo != null || _p.grupoDe(_t) != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  'Parte de: ${(widget.grupo ?? _p.grupoDe(_t))!.nombre}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: tintaSuave,
                  ),
                ),
              ),
            _Bloque(
              titulo: _esGrupo ? 'Grupo' : '1. ¿Qué se hace?',
              children: [
                TextField(
                  controller: _nombre,
                  textCapitalization: TextCapitalization.sentences,
                  maxLines: null,
                  decoration: InputDecoration(
                    labelText: 'Nombre *',
                    hintText: _esGrupo
                        ? 'Ej. Riesgo eléctrico en planta'
                        : 'Ej. Charla uso de EPP',
                  ),
                  onChanged: _alEscribirNombre,
                ),
                if (!_esGrupo) ..._tipo(),
                if (_esGrupo)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'Un grupo junta varias acciones (subtareas). Cada subtarea '
                      'tiene su tipo, su registro y sus meses; el grupo no se '
                      'realiza por sí solo.',
                      style: TextStyle(fontSize: 12, color: tintaSuave),
                    ),
                  ),
              ],
            ),
            if (!_esGrupo) ...[
              _Bloque(
                titulo: '2. ¿Cada cuánto se hace?',
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final f in Frecuencia.values)
                        ChoiceChip(
                          label: Text(f.etiqueta),
                          selected: _t.frecuencia == f,
                          onSelected: (_) => _ponerFrecuencia(f),
                        ),
                      ChoiceChip(
                        label: const Text('Elegir meses'),
                        selected: _t.frecuencia == null,
                        onSelected: (_) => _ponerFrecuencia(null),
                      ),
                    ],
                  ),
                  if (_t.frecuencia == Frecuencia.diaria) ...[
                    const SizedBox(height: 12),
                    const Text(
                      '¿Qué días corresponde?',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: tinta,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final d in DiasSemana.values)
                          ChoiceChip(
                            label: Text(d.etiqueta),
                            selected: _t.dias == d,
                            onSelected: (_) =>
                                setState(() => _t.diasSemana = d),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 10),
                  Text(
                    _t.frecuencia?.explicacion ??
                        'Marca cuántas veces toca en cada mes.',
                    style: const TextStyle(fontSize: 12.5, color: tintaSuave),
                  ),
                  if (_dependeDelInicio && _t.fechaProgramada == null)
                    const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Text(
                        'Parte en el primer mes del período. Para que parta '
                        'otro mes, pon la fecha en "Más opciones".',
                        style: TextStyle(fontSize: 12, color: tintaSuave),
                      ),
                    ),
                  if (_t.frecuencia == null) ...[
                    const SizedBox(height: 12),
                    GridView.count(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisCount: 3,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: 1.35,
                      children: [
                        for (var i = 0; i < _t.nMeses; i++)
                          _MesStepper(
                            etiqueta: mesCorto(_t.clave(i)),
                            valor: _t.plan[i],
                            // Cambiar un mes a mano deja la frecuencia en
                            // "Elegir meses".
                            onCambio: (v) => setState(() {
                              _t.plan[i] = v;
                              _t.frecuencia = null;
                            }),
                          ),
                      ],
                    ),
                  ] else if (_dependeDelInicio)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        cuandoToca(_t.plan, _t.claveInicio, _t.frecuencia),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: tinta,
                        ),
                      ),
                    ),
                ],
              ),
              _Bloque(
                titulo: '3. ¿Cómo se registra cuando se hace?',
                children: [
                  for (final k in destinos) ...[
                    _OpcionCierre(
                      seleccionada:
                          _t.tipoCierre == TipoCierre.modulo &&
                          _t.moduloKey == k,
                      icono: ModuleRegistry.byKey(k)!.icon,
                      color: ModuleRegistry.byKey(k)!.color,
                      titulo: destinosPrograma[k]!,
                      texto: _textoDestino(k),
                      onTap: () =>
                          setState(() => _ponerDestino(k, manual: true)),
                    ),
                    const SizedBox(height: 8),
                  ],
                  _OpcionCierre(
                    seleccionada: _t.tipoCierre == TipoCierre.evidencia,
                    icono: Icons.add_a_photo_outlined,
                    color: const Color(0xFF00897B),
                    titulo: fotoOArchivo,
                    texto: paraQueSirve(null),
                    onTap: () =>
                        setState(() => _ponerDestino(null, manual: true)),
                  ),
                ],
              ),
            ],
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              clipBehavior: Clip.antiAlias,
              child: ExpansionTile(
                title: const Text(
                  'Más opciones',
                  style: TextStyle(fontWeight: FontWeight.w800, color: tinta),
                ),
                subtitle: Text(
                  _esGrupo
                      ? 'N°, responsable, dirigido a, qué adjuntar, detalle'
                      : 'Grupo, N°, fecha, responsable, dirigido a, qué adjuntar, detalle',
                  style: const TextStyle(fontSize: 12, color: tintaSuave),
                ),
                initiallyExpanded: _t.fechaProgramada != null,
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: [
                  if (!_esGrupo && _p.grupos.isNotEmpty) ...[
                    DropdownButtonFormField<String?>(
                      initialValue: _p.grupos.any((g) => g.id == _t.padreId)
                          ? _t.padreId
                          : null,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Grupo',
                        prefixIcon: Icon(Icons.folder_outlined),
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Sin grupo'),
                        ),
                        for (final g in _p.grupos)
                          DropdownMenuItem<String?>(
                            value: g.id,
                            child: Text(
                              g.numero == null
                                  ? g.nombre
                                  : '${g.numero}. ${g.nombre}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) => setState(() => _t.padreId = v),
                    ),
                    const SizedBox(height: 12),
                  ],
                  Row(
                    children: [
                      SizedBox(
                        width: 80,
                        child: TextField(
                          controller: _numero,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'N°'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      if (!_esGrupo)
                        Expanded(
                          child: InkWell(
                            onTap: _elegirFecha,
                            child: InputDecorator(
                              decoration: InputDecoration(
                                labelText: 'Fecha programada',
                                suffixIcon: _t.fechaProgramada == null
                                    ? const Icon(Icons.event_outlined)
                                    : IconButton(
                                        tooltip: 'Quitar fecha',
                                        onPressed: () {
                                          setState(
                                            () => _t.fechaProgramada = null,
                                          );
                                          // Con frecuencia, vuelve a partir
                                          // en el primer mes del período.
                                          if (_t.frecuencia != null) {
                                            _ponerFrecuencia(_t.frecuencia);
                                          }
                                        },
                                        icon: const Icon(Icons.close_rounded),
                                      ),
                              ),
                              child: Text(
                                _t.fechaProgramada == null
                                    ? 'Sin fecha'
                                    : fechaCorta(_t.fechaProgramada!),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _responsable,
                    decoration: const InputDecoration(
                      labelText: 'Responsable',
                      prefixIcon: Icon(Icons.badge_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _expuestos,
                    decoration: const InputDecoration(
                      labelText: 'Dirigido a / expuestos',
                      prefixIcon: Icon(Icons.groups_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _evidencia,
                    decoration: const InputDecoration(
                      labelText: 'Qué se debe adjuntar',
                      hintText: 'Ej. Registro de asistencia, informe',
                      prefixIcon: Icon(Icons.inventory_2_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _detalle,
                    minLines: 1,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Detalle',
                      hintText: 'Duración, modalidad, peligro, riesgo…',
                      prefixIcon: Icon(Icons.notes_rounded),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Mensual o más seguido toca siempre; las demás, según desde cuándo.
  bool get _dependeDelInicio =>
      _t.frecuencia == Frecuencia.unica || (_t.frecuencia?.cadaMeses ?? 0) > 1;

  /// El tipo se propone según el nombre; se cambia solo si hace falta.
  List<Widget> _tipo() => [
    const SizedBox(height: 10),
    Row(
      children: [
        Expanded(
          child: Text.rich(
            TextSpan(
              text: 'Tipo: ',
              children: [
                TextSpan(
                  text: _t.tipo.etiqueta,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: tinta,
                  ),
                ),
              ],
            ),
            style: const TextStyle(fontSize: 14, color: tintaSuave),
          ),
        ),
        TextButton(
          onPressed: () => setState(() => _verTipos = !_verTipos),
          child: Text(_verTipos ? 'Listo' : 'Cambiar'),
        ),
      ],
    ),
    if (_verTipos)
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final tipo in TipoActividad.values)
            ChoiceChip(
              label: Text(tipo.etiqueta),
              selected: _t.tipo == tipo,
              onSelected: (_) => setState(() => _ponerTipo(tipo, manual: true)),
            ),
        ],
      ),
    if (variasAcciones(_nombre.text) != null)
      const Padding(
        padding: EdgeInsets.only(top: 8),
        child: Text(
          'Parece que junta varias acciones. Conviene agregar cada una por '
          'separado, porque se registran distinto.',
          style: TextStyle(fontSize: 12.5, color: Color(0xFF8A5A12)),
        ),
      ),
  ];

  String _textoDestino(String k) {
    final habilitado = _puedeAbrir(k);
    final base = paraQueSirve(k);
    return habilitado
        ? base
        : '$base Tu empresa no lo tiene: se cerrará con foto o archivo.';
  }
}

class _Bloque extends StatelessWidget {
  final String titulo;
  final List<Widget> children;
  const _Bloque({required this.titulo, required this.children});

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                titulo,
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: tinta,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...children,
      ],
    ),
  );
}

class _OpcionCierre extends StatelessWidget {
  final bool seleccionada;
  final IconData icono;
  final Color color;
  final String titulo;
  final String texto;
  final VoidCallback onTap;
  const _OpcionCierre({
    required this.seleccionada,
    required this.icono,
    required this.color,
    required this.titulo,
    required this.texto,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(16),
    onTap: onTap,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: seleccionada ? color.withValues(alpha: 0.07) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: seleccionada ? color : const Color(0xFFE2E5EC),
          width: seleccionada ? 2 : 1,
        ),
      ),
      child: Row(
        children: [
          Icon(icono, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: tinta,
                  ),
                ),
                Text(
                  texto,
                  style: const TextStyle(fontSize: 12, color: tintaSuave),
                ),
              ],
            ),
          ),
          Icon(
            seleccionada
                ? Icons.radio_button_checked_rounded
                : Icons.radio_button_off_rounded,
            color: seleccionada ? color : tintaTenue,
          ),
        ],
      ),
    ),
  );
}

class _MesStepper extends StatelessWidget {
  final String etiqueta;
  final int valor;
  final ValueChanged<int> onCambio;
  const _MesStepper({
    required this.etiqueta,
    required this.valor,
    required this.onCambio,
  });

  @override
  Widget build(BuildContext context) {
    final activo = valor > 0;
    return Container(
      decoration: BoxDecoration(
        color: activo
            ? const Color(0xFF2E6DB4).withValues(alpha: 0.07)
            : const Color(0xFFF6F7FA),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: activo
              ? const Color(0xFF2E6DB4).withValues(alpha: 0.4)
              : const Color(0xFFE6E8EE),
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            etiqueta,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: activo ? tinta : tintaTenue,
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _MiniBoton(
                icono: Icons.remove_rounded,
                onTap: valor > 0 ? () => onCambio(valor - 1) : null,
              ),
              SizedBox(
                width: 24,
                child: Text(
                  '$valor',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: activo ? tinta : tintaTenue,
                  ),
                ),
              ),
              _MiniBoton(
                icono: Icons.add_rounded,
                onTap: valor < 31 ? () => onCambio(valor + 1) : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniBoton extends StatelessWidget {
  final IconData icono;
  final VoidCallback? onTap;
  const _MiniBoton({required this.icono, this.onTap});

  @override
  Widget build(BuildContext context) => InkResponse(
    onTap: onTap,
    radius: 18,
    child: Padding(
      padding: const EdgeInsets.all(4),
      child: Icon(
        icono,
        size: 18,
        color: onTap == null ? const Color(0xFFC5CAD6) : tinta,
      ),
    ),
  );
}
