// Piezas del estilo actual de formularios (ver docs/ACTUALIZAR_INTERFAZ.md):
// sección, rótulo, segmentos, aviso, campo de texto y campo que se toca
// (fecha u hora). Van con [CampoSeleccion] (campo_seleccion.dart).

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';

/// Bloque blanco con borde suave y título en el color del módulo.
/// Una sección por tema. [icono] y [accion] (ej. botón "Agregar") son
/// opcionales.
class SeccionFormulario extends StatelessWidget {
  final String titulo;
  final List<Widget> children;
  final IconData? icono;
  final Color color;

  /// Texto chico bajo el título (ej. "3 integrantes").
  final String? subtitulo;

  /// Widget a la derecha del título.
  final Widget? accion;
  final EdgeInsetsGeometry margin;

  const SeccionFormulario({
    super.key,
    required this.titulo,
    required this.children,
    this.icono,
    this.color = AppTheme.primaryBlue,
    this.subtitulo,
    this.accion,
    this.margin = const EdgeInsets.only(bottom: 14),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 12),
            child: Row(
              children: [
                if (icono != null) ...[
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icono, size: 19, color: color),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        titulo,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: color,
                            ),
                      ),
                      if (subtitulo != null)
                        Text(
                          subtitulo!,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: Colors.grey.shade600,
                          ),
                        ),
                    ],
                  ),
                ),
                if (accion != null) accion!,
              ],
            ),
          ),
          ...children,
        ],
      ),
    );
  }
}

/// Rótulo chico dentro de una sección (ej. "Tipo de informe").
class RotuloFormulario extends StatelessWidget {
  final String texto;
  const RotuloFormulario(this.texto, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 2, bottom: 8),
      child: Text(
        texto,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: Colors.grey.shade600,
        ),
      ),
    );
  }
}

/// Selector de 2–3 opciones siempre visibles (botones grandes, fáciles de
/// tocar con guantes).
class SegmentosFormulario<T> extends StatelessWidget {
  final T valor;
  final List<(T, String, IconData)> opciones;
  final ValueChanged<T> onChanged;
  final Color color;

  const SegmentosFormulario({
    super.key,
    required this.valor,
    required this.opciones,
    required this.onChanged,
    this.color = AppTheme.primaryBlue,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < opciones.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: _segmento(opciones[i])),
        ],
      ],
    );
  }

  Widget _segmento((T, String, IconData) o) {
    final (v, texto, icono) = o;
    final sel = v == valor;
    return Material(
      color: sel ? color : Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => onChanged(v),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: sel ? color : Colors.grey.shade300),
          ),
          child: Column(
            children: [
              Icon(icono, size: 22, color: sel ? Colors.white : color),
              const SizedBox(height: 4),
              Text(
                texto,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: sel ? Colors.white : Colors.black87,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Aviso: fondo del color al 8 %, ícono y texto en negrita.
/// Verde = información/OK, naranjo = atención, rojo = error.
class AvisoFormulario extends StatelessWidget {
  final IconData icono;
  final Color color;
  final String texto;

  const AvisoFormulario({
    super.key,
    required this.icono,
    required this.color,
    required this.texto,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icono, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              texto,
              style: TextStyle(fontWeight: FontWeight.w600, color: color),
            ),
          ),
        ],
      ),
    );
  }
}

/// Campo de texto con el mismo aspecto que [CampoSeleccion]: fondo blanco,
/// radio 14, ícono en el color del módulo y "· opcional" en la etiqueta.
class CampoTexto extends StatelessWidget {
  final String etiqueta;
  final IconData? icono;
  final TextEditingController? controller;

  /// Solo si no hay [controller].
  final String? valorInicial;
  final ValueChanged<String>? onChanged;
  final Color color;
  final String? hint;
  final String? errorText;
  final bool opcional;
  final bool soloLectura;
  final int maxLines;
  final int? minLines;
  final TextInputType? teclado;
  final TextCapitalization mayusculas;
  final List<TextInputFormatter>? formateadores;

  const CampoTexto({
    super.key,
    required this.etiqueta,
    this.icono,
    this.controller,
    this.valorInicial,
    this.onChanged,
    this.color = AppTheme.primaryBlue,
    this.hint,
    this.errorText,
    this.opcional = false,
    this.soloLectura = false,
    this.maxLines = 1,
    this.minLines,
    this.teclado,
    this.mayusculas = TextCapitalization.none,
    this.formateadores,
  });

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder borde(Color c, [double ancho = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: c, width: ancho),
    );
    return TextFormField(
      controller: controller,
      initialValue: controller == null ? valorInicial : null,
      onChanged: onChanged,
      readOnly: soloLectura,
      maxLines: maxLines,
      minLines: minLines,
      keyboardType: teclado,
      textCapitalization: mayusculas,
      inputFormatters: formateadores,
      style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        labelText: opcional ? '$etiqueta · opcional' : etiqueta,
        labelStyle: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: Colors.grey.shade600,
        ),
        floatingLabelStyle: TextStyle(
          fontWeight: FontWeight.w700,
          color: errorText != null ? Colors.red.shade700 : color,
        ),
        hintText: hint,
        hintStyle: TextStyle(
          fontWeight: FontWeight.w400,
          color: Colors.grey.shade400,
        ),
        errorText: errorText,
        errorMaxLines: 2,
        alignLabelWithHint: maxLines > 1,
        prefixIcon: icono == null
            ? null
            : Icon(icono, size: 21, color: color.withValues(alpha: 0.85)),
        filled: true,
        fillColor: soloLectura ? Colors.grey.shade50 : Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 15,
        ),
        border: borde(Colors.grey.shade300),
        enabledBorder: borde(Colors.grey.shade300),
        focusedBorder: borde(color, 1.8),
        errorBorder: borde(Colors.red.shade300),
        focusedErrorBorder: borde(Colors.red.shade700, 1.8),
      ),
    );
  }
}

/// Campo que se toca para elegir algo (fecha, hora): mismo aspecto que
/// [CampoTexto], con el valor en grande.
class CampoToque extends StatelessWidget {
  final String etiqueta;
  final IconData icono;

  /// Null muestra [vacio] en gris.
  final String? valor;
  final String vacio;
  final VoidCallback onTap;
  final Color color;
  final bool opcional;

  const CampoToque({
    super.key,
    required this.etiqueta,
    required this.icono,
    required this.valor,
    required this.onTap,
    this.vacio = 'Elegir',
    this.color = AppTheme.primaryBlue,
    this.opcional = false,
  });

  @override
  Widget build(BuildContext context) {
    final conValor = valor != null && valor!.isNotEmpty;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: conValor
                  ? color.withValues(alpha: 0.45)
                  : Colors.grey.shade300,
              width: conValor ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(icono, size: 21, color: color.withValues(alpha: 0.85)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      opcional ? '$etiqueta · opcional' : etiqueta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      conValor ? valor! : vacio,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: conValor
                            ? FontWeight.w800
                            : FontWeight.w400,
                        color: conValor ? Colors.black87 : Colors.grey.shade400,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
