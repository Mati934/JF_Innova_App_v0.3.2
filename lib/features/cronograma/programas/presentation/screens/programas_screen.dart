// Pantalla principal del módulo Programa de trabajo: programas visibles, con
// su cumplimiento. Plan: docs/planificacion/02_en_progreso/cronograma/

import 'package:flutter/material.dart';

import '../../../../../core/services/user_session.dart';
import '../../../../../core/theme/app_theme.dart';
import '../../../../../shared/widgets/gradient_app_bar.dart';
import '../../data/programas_repository.dart';
import '../../domain/programa.dart';
import '../controllers/programas_controllers.dart';
import '../widgets/widgets_programa.dart';
import 'cargar_excel_screen.dart';
import 'programa_detalle_screen.dart';

enum _Orden { menorCumplimiento, nombre, inicio }

enum _Vista {
  vigentes('Vigentes y por comenzar'),
  terminados('Terminados'),
  todos('Todos');

  final String label;
  const _Vista(this.label);
}

class ProgramasScreen extends StatefulWidget {
  /// Solo para tests; en la app se usa el repositorio real.
  final ProgramasRepository? repo;
  const ProgramasScreen({super.key, this.repo});

  @override
  State<ProgramasScreen> createState() => _ProgramasScreenState();
}

class _ProgramasScreenState extends State<ProgramasScreen> {
  late final ProgramasController _ctrl = ProgramasController(repo: widget.repo);
  final _busqueda = TextEditingController();
  EstadoCumplimiento? _filtro;
  _Vista _vista = _Vista.vigentes;
  _Orden _orden = _Orden.menorCumplimiento;

  bool get _esAdmin => UserSession().esAdmin;

  @override
  void dispose() {
    _ctrl.dispose();
    _busqueda.dispose();
    super.dispose();
  }

  List<Programa> get _todos => _ctrl.programas;

  /// Programas de la vista elegida. Si no hay vigentes, se muestran todos.
  List<Programa> get _deLaVista {
    List<Programa> de(_Vista v) => switch (v) {
      _Vista.vigentes => _todos.where((p) => !p.terminado).toList(),
      _Vista.terminados => _todos.where((p) => p.terminado).toList(),
      _Vista.todos => _todos,
    };
    final l = de(_vista);
    if (l.isEmpty && _vista == _Vista.vigentes) return _todos;
    return l;
  }

  List<Programa> get _visibles {
    final q = _busqueda.text.trim().toLowerCase();
    final lista = _deLaVista.where((p) {
      if (q.isNotEmpty &&
          !p.clienteNombre.toLowerCase().contains(q) &&
          !p.nombre.toLowerCase().contains(q) &&
          !p.codigo.toLowerCase().contains(q)) {
        return false;
      }
      if (_filtro != null && EstadoCumplimiento.de(p.cumplimiento) != _filtro) {
        return false;
      }
      return true;
    }).toList();
    lista.sort(switch (_orden) {
      _Orden.nombre => (a, b) => a.clienteNombre.compareTo(b.clienteNombre),
      _Orden.inicio => (a, b) => b.fechaInicio.compareTo(a.fechaInicio),
      _Orden.menorCumplimiento => (a, b) => (a.cumplimiento ?? 2).compareTo(
        b.cumplimiento ?? 2,
      ),
    });
    return lista;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _ctrl,
      builder: (context, _) => Scaffold(
        backgroundColor: const Color(0xFFF4F6F8),
        appBar: GradientAppBar(
          title: const Text('Programas de trabajo'),
          actions: [
            if (_todos.any((p) => p.terminado))
              PopupMenuButton<_Vista>(
                tooltip: 'Mostrar',
                icon: const Icon(Icons.filter_list_rounded),
                onSelected: (v) => setState(() => _vista = v),
                itemBuilder: (_) => [
                  for (final v in _Vista.values)
                    CheckedPopupMenuItem(
                      value: v,
                      checked: v == _vista,
                      child: Text(v.label),
                    ),
                ],
              ),
            PopupMenuButton<_Orden>(
              tooltip: 'Ordenar',
              icon: const Icon(Icons.sort_rounded),
              initialValue: _orden,
              onSelected: (o) => setState(() => _orden = o),
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: _Orden.menorCumplimiento,
                  child: Text('Menor cumplimiento primero'),
                ),
                PopupMenuItem(value: _Orden.nombre, child: Text('Por cliente')),
                PopupMenuItem(
                  value: _Orden.inicio,
                  child: Text('Más recientes primero'),
                ),
              ],
            ),
          ],
        ),
        floatingActionButton: _esAdmin && !_ctrl.isBlocked && _todos.isNotEmpty
            ? FloatingActionButton.extended(
                onPressed: _nuevoPrograma,
                backgroundColor: AppTheme.primaryBlue,
                foregroundColor: Colors.white,
                icon: const Icon(Icons.add),
                label: const Text('Nuevo programa'),
              )
            : null,
        body: SafeArea(top: false, child: _cuerpo()),
      ),
    );
  }

  Widget _cuerpo() {
    if (_ctrl.isBlocked) return SinConexion(onReintentar: _ctrl.cargar);
    if (_ctrl.cargando) return const Center(child: CircularProgressIndicator());
    if (_ctrl.error != null && _todos.isEmpty) {
      return ErrorCarga(mensaje: _ctrl.error!, onReintentar: _ctrl.cargar);
    }
    final visibles = _visibles;
    final delAnio = _deLaVista;
    return RefreshIndicator(
      onRefresh: _ctrl.cargar,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          if (_todos.isEmpty)
            _Vacio(esAdmin: _esAdmin, onCrear: _nuevoPrograma)
          else ...[
            _ResumenGeneral(programas: delAnio),
            const SizedBox(height: 14),
            _Alertas(programas: delAnio, onAbrir: _abrirPrograma),
            _buscadorYFiltros(delAnio),
            const SizedBox(height: 12),
            if (visibles.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(
                  child: Text(
                    'No hay programas con ese filtro.',
                    style: TextStyle(color: tintaSuave),
                  ),
                ),
              ),
            for (final p in visibles) ...[
              _TarjetaPrograma(programa: p, onTap: () => _abrirPrograma(p)),
              const SizedBox(height: 12),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buscadorYFiltros(List<Programa> delAnio) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                _vista == _Vista.vigentes ? 'Programas' : _vista.label,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: tinta,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: AppTheme.primaryBlue.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${delAnio.length}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppTheme.primaryBlue,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _busqueda,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Buscar cliente o programa',
            prefixIcon: const Icon(Icons.search_rounded),
            isDense: true,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFFE2E5EC)),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _chipFiltro(null, 'Todos', delAnio),
              for (final e in EstadoCumplimiento.values)
                _chipFiltro(e, e.label, delAnio),
            ],
          ),
        ),
      ],
    );
  }

  Widget _chipFiltro(
    EstadoCumplimiento? e,
    String label,
    List<Programa> lista,
  ) {
    final sel = _filtro == e;
    final n = e == null
        ? lista.length
        : lista.where((p) => EstadoCumplimiento.de(p.cumplimiento) == e).length;
    if (e != null && n == 0 && !sel) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        selected: sel,
        onSelected: (_) => setState(() => _filtro = e),
        avatar: e == null
            ? null
            : Icon(e.icon, size: 16, color: sel ? Colors.white : e.color),
        label: Text('$label · $n'),
        showCheckmark: false,
        selectedColor: e?.color ?? AppTheme.primaryBlue,
        labelStyle: TextStyle(
          color: sel ? Colors.white : tinta,
          fontWeight: FontWeight.w600,
        ),
        backgroundColor: Colors.white,
        side: const BorderSide(color: Color(0xFFE2E5EC)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
    );
  }

  Future<void> _abrirPrograma(Programa p) async {
    final cambio = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ProgramaDetalleScreen(
          programaId: p.id,
          inicial: p,
          repo: _ctrl.repo,
        ),
      ),
    );
    if (cambio == true) _ctrl.cargar();
  }

  Future<void> _nuevoPrograma() async {
    final datos = await showModalBottomSheet<_DatosNuevo>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _NuevoProgramaSheet(ctrl: _ctrl, existentes: _todos),
    );
    if (datos == null || !mounted) return;
    try {
      final id = await _ctrl.repo.crearPrograma(
        cliente: datos.cliente,
        clienteEmpresaId: datos.empresaId,
        fechaInicio: datos.inicio,
        fechaFin: datos.fin,
      );
      var p = await _ctrl.repo.obtener(id);
      if (!mounted || p == null) return;
      await _ctrl.cargar();
      if (!mounted) return;
      if (datos.cargarExcel) {
        final cargado = await Navigator.of(context).push<bool>(
          MaterialPageRoute(
            builder: (_) => CargarExcelScreen(programa: p!, repo: _ctrl.repo),
          ),
        );
        if (!mounted) return;
        if (cargado == true) {
          // Programa ya con sus actividades, para el detalle y la lista.
          p = await _ctrl.repo.obtener(id) ?? p;
          await _ctrl.cargar();
          if (!mounted) return;
        }
      }
      await _abrirPrograma(p);
    } catch (e) {
      if (mounted) mostrarMensaje(context, mensajeError(e), error: true);
    }
  }
}

// ---------------------------------------------------------------------------

class _DatosNuevo {
  final String cliente;
  final String? empresaId;
  final DateTime inicio, fin;
  final bool cargarExcel;
  const _DatosNuevo(
    this.cliente,
    this.empresaId,
    this.inicio,
    this.fin,
    this.cargarExcel,
  );
}

/// Paso 1 de todo programa: cliente (vinculado a una empresa del sistema si
/// existe) y período (propuesto: hoy a un año más; si se carga un Excel con
/// su propio período, se ofrece usarlo).
class _NuevoProgramaSheet extends StatefulWidget {
  final ProgramasController ctrl;
  final List<Programa> existentes;
  const _NuevoProgramaSheet({required this.ctrl, required this.existentes});

  @override
  State<_NuevoProgramaSheet> createState() => _NuevoProgramaSheetState();
}

class _NuevoProgramaSheetState extends State<_NuevoProgramaSheet> {
  final _cliente = TextEditingController();
  List<({String id, String nombre})> _empresas = [];
  ({String id, String nombre})? _empresa;
  late DateTime _inicio = periodoPropuesto().$1;
  late DateTime _fin = periodoPropuesto().$2;

  @override
  void initState() {
    super.initState();
    widget.ctrl.repo
        .empresas()
        .then((e) {
          if (mounted) setState(() => _empresas = e);
        })
        .catchError((_) {});
  }

  @override
  void dispose() {
    _cliente.dispose();
    super.dispose();
  }

  String get _texto => _cliente.text.trim();

  /// Ya hay un programa del mismo cliente que se cruza con este período.
  bool get _duplicado => widget.existentes.any(
    (p) =>
        p.clienteNombre.toLowerCase() == _texto.toLowerCase() &&
        !p.fechaFin.isBefore(_inicio) &&
        !p.fechaInicio.isAfter(_fin),
  );

  bool get _valido =>
      _texto.isNotEmpty && validarPeriodo(_inicio, _fin) == null;

  void _alEscribir(String v) {
    final exacta = _empresas.where(
      (e) => e.nombre.toLowerCase() == v.trim().toLowerCase(),
    );
    setState(() => _empresa = exacta.isEmpty ? null : exacta.first);
  }

  @override
  Widget build(BuildContext context) {
    final sugerencias = _texto.length < 2 || _empresa != null
        ? const <({String id, String nombre})>[]
        : _empresas
              .where(
                (e) => e.nombre.toLowerCase().contains(_texto.toLowerCase()),
              )
              .take(4)
              .toList();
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Nuevo programa',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: tinta,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Elige el cliente y el período. Después cargas sus actividades desde el Excel o a mano.',
                style: TextStyle(color: tintaSuave),
              ),
              const SizedBox(height: 18),
              TextField(
                controller: _cliente,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: 'Cliente',
                  hintText: 'Ej. Empresa Benji',
                  prefixIcon: const Icon(Icons.business_outlined),
                  suffixIcon: _empresa != null
                      ? const Tooltip(
                          message: 'Vinculado a una empresa del sistema',
                          child: Icon(
                            Icons.link_rounded,
                            color: Color(0xFF2E7D4F),
                          ),
                        )
                      : null,
                ),
                onChanged: _alEscribir,
              ),
              if (_empresa != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6, left: 4),
                  child: Text(
                    'Se vincula a la empresa "${_empresa!.nombre}" del sistema.',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF2E7D4F),
                    ),
                  ),
                ),
              for (final e in sugerencias)
                ListTile(
                  dense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  leading: const Icon(Icons.link_rounded, size: 18),
                  title: Text(e.nombre),
                  subtitle: const Text(
                    'Empresa del sistema: tocar para vincular',
                  ),
                  onTap: () {
                    _cliente.text = e.nombre;
                    setState(() => _empresa = e);
                  },
                ),
              const SizedBox(height: 18),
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
              if (_duplicado)
                const Padding(
                  padding: EdgeInsets.only(top: 10),
                  child: Text(
                    'Ya hay un programa de este cliente en ese período.',
                    style: TextStyle(fontSize: 12, color: Color(0xFFB7791F)),
                  ),
                ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: !_valido
                      ? null
                      : () => Navigator.pop(
                          context,
                          _DatosNuevo(
                            _texto,
                            _empresa?.id,
                            _inicio,
                            _fin,
                            true,
                          ),
                        ),
                  icon: const Icon(Icons.upload_file_outlined),
                  label: const Text('Crear y cargar Excel'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: !_valido
                      ? null
                      : () => Navigator.pop(
                          context,
                          _DatosNuevo(
                            _texto,
                            _empresa?.id,
                            _inicio,
                            _fin,
                            false,
                          ),
                        ),
                  icon: const Icon(Icons.edit_note_rounded),
                  label: const Text('Crear y agregar actividades a mano'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ResumenGeneral extends StatelessWidget {
  final List<Programa> programas;
  const _ResumenGeneral({required this.programas});

  @override
  Widget build(BuildContext context) {
    if (programas.isEmpty) return const SizedBox.shrink();
    final planHasta = programas.fold(0, (s, p) => s + p.planHasta(p.mesActual));
    final realHasta = programas.fold<num>(
      0,
      (s, p) => s + p.realHasta(p.mesActual),
    );
    final double? cumplimiento = planHasta == 0 ? null : realHasta / planHasta;
    final hoy = claveDe(DateTime.now());
    final desde = programas
        .map((p) => p.claveInicio)
        .reduce((a, b) => a < b ? a : b);
    var hasta = programas
        .map((p) => p.claveFin)
        .reduce((a, b) => a > b ? a : b);
    if (hasta - desde >= maxMesesPrograma) hasta = desde + maxMesesPrograma - 1;
    // El mes que se resume: hoy si está dentro; si no, el más cercano.
    final mes = hoy.clamp(desde, hasta);
    final planMes = programas.fold(0, (s, p) => s + p.planClave(mes));
    final realMes = programas.fold<num>(0, (s, p) => s + p.realClave(mes));
    final atrasadas = programas.fold(0, (s, p) => s + p.atrasadas);
    final alDia = programas
        .where(
          (p) =>
              EstadoCumplimiento.de(p.cumplimiento) == EstadoCumplimiento.alDia,
        )
        .length;
    final planPorMes = [
      for (var c = desde; c <= hasta; c++)
        programas.fold(0, (s, p) => s + p.planClave(c)),
    ];
    final realPorMes = [
      for (var c = desde; c <= hasta; c++)
        programas.fold<num>(0, (s, p) => s + p.realClave(c)),
    ];
    final nombre = mesesLargos[mes % 12].toLowerCase();

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: _tarjeta,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.insights_rounded, size: 16, color: tintaSuave),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Resumen a ${nombreMes(mes).toLowerCase()}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: tinta,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              AnilloCumplimiento(valor: cumplimiento, etiqueta: 'a la fecha'),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  children: [
                    _Dato(
                      icono: Icons.event_available_rounded,
                      valor: '${cifra(realMes)} / $planMes',
                      texto: 'Actividades de $nombre',
                    ),
                    const SizedBox(height: 10),
                    _Dato(
                      icono: Icons.history_toggle_off_rounded,
                      valor: '$atrasadas',
                      texto: 'Atrasadas (se pueden hacer igual)',
                      color: atrasadas > 0
                          ? EstadoCumplimiento.atrasado.color
                          : null,
                    ),
                    const SizedBox(height: 10),
                    _Dato(
                      icono: Icons.verified_rounded,
                      valor: '$alDia de ${programas.length}',
                      texto: 'Clientes al día',
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Text(
            'Planificado vs realizado por mes',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: tintaTenue,
            ),
          ),
          const SizedBox(height: 8),
          BarrasMensuales(
            plan: planPorMes,
            real: realPorMes,
            mesActual: hoy < desde ? -1 : hoy - desde,
            claveInicio: desde,
          ),
          const SizedBox(height: 10),
          const LeyendaBarras(),
        ],
      ),
    );
  }
}

class _Dato extends StatelessWidget {
  final IconData icono;
  final String valor;
  final String texto;
  final Color? color;
  const _Dato({
    required this.icono,
    required this.valor,
    required this.texto,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: (color ?? AppTheme.primaryBlue).withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icono, size: 18, color: color ?? AppTheme.primaryBlue),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                valor,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: tinta,
                ),
              ),
              Text(
                texto,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5, color: tintaSuave),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Alertas extends StatelessWidget {
  final List<Programa> programas;
  final ValueChanged<Programa> onAbrir;
  const _Alertas({required this.programas, required this.onAbrir});

  @override
  Widget build(BuildContext context) {
    final hoy = DateTime.now();
    final finDeMes = DateTime(hoy.year, hoy.month + 1, 0);
    final diasRestantes = finDeMes
        .difference(DateTime(hoy.year, hoy.month, hoy.day))
        .inDays;
    final claveHoy = claveDe(hoy);
    // Actividades (no metas) que aún no completan el mes: una diaria a medio
    // mes cuenta 1, no los días que le faltan.
    final pendientesMes = programas.fold(0, (s, p) {
      final i = claveHoy - p.claveInicio;
      if (i < 0 || i >= p.nMeses) return s;
      return s +
          p.actividades
              .where((t) => t.plan[i] > 0 && t.realEn(i) < t.plan[i])
              .length;
    });
    final conAtrasos = programas.where((p) => p.atrasadas > 0).toList()
      ..sort((a, b) => b.atrasadas.compareTo(a.atrasadas));

    final items = <Widget>[
      if (pendientesMes > 0)
        _Aviso(
          color: const Color(0xFF2E6DB4),
          icono: Icons.timer_outlined,
          titulo: diasRestantes == 0
              ? 'Hoy termina ${mesesLargos[hoy.month - 1].toLowerCase()}'
              : 'Quedan $diasRestantes días de ${mesesLargos[hoy.month - 1].toLowerCase()}',
          texto: '$pendientesMes actividades pendientes este mes',
        ),
      for (final p in conAtrasos.take(3))
        _Aviso(
          color: EstadoCumplimiento.atrasado.color,
          icono: Icons.error_outline_rounded,
          titulo: p.clienteNombre,
          texto: '${p.atrasadas} actividades atrasadas',
          onTap: () => onAbrir(p),
        ),
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: SizedBox(
        height: 82,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(width: 10),
          itemBuilder: (_, i) => items[i],
        ),
      ),
    );
  }
}

class _Aviso extends StatelessWidget {
  final Color color;
  final IconData icono;
  final String titulo;
  final String texto;
  final VoidCallback? onTap;
  const _Aviso({
    required this.color,
    required this.icono,
    required this.titulo,
    required this.texto,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          width: 236,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border(left: BorderSide(color: color, width: 4)),
          ),
          child: Row(
            children: [
              Icon(icono, color: color),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titulo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: tinta,
                      ),
                    ),
                    Text(
                      texto,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: tintaSuave),
                    ),
                  ],
                ),
              ),
              if (onTap != null)
                const Icon(Icons.chevron_right_rounded, color: tintaTenue),
            ],
          ),
        ),
      ),
    );
  }
}

class _TarjetaPrograma extends StatelessWidget {
  final Programa programa;
  final VoidCallback onTap;
  const _TarjetaPrograma({required this.programa, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = programa;
    final mes = p.mesVista;
    final cumplimiento = p.cumplimiento;
    final estado = EstadoCumplimiento.de(cumplimiento);
    final planMes = p.planMes(mes);
    final realMes = p.realMes(mes);
    final proxima = p.proxima;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            boxShadow: const [
              BoxShadow(
                color: Color(0x1410172D),
                blurRadius: 20,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Hero(
                    tag: 'avatar-${p.id}',
                    child: AvatarCliente(programa: p),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.clienteNombre,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: tinta,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          [
                            p.periodo,
                            if (p.codigo.isNotEmpty)
                              '${p.codigo}${p.version.isEmpty ? '' : ' v${p.version}'}',
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: tintaSuave,
                          ),
                        ),
                        const SizedBox(height: 6),
                        EstadoChip(estado: estado, compacto: true),
                      ],
                    ),
                  ),
                  AnilloCumplimiento(
                    valor: cumplimiento,
                    tamano: 62,
                    grosor: 6,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (p.tareas.isEmpty)
                const Text(
                  'Sin actividades: falta cargar el Excel o agregarlas.',
                  style: TextStyle(color: tintaSuave),
                )
              else ...[
                Row(
                  children: [
                    Expanded(
                      child: _MiniDato(
                        titulo: p.mesActual < 0 || p.mesActual >= p.nMeses
                            ? mesCorto(p.clave(mes))
                            : 'Este mes',
                        valor: '${cifra(realMes)} de $planMes',
                        progreso: planMes == 0 ? null : realMes / planMes,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _MiniDato(
                        titulo: 'Actividades',
                        valor: '${p.actividades.length}',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _MiniDato(
                        titulo: 'Atrasadas',
                        valor: '${p.atrasadas}',
                        color: p.atrasadas > 0
                            ? EstadoCumplimiento.atrasado.color
                            : EstadoCumplimiento.alDia.color,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                TiraMeses(
                  plan: p.planPorMes,
                  real: p.realPorMes,
                  mesActual: p.mesActual,
                  claveInicio: p.claveInicio,
                  alto: 16,
                ),
                if (proxima != null) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(
                        Icons.upcoming_outlined,
                        size: 15,
                        color: tintaTenue,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Próxima: ${proxima.$1.nombre} (${nombreMes(p.clave(proxima.$2)).toLowerCase()})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: tintaSuave,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniDato extends StatelessWidget {
  final String titulo;
  final String valor;
  final double? progreso;
  final Color? color;
  const _MiniDato({
    required this.titulo,
    required this.valor,
    this.progreso,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          titulo,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: tintaTenue,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          valor,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: color ?? tinta,
          ),
        ),
        if (progreso != null) ...[
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progreso!.clamp(0, 1).toDouble(),
              minHeight: 5,
              backgroundColor: pista,
              valueColor: const AlwaysStoppedAnimation(Color(0xFF2E6DB4)),
            ),
          ),
        ],
      ],
    );
  }
}

class _Vacio extends StatelessWidget {
  final bool esAdmin;
  final VoidCallback onCrear;
  const _Vacio({required this.esAdmin, required this.onCrear});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 48),
      child: Column(
        children: [
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              color: AppTheme.primaryBlue.withValues(alpha: 0.07),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.event_note_rounded,
              size: 46,
              color: AppTheme.primaryBlue,
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Todavía no hay programas',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: tinta,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            esAdmin
                ? 'Crea el primero: eliges el cliente y el período, y cargas sus actividades desde el Excel o a mano.'
                : 'Cuando un administrador cree un programa, aparecerá aquí con sus actividades del mes.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: tintaSuave, height: 1.4),
          ),
          if (esAdmin) ...[
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onCrear,
              icon: const Icon(Icons.add),
              label: const Text('Crear el primer programa'),
            ),
          ],
          const SizedBox(height: 28),
          const _PasoGuia(
            numero: 1,
            texto: 'Crear el programa: cliente y período.',
          ),
          const _PasoGuia(
            numero: 2,
            texto: 'Cargar el Excel (o agregar actividades a mano).',
          ),
          const _PasoGuia(
            numero: 3,
            texto:
                'Cada mes, realizar las actividades: con su módulo o con evidencia y un comentario.',
          ),
        ],
      ),
    );
  }
}

class _PasoGuia extends StatelessWidget {
  final int numero;
  final String texto;
  const _PasoGuia({required this.numero, required this.texto});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 12,
          backgroundColor: AppTheme.primaryBlue.withValues(alpha: 0.1),
          child: Text(
            '$numero',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppTheme.primaryBlue,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(texto, style: const TextStyle(color: tinta)),
        ),
      ],
    ),
  );
}

const _tarjeta = BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.all(Radius.circular(24)),
  boxShadow: [
    BoxShadow(color: Color(0x1A10172D), blurRadius: 28, offset: Offset(0, 12)),
  ],
);
