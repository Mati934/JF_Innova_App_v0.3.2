// Carga de actividades desde el Excel del programa: elegir el .xlsx, la
// hoja, revisar lo que se leyó (tipo, dónde se registra, meses y avisos) y
// guardar. Formatos: lector_pgr.dart y
// docs/planificacion/02_en_progreso/cronograma/MENSAJE_TIO_COLUMNAS_EXCEL.md

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../../../../shared/widgets/gradient_app_bar.dart';
import '../../data/lector_pgr.dart';
import '../../data/lector_xlsx.dart';
import '../../data/programas_repository.dart';
import '../../domain/programa.dart';
import '../controllers/programas_controllers.dart';
import '../widgets/widgets_programa.dart';

class CargarExcelScreen extends StatefulWidget {
  final Programa programa;
  final ProgramasRepository? repo;
  const CargarExcelScreen({super.key, required this.programa, this.repo});

  @override
  State<CargarExcelScreen> createState() => _CargarExcelScreenState();
}

class _CargarExcelScreenState extends State<CargarExcelScreen> {
  late final ProgramasRepository _repo = widget.repo ?? ProgramasRepository();
  LecturaExcel? _lectura;
  HojaPgr? _hoja;
  String? _error;
  bool _leyendo = false;
  bool _guardando = false;
  bool _conRealizado = false;
  bool _usarPeriodoExcel = false;
  Set<String>? _habilitados;

  /// Filas con varias acciones que se cargan como una sola actividad (por
  /// defecto se separan en un grupo con subtareas).
  final Set<int> _sinSeparar = {};

  Programa get _p => widget.programa;

  @override
  void initState() {
    super.initState();
    _repo.modulosHabilitados().then((h) {
      if (mounted) setState(() => _habilitados = h);
    });
  }

  /// Período del Excel si es distinto del actual.
  (DateTime, DateTime)? _periodoExcel(HojaPgr h) {
    final pe = h.periodo;
    if (pe == null) return null;
    if (claveDe(pe.$1) == _p.claveInicio && claveDe(pe.$2) == _p.claveFin) {
      return null;
    }
    return pe;
  }

  (DateTime, DateTime) _periodo(HojaPgr h) {
    final pe = _periodoExcel(h);
    return _usarPeriodoExcel && pe != null ? pe : (_p.fechaInicio, _p.fechaFin);
  }

  void _elegirHoja(HojaPgr? h) {
    _hoja = h;
    _conRealizado = false;
    _sinSeparar.clear();
    // Programa sin actividades: se propone el período del Excel.
    _usarPeriodoExcel =
        h != null && _p.tareas.isEmpty && _periodoExcel(h) != null;
  }

  Future<void> _elegir() async {
    setState(() {
      _error = null;
      _leyendo = true;
    });
    try {
      final r = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['xlsx'],
        withData: true,
      );
      if (!mounted) return;
      final f = r?.files.single;
      if (f == null) {
        setState(() => _leyendo = false);
        return;
      }
      if (f.bytes == null) {
        throw const FormatoXlsxInvalido('No se pudo leer el archivo.');
      }
      // Fuera del hilo de la UI: un Excel grande no congela la pantalla.
      final lectura = await compute(leerExcelPgrAislado, (f.bytes!, f.name));
      if (!mounted) return;
      setState(() {
        _lectura = lectura;
        _elegirHoja(lectura.mejor);
        _error = lectura.hojas.isEmpty
            ? 'No se encontró ninguna hoja que se pueda leer. Debe tener una '
                  'columna ACTIVIDAD (o TEMA) y los meses ENE…DIC, o una columna '
                  'FECHA PROGRAMADA (o MES).'
            : null;
      });
    } on FormatoXlsxInvalido catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } catch (e) {
      if (mounted) setState(() => _error = 'No se pudo leer el Excel: $e');
    } finally {
      if (mounted) setState(() => _leyendo = false);
    }
  }

  Future<void> _guardar() async {
    final hoja = _hoja;
    final lectura = _lectura;
    if (hoja == null || lectura == null || hoja.filas.isEmpty) return;
    var reemplazar = false;
    if (_p.tareas.isNotEmpty) {
      final r = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('El programa ya tiene actividades'),
          content: Text(
            'Tiene ${_p.tareas.length} actividades y ${_p.totalCumplimientos} registros.\n\n'
            '• Reemplazar: las actuales dejan de verse (no se borran de la base) y quedan las del Excel.\n'
            '• Agregar: se suman las del Excel a las actuales.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            OutlinedButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Agregar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Reemplazar'),
            ),
          ],
        ),
      );
      if (r == null) return;
      reemplazar = r;
    }
    if (!mounted) return;
    if (_usarPeriodoExcel && !reemplazar && _p.tareas.isNotEmpty) {
      final (inicio, fin) = _periodo(hoja);
      final (metas, registros) = _p.fueraDe(inicio, fin);
      if (metas > 0 || registros > 0) {
        final ok = await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Cambia el período'),
            content: Text(
              'Con el período del Excel quedan fuera $metas meses planificados y '
              '$registros registros de las actividades actuales. No se borran: '
              'vuelven a verse si se amplía el período.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Cargar igual'),
              ),
            ],
          ),
        );
        if (ok != true || !mounted) return;
      }
    }
    setState(() => _guardando = true);
    try {
      final (inicio, fin) = _periodo(hoja);
      await _repo.importarExcel(
        programa: _p,
        archivo: lectura.archivo,
        hoja: hoja,
        conRealizado: _conRealizado,
        reemplazar: reemplazar,
        periodo: _usarPeriodoExcel ? (inicio, fin) : null,
        avisos: validarCarga(
          hoja,
          inicio,
          fin,
          habilitados: _habilitados,
          sinSeparar: _sinSeparar,
        ),
        sinSeparar: Set.of(_sinSeparar),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _guardando = false);
        mostrarMensaje(context, mensajeError(e), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final hoja = _hoja;
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F8),
      appBar: GradientAppBar(title: const Text('Cargar Excel')),
      bottomNavigationBar: hoja == null || hoja.filas.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: _guardando ? null : _guardar,
                  icon: _guardando
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.cloud_upload_outlined),
                  label: Text('Cargar ${hoja.filas.length} actividades'),
                ),
              ),
            ),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            _Paso(
              numero: 1,
              titulo: 'Archivo',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${_p.clienteNombre} · ${_p.periodo}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: tinta,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Elige el Excel del programa (.xlsx). Sirve el PGR (meses ENE…DIC con '
                    'filas Planificado / Realizado) o una fila por actividad con su fecha '
                    'programada. Si trae las columnas TIPO y REGISTRO EN APP, se usan.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: tintaSuave,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _leyendo || _guardando ? null : _elegir,
                    icon: _leyendo
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.folder_open_outlined),
                    label: Text(
                      _lectura == null
                          ? 'Elegir archivo'
                          : 'Elegir otro archivo',
                    ),
                  ),
                  if (_lectura != null) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Icon(
                          Icons.description_outlined,
                          size: 18,
                          color: Color(0xFF2E7D4F),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _lectura!.archivo,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    _Advertencia(
                      texto: _error!,
                      color: EstadoCumplimiento.atrasado.color,
                    ),
                  ],
                ],
              ),
            ),
            if (_lectura != null && _lectura!.hojas.isNotEmpty) ...[
              _Paso(
                numero: 2,
                titulo: 'Hoja',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final h in _lectura!.hojas)
                      RadioGroup<HojaPgr>(
                        groupValue: _hoja,
                        onChanged: (v) => setState(() => _elegirHoja(v)),
                        child: RadioListTile<HojaPgr>(
                          value: h,
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            h.hoja,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '${h.filas.length} actividades · ${h.totalPlan} veces'
                            '${h.omitidas > 0 ? ' · ${h.omitidas} sin nombre' : ''}',
                          ),
                        ),
                      ),
                    if (_lectura!.hojasIgnoradas.isNotEmpty)
                      Text(
                        'Otras hojas (sin actividades que leer): ${_lectura!.hojasIgnoradas.join(', ')}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: tintaTenue,
                        ),
                      ),
                  ],
                ),
              ),
              if (hoja != null) _resumen(hoja),
            ],
          ],
        ),
      ),
    );
  }

  bool _separada(FilaPgr f) =>
      f.partes.isNotEmpty && !_sinSeparar.contains(f.fila);

  Widget _resumen(HojaPgr h) {
    // Cuentan las actividades que se crean: las subtareas de cada grupo.
    var nActividades = 0, porModulo = 0, veces = 0;
    for (final f in h.filas) {
      if (_separada(f)) {
        nActividades += f.partes.length;
        porModulo += f.partes.where((pt) => pt.destino != null).length;
        veces += f.totalPlan * f.partes.length;
      } else {
        nActividades++;
        if (f.destino != null) porModulo++;
        veces += f.totalPlan;
      }
    }
    final nGrupos = h.filas.where(_separada).length;
    final pe = _periodoExcel(h);
    final (inicio, fin) = _periodo(h);
    final claveInicio = claveDe(inicio);
    final nMeses = claveDe(fin) - claveInicio + 1;
    final avisos = [
      ...h.avisos,
      ...validarCarga(
        h,
        inicio,
        fin,
        habilitados: _habilitados,
        sinSeparar: _sinSeparar,
      ),
    ];
    return _Paso(
      numero: 3,
      titulo: 'Revisar',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Numero(valor: '$nActividades', texto: 'actividades'),
              if (nGrupos > 0) _Numero(valor: '$nGrupos', texto: 'grupos'),
              _Numero(valor: '$veces', texto: 'veces en total'),
              _Numero(valor: '$porModulo', texto: 'con módulo'),
              if (h.totalReal > 0)
                _Numero(valor: '${h.totalReal}', texto: 'ya realizadas'),
            ],
          ),
          const SizedBox(height: 12),
          if (h.titulo.isNotEmpty) _Dato('Título', h.titulo),
          _Dato('Se guardará como', h.nombreSinAnio),
          if (h.codigo.isNotEmpty)
            _Dato(
              'Código',
              '${h.codigo}${h.version.isEmpty ? '' : ' · v${h.version}'}',
            ),
          if (h.fecha != null) _Dato('Fecha', fechaCorta(h.fecha!)),
          if (h.elaboradoPor.isNotEmpty) _Dato('Elaborado por', h.elaboradoPor),
          _Dato(
            'Período',
            '${fechaCorta(inicio)} a ${fechaCorta(fin)} ($nMeses meses)',
          ),
          if (pe != null)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _usarPeriodoExcel,
              onChanged: (v) => setState(() => _usarPeriodoExcel = v),
              title: const Text('Usar el período del Excel'),
              subtitle: Text(
                '${fechaCorta(pe.$1)} a ${fechaCorta(pe.$2)}. Hoy el programa va '
                'de ${fechaCorta(_p.fechaInicio)} a ${fechaCorta(_p.fechaFin)}.',
              ),
            ),
          if (h.totalReal > 0) ...[
            const SizedBox(height: 4),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _conRealizado,
              onChanged: (v) => setState(() => _conRealizado = v),
              title: const Text('Cargar también lo ya realizado'),
              subtitle: Text(
                'El Excel marca ${h.totalReal} veces como realizadas. Se guardan como '
                '"Importado del Excel", sin evidencia.',
              ),
            ),
          ],
          if (avisos.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Revisa (${avisos.length})',
              style: const TextStyle(fontWeight: FontWeight.w700, color: tinta),
            ),
            for (final a in avisos) ...[
              const SizedBox(height: 6),
              _Advertencia(texto: a, color: const Color(0xFFB7791F)),
            ],
          ],
          const SizedBox(height: 12),
          const Text(
            'Actividades',
            style: TextStyle(fontWeight: FontWeight.w700, color: tinta),
          ),
          const Text(
            'El tipo y dónde se registra se proponen si el Excel no los trae; '
            'después puedes modificar cada actividad. Una fila con varias '
            'acciones (una por línea) se carga como grupo con una subtarea por '
            'acción.',
            style: TextStyle(fontSize: 12, color: tintaSuave),
          ),
          const SizedBox(height: 4),
          const LeyendaMeses(),
          const SizedBox(height: 8),
          for (final f in h.filas)
            _FilaPreview(
              fila: f,
              claveInicio: claveInicio,
              nMeses: nMeses,
              conRealizado: _conRealizado,
              habilitados: _habilitados,
              separada: _separada(f),
              onSeparar: f.partes.isEmpty
                  ? null
                  : (v) => setState(
                      () => v
                          ? _sinSeparar.remove(f.fila)
                          : _sinSeparar.add(f.fila),
                    ),
            ),
        ],
      ),
    );
  }
}

class _Paso extends StatelessWidget {
  final int numero;
  final String titulo;
  final Widget child;
  const _Paso({
    required this.numero,
    required this.titulo,
    required this.child,
  });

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
            CircleAvatar(
              radius: 13,
              backgroundColor: AppTheme.primaryBlue,
              child: Text(
                '$numero',
                style: const TextStyle(
                  fontSize: 13,
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              titulo,
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: tinta,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        child,
      ],
    ),
  );
}

class _Numero extends StatelessWidget {
  final String valor;
  final String texto;
  const _Numero({required this.valor, required this.texto});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: const Color(0xFFF1F3F7),
      borderRadius: BorderRadius.circular(12),
    ),
    child: RichText(
      text: TextSpan(
        style: const TextStyle(color: tinta, fontSize: 12.5),
        children: [
          TextSpan(
            text: '$valor ',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          ),
          TextSpan(text: texto),
        ],
      ),
    ),
  );
}

class _Dato extends StatelessWidget {
  final String k;
  final String v;
  const _Dato(this.k, this.v);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: Text(
            k,
            style: const TextStyle(fontSize: 12.5, color: tintaSuave),
          ),
        ),
        Expanded(
          child: Text(
            v,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: tinta,
            ),
          ),
        ),
      ],
    ),
  );
}

class _Advertencia extends StatelessWidget {
  final String texto;
  final Color color;
  const _Advertencia({required this.texto, required this.color});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline_rounded, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            texto,
            style: const TextStyle(fontSize: 12.5, color: tinta, height: 1.3),
          ),
        ),
      ],
    ),
  );
}

class _FilaPreview extends StatelessWidget {
  final FilaPgr fila;
  final int claveInicio;
  final int nMeses;
  final bool conRealizado;
  final Set<String>? habilitados;

  /// Se carga como grupo con una subtarea por acción.
  final bool separada;

  /// null si la fila no junta varias acciones.
  final ValueChanged<bool>? onSeparar;
  const _FilaPreview({
    required this.fila,
    required this.claveInicio,
    required this.nMeses,
    required this.conRealizado,
    required this.habilitados,
    required this.separada,
    required this.onSeparar,
  });

  /// Línea "tipo · dónde se registra" de una actividad o subtarea.
  Widget _registro(
    TipoActividad tipo,
    String? destino,
    bool delExcel, {
    Widget? fin,
  }) {
    final habilitado =
        destino == null || (habilitados?.contains(destino) ?? true);
    final esModulo = destino != null;
    return Row(
      children: [
        Icon(
          esModulo ? Icons.open_in_new_rounded : Icons.add_a_photo_outlined,
          size: 14,
          color: esModulo ? const Color(0xFF7A4FB3) : const Color(0xFF00897B),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            '${tipo.etiqueta} · '
            '${esModulo ? (destinosPrograma[destino] ?? destino) : 'Evidencia'}'
            '${habilitado ? '' : ' (tu empresa no lo tiene)'}'
            '${delExcel ? '' : ' · propuesto'}',
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              color: habilitado ? tintaSuave : const Color(0xFFB7791F),
            ),
          ),
        ),
        ?fin,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final f = fila;
    final u = ubicarFila(f, claveInicio, nMeses);
    final plan = [
      for (var i = 0; i < nMeses; i++) u.metas[claveInicio + i] ?? 0,
    ];
    final real = [
      for (var i = 0; i < nMeses; i++)
        conRealizado ? (u.real[claveInicio + i] ?? 0) : 0,
    ];
    final mesActual = (claveDe(DateTime.now()) - claveInicio).clamp(-1, nMeses);
    final cuando = Text(
      f.fechaProgramada != null
          ? fechaCorta(f.fechaProgramada!)
          : '${f.totalPlan} veces',
      style: const TextStyle(fontSize: 11.5, color: tintaSuave),
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE6E8EE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (separada) ...[
                const Padding(
                  padding: EdgeInsets.only(top: 1, right: 6),
                  child: Icon(
                    Icons.folder_open_rounded,
                    size: 16,
                    color: Color(0xFF5B6475),
                  ),
                ),
              ],
              Expanded(
                child: Text(
                  separada
                      ? '${f.numero == null ? '' : '${f.numero}. '}'
                            '${f.nombreGrupo} · ${f.partes.length} subtareas'
                      : f.numero == null
                      ? f.nombre
                      : '${f.numero}. ${f.nombre}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: tinta,
                  ),
                ),
              ),
              if (separada) cuando,
            ],
          ),
          const SizedBox(height: 4),
          if (!separada)
            _registro(f.tipo, f.destino, f.destinoDelExcel, fin: cuando)
          else
            for (final pt in f.partes)
              Padding(
                padding: const EdgeInsets.only(left: 22, top: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pt.nombre,
                      style: const TextStyle(fontSize: 12.5, color: tinta),
                    ),
                    _registro(pt.tipo, pt.destino, pt.destinoDelExcel),
                  ],
                ),
              ),
          if (onSeparar != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: () => onSeparar!(!separada),
                icon: Icon(
                  separada ? Icons.merge_rounded : Icons.call_split_rounded,
                  size: 16,
                ),
                label: Text(
                  separada
                      ? 'Cargar como una sola actividad'
                      : 'Separar en ${f.partes.length} subtareas',
                ),
              ),
            ),
          const SizedBox(height: 8),
          TiraMeses(
            plan: plan,
            real: real,
            mesActual: mesActual,
            claveInicio: claveInicio,
            alto: 12,
          ),
        ],
      ),
    );
  }
}
