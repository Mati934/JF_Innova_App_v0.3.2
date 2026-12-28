// Piezas visuales de las pantallas del módulo Programa de trabajo.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../domain/programa.dart';

const tinta = Color(0xFF10162B);
const tintaSuave = Color(0xFF656B80);
const tintaTenue = Color(0xFF8990A3);
const pista = Color(0xFFEEEFF3);

/// Estado del cumplimiento. Umbrales provisorios (pregunta #3 para el tío).
enum EstadoCumplimiento {
  alDia('Al día', Color(0xFF2E7D4F), Icons.check_circle_rounded),
  enRiesgo('En riesgo', Color(0xFFB7791F), Icons.warning_amber_rounded),
  atrasado('Atrasado', Color(0xFFC62828), Icons.error_rounded),
  sinVencimientos(
    'Sin vencimientos',
    Color(0xFF6B7385),
    Icons.schedule_rounded,
  );

  final String label;
  final Color color;
  final IconData icon;
  const EstadoCumplimiento(this.label, this.color, this.icon);

  /// Null = todavía no vence ninguna actividad.
  static EstadoCumplimiento de(double? v) => v == null
      ? sinVencimientos
      : v >= 0.9
      ? alDia
      : v >= 0.7
      ? enRiesgo
      : atrasado;
}

/// Chip de estado: siempre ícono + texto, nunca solo color.
class EstadoChip extends StatelessWidget {
  final EstadoCumplimiento estado;
  final bool compacto;
  const EstadoChip({super.key, required this.estado, this.compacto = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compacto ? 8 : 10,
        vertical: compacto ? 3 : 4,
      ),
      decoration: BoxDecoration(
        color: estado.color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(estado.icon, size: compacto ? 12 : 14, color: estado.color),
          const SizedBox(width: 4),
          Text(
            estado.label,
            style: TextStyle(
              color: estado.color,
              fontWeight: FontWeight.w700,
              fontSize: compacto ? 10.5 : 11.5,
            ),
          ),
        ],
      ),
    );
  }
}

/// Anillo animado con el % al centro.
class AnilloCumplimiento extends StatelessWidget {
  /// Null = sin vencimientos: anillo vacío y "—".
  final double? valor;
  final double tamano;
  final double grosor;
  final String? etiqueta;

  const AnilloCumplimiento({
    super.key,
    required this.valor,
    this.tamano = 106,
    this.grosor = 9,
    this.etiqueta,
  });

  @override
  Widget build(BuildContext context) {
    final estado = EstadoCumplimiento.de(valor);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: (valor ?? 0).clamp(0, 1).toDouble()),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => SizedBox(
        width: tamano,
        height: tamano,
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox.expand(
              child: CircularProgressIndicator(
                value: 1,
                strokeWidth: grosor,
                valueColor: const AlwaysStoppedAnimation(pista),
              ),
            ),
            SizedBox.expand(
              child: CircularProgressIndicator(
                value: v,
                strokeWidth: grosor,
                strokeCap: StrokeCap.round,
                valueColor: AlwaysStoppedAnimation(estado.color),
                backgroundColor: Colors.transparent,
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  valor == null ? '—' : '${(v * 100).round()}%',
                  style: TextStyle(
                    fontSize: tamano * 0.22,
                    fontWeight: FontWeight.w800,
                    color: tinta,
                  ),
                ),
                if (etiqueta != null)
                  Text(
                    etiqueta!,
                    style: TextStyle(
                      fontSize: tamano * 0.095,
                      fontWeight: FontWeight.w600,
                      color: tintaTenue,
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

/// Estado de un mes del programa, para la tira de 12 meses.
enum EstadoMes {
  cumplido(Color(0xFF2E7D4F), 'Cumplido'),
  parcial(Color(0xFFE0A030), 'Parcial'),
  atrasado(Color(0xFFC62828), 'Sin realizar'),
  enCurso(Color(0xFF2E6DB4), 'En curso'),
  futuro(Color(0xFFD5D9E2), 'Por venir'),
  sinActividades(Color(0x00000000), 'Sin actividades');

  final Color color;
  final String label;
  const EstadoMes(this.color, this.label);

  static EstadoMes de(int plan, num real, int mes, int mesActual) {
    if (plan == 0) return sinActividades;
    if (mes > mesActual) return futuro;
    if (mes == mesActual) return real >= plan ? cumplido : enCurso;
    if (real >= plan) return cumplido;
    return real > 0 ? parcial : atrasado;
  }
}

/// Un cuadrito por mes del período, con su estado. Toque largo: tooltip.
class TiraMeses extends StatelessWidget {
  final List<int> plan;
  final List<num> real;
  final int mesActual;

  /// Clave del primer mes ([claveMes]), para los nombres.
  final int claveInicio;
  final double alto;

  /// Si se indica, cada mes se puede tocar (y [seleccionado] se resalta).
  final ValueChanged<int>? onTap;
  final int? seleccionado;

  const TiraMeses({
    super.key,
    required this.plan,
    required this.real,
    required this.mesActual,
    required this.claveInicio,
    this.alto = 22,
    this.onTap,
    this.seleccionado,
  });

  @override
  Widget build(BuildContext context) {
    final n = plan.length;
    return Row(
      children: [
        for (var i = 0; i < n; i++)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(
                right: i == n - 1 ? 0 : (n > 14 ? 2 : 3),
              ),
              child: _celda(i),
            ),
          ),
      ],
    );
  }

  Widget _celda(int i) {
    final estado = EstadoMes.de(plan[i], real[i], i, mesActual);
    final esActual = i == mesActual;
    final sel = seleccionado == i;
    final clave = claveInicio + i;
    final celda = Tooltip(
      message: plan[i] == 0
          ? '${nombreMes(clave)}: sin actividades'
          : '${nombreMes(clave)}: ${cifra(real[i])} de ${plan[i]} · ${estado.label}',
      child: Column(
        children: [
          Container(
            height: alto,
            decoration: BoxDecoration(
              color: estado == EstadoMes.sinActividades
                  ? null
                  : estado.color.withValues(
                      alpha: estado == EstadoMes.futuro ? 1 : 0.9,
                    ),
              borderRadius: BorderRadius.circular(4),
              border: sel
                  ? Border.all(color: tinta, width: 2.5)
                  : estado == EstadoMes.sinActividades
                  ? Border.all(color: pista, width: 1.5)
                  : esActual
                  ? Border.all(color: tinta, width: 1.5)
                  : null,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            mesesCortos[clave % 12].substring(0, 1),
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: esActual || sel ? FontWeight.w800 : FontWeight.w500,
              color: esActual || sel ? tinta : tintaTenue,
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return celda;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onTap!(i),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: celda,
      ),
    );
  }
}

/// Leyenda de la tira de meses.
class LeyendaMeses extends StatelessWidget {
  const LeyendaMeses({super.key});

  @override
  Widget build(BuildContext context) {
    const items = [
      EstadoMes.cumplido,
      EstadoMes.parcial,
      EstadoMes.atrasado,
      EstadoMes.enCurso,
      EstadoMes.futuro,
    ];
    return Wrap(
      spacing: 12,
      runSpacing: 6,
      children: [
        for (final e in items)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: e.color,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                e.label,
                style: const TextStyle(fontSize: 11, color: tintaSuave),
              ),
            ],
          ),
      ],
    );
  }
}

/// Barras por mes: planificado (barra clara de fondo) y realizado (barra
/// llena encima). Misma escala, un solo eje. Tocar una barra muestra el
/// detalle del mes.
class BarrasMensuales extends StatefulWidget {
  final List<int> plan;
  final List<num> real;
  final int mesActual;
  final int claveInicio;
  final double alto;

  const BarrasMensuales({
    super.key,
    required this.plan,
    required this.real,
    required this.mesActual,
    required this.claveInicio,
    this.alto = 96,
  });

  @override
  State<BarrasMensuales> createState() => _BarrasMensualesState();
}

class _BarrasMensualesState extends State<BarrasMensuales> {
  int? _seleccionado;

  @override
  Widget build(BuildContext context) {
    final n = widget.plan.length;
    final maximo = widget.plan.fold<int>(1, (a, b) => a > b ? a : b);
    // mesActual es -1 en un programa que todavía no empieza.
    final sel = (_seleccionado ?? widget.mesActual).clamp(0, n - 1);
    final p = widget.plan[sel];
    final r = widget.real[sel];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '${nombreMes(widget.claveInicio + sel)}  ',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: tinta,
                ),
              ),
              TextSpan(
                text: p == 0
                    ? 'sin actividades'
                    : '${cifra(r)} de $p realizadas'
                          '${sel > widget.mesActual ? ' (por venir)' : ''}',
                style: const TextStyle(color: tintaSuave),
              ),
            ],
          ),
          style: const TextStyle(fontSize: 12.5),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: widget.alto,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var m = 0; m < n; m++)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _seleccionado = m),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: n > 14 ? 1.5 : 2.5,
                      ),
                      child: _barra(m, maximo, m == sel),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            for (var m = 0; m < n; m++)
              Expanded(
                child: Text(
                  mesesCortos[(widget.claveInicio + m) % 12].substring(0, 1),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: m == sel ? FontWeight.w800 : FontWeight.w500,
                    color: m == sel ? tinta : tintaTenue,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _barra(int m, int maximo, bool seleccionado) {
    final plan = widget.plan[m];
    final real = widget.real[m] > plan ? plan : widget.real[m];
    final hPlan = plan / maximo;
    final hReal = real / maximo;
    final pasado = m < widget.mesActual;
    final colorReal = pasado && real < plan
        ? const Color(0xFFE0A030)
        : const Color(0xFF2E6DB4);
    return LayoutBuilder(
      builder: (context, c) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: 500 + m * 40),
        curve: Curves.easeOutCubic,
        builder: (context, t, _) => Stack(
          alignment: Alignment.bottomCenter,
          children: [
            if (plan > 0)
              Container(
                height: c.maxHeight * hPlan * t,
                decoration: BoxDecoration(
                  color: seleccionado
                      ? const Color(0xFFCFD8E8)
                      : const Color(0xFFE4E8F0),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(4),
                  ),
                ),
              ),
            if (real > 0)
              Container(
                height: c.maxHeight * hReal * t,
                decoration: BoxDecoration(
                  color: colorReal,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(4),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Leyenda de las barras.
class LeyendaBarras extends StatelessWidget {
  const LeyendaBarras({super.key});

  Widget _item(Color c, String t) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: c,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
      const SizedBox(width: 4),
      Text(t, style: const TextStyle(fontSize: 11, color: tintaSuave)),
    ],
  );

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 12,
    children: [
      _item(const Color(0xFFE4E8F0), 'Planificado'),
      _item(const Color(0xFF2E6DB4), 'Realizado'),
      _item(const Color(0xFFE0A030), 'Realizado incompleto'),
    ],
  );
}

/// Avatar con las iniciales del cliente.
class AvatarCliente extends StatelessWidget {
  final Programa programa;
  final double tamano;
  const AvatarCliente({super.key, required this.programa, this.tamano = 44});

  static const _colores = [
    Color(0xFF2E6DB4),
    Color(0xFF7A4FB3),
    Color(0xFF00897B),
    Color(0xFFB4532E),
    Color(0xFF5B6B2E),
    Color(0xFF8E3B6E),
  ];

  static Color colorDe(String clave) =>
      _colores[clave.codeUnits.fold(0, (a, b) => a + b) % _colores.length];

  @override
  Widget build(BuildContext context) {
    final color = colorDe(programa.clienteNombre);
    return Container(
      width: tamano,
      height: tamano,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(tamano * 0.3),
      ),
      child: Text(
        programa.iniciales,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w800,
          fontSize: tamano * 0.34,
        ),
      ),
    );
  }
}

/// Mensaje breve al pie de la pantalla.
void mostrarMensaje(BuildContext context, String texto, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(texto),
        behavior: SnackBarBehavior.floating,
        backgroundColor: error ? const Color(0xFFC62828) : null,
      ),
    );
}

/// Bloqueo cuando no hay internet (el módulo es solo online).
class SinConexion extends StatelessWidget {
  final VoidCallback onReintentar;
  const SinConexion({super.key, required this.onReintentar});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.wifi_off_rounded, size: 56, color: tintaTenue),
          const SizedBox(height: 12),
          const Text(
            'Sin conexión',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: tinta,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Los programas de trabajo necesitan internet para cargarse y guardarse.',
            textAlign: TextAlign.center,
            style: TextStyle(color: tintaSuave),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: onReintentar,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Reintentar'),
          ),
        ],
      ),
    ),
  );
}

/// Error con botón de reintento.
class ErrorCarga extends StatelessWidget {
  final String mensaje;
  final VoidCallback onReintentar;
  const ErrorCarga({
    super.key,
    required this.mensaje,
    required this.onReintentar,
  });

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 52,
            color: Color(0xFFC62828),
          ),
          const SizedBox(height: 12),
          Text(
            mensaje,
            textAlign: TextAlign.center,
            style: const TextStyle(color: tinta),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: onReintentar,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Reintentar'),
          ),
        ],
      ),
    ),
  );
}

/// Período del programa: dos fechas (inicio y término) que se tocan para
/// cambiarlas, con el total de meses y el error si no es válido.
class SelectorPeriodo extends StatelessWidget {
  final DateTime inicio;
  final DateTime fin;
  final void Function(DateTime inicio, DateTime fin) onCambio;
  const SelectorPeriodo({
    super.key,
    required this.inicio,
    required this.fin,
    required this.onCambio,
  });

  Future<void> _elegir(BuildContext context, bool esInicio) async {
    final actual = esInicio ? inicio : fin;
    final d = await showDatePicker(
      context: context,
      initialDate: actual,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: esInicio ? 'Inicio del programa' : 'Término del programa',
    );
    if (d == null) return;
    if (esInicio) {
      // Si el término queda antes, se corre para mantener la duración.
      final dur = fin.difference(inicio);
      onCambio(d, fin.isAfter(d) ? fin : d.add(dur));
    } else {
      onCambio(inicio, d);
    }
  }

  @override
  Widget build(BuildContext context) {
    final error = validarPeriodo(inicio, fin);
    final meses = claveDe(fin) - claveDe(inicio) + 1;
    Widget caja(String titulo, DateTime d, bool esInicio) => Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _elegir(context, esInicio),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFF6F7FA),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E5EC)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titulo,
                style: const TextStyle(fontSize: 11.5, color: tintaSuave),
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  const Icon(Icons.event_outlined, size: 16, color: tinta),
                  const SizedBox(width: 6),
                  // Con letra grande en el teléfono se achica en vez de cortarse.
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        fechaCorta(d),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: tinta,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            caja('Inicio', inicio, true),
            const SizedBox(width: 10),
            caja('Término', fin, false),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          error ??
              '$meses meses: ${nombreMes(claveDe(inicio)).toLowerCase()} a '
                  '${nombreMes(claveDe(fin)).toLowerCase()}.',
          style: TextStyle(
            fontSize: 12,
            color: error == null ? tintaSuave : const Color(0xFFC62828),
          ),
        ),
      ],
    );
  }
}

/// Superficie tocable del módulo: al apretar se achica apenas y se tiñe del
/// [color] de lo que se toca (en vez del gris de siempre), con un toque
/// háptico suave.
class Pulsable extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final Color color;
  final Color fondo;
  final BorderRadius borderRadius;

  /// Cuánto se achica al apretar (1 = nada).
  final double escala;
  const Pulsable({
    super.key,
    required this.child,
    required this.onTap,
    required this.color,
    this.fondo = Colors.transparent,
    this.borderRadius = BorderRadius.zero,
    this.escala = 0.97,
  });

  @override
  State<Pulsable> createState() => _PulsableState();
}

class _PulsableState extends State<Pulsable> {
  bool _apretado = false;

  @override
  Widget build(BuildContext context) => AnimatedScale(
    scale: _apretado ? widget.escala : 1,
    duration: Duration(milliseconds: _apretado ? 90 : 220),
    curve: _apretado ? Curves.easeOut : Curves.easeOutBack,
    child: Material(
      color: widget.fondo,
      borderRadius: widget.borderRadius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: widget.borderRadius,
        splashColor: widget.color.withValues(alpha: 0.16),
        highlightColor: widget.color.withValues(alpha: 0.08),
        onHighlightChanged: (v) {
          if (mounted && v != _apretado) setState(() => _apretado = v);
        },
        onTap: () {
          HapticFeedback.selectionClick();
          widget.onTap();
        },
        child: widget.child,
      ),
    ),
  );
}

/// El detalle de una actividad ordenado: áreas como fichas, peligros como
/// lista y el resto como "etiqueta: valor". Las listas largas se acortan con
/// "Ver todo". Reemplaza mostrar el texto entero en una sola etiqueta.
class DetalleActividad extends StatefulWidget {
  final String detalle;
  const DetalleActividad({super.key, required this.detalle});

  @override
  State<DetalleActividad> createState() => _DetalleActividadState();
}

class _DetalleActividadState extends State<DetalleActividad> {
  static const _maxAreas = 6;
  static const _maxPeligros = 3;
  bool _todo = false;

  @override
  Widget build(BuildContext context) {
    final secciones = seccionesDetalle(widget.detalle);
    if (secciones.isEmpty) return const SizedBox.shrink();
    final areas = secciones.where((s) => s.esArea).expand((s) => s.valores);
    final dondeAplica = areas.isNotEmpty;
    final hayMas = secciones.any(
      (s) =>
          (s.esArea && s.valores.length > _maxAreas) ||
          (s.esPeligro && s.valores.length > _maxPeligros),
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF6F7FA),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                dondeAplica ? Icons.place_outlined : Icons.notes_rounded,
                size: 16,
                color: tintaSuave,
              ),
              const SizedBox(width: 6),
              Text(
                dondeAplica ? 'Dónde aplica' : 'Detalle',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: tinta,
                ),
              ),
            ],
          ),
          if (areas.length > 1) ...[
            const SizedBox(height: 2),
            Text(
              'Aparece en ${areas.length} áreas.',
              style: const TextStyle(fontSize: 11.5, color: tintaSuave),
            ),
          ],
          for (final s in secciones) ...[
            const SizedBox(height: 10),
            if (s.esArea)
              _areas(s)
            else if (s.esPeligro)
              _peligros(s)
            else if (s.etiqueta.isEmpty)
              Text(
                s.valores.join(),
                style: const TextStyle(
                  fontSize: 12.5,
                  color: tinta,
                  height: 1.35,
                ),
              )
            else
              _campo(s),
          ],
          if (hayMas)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => setState(() => _todo = !_todo),
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(_todo ? 'Ver menos' : 'Ver todo'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _titulo(SeccionDetalle s) => Text(
    s.valores.length > 1
        ? '${s.etiqueta.toUpperCase()} · ${s.valores.length}'
        : s.etiqueta.toUpperCase(),
    style: const TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.4,
      color: tintaTenue,
    ),
  );

  Widget _areas(SeccionDetalle s) {
    final visibles = _todo ? s.valores : s.valores.take(_maxAreas).toList();
    final resto = s.valores.length - visibles.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _titulo(s),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final a in visibles) _ficha(a),
            if (resto > 0) _ficha('+$resto más', tenue: true),
          ],
        ),
      ],
    );
  }

  Widget _ficha(String texto, {bool tenue = false}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: const Color(0xFFE6E8EE)),
    ),
    child: Text(
      texto,
      style: TextStyle(fontSize: 12, color: tenue ? tintaSuave : tinta),
    ),
  );

  Widget _peligros(SeccionDetalle s) {
    final visibles = _todo ? s.valores : s.valores.take(_maxPeligros).toList();
    final resto = s.valores.length - visibles.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _titulo(s),
        const SizedBox(height: 4),
        for (final p in visibles)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.warning_amber_rounded,
                    size: 14,
                    color: Color(0xFFB7791F),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    p,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: tinta,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (resto > 0)
          Padding(
            padding: const EdgeInsets.only(top: 4, left: 20),
            child: Text(
              'y $resto más',
              style: const TextStyle(fontSize: 12, color: tintaSuave),
            ),
          ),
      ],
    );
  }

  Widget _campo(SeccionDetalle s) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _titulo(SeccionDetalle(s.etiqueta, const [''])),
      const SizedBox(height: 2),
      Text(
        s.valores.join(),
        style: const TextStyle(fontSize: 12.5, color: tinta, height: 1.3),
      ),
    ],
  );
}
