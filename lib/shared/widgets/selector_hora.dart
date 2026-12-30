import 'package:flutter/cupertino.dart' show CupertinoPicker;
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

String horaTexto(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// Hora simple: dos ruedas (hora y minutos de 5 en 5) y un botón "Ahora".
/// Trabaja con textos 'HH:mm' de 24 horas. Null si se cierra sin elegir.
///
/// Más fácil que el reloj de Material para usar con guantes o apurado; pensado
/// para reemplazarlo en los demás módulos.
Future<String?> elegirHora(
  BuildContext context, {
  required String titulo,
  String? inicial,
  Color color = AppTheme.primaryBlue,
}) => showModalBottomSheet<String>(
  context: context,
  useSafeArea: true,
  showDragHandle: true,
  // Sin arrastre: las ruedas se mueven con el mismo gesto.
  enableDrag: false,
  backgroundColor: Colors.white,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
  ),
  builder: (_) => _HojaHora(
    titulo: titulo,
    inicial: inicial ?? horaTexto(DateTime.now()),
    color: color,
  ),
);

class _HojaHora extends StatefulWidget {
  final String titulo;
  final String inicial;
  final Color color;

  const _HojaHora({
    required this.titulo,
    required this.inicial,
    required this.color,
  });

  @override
  State<_HojaHora> createState() => _HojaHoraState();
}

class _HojaHoraState extends State<_HojaHora> {
  late int _hora = int.parse(widget.inicial.split(':')[0]);
  late int _minuto = int.parse(widget.inicial.split(':')[1]);
  late final _ruedaHora = FixedExtentScrollController(initialItem: _hora);
  late final _ruedaMinuto = FixedExtentScrollController(
    initialItem: _minuto ~/ 5,
  );

  @override
  void dispose() {
    _ruedaHora.dispose();
    _ruedaMinuto.dispose();
    super.dispose();
  }

  String get _valor =>
      '${_hora.toString().padLeft(2, '0')}:${_minuto.toString().padLeft(2, '0')}';

  Widget _rueda(
    FixedExtentScrollController ctrl,
    int cantidad,
    int paso,
    ValueChanged<int> onChanged,
  ) => SizedBox(
    width: 92,
    child: CupertinoPicker.builder(
      scrollController: ctrl,
      itemExtent: 48,
      onSelectedItemChanged: (i) => onChanged((i % cantidad) * paso),
      itemBuilder: (_, i) => Center(
        child: Text(
          ((i % cantidad) * paso).toString().padLeft(2, '0'),
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontSize: 28,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.titulo,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  _valor,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: widget.color,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 180,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _rueda(
                    _ruedaHora,
                    24,
                    1,
                    // Al mover una rueda vale lo que muestran las dos.
                    (v) => setState(() {
                      _hora = v;
                      _minuto -= _minuto % 5;
                    }),
                  ),
                  const Text(
                    ':',
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
                  ),
                  _rueda(
                    _ruedaMinuto,
                    12,
                    5,
                    (v) => setState(() => _minuto = v),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                      foregroundColor: widget.color,
                    ),
                    onPressed: () =>
                        Navigator.pop(context, horaTexto(DateTime.now())),
                    child: const Text('Ahora'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                      backgroundColor: widget.color,
                    ),
                    onPressed: () => Navigator.pop(context, _valor),
                    child: const Text('Listo'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
