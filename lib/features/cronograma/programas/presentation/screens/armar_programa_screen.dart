// Asistente para crear un programa, con Excel o a mano, en 3 pasos: cliente,
// fechas y actividades. Nada se guarda hasta el botón final. También carga un
// Excel en un programa que ya existe ([programa]): ahí el paso 1 es el
// archivo. Formatos del Excel: lector_pgr.dart.

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show Uint8List, compute;
import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../../../../shared/widgets/campo_seleccion.dart';
import '../../../../../shared/widgets/formulario_ui.dart';
import '../../../../../shared/widgets/gradient_app_bar.dart';
import '../../data/lector_pgr.dart';
import '../../data/lector_xlsx.dart';
import '../../data/programas_repository.dart';
import '../../domain/programa.dart';
import '../controllers/programas_controllers.dart';
import '../widgets/revision_actividades.dart';
import '../widgets/widgets_programa.dart';
import 'tarea_form_screen.dart';

const _naranjo = Color(0xFF8A5A12);
const _verde = Color(0xFF2E7D4F);

class ArmarProgramaScreen extends StatefulWidget {
  final ProgramasRepository repo;

  /// Programa donde se carga el Excel; null = se crea uno nuevo.
  final Programa? programa;

  /// Programas que ya hay, para avisar si el cliente se repite.
  final List<Programa> existentes;

  /// Solo para tests: el archivo sin pasar por el selector del teléfono.
  final Future<LecturaExcel?> Function()? leerArchivo;
  const ArmarProgramaScreen({
    super.key,
    required this.repo,
    this.programa,
    this.existentes = const [],
    this.leerArchivo,
  });

  @override
  State<ArmarProgramaScreen> createState() => _ArmarProgramaScreenState();
}

/// Una actividad del Excel en la vista previa: su fila y, si la fila junta
/// varias, cuál de ellas.
typedef _Ref = (int fila, int? parte);

class _ArmarProgramaScreenState extends State<ArmarProgramaScreen> {
  int _paso = 0;
  bool _guardando = false;
  Set<String>? _habilitados;

  // Paso 1
  final _cliente = TextEditingController();
  List<({String id, String nombre})> _empresas = [];
  ({String id, String nombre})? _empresa;
  bool? _conExcel;
  bool _leyendo = false;
  String? _error;
  LecturaExcel? _lectura;

  /// Qué se hace con las actividades que el programa ya tiene; null = falta
  /// elegir.
  bool? _reemplazar;

  /// La hoja tal como se leyó, y la que se carga (según [_modo] y con las
  /// correcciones).
  HojaPgr? _leida;
  HojaPgr? _hoja;
  List<OpcionCarga>? _opciones;
  ModoCarga _modo = ModoCarga.porFila;

  /// Filas con varias acciones que se cargan como una sola actividad.
  final Set<int> _sinSeparar = {};

  /// Se corrigió o quitó algo en la vista previa (se pierde al releer la hoja).
  bool _corregido = false;

  /// Filas con alguna de sus acciones corregida o quitada: ya no se ofrece
  /// dejarlas como una, porque volvería el texto original.
  final Set<int> _partesTocadas = {};

  /// Falló un guardado: al salir, la pantalla anterior tiene que recargar.
  bool _fallo = false;
  bool _conRealizado = false;

  // Paso 2
  late DateTime _inicio;
  late DateTime _fin;

  // Paso 3, a mano
  List<TareaPrograma> _manuales = [];

  Programa? get _p => widget.programa;
  bool get _nuevo => _p == null;
  bool get _excel => _conExcel == true;
  String get _nombreCliente =>
      _nuevo ? _cliente.text.trim() : _p!.clienteNombre;
  int get _claveInicio => claveDe(_inicio);
  int get _nMeses => claveDe(_fin) - _claveInicio + 1;

  @override
  void initState() {
    super.initState();
    final (a, b) = _nuevo
        ? periodoPropuesto()
        : (_p!.fechaInicio, _p!.fechaFin);
    _inicio = a;
    _fin = b;
    if (!_nuevo) _conExcel = true;
    widget.repo.modulosHabilitados().then((h) {
      if (mounted) setState(() => _habilitados = h);
    });
    if (_nuevo) {
      widget.repo
          .empresas()
          .then((e) {
            if (mounted) setState(() => _empresas = e);
          })
          .catchError((_) {});
    }
  }

  @override
  void dispose() {
    _cliente.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------- Excel

  void _elegirHoja(HojaPgr? h) {
    _leida = h;
    _opciones = h == null ? null : opcionesDeCarga(h);
    _conRealizado = false;
    _elegirModo(
      _opciones?.firstWhere((o) => o.recomendada).modo ?? ModoCarga.porFila,
    );
    // Un programa que ya tiene actividades conserva sus fechas.
    final pe = h?.periodo;
    if (pe != null && (_nuevo || _p!.tareas.isEmpty)) {
      _inicio = pe.$1;
      _fin = pe.$2;
    }
  }

  void _elegirModo(ModoCarga m) {
    _modo = m;
    _hoja = _leida == null ? null : cargarComo(_leida!, m);
    _sinSeparar.clear();
    _partesTocadas.clear();
    _corregido = false;
  }

  /// Volver a leer la hoja borra las correcciones: pregunta si hay alguna.
  Future<bool> _descartarCorrecciones() async {
    if (!_corregido) return true;
    final ok = await _confirmar(
      titulo: '¿Descartar tus cambios?',
      texto:
          'Las actividades que corregiste o quitaste vuelven a como están '
          'en el Excel.',
      si: 'Descartar',
    );
    return ok && mounted;
  }

  Future<void> _cambiarHoja(HojaPgr h) async {
    if (identical(h, _leida) || !await _descartarCorrecciones()) return;
    setState(() => _elegirHoja(h));
  }

  Future<void> _cambiarModo(ModoCarga m) async {
    if (m == _modo || !await _descartarCorrecciones()) return;
    setState(() => _elegirModo(m));
  }

  Future<bool> _confirmar({
    required String titulo,
    required String texto,
    required String si,
    String no = 'Cancelar',
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: Text(titulo),
          content: Text(texto),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(no),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(si),
            ),
          ],
        ),
      ) ??
      false;

  Future<LecturaExcel?> _delTelefono() async {
    final r = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['xlsx'],
      withData: true,
    );
    final f = r?.files.single;
    if (f == null) return null;
    final Uint8List? bytes = f.bytes;
    if (bytes == null) {
      throw const FormatoXlsxInvalido('No se pudo leer el archivo.');
    }
    // Fuera del hilo de la UI: un Excel grande no congela la pantalla.
    return compute(leerExcelPgrAislado, (bytes, f.name));
  }

  Future<void> _elegirArchivo() async {
    setState(() {
      _error = null;
      _leyendo = true;
    });
    try {
      final l = await (widget.leerArchivo ?? _delTelefono)();
      if (!mounted || l == null) return;
      setState(() {
        _lectura = l;
        _elegirHoja(l.mejor);
        if (l.hojas.isEmpty) {
          _error =
              'No encontramos actividades en este Excel. Necesita una columna '
              'ACTIVIDAD (o MEDIDA DE CONTROL, si es una IPER) y, para saber cuándo tocan, los meses ENE a DIC, una '
              'FECHA PROGRAMADA o una FRECUENCIA.';
        }
      });
    } on FormatoXlsxInvalido catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } catch (e) {
      if (mounted) setState(() => _error = 'No se pudo leer el Excel: $e');
    } finally {
      if (mounted) setState(() => _leyendo = false);
    }
  }

  bool _separada(FilaPgr f) =>
      f.partes.isNotEmpty && !_sinSeparar.contains(f.fila);

  /// La actividad del Excel como se verá en el programa.
  TareaPrograma _comoTarea(FilaPgr f) {
    final metas = ubicarFila(f, _claveInicio, _nMeses).metas;
    return TareaPrograma(
      nombre: f.nombre,
      tipo: f.tipo,
      frecuencia: f.metasPorFrecuencia ? f.frecuencia : null,
      tipoCierre: f.destino == null ? TipoCierre.evidencia : TipoCierre.modulo,
      moduloKey: f.destino,
      claveInicio: _claveInicio,
      nMeses: _nMeses,
      plan: [for (var i = 0; i < _nMeses; i++) metas[_claveInicio + i] ?? 0],
    );
  }

  FilaPgr _actividad(_Ref r) {
    final f = _hoja!.filas[r.$1];
    return r.$2 == null ? f : f.paraParte(f.partes[r.$2!]);
  }

  /// Todas las actividades que se van a crear.
  List<_Ref> get _refs => [
    for (final (i, f) in (_hoja?.filas ?? const <FilaPgr>[]).indexed)
      if (_separada(f)) ...[
        for (var k = 0; k < f.partes.length; k++) (i, k),
      ] else
        (i, null),
  ];

  /// Cambia (o quita, con null) la actividad [r] de la hoja.
  void _cambiar(
    _Ref r, {
    bool quitar = false,
    String? nombre,
    TipoActividad? tipo,
    (String?,)? destino,
  }) => setState(() {
    _corregido = true;
    final filas = List.of(_hoja!.filas);
    final f = filas[r.$1];
    if (r.$2 == null) {
      if (quitar) {
        filas.removeAt(r.$1);
      } else {
        filas[r.$1] = f.corregida(nombre: nombre, tipo: tipo, destino: destino);
      }
    } else {
      final partes = List.of(f.partes);
      if (quitar) {
        partes.removeAt(r.$2!);
      } else {
        partes[r.$2!] = partes[r.$2!].corregida(
          nombre: nombre,
          tipo: tipo,
          destino: destino,
        );
      }
      _partesTocadas.add(f.fila);
      if (partes.isEmpty) {
        filas.removeAt(r.$1);
      } else if (partes.length == 1 && _modo == ModoCarga.porFila) {
        // Queda una sola: deja de ser un grupo.
        filas[r.$1] = f.paraParte(partes.single, suelta: true);
      } else {
        filas[r.$1] = f.corregida(partes: partes);
      }
    }
    _hoja = _hoja!.conFilas(filas);
  });

  Future<void> _corregir(_Ref r) async {
    final c = await corregirActividad(
      context,
      tarea: _comoTarea(_actividad(r)),
      habilitados: _habilitados,
    );
    if (c == null || !mounted) return;
    _cambiar(
      r,
      quitar: c.quitar,
      nombre: c.nombre,
      tipo: c.tipo,
      destino: (c.registro,),
    );
  }

  // ------------------------------------------------------------- A mano

  Future<void> _editarManual([int? i]) async {
    final t = await Navigator.of(context).push<TareaPrograma>(
      MaterialPageRoute(
        builder: (_) => TareaFormScreen(
          borrador: Programa.borrador(
            cliente: _nombreCliente,
            inicio: _inicio,
            fin: _fin,
            tareas: _manuales,
          ),
          habilitados: _habilitados,
          tarea: i == null ? null : _manuales[i],
        ),
      ),
    );
    if (t == null || !mounted) return;
    setState(() => i == null ? _manuales.add(t) : _manuales[i] = t);
  }

  // ------------------------------------------------------------- Pasos

  int get _cantidad => _excel ? _refs.length : _manuales.length;

  bool get _yaTiene => !_nuevo && _p!.tareas.isNotEmpty;

  /// Actividades a mano que no tocan en ningún mes: la app nunca las pediría.
  int get _sinMeses =>
      _excel ? 0 : _manuales.where((t) => t.totalPlan == 0).length;

  bool get _puedeSeguir => switch (_paso) {
    0 =>
      _nombreCliente.isNotEmpty &&
          _conExcel != null &&
          !_leyendo &&
          (!_excel || _leida != null) &&
          (!_yaTiene || _reemplazar != null),
    1 => validarPeriodo(_inicio, _fin) == null,
    _ => _cantidad > 0 && _sinMeses == 0 && !_guardando,
  };

  void _seguir() {
    FocusScope.of(context).unfocus();
    if (_paso == 2) {
      _guardar();
      return;
    }
    setState(() {
      _paso++;
      if (_paso == 2) {
        _manuales = [
          for (final t in _manuales) t.enPeriodo(_claveInicio, _nMeses),
        ];
      }
    });
  }

  Future<void> _atras() async {
    if (_guardando) return;
    if (_paso > 0) {
      setState(() => _paso--);
      return;
    }
    if (_lectura != null || _manuales.isNotEmpty) {
      final salir = await _confirmar(
        titulo: _nuevo ? '¿Salir sin crear?' : '¿Salir sin cargar?',
        texto: 'Lo que llevas no se guarda.',
        si: 'Salir',
        no: 'Seguir aquí',
      );
      if (!salir || !mounted) return;
    }
    Navigator.of(context).pop(_fallo ? '' : null);
  }

  Future<void> _guardar() async {
    final p = _p;
    final hoja = _hoja;
    final reemplazar = _yaTiene && _reemplazar == true;
    if (reemplazar) {
      final ok = await _confirmar(
        titulo: '¿Reemplazar las actividades?',
        texto:
            'Dejan de verse las ${p!.actividades.length} actividades actuales '
            'y sus ${p.totalCumplimientos} registros. Quedan solo las '
            '$_cantidad del Excel.',
        si: 'Reemplazar',
      );
      if (!ok || !mounted) return;
    } else if (p != null && _yaTiene) {
      final (metas, registros) = p.fueraDe(_inicio, _fin);
      if (metas > 0 || registros > 0) {
        final ok = await _confirmar(
          titulo: 'Cambian las fechas',
          texto:
              'Quedan fuera $metas meses planificados y $registros registros '
              'de las actividades actuales. No se borran: vuelven a verse si '
              'amplías las fechas.',
          si: 'Cargar igual',
        );
        if (!ok || !mounted) return;
      }
    }
    setState(() => _guardando = true);
    String? creado;
    try {
      var destino = p;
      if (destino == null) {
        creado = await widget.repo.crearPrograma(
          cliente: _nombreCliente,
          clienteEmpresaId: _empresa?.id,
          fechaInicio: _inicio,
          fechaFin: _fin,
        );
        destino = await widget.repo.obtener(creado);
        if (destino == null) throw Exception('El programa no quedó creado.');
      }
      if (_excel) {
        final cambia =
            _inicio != destino.fechaInicio || _fin != destino.fechaFin;
        await widget.repo.importarExcel(
          programa: destino,
          archivo: _lectura!.archivo,
          hoja: hoja!,
          conRealizado: _conRealizado,
          reemplazar: reemplazar,
          periodo: cambia ? (_inicio, _fin) : null,
          avisos: validarCarga(
            hoja,
            _inicio,
            _fin,
            habilitados: _habilitados,
            sinSeparar: _sinSeparar,
          ),
          sinSeparar: Set.of(_sinSeparar),
        );
      } else {
        for (final (i, t) in _manuales.indexed) {
          await widget.repo.guardarTarea(destino, t..orden = i);
        }
      }
      if (mounted) Navigator.pop(context, destino.id);
    } catch (e) {
      // Un programa a medias confunde: se elimina y se puede reintentar.
      var quedo = false;
      if (creado != null) {
        try {
          await widget.repo.eliminarPrograma(creado);
        } catch (_) {
          quedo = true;
        }
      }
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _fallo = true;
      });
      mostrarMensaje(
        context,
        '${mensajeError(e)} '
        '${quedo
            ? 'Quedó un programa incompleto en la lista: elimínalo antes de reintentar.'
            : p != null
            ? 'Puede haber quedado una parte cargada: sal y revisa el programa antes de reintentar.'
            : 'No se guardó nada: puedes reintentar.'}',
        error: true,
      );
    }
  }

  // ------------------------------------------------------------- Vista

  @override
  Widget build(BuildContext context) {
    final titulos = [
      _nuevo ? '¿Para quién es el programa?' : 'Elige el Excel',
      '¿Qué fechas cubre?',
      _excel ? 'Revisa las actividades' : 'Agrega las actividades',
    ];
    final n = _cantidad;
    final actividades = '$n ${n == 1 ? 'actividad' : 'actividades'}';
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _atras();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF4F6F8),
        appBar: GradientAppBar(
          title: Text(_nuevo ? 'Nuevo programa' : 'Cargar Excel'),
          leading: BackButton(onPressed: _atras),
        ),
        bottomNavigationBar: Material(
          color: Colors.white,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(54),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _puedeSeguir ? _seguir : null,
                child: _guardando
                    ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          SizedBox(width: 12),
                          Text('Guardando…'),
                        ],
                      )
                    : Text(
                        _paso < 2
                            ? 'Continuar'
                            : n == 0
                            ? (_excel
                                  ? 'No queda ninguna actividad'
                                  : 'Agrega al menos una actividad')
                            : _sinMeses > 0
                            ? 'Falta decir cuándo se hacen'
                            : _nuevo
                            ? 'Crear programa con $actividades'
                            : 'Cargar $actividades',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
          ),
        ),
        body: AbsorbPointer(
          absorbing: _guardando,
          child: ListView(
            key: ValueKey(_paso),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              _Avance(paso: _paso, titulo: titulos[_paso]),
              const SizedBox(height: 16),
              ...switch (_paso) {
                0 => _pasoCliente(),
                1 => _pasoFechas(),
                _ => _excel ? _pasoRevisar() : _pasoManual(),
              },
            ],
          ),
        ),
      ),
    );
  }

  // ---- Paso 1

  List<Widget> _pasoCliente() {
    final q = _cliente.text.trim();
    final sugerencias = q.length < 2 || _empresa != null
        ? const <({String id, String nombre})>[]
        : _empresas.where((e) => contieneTexto(e.nombre, q)).take(4);
    return [
      if (_nuevo) ...[
        SeccionFormulario(
          titulo: 'Cliente',
          children: [
            CampoTexto(
              etiqueta: 'Nombre del cliente',
              icono: Icons.business_outlined,
              hint: 'Ej. Empresa Benji',
              controller: _cliente,
              mayusculas: TextCapitalization.words,
              onChanged: (v) => setState(() {
                final exacta = _empresas.where(
                  (e) => e.nombre.toLowerCase() == v.trim().toLowerCase(),
                );
                _empresa = exacta.isEmpty ? null : exacta.first;
              }),
            ),
            for (final e in sugerencias)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: const Icon(Icons.business_rounded, size: 20),
                title: Text(e.nombre),
                subtitle: const Text('Ya está en la app: toca para usarla'),
                onTap: () => setState(() {
                  _cliente.text = e.nombre;
                  _empresa = e;
                }),
              ),
          ],
        ),
        SeccionFormulario(
          titulo: '¿Cómo quieres armarlo?',
          children: [
            _Camino(
              icono: Icons.upload_file_outlined,
              titulo: 'Tengo un Excel',
              texto: 'La app lee las actividades y tú las revisas.',
              elegido: _conExcel == true,
              onTap: () => setState(() => _conExcel = true),
            ),
            const SizedBox(height: 10),
            _Camino(
              icono: Icons.edit_note_rounded,
              titulo: 'Lo armo a mano',
              texto: 'Agregas las actividades una por una.',
              elegido: _conExcel == false,
              onTap: () => setState(() => _conExcel = false),
            ),
          ],
        ),
      ],
      if (_excel) _seccionArchivo(),
      if (_yaTiene && _hoja != null)
        SeccionFormulario(
          titulo: '¿Qué hacemos con las actividades que ya tiene?',
          subtitulo:
              '${_p!.actividades.length} actividades y ${_p!.totalCumplimientos} registros',
          children: [
            SegmentosFormulario<bool?>(
              valor: _reemplazar,
              opciones: const [
                (true, 'Reemplazarlas', Icons.swap_horiz_rounded),
                (false, 'Sumar estas', Icons.add_rounded),
              ],
              onChanged: (v) => setState(() => _reemplazar = v),
            ),
            const SizedBox(height: 10),
            Text(
              _reemplazar == null
                  ? 'Elige una para continuar.'
                  : _reemplazar!
                  ? 'Las actividades actuales y sus registros dejan de verse, y '
                        'quedan solo las del Excel.'
                  : 'Quedan las actuales y se agregan las del Excel.',
              style: const TextStyle(fontSize: 13, color: tintaSuave),
            ),
          ],
        ),
    ];
  }

  Widget _seccionArchivo() {
    final l = _lectura;
    final h = _leida;
    return SeccionFormulario(
      titulo: 'Tu Excel',
      children: [
        if (l != null && h != null) ...[
          Row(
            children: [
              const Icon(Icons.check_circle_rounded, color: _verde),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$_cantidad actividades encontradas',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: tinta,
                      ),
                    ),
                    Text(
                      l.archivo,
                      style: const TextStyle(fontSize: 12.5, color: tintaSuave),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (l.hojas.length > 1) ...[
            CampoSeleccion<HojaPgr>(
              etiqueta: '¿Qué hoja del Excel usamos?',
              icono: Icons.table_chart_outlined,
              opciones: [
                for (final x in l.hojas)
                  OpcionSeleccion(
                    valor: x,
                    titulo: x.hoja,
                    subtitulo: '${x.filas.length} filas con actividades',
                  ),
              ],
              valor: h,
              onChanged: _cambiarHoja,
            ),
            const SizedBox(height: 12),
          ],
        ] else ...[
          const Text(
            'Debe tener una columna con las actividades. Si no trae las columnas '
            'TIPO o REGISTRO EN APP, igual sirve: la app las propone.',
            style: TextStyle(fontSize: 13, height: 1.35, color: tintaSuave),
          ),
          const SizedBox(height: 12),
        ],
        if (_error != null) ...[
          AvisoFormulario(
            icono: Icons.error_outline_rounded,
            color: EstadoCumplimiento.atrasado.color,
            texto: _error!,
          ),
          const SizedBox(height: 12),
        ],
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(50),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          onPressed: _leyendo ? null : _elegirArchivo,
          icon: _leyendo
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.folder_open_outlined),
          label: Text(
            _leyendo
                ? 'Leyendo…'
                : l == null
                ? 'Elegir archivo (.xlsx)'
                : 'Elegir otro archivo',
          ),
        ),
      ],
    );
  }

  // ---- Paso 2

  List<Widget> _pasoFechas() {
    final h = _excel ? _leida : null;
    final pe = h?.periodo;
    final esDelExcel = pe != null && pe.$1 == _inicio && pe.$2 == _fin;
    final duplicado = widget.existentes.any(
      (p) =>
          p.clienteNombre.toLowerCase() == _nombreCliente.toLowerCase() &&
          !p.fechaFin.isBefore(_inicio) &&
          !p.fechaInicio.isAfter(_fin),
    );
    void usar((DateTime, DateTime) x) => setState(() {
      _inicio = x.$1;
      _fin = x.$2;
    });
    return [
      SeccionFormulario(
        titulo: 'Fechas del programa',
        subtitulo: 'Lo normal es un año. Toca una fecha para cambiarla.',
        children: [
          SelectorPeriodo(
            inicio: _inicio,
            fin: _fin,
            onCambio: (a, b) => usar((a, b)),
          ),
          if (pe != null && !esDelExcel)
            TextButton(
              onPressed: () => usar(pe),
              child: Text(
                'Usar las del Excel: ${fechaCorta(pe.$1)} a ${fechaCorta(pe.$2)}',
              ),
            ),
          if (!_nuevo && (_inicio != _p!.fechaInicio || _fin != _p!.fechaFin))
            TextButton(
              onPressed: () => usar((_p!.fechaInicio, _p!.fechaFin)),
              child: const Text('Volver a las fechas del programa'),
            ),
        ],
      ),
      if (h != null && _nuevo)
        if (esDelExcel && h.periodoEscrito)
          const AvisoFormulario(
            icono: Icons.check_circle_outline_rounded,
            color: _verde,
            texto: 'Son las fechas que trae tu Excel.',
          )
        else if (pe == null || !h.periodoEscrito)
          const AvisoFormulario(
            icono: Icons.info_outline_rounded,
            color: _naranjo,
            texto:
                'Tu Excel no dice qué fechas cubre: estas las propone la app. '
                'Confirma sobre todo el año.',
          ),
      if (_fin.isBefore(DateTime.now()))
        const Padding(
          padding: EdgeInsets.only(top: 10),
          child: AvisoFormulario(
            icono: Icons.event_busy_outlined,
            color: _naranjo,
            texto:
                'Estas fechas ya pasaron: todas las actividades aparecerían '
                'atrasadas.',
          ),
        ),
      if (_nuevo && duplicado)
        const Padding(
          padding: EdgeInsets.only(top: 10),
          child: AvisoFormulario(
            icono: Icons.copy_all_outlined,
            color: _naranjo,
            texto: 'Este cliente ya tiene un programa en esas fechas.',
          ),
        ),
    ];
  }

  // ---- Paso 3

  Widget _resumen(List<TareaPrograma> tareas) {
    final porTipo = <TipoActividad, int>{};
    for (final t in tareas) {
      porTipo[t.tipo] = (porTipo[t.tipo] ?? 0) + 1;
    }
    return Padding(
      padding: const EdgeInsets.only(left: 2, bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$_nombreCliente · ${fechaCorta(_inicio)} a ${fechaCorta(_fin)}',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: tinta,
            ),
          ),
          if (tareas.isNotEmpty)
            Text(
              '${tareas.length} en total. '
              '${[for (final t in TipoActividad.values)
                if ((porTipo[t] ?? 0) > 0) '${t.etiqueta}: ${porTipo[t]}'].join(', ')}.',
              style: const TextStyle(
                fontSize: 13,
                height: 1.35,
                color: tintaSuave,
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _pasoRevisar() {
    final h = _hoja!;
    final refs = _refs;
    final tareas = {for (final r in refs) r: _comoTarea(_actividad(r))};
    final dudas = {
      for (final r in refs)
        r: ?dudaDe(_actividad(r), _inicio, _fin, habilitados: _habilitados),
    };
    final listas = refs.length - dudas.length;
    final ignoradas = _lectura!.hojasIgnoradas;
    final documento = [
      if (h.nombreSinAnio.isNotEmpty) 'nombre "${h.nombreSinAnio}"',
      if (h.codigo.trim().isNotEmpty) 'código ${h.codigo.trim()}',
      if (h.version.trim().isNotEmpty) 'versión ${h.version.trim()}',
      if (h.elaboradoPor.trim().isNotEmpty)
        'elaborado por ${h.elaboradoPor.trim()}',
    ];
    final avisos = {
      ...h.avisos,
      ...avisosGenerales(h, _inicio, _fin),
      if (documento.isNotEmpty)
        'El programa toma del Excel: ${documento.join(', ')}.',
      if (ignoradas.isNotEmpty)
        'Hojas que no se usan: ${ignoradas.join(', ')}.',
    };
    final filas = <Widget>[];
    for (final (i, f) in h.filas.indexed) {
      final suyas = refs
          .where((r) => r.$1 == i && !dudas.containsKey(r))
          .toList();
      if (_separada(f) && suyas.isNotEmpty) {
        filas.add(
          CabeceraJuntas(
            nombre: f.nombreGrupo,
            cantidad: f.partes.length,
            // En las otras formas de carga ya se decidió cómo juntarlas.
            onJuntar:
                _modo != ModoCarga.porFila || _partesTocadas.contains(f.fila)
                ? null
                : () => setState(() => _sinSeparar.add(f.fila)),
          ),
        );
      }
      for (final r in suyas) {
        filas.add(
          FilaLista(
            tarea: tareas[r]!,
            sangria: r.$2 != null,
            onTap: () => _corregir(r),
          ),
        );
      }
      if (f.partes.length > 1 && !_separada(f)) {
        filas.add(
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(left: 48),
              child: TextButton(
                onPressed: () => setState(() => _sinSeparar.remove(f.fila)),
                child: Text('Separar en ${f.partes.length} actividades'),
              ),
            ),
          ),
        );
      }
    }
    return [
      _resumen(tareas.values.toList()),
      if (_opciones != null) ...[
        CampoSeleccion<ModoCarga>(
          etiqueta: 'El Excel repite o junta medidas. ¿Cómo las dejamos?',
          icono: Icons.account_tree_outlined,
          opciones: [
            for (final o in _opciones!)
              OpcionSeleccion(
                valor: o.modo,
                titulo: o.recomendada ? '${o.titulo} (recomendada)' : o.titulo,
                subtitulo: '${o.queQueda} ${o.porQue}',
              ),
          ],
          valor: _modo,
          onChanged: _cambiarModo,
        ),
        const SizedBox(height: 16),
      ],
      if (refs.isEmpty)
        OutlinedButton.icon(
          onPressed: () => setState(() => _elegirModo(_modo)),
          icon: const Icon(Icons.restart_alt_rounded),
          label: const Text('Volver a mostrar las del Excel'),
        ),
      if (dudas.isEmpty && refs.isNotEmpty)
        const Padding(
          padding: EdgeInsets.only(bottom: 16),
          child: AvisoFormulario(
            icono: Icons.check_circle_outline_rounded,
            color: _verde,
            texto: 'Todo listo. Toca una actividad si quieres cambiarla.',
          ),
        ),
      if (dudas.isNotEmpty) ...[
        _TituloLista(
          'Revisa ${dudas.length == 1 ? 'esta' : 'estas ${dudas.length}'}',
          _naranjo,
          'Si no estás seguro, sigue igual: después se puede cambiar.',
        ),
        for (final e in dudas.entries)
          TarjetaDuda(
            tarea: tareas[e.key]!,
            motivo: e.value,
            habilitados: _habilitados,
            onRegistro: (k) => _cambiar(e.key, destino: (k,)),
            onEstaBien: () => _cambiar(e.key),
            onModificar: () => _corregir(e.key),
          ),
        const SizedBox(height: 12),
      ],
      if (listas > 0) ...[
        _TituloLista(
          listas == 1 ? '1 está lista' : '$listas están listas',
          _verde,
          'Toca una para cambiarla.',
        ),
        TarjetaFilas(filas: filas, verTodas: 'Ver las $listas'),
      ],
      if (h.totalReal > 0) ...[
        const SizedBox(height: 16),
        SeccionFormulario(
          titulo: 'Lo que ya se hizo',
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _conRealizado,
              onChanged: (v) => setState(() => _conRealizado = v),
              title: const Text('Cargar también lo ya realizado'),
              subtitle: Text(
                'El Excel marca ${h.totalReal} veces como realizadas. Cuentan en '
                'el avance, pero sin foto ni archivo.',
              ),
            ),
          ],
        ),
      ],
      if (avisos.isNotEmpty) ...[
        const SizedBox(height: 16),
        Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
            shape: const Border(),
            title: Text(
              'Cómo se leyó el Excel (${avisos.length})',
              style: const TextStyle(fontWeight: FontWeight.w700, color: tinta),
            ),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final a in avisos)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    a,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.35,
                      color: tintaSuave,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    ];
  }

  List<Widget> _pasoManual() => [
    _resumen(_manuales),
    if (_manuales.isEmpty)
      const Padding(
        padding: EdgeInsets.only(bottom: 16),
        child: Text(
          'Por cada actividad dices qué se hace, cada cuánto y cómo se registra. '
          'Por ejemplo: "Charla uso de EPP", mensual, con Registro de Actividad.',
          style: TextStyle(fontSize: 14, height: 1.4, color: tintaSuave),
        ),
      )
    else ...[
      if (_sinMeses > 0)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: AvisoFormulario(
            icono: Icons.event_busy_outlined,
            color: _naranjo,
            texto:
                '${_sinMeses == 1 ? 'Una actividad no tiene' : '$_sinMeses actividades no tienen'} '
                'ningún mes dentro de las fechas del programa. Toca las que '
                'dicen "Sin meses asignados" y elige cuándo se hacen.',
          ),
        ),
      TarjetaFilas(
        verTodas: 'Ver las ${_manuales.length}',
        filas: [
          for (var i = 0; i < _manuales.length; i++)
            FilaLista(
              tarea: _manuales[i],
              onTap: () => _editarManual(i),
              onQuitar: () => setState(() => _manuales.removeAt(i)),
            ),
        ],
      ),
      const SizedBox(height: 12),
    ],
    OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        backgroundColor: Colors.white,
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      onPressed: _editarManual,
      icon: const Icon(Icons.add_rounded),
      label: Text(
        _manuales.isEmpty ? 'Agregar la primera actividad' : 'Agregar otra',
      ),
    ),
  ];
}

/// "Paso 1 de 3" con su barra y la pregunta del paso.
class _Avance extends StatelessWidget {
  final int paso;
  final String titulo;
  const _Avance({required this.paso, required this.titulo});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          for (var i = 0; i < 3; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                height: 5,
                decoration: BoxDecoration(
                  color: i <= paso
                      ? AppTheme.primaryBlue
                      : const Color(0xFFD5DAE4),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ],
        ],
      ),
      const SizedBox(height: 12),
      Text(
        'Paso ${paso + 1} de 3',
        style: const TextStyle(fontSize: 13, color: tintaSuave),
      ),
      Text(
        titulo,
        style: const TextStyle(
          fontSize: 21,
          fontWeight: FontWeight.w800,
          color: tinta,
        ),
      ),
    ],
  );
}

class _TituloLista extends StatelessWidget {
  final String texto;
  final Color color;
  final String ayuda;
  const _TituloLista(this.texto, this.color, this.ayuda);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 2, bottom: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          texto,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
        Text(ayuda, style: const TextStyle(fontSize: 12.5, color: tintaSuave)),
      ],
    ),
  );
}

/// Las dos formas de armar el programa.
class _Camino extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String texto;
  final bool elegido;
  final VoidCallback onTap;
  const _Camino({
    required this.icono,
    required this.titulo,
    required this.texto,
    required this.elegido,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    const color = AppTheme.primaryBlue;
    return Semantics(
      selected: elegido,
      button: true,
      child: Material(
        color: elegido ? color.withValues(alpha: 0.06) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: elegido ? color : Colors.grey.shade300,
                width: elegido ? 1.8 : 1,
              ),
            ),
            child: Row(
              children: [
                Icon(icono, color: color, size: 26),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        titulo,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: tinta,
                        ),
                      ),
                      Text(
                        texto,
                        style: const TextStyle(fontSize: 13, color: tintaSuave),
                      ),
                    ],
                  ),
                ),
                if (elegido) const Icon(Icons.check_rounded, color: color),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
