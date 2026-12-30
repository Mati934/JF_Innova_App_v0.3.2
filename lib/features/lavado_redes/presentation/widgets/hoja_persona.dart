import 'package:flutter/material.dart';

import '../../../../core/utils/rut_utils.dart';
import '../../../../shared/widgets/formulario_ui.dart';
import '../../domain/lavado_redes_models.dart';
import '../../domain/sugerencias_lavado.dart';

/// Pide RUT y nombre. Al completar un RUT conocido, el nombre se llena solo.
Future<PersonaSugerida?> pedirPersona(
  BuildContext context, {
  required Future<String?> Function(String rut) buscarNombre,
  required bool Function(String rut) yaEsta,
}) => showModalBottomSheet<PersonaSugerida>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  backgroundColor: Colors.white,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
  ),
  builder: (_) => _HojaPersona(buscarNombre: buscarNombre, yaEsta: yaEsta),
);

class _HojaPersona extends StatefulWidget {
  final Future<String?> Function(String rut) buscarNombre;
  final bool Function(String rut) yaEsta;
  const _HojaPersona({required this.buscarNombre, required this.yaEsta});

  @override
  State<_HojaPersona> createState() => _HojaPersonaState();
}

class _HojaPersonaState extends State<_HojaPersona> {
  final _rut = TextEditingController();
  final _nombre = TextEditingController();
  String? _errorRut;
  String? _errorNombre;

  /// Nombre puesto por la app: se cambia si cambia el RUT.
  String? _automatico;

  @override
  void dispose() {
    _rut.dispose();
    _nombre.dispose();
    super.dispose();
  }

  Future<void> _alEscribirRut(String v) async {
    setState(() => _errorRut = null);
    if (_automatico != null && _nombre.text == _automatico) {
      _nombre.clear();
      _automatico = null;
    }
    if (!RutUtils.isValid(v)) return;
    final nombre = await widget.buscarNombre(v);
    if (!mounted || nombre == null || nombre.trim().isEmpty) return;
    // Pudo seguir escribiendo mientras se buscaba.
    if (_rut.text != v || _nombre.text.trim().isNotEmpty) return;
    setState(() {
      _nombre.text = _automatico = nombre.trim();
      _errorNombre = null;
    });
  }

  void _agregar() {
    final rut = RutUtils.normalize(_rut.text);
    final nombre = _nombre.text.trim();
    setState(() {
      _errorRut = !RutUtils.isValid(rut)
          ? 'Revisa el RUT: no es válido'
          : widget.yaEsta(rut)
          ? 'Esta persona ya está en la ficha'
          : null;
      _errorNombre = nombre.isEmpty ? 'Escribe el nombre' : null;
    });
    if (_errorRut == null && _errorNombre == null) {
      Navigator.pop(context, (rut: rut, nombre: nombre));
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Agregar persona',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 16),
            CampoTexto(
              etiqueta: 'RUT',
              icono: Icons.badge_outlined,
              controller: _rut,
              color: kLavadoRedesColor,
              errorText: _errorRut,
              // Con letras: el dígito verificador puede ser K.
              teclado: TextInputType.visiblePassword,
              formateadores: [RutInputFormatter()],
              onChanged: _alEscribirRut,
            ),
            const SizedBox(height: 12),
            CampoTexto(
              etiqueta: 'Nombre',
              icono: Icons.person_outline,
              controller: _nombre,
              color: kLavadoRedesColor,
              errorText: _errorNombre,
              mayusculas: TextCapitalization.words,
              onChanged: (_) => setState(() => _errorNombre = null),
            ),
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
                backgroundColor: kLavadoRedesColor,
              ),
              onPressed: _agregar,
              child: const Text('Agregar'),
            ),
          ],
        ),
      ),
    );
  }
}
