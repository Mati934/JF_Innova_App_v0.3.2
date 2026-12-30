// Pestañas "Por hacer" y "Actividades" del detalle de un programa. Ordenan
// las actividades por lo que hay que hacer y no mes a mes; los meses de cada
// una se ven en su ficha.

import 'package:flutter/material.dart';

import '../../domain/programa.dart';
import '../screens/programa_detalle_screen.dart'
    show IconoCierre, IconoGrupo, estadoEnMes, tituloTarea;
import 'widgets_programa.dart';

const _azul = Color(0xFF2E6DB4);

typedef AbrirTarea = void Function(TareaPrograma tarea, int mes);

// --------------------------------------------------------------------- Por hacer

class PestanaPorHacer extends StatelessWidget {
  final Programa programa;
  final AbrirTarea onAbrir;
  const PestanaPorHacer({
    super.key,
    required this.programa,
    required this.onAbrir,
  });

  @override
  Widget build(BuildContext context) {
    final p = programa;
    final x = p.porHacer;
    final rojo = EstadoCumplimiento.atrasado.color;
    final verde = EstadoCumplimiento.alDia.color;
    final nada = x.atrasadas.isEmpty && x.ahora.isEmpty;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        if (nada)
          _NadaPendiente(
            texto: p.mesActual < 0
                ? 'El programa todavía no comienza.'
                : p.terminado
                ? 'Programa terminado, sin actividades pendientes.'
                : 'No hay nada pendiente por ahora.',
          ),
        if (x.atrasadas.isNotEmpty) ...[
          _Titulo('Atrasadas', x.atrasadas.length, rojo),
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: Text(
              'Quedaron sin hacer en meses anteriores. Se pueden hacer igual.',
              style: TextStyle(fontSize: 12.5, color: tintaSuave),
            ),
          ),
          for (final (t, m) in x.atrasadas)
            _TarjetaAccion(
              tarea: t,
              grupo: p.grupoDe(t)?.nombre,
              color: rojo,
              icono: Icons.error_rounded,
              estado: _textoFaltan(t),
              onTap: () => onAbrir(t, m),
            ),
          const SizedBox(height: 12),
        ],
        if (x.ahora.isNotEmpty) ...[
          _Titulo(
            p.terminado ? 'Quedaron pendientes' : 'Para hacer ahora',
            x.ahora.length,
            _azul,
          ),
          const SizedBox(height: 4),
          for (final (t, m) in x.ahora)
            _TarjetaAccion(
              tarea: t,
              grupo: p.grupoDe(t)?.nombre,
              color: _azul,
              icono: Icons.schedule_rounded,
              estado: _textoAhora(t, m),
              onTap: () => onAbrir(t, m),
            ),
          const SizedBox(height: 12),
        ],
        if (x.despues.isNotEmpty)
          _ListaCorta(
            key: const ValueKey('despues'),
            titulo: 'Más adelante',
            color: tintaSuave,
            abierta: true,
            filas: [
              for (final (t, m) in x.despues)
                FilaActividad(
                  tarea: t,
                  resumen: m == p.mesActual
                      ? estadoEnMes(t, m, p.mesActual).$1
                      : 'En ${p.mesEnFrase(m)}',
                  onTap: () => onAbrir(t, m),
                ),
            ],
          ),
        if (x.hechas.isNotEmpty)
          _ListaCorta(
            key: const ValueKey('hechas'),
            titulo: 'Hechas este mes',
            color: verde,
            abierta: false,
            filas: [
              for (final (t, m) in x.hechas)
                FilaActividad(
                  tarea: t,
                  resumen: estadoEnMes(t, m, p.mesActual).$1,
                  colorResumen: verde,
                  onTap: () => onAbrir(t, m),
                ),
            ],
          ),
      ],
    );
  }

  String _textoFaltan(TareaPrograma t) {
    final meses = t.mesesAtrasados(programa.mesActual);
    return '${meses.length == 1 ? 'Falta' : 'Faltan'}: '
        '${programa.mesesEnFrase(meses)}';
  }

  /// Diaria, semanal y quincenal dicen qué falta hoy o en su tramo; las demás,
  /// hasta cuándo hay plazo.
  String _textoAhora(TareaPrograma t, int m) {
    if (programa.terminado) {
      return 'El plazo venció el ${programa.limiteDe(m)}';
    }
    if (t.esDiaria || t.porTramos) {
      return estadoEnMes(t, m, programa.mesActual).$1;
    }
    final limite = 'asta el ${programa.limiteDe(m)}';
    return t.plan[m] > 1
        ? '${cifra(t.realEn(m))} de ${t.plan[m]} hechas · h$limite'
        : 'H$limite';
  }
}

class _Titulo extends StatelessWidget {
  final String texto;
  final int cantidad;
  final Color color;
  const _Titulo(this.texto, this.cantidad, this.color);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Text(
      '$texto ($cantidad)',
      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: color),
    ),
  );
}

class _NadaPendiente extends StatelessWidget {
  final String texto;
  const _NadaPendiente({required this.texto});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Row(
      children: [
        Icon(
          Icons.check_circle_rounded,
          color: EstadoCumplimiento.alDia.color,
          size: 28,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            texto,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: tinta,
            ),
          ),
        ),
      ],
    ),
  );
}

/// Actividad que hay que hacer: qué es, qué falta y "Realizar".
class _TarjetaAccion extends StatelessWidget {
  final TareaPrograma tarea;
  final String? grupo;
  final Color color;
  final IconData icono;
  final String estado;
  final VoidCallback onTap;
  const _TarjetaAccion({
    required this.tarea,
    required this.grupo,
    required this.color,
    required this.icono,
    required this.estado,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Pulsable(
      fondo: Colors.white,
      borderRadius: BorderRadius.circular(16),
      color: color,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconoCierre(tarea: tarea),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (grupo != null)
                        Text(
                          grupo!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: tintaSuave,
                          ),
                        ),
                      Text(
                        tituloTarea(tarea),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: tinta,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(icono, size: 16, color: color),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    estado,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonal(
                  onPressed: onTap,
                  style: FilledButton.styleFrom(
                    backgroundColor: _azul.withValues(alpha: 0.12),
                    foregroundColor: const Color(0xFF1F4F86),
                  ),
                  child: const Text('Realizar'),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// Sección que se abre y cierra; si es larga muestra las primeras.
class _ListaCorta extends StatefulWidget {
  final String titulo;
  final Color color;
  final bool abierta;
  final List<Widget> filas;
  const _ListaCorta({
    super.key,
    required this.titulo,
    required this.color,
    required this.abierta,
    required this.filas,
  });

  @override
  State<_ListaCorta> createState() => _ListaCortaState();
}

class _ListaCortaState extends State<_ListaCorta> {
  static const _primeras = 5;
  late bool _abierta = widget.abierta;
  bool _todas = false;

  @override
  Widget build(BuildContext context) {
    final n = widget.filas.length;
    final corta = !_todas && n > _primeras + 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => setState(() => _abierta = !_abierta),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              children: [
                Expanded(child: _Titulo(widget.titulo, n, widget.color)),
                Icon(
                  _abierta
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                  color: tintaSuave,
                ),
              ],
            ),
          ),
        ),
        if (_abierta) ...[
          ...corta ? widget.filas.take(_primeras) : widget.filas,
          if (corta)
            TextButton(
              onPressed: () => setState(() => _todas = true),
              child: Text('Ver ${n - _primeras} más'),
            ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

// ------------------------------------------------------------------- Actividades

class PestanaActividades extends StatefulWidget {
  final Programa programa;
  final AbrirTarea onAbrir;
  const PestanaActividades({
    super.key,
    required this.programa,
    required this.onAbrir,
  });

  @override
  State<PestanaActividades> createState() => _PestanaActividadesState();
}

class _PestanaActividadesState extends State<PestanaActividades> {
  final _busqueda = TextEditingController();

  @override
  void dispose() {
    _busqueda.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.programa;
    final q = _busqueda.text;
    bool calza(TareaPrograma t) => contieneTexto(t.nombre, q);
    final filas = <Widget>[];
    for (final t in p.tareas) {
      if (t.esGrupo) {
        // Si calza el grupo, se ven todas sus subtareas.
        final subs = p
            .subtareasDe(t.id)
            .where((s) => calza(t) || calza(s))
            .toList();
        if (subs.isEmpty && !calza(t)) continue;
        filas.add(
          _CabeceraGrupo(
            grupo: t,
            programa: p,
            onTap: () => widget.onAbrir(t, p.mesVista),
          ),
        );
        for (final s in subs) {
          filas.add(
            Padding(padding: const EdgeInsets.only(left: 16), child: _fila(s)),
          );
        }
      } else if (p.grupoDe(t) == null && calza(t)) {
        filas.add(_fila(t));
      }
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
      children: [
        if (p.actividades.length > 8 || q.isNotEmpty) ...[
          TextField(
            controller: _busqueda,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Buscar actividad',
              prefixIcon: const Icon(Icons.search_rounded),
              isDense: true,
              filled: true,
              fillColor: Colors.white,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFE2E5EC)),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (filas.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(
              child: Text(
                'Ninguna actividad con ese nombre.',
                style: TextStyle(color: tintaSuave),
              ),
            ),
          ),
        ...filas,
      ],
    );
  }

  Widget _fila(TareaPrograma t) {
    final p = widget.programa;
    final m = p.mesActual;
    final faltan = t.mesesAtrasados(m);
    final prox = t.proximoMes(m);
    final incompleto =
        m >= 0 && m < p.nMeses && t.plan[m] > 0 && t.realEn(m) < t.plan[m];
    final tocaAhora = incompleto && !t.hechaAhora(m, m);
    final (String, Color)? estado = faltan.isNotEmpty
        ? (
            '${faltan.length == 1 ? 'Falta' : 'Faltan'}: ${p.mesesEnFrase(faltan)}',
            EstadoCumplimiento.atrasado.color,
          )
        : tocaAhora
        ? (p.terminado ? 'Quedó pendiente' : 'Toca ahora', _azul)
        : incompleto
        // Hecha hoy o esta semana, pero el mes sigue: no es "Completa".
        ? (estadoEnMes(t, m, m).$1, tintaSuave)
        : prox != null
        ? ('Próxima en ${p.mesEnFrase(prox)}', tintaSuave)
        : t.totalPlan > 0
        ? ('Completa', EstadoCumplimiento.alDia.color)
        : null;
    return FilaActividad(
      tarea: t,
      resumen: p.resumenDe(t),
      estado: estado,
      onTap: () => widget.onAbrir(
        t,
        faltan.isNotEmpty
            ? faltan.first
            : incompleto
            ? m
            : prox ?? p.mesVista,
      ),
    );
  }
}

/// Fila de una actividad: nombre y una o dos frases.
class FilaActividad extends StatelessWidget {
  final TareaPrograma tarea;
  final String resumen;
  final Color colorResumen;
  final (String, Color)? estado;
  final VoidCallback onTap;
  const FilaActividad({
    super.key,
    required this.tarea,
    required this.resumen,
    required this.onTap,
    this.colorResumen = tintaSuave,
    this.estado,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Pulsable(
      fondo: Colors.white,
      borderRadius: BorderRadius.circular(14),
      color: _azul,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 11, 8, 11),
        child: Row(
          children: [
            IconoCierre(tarea: tarea, tamano: 34),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tituloTarea(tarea),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: tinta,
                    ),
                  ),
                  if (resumen.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      resumen,
                      style: TextStyle(fontSize: 12.5, color: colorResumen),
                    ),
                  ],
                  if (estado != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      estado!.$1,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: estado!.$2,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: tintaTenue),
          ],
        ),
      ),
    ),
  );
}

/// Encabezado de un grupo, con el avance de sus subtareas.
class _CabeceraGrupo extends StatelessWidget {
  final TareaPrograma grupo;
  final Programa programa;
  final VoidCallback onTap;
  const _CabeceraGrupo({
    required this.grupo,
    required this.programa,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final n = programa.subtareasDe(grupo.id).length;
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: Pulsable(
        fondo: _azul.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        color: _azul,
        escala: 0.985,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
          child: Row(
            children: [
              const IconoGrupo(tamano: 34, color: _azul),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tituloTarea(grupo),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: tinta,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      n == 0
                          ? 'Sin subtareas'
                          : n == 1
                          ? 'Grupo de 1 subtarea'
                          : 'Grupo con $n subtareas',
                      style: const TextStyle(fontSize: 12.5, color: tintaSuave),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: tintaTenue),
            ],
          ),
        ),
      ),
    );
  }
}
