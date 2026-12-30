import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/nombres_parecidos.dart';
import 'formulario_ui.dart';

/// Campo escrito a mano que ofrece lo ya usado. Mientras se escribe muestra
/// hasta 4 coincidencias para tocar; al salir, si es el mismo nombre con otras
/// mayúsculas o tildes toma el existente, y si se parece mucho a uno
/// ([parecido]) pregunta "¿Quisiste decir…?".
class CampoSugerencias extends StatefulWidget {
  final String etiqueta;
  final IconData icono;
  final TextEditingController controller;
  final List<String> sugerencias;
  final ValueChanged<String> onChanged;
  final Color color;

  /// Nombre existente muy parecido al escrito, si hay duda sin resolver.
  final String? parecido;

  /// "No, es otro".
  final VoidCallback? onEsOtro;

  const CampoSugerencias({
    super.key,
    required this.etiqueta,
    required this.icono,
    required this.controller,
    required this.sugerencias,
    required this.onChanged,
    this.color = AppTheme.primaryBlue,
    this.parecido,
    this.onEsOtro,
  });

  @override
  State<CampoSugerencias> createState() => _CampoSugerenciasState();
}

class _CampoSugerenciasState extends State<CampoSugerencias> {
  bool _enFoco = false;

  void _usar(String valor) {
    widget.controller.text = valor;
    widget.onChanged(valor);
    FocusScope.of(context).unfocus();
  }

  void _alCambiarFoco(bool foco) {
    if (!mounted) return;
    setState(() => _enFoco = foco);
    if (foco) return;
    final igual = mismoNombre(widget.controller.text, widget.sugerencias);
    if (igual != null && igual != widget.controller.text) {
      widget.controller.text = igual;
      widget.onChanged(igual);
    }
  }

  List<String> get _coincidencias {
    final q = claveComparable(widget.controller.text);
    return widget.sugerencias
        .where((s) {
          final c = claveComparable(s);
          return c != q && c.contains(q);
        })
        .take(4)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final opciones = _enFoco ? _coincidencias : const <String>[];
    final parecido = _enFoco ? null : widget.parecido;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onFocusChange: _alCambiarFoco,
          child: CampoTexto(
            etiqueta: widget.etiqueta,
            icono: widget.icono,
            controller: widget.controller,
            color: widget.color,
            mayusculas: TextCapitalization.words,
            onChanged: (v) {
              widget.onChanged(v);
              setState(() {});
            },
          ),
        ),
        if (opciones.isNotEmpty)
          // En la web, tocar fuera del campo le quita el foco antes del toque.
          TextFieldTapRegion(
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Wrap(
                spacing: 8,
                children: [
                  for (final o in opciones)
                    ActionChip(
                      backgroundColor: Colors.white,
                      side: BorderSide(
                        color: widget.color.withValues(alpha: 0.45),
                      ),
                      label: Text(o),
                      onPressed: () => _usar(o),
                    ),
                ],
              ),
            ),
          ),
        if (parecido != null)
          Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            decoration: BoxDecoration(
              color: Colors.orange.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '¿Quisiste decir $parecido?',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Colors.orange.shade900,
                  ),
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: widget.color,
                      ),
                      onPressed: () => _usar(parecido),
                      child: Text('Sí, usar $parecido'),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: widget.color,
                      ),
                      onPressed: widget.onEsOtro,
                      child: const Text('No, es otro'),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}
