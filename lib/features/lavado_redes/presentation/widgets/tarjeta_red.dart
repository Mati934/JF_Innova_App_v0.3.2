import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../shared/widgets/campo_seleccion.dart';
import '../../../../shared/widgets/formulario_ui.dart';
import '../../domain/lavado_redes_models.dart';
import '../controllers/lavado_redes_form_controller.dart';

const _color = kLavadoRedesColor;
final _soloNumeros = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))];
const _tecladoNumero = TextInputType.numberWithOptions(decimal: true);

/// Una red de la ficha. Lo que cambia siempre (jaula y código) está a la
/// vista; el tipo, el lavado y las medidas van resumidos en una línea y se
/// abren con "Cambiar", porque las redes suelen ser iguales.
class TarjetaRed extends StatefulWidget {
  final LavadoRedesFormController ctrl;
  final RedLavada red;
  final int numero;
  final bool detalleAbierto;
  final VoidCallback onQuitar;

  const TarjetaRed({
    super.key,
    required this.ctrl,
    required this.red,
    required this.numero,
    required this.detalleAbierto,
    required this.onQuitar,
  });

  @override
  State<TarjetaRed> createState() => _TarjetaRedState();
}

class _TarjetaRedState extends State<TarjetaRed> {
  RedLavada get r => widget.red;

  late bool _abierto =
      widget.detalleAbierto || r.m2 == null || r.tipo == TipoRed.otra;
  late final _jaula = TextEditingController(text: r.jaula);
  late final _codigo = TextEditingController(text: r.codigo);
  late final _ancho = TextEditingController(text: numeroEditable(r.ancho));
  late final _paredes = TextEditingController(text: '${r.paredes ?? ''}');
  late final _prof = TextEditingController(text: numeroEditable(r.profundidad));
  late final _m2 = TextEditingController(text: numeroEditable(r.m2Manual));

  @override
  void dispose() {
    for (final c in [_jaula, _codigo, _ancho, _paredes, _prof, _m2]) {
      c.dispose();
    }
    super.dispose();
  }

  void _editar(VoidCallback cambio, {bool cambiaRed = false}) =>
      widget.ctrl.editarRed(r, cambio, cambiaRed: cambiaRed);

  void _cambiarTipo(String tipo) {
    _editar(() => r.cambiarTipo(tipo), cambiaRed: true);
    _ancho.text = numeroEditable(r.ancho);
    _paredes.text = '${r.paredes ?? ''}';
    _prof.text = numeroEditable(r.profundidad);
    _m2.clear();
  }

  Widget _numero(
    String etiqueta,
    TextEditingController c,
    ValueChanged<String> onChanged, {
    bool entero = false,
  }) => Expanded(
    child: CampoTexto(
      etiqueta: etiqueta,
      controller: c,
      color: _color,
      teclado: entero ? TextInputType.number : _tecladoNumero,
      formateadores: entero
          ? [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(3),
            ]
          : _soloNumeros,
      onChanged: onChanged,
    ),
  );

  Widget _otro(String etiqueta, String inicial, ValueChanged<String> set) =>
      Padding(
        padding: const EdgeInsets.only(top: 10),
        child: CampoTexto(
          etiqueta: etiqueta,
          valorInicial: inicial,
          color: _color,
          mayusculas: TextCapitalization.sentences,
          onChanged: (v) => _editar(() => set(v)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    // El código puede ponerlo la app (al elegir el centro o la jaula).
    if (_codigo.text != r.codigo) _codigo.text = r.codigo;
    final m2 = r.m2;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      decoration: BoxDecoration(
        color: _color.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Red ${widget.numero}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                m2 == null ? 'Sin m²' : '${formatoNumero(m2)} m²',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: m2 == null ? Colors.orange.shade800 : _color,
                ),
              ),
              IconButton(
                tooltip: 'Quitar red ${widget.numero}',
                onPressed: widget.onQuitar,
                icon: Icon(Icons.delete_outline, color: Colors.grey.shade600),
              ),
            ],
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 2,
                child: CampoTexto(
                  etiqueta: 'Jaula',
                  controller: _jaula,
                  color: _color,
                  mayusculas: TextCapitalization.characters,
                  onChanged: (v) => _editar(() => r.jaula = v, cambiaRed: true),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 3,
                child: CampoTexto(
                  etiqueta: 'Código de la red',
                  controller: _codigo,
                  color: _color,
                  mayusculas: TextCapitalization.characters,
                  onChanged: (v) => _editar(() {
                    r.codigo = v;
                    r.codigoSugerido = false;
                  }),
                ),
              ),
            ],
          ),
          if (r.codigoSugerido)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 2),
              child: Text(
                'Código de la última vez en esta jaula. Cámbialo si pusieron '
                'otra red.',
                style: TextStyle(fontSize: 12.5, color: Colors.grey.shade700),
              ),
            ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  [
                    r.nombreCompleto,
                    r.nombreMetodo,
                    if (r.medidas.isNotEmpty) r.medidas,
                  ].join(' · '),
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade800),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(foregroundColor: _color),
                onPressed: () => setState(() => _abierto = !_abierto),
                child: Text(_abierto ? 'Listo' : 'Cambiar'),
              ),
            ],
          ),
          if (_abierto) ..._detalle(),
        ],
      ),
    );
  }

  List<Widget> _detalle() => [
    CampoSeleccion<String>(
      etiqueta: 'Tipo de red',
      icono: Icons.grid_4x4_rounded,
      color: _color,
      valor: r.tipo,
      opciones: [
        for (final e in TipoRed.nombres.entries)
          OpcionSeleccion(valor: e.key, titulo: e.value),
      ],
      onChanged: _cambiarTipo,
    ),
    if (r.tipo == TipoRed.otra)
      _otro('¿Qué tipo de red?', r.tipoOtro, (v) => r.tipoOtro = v),
    if (r.tipo == TipoRed.lobera) ...[
      const SizedBox(height: 10),
      CampoSeleccion<String>(
        etiqueta: 'Parte de la lobera',
        icono: Icons.crop_square_rounded,
        color: _color,
        valor: r.parte,
        opciones: [
          for (final e in ParteRed.nombres.entries)
            OpcionSeleccion(valor: e.key, titulo: e.value),
        ],
        onChanged: (v) => _editar(() => r.parte = v, cambiaRed: true),
      ),
      if (r.parte == ParteRed.otra)
        _otro('¿Qué parte?', r.parteOtra, (v) => r.parteOtra = v),
    ],
    const SizedBox(height: 12),
    const RotuloFormulario('Lavado con'),
    SegmentosFormulario<String>(
      color: _color,
      valor: r.metodo,
      opciones: [
        for (final e in MetodoLavado.nombres.entries)
          (
            e.key,
            e.value,
            switch (e.key) {
              MetodoLavado.disco => Icons.album_outlined,
              MetodoLavado.otro => Icons.more_horiz,
              _ => Icons.water_drop_outlined,
            },
          ),
      ],
      onChanged: (v) => _editar(() => r.metodo = v),
    ),
    if (r.metodo == MetodoLavado.otro)
      _otro('¿Con qué se lavó?', r.metodoOtro, (v) => r.metodoOtro = v),
    const SizedBox(height: 12),
    if (r.aMano) ...[
      Row(
        children: [
          _numero(
            'm² lavados',
            _m2,
            (v) => _editar(() => r.m2Manual = parseNumero(v)),
          ),
        ],
      ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          style: TextButton.styleFrom(foregroundColor: _color),
          onPressed: () {
            _m2.clear();
            _editar(
              () => r
                ..aMano = false
                ..m2Manual = null,
            );
          },
          child: const Text('Calcular con las medidas'),
        ),
      ),
    ] else ...[
      const RotuloFormulario('Medidas en metros'),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _numero(
            'Ancho',
            _ancho,
            (v) => _editar(() => r.ancho = parseNumero(v)),
          ),
          const SizedBox(width: 8),
          _numero(
            'Paredes',
            _paredes,
            (v) => _editar(() => r.paredes = parseNumero(v)?.toInt()),
            entero: true,
          ),
          const SizedBox(width: 8),
          _numero(
            'Prof.',
            _prof,
            (v) => _editar(() => r.profundidad = parseNumero(v)),
          ),
        ],
      ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          style: TextButton.styleFrom(foregroundColor: _color),
          onPressed: () {
            final actual = r.m2Calculado;
            _m2.text = numeroEditable(actual);
            _editar(
              () => r
                ..aMano = true
                ..m2Manual = actual,
            );
          },
          child: const Text('Escribir los m² a mano'),
        ),
      ),
    ],
  ];
}
