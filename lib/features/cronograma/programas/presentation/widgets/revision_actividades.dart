// Lista de actividades antes de guardarlas: la usan los dos caminos para
// crear un programa (Excel y a mano). Primero las dudosas, con su corrección
// ahí mismo, y después las que están listas.

import 'package:flutter/material.dart';

import '../../../../../shared/widgets/campo_seleccion.dart';
import '../../../../../shared/widgets/formulario_ui.dart';
import '../../domain/programa.dart';
import '../screens/programa_detalle_screen.dart' show IconoCierre, IconoGrupo;
import 'widgets_programa.dart';

const _atencion = Color(0xFF8A5A12);

/// "Todos los meses · Foto o archivo".
String resumenActividad(TareaPrograma t) => [
  cuandoToca(t.plan, t.claveInicio, t.frecuencia),
  nombreRegistro(t.tipoCierre == TipoCierre.modulo ? t.moduloKey : null),
].join(' · ');

/// Registros que se ofrecen: los de la empresa y el que ya tenga la
/// actividad. Foto o archivo siempre.
List<OpcionSeleccion<String?>> opcionesRegistro(
  Set<String>? habilitados,
  String? actual,
) => [
  OpcionSeleccion(
    valor: null,
    titulo: fotoOArchivo,
    subtitulo: paraQueSirve(null),
  ),
  for (final k in destinosPrograma.keys)
    if (habilitados == null || habilitados.contains(k) || k == actual)
      OpcionSeleccion(
        valor: k,
        titulo: nombreRegistro(k),
        subtitulo: habilitados == null || habilitados.contains(k)
            ? paraQueSirve(k)
            : 'Tu empresa no lo tiene: se cerrará con foto o archivo.',
      ),
];

/// Actividad dudosa: por qué, cómo se registra y las dos salidas.
class TarjetaDuda extends StatelessWidget {
  final TareaPrograma tarea;
  final String motivo;
  final Set<String>? habilitados;
  final ValueChanged<String?> onRegistro;
  final VoidCallback onEstaBien;
  final VoidCallback onModificar;
  const TarjetaDuda({
    super.key,
    required this.tarea,
    required this.motivo,
    required this.habilitados,
    required this.onRegistro,
    required this.onEstaBien,
    required this.onModificar,
  });

  @override
  Widget build(BuildContext context) {
    final t = tarea;
    final registro = t.tipoCierre == TipoCierre.modulo ? t.moduloKey : null;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE7C98F)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            t.nombre,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: tinta,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            motivo,
            style: const TextStyle(
              fontSize: 13,
              height: 1.3,
              fontWeight: FontWeight.w600,
              color: _atencion,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${t.tipo.etiqueta} · '
            '${cuandoToca(t.plan, t.claveInicio, t.frecuencia)}',
            style: const TextStyle(fontSize: 12.5, color: tintaSuave),
          ),
          const SizedBox(height: 12),
          CampoSeleccion<String?>(
            etiqueta: '¿Cómo se registra?',
            icono: Icons.fact_check_outlined,
            opciones: opcionesRegistro(habilitados, registro),
            valor: registro,
            onChanged: onRegistro,
          ),
          const SizedBox(height: 4),
          Wrap(
            alignment: WrapAlignment.end,
            children: [
              TextButton(
                onPressed: onModificar,
                child: const Text('Cambiar más'),
              ),
              TextButton(
                onPressed: onEstaBien,
                child: const Text('Está bien así'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Actividad lista: qué es, cuándo toca y cómo se registra.
class FilaLista extends StatelessWidget {
  final TareaPrograma tarea;
  final bool sangria;
  final VoidCallback onTap;

  /// Null: no se puede quitar desde la fila.
  final VoidCallback? onQuitar;
  const FilaLista({
    super.key,
    required this.tarea,
    required this.onTap,
    this.sangria = false,
    this.onQuitar,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: EdgeInsets.fromLTRB(sangria ? 30 : 14, 11, 4, 11),
      child: Row(
        children: [
          IconoCierre(tarea: tarea, tamano: 34),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tarea.nombre,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: tinta,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  resumenActividad(tarea),
                  style: const TextStyle(fontSize: 12.5, color: tintaSuave),
                ),
              ],
            ),
          ),
          if (onQuitar != null)
            IconButton(
              tooltip: 'Quitar',
              onPressed: onQuitar,
              icon: const Icon(Icons.close_rounded, color: tintaSuave),
            )
          else
            const Padding(
              padding: EdgeInsets.only(left: 4, right: 10),
              child: Icon(Icons.edit_outlined, size: 18, color: tintaTenue),
            ),
        ],
      ),
    ),
  );
}

/// Fila del Excel que junta varias acciones: se ve como un título con sus
/// acciones debajo.
class CabeceraJuntas extends StatelessWidget {
  final String nombre;
  final int cantidad;

  /// Null: en esta forma de carga no se puede juntar.
  final VoidCallback? onJuntar;
  const CabeceraJuntas({
    super.key,
    required this.nombre,
    required this.cantidad,
    required this.onJuntar,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 12, 6, 4),
    child: Row(
      children: [
        const IconoGrupo(tamano: 30, color: Color(0xFF2E6DB4)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                nombre,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: tinta,
                ),
              ),
              Text(
                'Grupo de $cantidad ${cantidad == 1 ? 'actividad' : 'actividades'}',
                style: const TextStyle(fontSize: 12.5, color: tintaSuave),
              ),
            ],
          ),
        ),
        if (onJuntar != null)
          TextButton(onPressed: onJuntar, child: const Text('Dejar como una')),
      ],
    ),
  );
}

/// Tarjeta blanca con las filas separadas por una línea; si son muchas
/// muestra las primeras.
class TarjetaFilas extends StatefulWidget {
  final List<Widget> filas;

  /// Texto del botón que muestra el resto.
  final String verTodas;
  const TarjetaFilas({super.key, required this.filas, required this.verTodas});

  @override
  State<TarjetaFilas> createState() => _TarjetaFilasState();
}

class _TarjetaFilasState extends State<TarjetaFilas> {
  static const _primeras = 6;
  bool _todas = false;

  @override
  Widget build(BuildContext context) {
    final corta = !_todas && widget.filas.length > _primeras + 2;
    final filas = corta ? widget.filas.take(_primeras).toList() : widget.filas;
    return Material(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < filas.length; i++) ...[
            if (i > 0) Divider(height: 1, color: Colors.grey.shade200),
            filas[i],
          ],
          if (corta) ...[
            Divider(height: 1, color: Colors.grey.shade200),
            TextButton(
              onPressed: () => setState(() => _todas = true),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(widget.verTodas),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Lo que se corrigió de una actividad del Excel. [quitar]: no se carga.
class CorreccionActividad {
  final String nombre;
  final TipoActividad tipo;
  final String? registro;
  final bool quitar;
  const CorreccionActividad({
    required this.nombre,
    required this.tipo,
    required this.registro,
    this.quitar = false,
  });
}

Future<CorreccionActividad?> corregirActividad(
  BuildContext context, {
  required TareaPrograma tarea,
  required Set<String>? habilitados,
}) => showModalBottomSheet<CorreccionActividad>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  backgroundColor: Colors.white,
  builder: (_) => _CorregirSheet(tarea: tarea, habilitados: habilitados),
);

class _CorregirSheet extends StatefulWidget {
  final TareaPrograma tarea;
  final Set<String>? habilitados;
  const _CorregirSheet({required this.tarea, required this.habilitados});

  @override
  State<_CorregirSheet> createState() => _CorregirSheetState();
}

class _CorregirSheetState extends State<_CorregirSheet> {
  late final _nombre = TextEditingController(text: widget.tarea.nombre);
  late TipoActividad _tipo = widget.tarea.tipo;
  late String? _registro = widget.tarea.tipoCierre == TipoCierre.modulo
      ? widget.tarea.moduloKey
      : null;

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  void _salir({bool quitar = false}) => Navigator.pop(
    context,
    CorreccionActividad(
      nombre: _nombre.text.trim(),
      tipo: _tipo,
      registro: _registro,
      quitar: quitar,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final t = widget.tarea;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          16 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Corregir actividad',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: tinta,
              ),
            ),
            const SizedBox(height: 16),
            CampoTexto(
              etiqueta: '¿Qué se hace?',
              controller: _nombre,
              maxLines: 4,
              minLines: 1,
              mayusculas: TextCapitalization.sentences,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            CampoSeleccion<TipoActividad>(
              etiqueta: 'Tipo',
              icono: Icons.label_outline_rounded,
              opciones: [
                for (final x in TipoActividad.values)
                  OpcionSeleccion(valor: x, titulo: x.etiqueta),
              ],
              valor: _tipo,
              onChanged: (v) => setState(() => _tipo = v),
            ),
            const SizedBox(height: 12),
            CampoSeleccion<String?>(
              etiqueta: '¿Cómo se registra?',
              icono: Icons.fact_check_outlined,
              opciones: opcionesRegistro(widget.habilitados, _registro),
              valor: _registro,
              onChanged: (v) => setState(() => _registro = v),
            ),
            const SizedBox(height: 12),
            Text(
              '${cuandoToca(t.plan, t.claveInicio, t.frecuencia)}. Los meses '
              'vienen del Excel; se pueden cambiar cuando el programa ya esté '
              'creado.',
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.35,
                color: tintaSuave,
              ),
            ),
            const SizedBox(height: 18),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: _nombre.text.trim().isEmpty ? null : () => _salir(),
              child: const Text('Guardar corrección'),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => _salir(quitar: true),
              child: const Text('No cargar esta actividad'),
            ),
          ],
        ),
      ),
    );
  }
}
