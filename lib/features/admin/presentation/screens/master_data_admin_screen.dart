import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/services/user_session.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/rut_utils.dart';
import '../../../../shared/widgets/campo_seleccion.dart';
import '../../../../shared/widgets/formulario_ui.dart';
import '../../domain/maestros_reglas.dart';
import '../controllers/admin_crud_controller.dart';
import 'empresa_modulos_screen.dart';
import 'checklist_nodes_admin_screen.dart';

/// Color de Administración (AppBar, segmentos, campos y botón).
const Color _kColor = AppTheme.primaryBlue;
const Color _kFondo = Color(0xFFF4F6F8);

class MasterDataAdminScreen extends StatefulWidget {
  const MasterDataAdminScreen({super.key});

  @override
  State<MasterDataAdminScreen> createState() => _MasterDataAdminScreenState();
}

class _MasterDataAdminScreenState extends State<MasterDataAdminScreen> {
  late final AdminCrudController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AdminCrudController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isSuperAdmin = UserSession().esSuperAdmin;
    // Admin Maestro: Datos Maestros, Modulos, Checklists, Usuarios (solo super admin)
    return DefaultTabController(
      length: isSuperAdmin ? 4 : 3,
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        backgroundColor: _kFondo,
        appBar: AppBar(
          title: const Text(
            'Administración',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          backgroundColor: _kColor,
          foregroundColor: Colors.white,
          bottom: TabBar(
            indicatorColor: Colors.white,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            isScrollable: true,
            tabs: [
              const Tab(icon: Icon(Icons.dataset), text: 'Datos maestros'),
              const Tab(icon: Icon(Icons.toggle_on), text: 'Módulos'),
              const Tab(
                icon: Icon(Icons.fact_check_outlined),
                text: 'Checklists',
              ),
              if (isSuperAdmin)
                const Tab(icon: Icon(Icons.people), text: 'Usuarios'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            SafeArea(child: _DatosMaestrosTab(controller: _controller)),
            SafeArea(child: const EmpresaModulosScreen(embedded: true)),
            SafeArea(child: const ChecklistNodesAdminScreen(embedded: true)),
            if (isSuperAdmin)
              SafeArea(child: _UsuariosTab(controller: _controller)),
          ],
        ),
      ),
    );
  }
}

// ─── Tab 1: Datos maestros ──────────────────────────────────────────────────

/// Textos e íconos de cada tipo de dato maestro.
class _Tipo {
  final String tabla;
  final String plural;
  final String singular;
  final IconData icono;
  final bool femenino;

  const _Tipo(
    this.tabla,
    this.plural,
    this.singular,
    this.icono, {
    this.femenino = false,
  });

  String get nuevo => femenino ? 'Nueva $singular' : 'Nuevo $singular';
  String get articulo => femenino ? 'la' : 'el';
}

const _tipos = [
  _Tipo('centros', 'Centros', 'centro', Icons.location_city),
  _Tipo('contratistas', 'Contratistas', 'contratista', Icons.engineering),
  _Tipo(
    'embarcaciones',
    'Embarcaciones',
    'embarcación',
    Icons.directions_boat,
    femenino: true,
  ),
];

_Tipo _tipoDe(String tabla) => _tipos.firstWhere((t) => t.tabla == tabla);

class _DatosMaestrosTab extends StatefulWidget {
  final AdminCrudController controller;
  const _DatosMaestrosTab({required this.controller});

  @override
  State<_DatosMaestrosTab> createState() => _DatosMaestrosTabState();
}

class _DatosMaestrosTabState extends State<_DatosMaestrosTab> {
  final _buscarCtrl = TextEditingController();
  String _tabla = 'embarcaciones';
  String _query = '';

  AdminCrudController get ctrl => widget.controller;
  _Tipo get _tipo => _tipoDe(_tabla);

  @override
  void dispose() {
    _buscarCtrl.dispose();
    super.dispose();
  }

  String _subtitulo(Map<String, dynamic> item) {
    switch (_tabla) {
      case 'centros':
        return ctrl.getAreaNombre(item['area_id'] as String? ?? '') ??
            'Sin área';
      case 'contratistas':
        final rut = item['rut'] as String? ?? '';
        final n = ctrl.embarcaciones
            .where((e) => e['contratista_id'] == item['id'])
            .length;
        final barcos = n == 0
            ? 'Sin embarcaciones'
            : '$n embarcaci${n == 1 ? 'ón' : 'ones'}';
        return rut.isEmpty || rut.startsWith('PENDIENTE-')
            ? 'Sin RUT · $barcos'
            : '${RutUtils.format(rut)} · $barcos';
      default:
        final contratista =
            ctrl.getContratistaNombre(
              item['contratista_id'] as String? ?? '',
            ) ??
            'Sin contratista';
        final mat = item['matricula'] as String?;
        return mat != null && mat.isNotEmpty
            ? '$contratista · $mat'
            : contratista;
    }
  }

  static String _sinFormato(String v) => v.replaceAll(RegExp(r'[.\-\s]'), '');

  List<Map<String, dynamic>> _filtrados() {
    final items = ctrl.lista(_tabla);
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return items;
    final qPlano = _sinFormato(q);
    return items.where((item) {
      final nombre = (item['nombre'] as String? ?? '').toLowerCase();
      final sub = _subtitulo(item).toLowerCase();
      final rut = (item['rut'] as String? ?? '').toLowerCase();
      if (nombre.contains(q) || sub.contains(q)) return true;
      // RUT o matrícula escritos con o sin puntos y guion.
      return qPlano.length >= 3 &&
          (_sinFormato(sub).contains(qPlano) || rut.contains(qPlano));
    }).toList();
  }

  void _abrirFormulario(Map<String, dynamic>? item) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _kFondo,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: _FormularioSheet(
          controller: ctrl,
          tabla: _tabla,
          itemEditar: item,
          onEditarOtro: _abrirFormulario,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        if (ctrl.isLoading) {
          return const Center(child: CircularProgressIndicator());
        }
        final filtrados = _filtrados();
        final total = ctrl.lista(_tabla).length;

        return Stack(
          children: [
            RefreshIndicator(
              color: _kColor,
              onRefresh: ctrl.actualizarDesdeServidor,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                    sliver: SliverList.list(
                      children: [
                        _EstadoServidor(controller: ctrl),
                        const SizedBox(height: 12),
                        SegmentosFormulario<String>(
                          valor: _tabla,
                          color: _kColor,
                          opciones: [
                            for (final t in _tipos)
                              (t.tabla, t.plural, t.icono),
                          ],
                          onChanged: (v) => setState(() {
                            _tabla = v;
                            _query = '';
                            _buscarCtrl.clear();
                          }),
                        ),
                        const SizedBox(height: 12),
                        _Buscador(
                          controller: _buscarCtrl,
                          hint: 'Buscar en ${_tipo.plural.toLowerCase()}',
                          onChanged: (v) => setState(() => _query = v),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 10, 4, 6),
                          child: Text(
                            _query.trim().isEmpty
                                ? '$total ${_tipo.plural.toLowerCase()}'
                                : '${filtrados.length} de $total',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (filtrados.isEmpty)
                    SliverToBoxAdapter(
                      child: _ListaVacia(
                        texto: _query.trim().isEmpty
                            ? 'Todavía no hay ${_tipo.plural.toLowerCase()}. '
                                  'Toca aquí para agregar ${_tipo.femenino ? 'la primera' : 'el primero'}.'
                            : 'Nada coincide con "${_query.trim()}". '
                                  'Toca aquí para agregar${_tipo.femenino ? 'la' : 'lo'} como ${_tipo.singular} nuev${_tipo.femenino ? 'a' : 'o'}.',
                        onTap: () => _abrirFormulario(
                          _query.trim().isEmpty
                              ? null
                              : {'nombre': _query.trim(), '_nuevo': true},
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                      sliver: SliverList.builder(
                        itemCount: filtrados.length,
                        itemBuilder: (context, i) {
                          final item = filtrados[i];
                          return _FilaMaestro(
                            icono: _tipo.icono,
                            nombre: item['nombre'] as String? ?? '',
                            subtitulo: _subtitulo(item),
                            pendiente: (item['subido'] as int? ?? 1) == 0,
                            onTap: () => _abrirFormulario(item),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
            Positioned(
              right: 16,
              bottom: 16,
              child: FloatingActionButton.extended(
                heroTag: 'maestros-agregar',
                backgroundColor: _kColor,
                foregroundColor: Colors.white,
                onPressed: () => _abrirFormulario(null),
                icon: const Icon(Icons.add_rounded),
                label: Text(
                  _tipo.nuevo,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Franja de estado: de dónde viene la lista y si quedó algo sin subir.
class _EstadoServidor extends StatelessWidget {
  final AdminCrudController controller;
  const _EstadoServidor({required this.controller});

  String _hace(DateTime t) {
    final min = DateTime.now().difference(t).inMinutes;
    if (min < 1) return 'recién';
    if (min < 60) return 'hace $min min';
    final h = t.hour.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    return 'a las $h:$m';
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final pendientes = c.pendientes;

    final (IconData icono, Color color, String texto) = c.actualizando
        ? (Icons.sync_rounded, _kColor, 'Actualizando desde el servidor…')
        : c.lastSyncError != null
        ? (Icons.error_outline_rounded, Colors.red.shade700, c.lastSyncError!)
        : c.sinConexion
        ? (
            Icons.cloud_off_rounded,
            Colors.orange.shade800,
            pendientes > 0
                ? 'Sin conexión. $pendientes ${pendientes == 1 ? 'registro guardado' : 'registros guardados'} solo en el teléfono.'
                : 'Sin conexión: se muestra lo guardado en el teléfono.',
          )
        : (
            Icons.cloud_done_rounded,
            Colors.green.shade700,
            c.actualizadoEn == null
                ? 'Lista guardada en el teléfono.'
                : 'Al día con el servidor · actualizado ${_hace(c.actualizadoEn!)}',
          );

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          if (c.actualizando)
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: color),
            )
          else
            Icon(icono, size: 20, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              texto,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
          if (!c.actualizando)
            TextButton(
              onPressed: c.actualizarDesdeServidor,
              style: TextButton.styleFrom(
                foregroundColor: color,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(0, 34),
              ),
              child: Text(
                c.lastSyncError != null || c.sinConexion
                    ? 'Reintentar'
                    : 'Actualizar',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
        ],
      ),
    );
  }
}

class _Buscador extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  const _Buscador({
    required this.controller,
    required this.hint,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) => TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(
            fontWeight: FontWeight.w400,
            color: Colors.grey.shade500,
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            color: _kColor.withValues(alpha: 0.85),
          ),
          suffixIcon: value.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Limpiar',
                  icon: Icon(Icons.close_rounded, color: Colors.grey.shade500),
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                ),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: _kColor, width: 1.8),
          ),
        ),
      ),
    );
  }
}

class _FilaMaestro extends StatelessWidget {
  final IconData icono;
  final String nombre;
  final String subtitulo;
  final bool pendiente;
  final VoidCallback onTap;

  const _FilaMaestro({
    required this.icono,
    required this.nombre,
    required this.subtitulo,
    required this.pendiente,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 11, 8, 11),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: _kColor.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(icono, size: 20, color: _kColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        nombre,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitulo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
                if (pendiente)
                  Container(
                    margin: const EdgeInsets.only(left: 6),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.orange.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Sin subir',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Colors.orange.shade900,
                      ),
                    ),
                  ),
                Icon(Icons.chevron_right_rounded, color: Colors.grey.shade400),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ListaVacia extends StatelessWidget {
  final String texto;
  final VoidCallback onTap;
  const _ListaVacia({required this.texto, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Row(
              children: [
                const Icon(Icons.add_circle_outline_rounded, color: _kColor),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    texto,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Formulario (agregar o editar) ──────────────────────────────────────────

class _FormularioSheet extends StatefulWidget {
  final AdminCrudController controller;
  final String tabla;

  /// Registro a editar. Con `_nuevo: true` es uno nuevo con el nombre ya escrito (desde la búsqueda).
  final Map<String, dynamic>? itemEditar;

  /// Abre otro registro (desde "¿Es alguno de estos?") con el contexto de la pestaña.
  final ValueChanged<Map<String, dynamic>>? onEditarOtro;

  const _FormularioSheet({
    required this.controller,
    required this.tabla,
    this.itemEditar,
    this.onEditarOtro,
  });

  @override
  State<_FormularioSheet> createState() => _FormularioSheetState();
}

class _FormularioSheetState extends State<_FormularioSheet> {
  final _nombreCtrl = TextEditingController();
  final _matriculaCtrl = TextEditingController();
  final _rutCtrl = TextEditingController();
  String? _areaId;
  String? _contratistaId;
  bool _saving = false;
  bool _intentoGuardar = false;

  bool get isEditing =>
      widget.itemEditar != null && widget.itemEditar!['_nuevo'] != true;
  String? get _id => isEditing ? widget.itemEditar!['id'] as String : null;
  AdminCrudController get ctrl => widget.controller;
  _Tipo get _tipo => _tipoDe(widget.tabla);

  @override
  void initState() {
    super.initState();
    final item = widget.itemEditar;
    if (item == null) return;
    _nombreCtrl.text = item['nombre'] as String? ?? '';
    if (!isEditing) return;
    _areaId = item['area_id'] as String?;
    _contratistaId = item['contratista_id'] as String?;
    _matriculaCtrl.text = item['matricula'] as String? ?? '';
    final rut = item['rut'] as String? ?? '';
    if (rut.isNotEmpty && !rut.startsWith('PENDIENTE-')) {
      _rutCtrl.text = RutUtils.format(rut);
    }
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _matriculaCtrl.dispose();
    _rutCtrl.dispose();
    super.dispose();
  }

  Map<String, dynamic> get _datos => switch (widget.tabla) {
    'centros' => {'nombre': _nombreCtrl.text.trim(), 'area_id': _areaId},
    'contratistas' => {
      'nombre': _nombreCtrl.text.trim(),
      'rut': _rutCtrl.text.trim().isEmpty
          ? null
          : RutUtils.normalize(_rutCtrl.text),
    },
    _ => {
      'nombre': _nombreCtrl.text.trim(),
      'contratista_id': _contratistaId,
      'matricula': _matriculaCtrl.text.trim(),
    },
  };

  /// Choque exacto con otro registro (mismas reglas que Supabase).
  DuplicadoMaestro? get _duplicado {
    if (_nombreCtrl.text.trim().isEmpty) return null;
    return buscarDuplicado(
      widget.tabla,
      ctrl.lista(widget.tabla),
      _datos,
      excluirId: _id,
    );
  }

  /// Nombres parecidos (ej. "Agua Marina" y "LM Agua Marina") para no crear el mismo con otro nombre.
  List<Map<String, dynamic>> get _parecidos {
    final q = claveNombre(_nombreCtrl.text);
    if (q.length < 3) return const [];
    return ctrl
        .lista(widget.tabla)
        .where((r) {
          if (r['id'] == _id) return false;
          final n = claveNombre(r['nombre'] as String?);
          return n != q && (n.contains(q) || q.contains(n) && n.length >= 3);
        })
        .take(4)
        .toList();
  }

  String _padreDe(Map<String, dynamic> r) => switch (widget.tabla) {
    'centros' => ctrl.getAreaNombre(r['area_id'] as String? ?? '') ?? '',
    'embarcaciones' =>
      ctrl.getContratistaNombre(r['contratista_id'] as String? ?? '') ?? '',
    _ => '',
  };

  String? get _errorPadre {
    if (!_intentoGuardar) return null;
    if (widget.tabla == 'centros' && _areaId == null) return 'Elige el área.';
    if (widget.tabla == 'embarcaciones' && _contratistaId == null) {
      return 'Elige el contratista.';
    }
    return null;
  }

  String? get _errorRut {
    final rut = _rutCtrl.text.trim();
    if (widget.tabla != 'contratistas' || rut.isEmpty) return null;
    return RutUtils.isValid(rut) ? null : 'RUT no válido.';
  }

  @override
  Widget build(BuildContext context) {
    final dup = _duplicado;
    final parecidos = dup == null ? _parecidos : const <Map<String, dynamic>>[];
    final errorNombre = _intentoGuardar && _nombreCtrl.text.trim().isEmpty
        ? 'Escribe el nombre.'
        : null;

    return AnimatedPadding(
      duration: const Duration(milliseconds: 100),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    isEditing ? 'Editar ${_tipo.singular}' : _tipo.nuevo,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (isEditing)
                  TextButton.icon(
                    onPressed: _saving ? null : _eliminar,
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.red.shade700,
                    ),
                    icon: const Icon(Icons.delete_outline_rounded, size: 20),
                    label: const Text(
                      'Eliminar',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            SeccionFormulario(
              titulo:
                  'Datos ${_tipo.femenino ? 'de la' : 'del'} ${_tipo.singular}',
              icono: _tipo.icono,
              color: _kColor,
              children: [
                // Primero el padre (área o contratista): el duplicado depende de él.
                ..._campoPadre(),
                CampoTexto(
                  etiqueta: 'Nombre',
                  icono: Icons.badge_outlined,
                  controller: _nombreCtrl,
                  color: _kColor,
                  mayusculas: TextCapitalization.words,
                  errorText: errorNombre,
                  onChanged: (_) => setState(() {}),
                ),
                ..._camposExtra(),
              ],
            ),
            if (dup != null) ...[
              AvisoFormulario(
                icono: Icons.block_rounded,
                color: Colors.red.shade700,
                texto: dup.motivo,
              ),
              const SizedBox(height: 12),
            ] else if (parecidos.isNotEmpty) ...[
              _Parecidos(
                tipo: _tipo,
                items: parecidos,
                padreDe: _padreDe,
                onTap: (r) {
                  Navigator.pop(context);
                  widget.onEditarOtro?.call(r);
                },
              ),
              const SizedBox(height: 12),
            ],
            SizedBox(
              height: 54,
              child: FilledButton.icon(
                onPressed: _saving || dup != null || _errorRut != null
                    ? null
                    : _guardar,
                style: FilledButton.styleFrom(
                  backgroundColor: _kColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                icon: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : Icon(isEditing ? Icons.save_rounded : Icons.add_rounded),
                label: Text(
                  _saving
                      ? 'Guardando…'
                      : isEditing
                      ? 'Guardar cambios'
                      : 'Agregar ${_tipo.singular}',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _campoPadre() {
    switch (widget.tabla) {
      case 'centros':
        return [
          CampoSeleccion<String>(
            etiqueta: 'Área',
            icono: Icons.map_outlined,
            color: _kColor,
            hint: 'Elige el área',
            ayuda: _errorPadre,
            valor: _areaId,
            opciones: [
              for (final a in ctrl.areas)
                OpcionSeleccion(
                  valor: a['id'] as String,
                  titulo: a['nombre'] as String? ?? '',
                ),
            ],
            onChanged: (v) => setState(() => _areaId = v),
          ),
          const SizedBox(height: 12),
        ];
      case 'embarcaciones':
        return [
          CampoSeleccion<String>(
            etiqueta: 'Contratista',
            icono: Icons.engineering_outlined,
            color: _kColor,
            hint: 'Elige el contratista',
            ayuda: _errorPadre,
            valor: _contratistaId,
            buscador: true,
            opciones: [
              for (final c in ctrl.contratistas)
                OpcionSeleccion(
                  valor: c['id'] as String,
                  titulo: c['nombre'] as String? ?? '',
                ),
            ],
            onChanged: (v) => setState(() => _contratistaId = v),
          ),
          const SizedBox(height: 12),
        ];
      default:
        return [];
    }
  }

  List<Widget> _camposExtra() {
    switch (widget.tabla) {
      case 'contratistas':
        return [
          const SizedBox(height: 12),
          CampoTexto(
            etiqueta: 'RUT',
            icono: Icons.pin_outlined,
            controller: _rutCtrl,
            color: _kColor,
            opcional: true,
            hint: '12.345.678-5',
            teclado: TextInputType.text,
            formateadores: [RutInputFormatter()],
            errorText: _errorRut,
            onChanged: (_) => setState(() {}),
          ),
        ];
      case 'embarcaciones':
        return [
          const SizedBox(height: 12),
          CampoTexto(
            etiqueta: 'Matrícula',
            icono: Icons.confirmation_number_outlined,
            controller: _matriculaCtrl,
            color: _kColor,
            opcional: true,
            mayusculas: TextCapitalization.characters,
            onChanged: (_) => setState(() {}),
          ),
        ];
      default:
        return [];
    }
  }

  Future<void> _guardar() async {
    setState(() => _intentoGuardar = true);
    if (_nombreCtrl.text.trim().isEmpty || _errorPadre != null) return;

    setState(() => _saving = true);
    final r = await ctrl.guardar(widget.tabla, _datos, id: _id);
    if (!mounted) return;
    setState(() => _saving = false);

    if (!r.ok) {
      _snack(r.mensaje, Colors.red.shade700);
      return;
    }
    Navigator.pop(context);
    _snack(
      r.mensaje,
      r.pendiente ? Colors.orange.shade800 : Colors.green.shade700,
    );
  }

  Future<void> _eliminar() async {
    final nombre = widget.itemEditar!['nombre'];
    final barcos = widget.tabla == 'contratistas'
        ? ctrl.embarcaciones.where((e) => e['contratista_id'] == _id).length
        : 0;
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('¿Eliminar ${_tipo.articulo} ${_tipo.singular}?'),
        content: Text(
          [
            '"$nombre" se eliminará para todos los usuarios.',
            if (barcos > 0)
              'También se eliminarán sus $barcos embarcaci${barcos == 1 ? 'ón' : 'ones'}.',
            'No se puede deshacer.',
          ].join('\n\n'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red.shade700),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmar != true || !mounted) return;

    setState(() => _saving = true);
    final r = await ctrl.eliminar(widget.tabla, _id!);
    if (!mounted) return;
    setState(() => _saving = false);

    if (!r.ok) {
      _snack(r.mensaje, Colors.red.shade700);
      return;
    }
    Navigator.pop(context);
    _snack(r.mensaje, Colors.green.shade700);
  }

  void _snack(String msg, Color color) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(msg), backgroundColor: color));
  }
}

/// Registros con nombre parecido: tocar uno lo abre para editar en vez de crear otro.
class _Parecidos extends StatelessWidget {
  final _Tipo tipo;
  final List<Map<String, dynamic>> items;
  final String Function(Map<String, dynamic>) padreDe;
  final ValueChanged<Map<String, dynamic>> onTap;

  const _Parecidos({
    required this.tipo,
    required this.items,
    required this.padreDe,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = Colors.orange.shade800;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.info_outline_rounded, color: color, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '¿Es alguno de estos? Tócalo para editarlo.',
                  style: TextStyle(fontWeight: FontWeight.w700, color: color),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          for (final r in items)
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => onTap(r),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
                child: Row(
                  children: [
                    Icon(tipo.icono, size: 17, color: Colors.grey.shade600),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          text: r['nombre'] as String? ?? '',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                          children: [
                            if (padreDe(r).isNotEmpty)
                              TextSpan(
                                text: ' · ${padreDe(r)}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w400,
                                  color: Colors.grey.shade700,
                                ),
                              ),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Icon(Icons.edit_outlined, size: 17, color: color),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
// ─── Tab Usuarios (solo superAdmin) ─────────────────────────────────────────

class _UsuariosTab extends StatefulWidget {
  final AdminCrudController controller;
  const _UsuariosTab({required this.controller});

  @override
  State<_UsuariosTab> createState() => _UsuariosTabState();
}

class _UsuariosTabState extends State<_UsuariosTab> {
  List<Map<String, dynamic>> _usuarios = [];
  bool _cargando = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final lista = await widget.controller.getUsuarios();
      if (mounted) setState(() => _usuarios = lista);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _confirmarEliminar(Map<String, dynamic> usuario) async {
    final nombre =
        usuario['nombre_completo'] as String? ??
        usuario['email'] as String? ??
        'Usuario';
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar usuario'),
        content: Text(
          '¿Seguro que deseas eliminar a "$nombre"?\n\nEsta acción es irreversible y eliminará la cuenta de Supabase.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmar != true || !mounted) return;

    final error = await widget.controller.deleteUser(usuario['id'] as String);

    if (!mounted) return;
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $error'), backgroundColor: Colors.red),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Usuario "$nombre" eliminado'),
          backgroundColor: Colors.green,
        ),
      );
      _cargar();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_cargando) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Error: $_error'),
            const SizedBox(height: 8),
            ElevatedButton(onPressed: _cargar, child: const Text('Reintentar')),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _cargar,
      child: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: _usuarios.length,
        itemBuilder: (context, i) {
          final u = _usuarios[i];
          final nombre = u['nombre_completo'] as String? ?? '';
          final email = u['email'] as String? ?? '';
          final rol = u['nombre_rol'] as String? ?? '';
          final empresa = u['empresa_nombre'] as String? ?? '';
          final esMiCuenta =
              u['id'] == Supabase.instance.client.auth.currentUser?.id;

          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: AppTheme.primaryBlue.withValues(alpha: 0.1),
                child: Text(
                  nombre.isNotEmpty ? nombre[0].toUpperCase() : '?',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primaryBlue,
                  ),
                ),
              ),
              title: Text(nombre.isNotEmpty ? nombre : email),
              subtitle: Text(
                [
                  if (email.isNotEmpty) email,
                  if (rol.isNotEmpty) rol,
                  if (empresa.isNotEmpty) empresa,
                ].join(' · '),
                style: const TextStyle(fontSize: 12),
              ),
              trailing: esMiCuenta
                  ? const Chip(
                      label: Text('Tú', style: TextStyle(fontSize: 11)),
                      padding: EdgeInsets.zero,
                    )
                  : IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                      tooltip: 'Eliminar usuario',
                      onPressed: () => _confirmarEliminar(u),
                    ),
            ),
          );
        },
      ),
    );
  }
}
