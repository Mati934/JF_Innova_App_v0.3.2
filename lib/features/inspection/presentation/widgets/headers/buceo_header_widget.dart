// Cabecera del formulario de inspección (buceo y embarcación): cuadrilla,
// datos técnicos, estado de faena y verificaciones críticas.
// Estilo de docs/ACTUALIZAR_INTERFAZ.md (piezas de formulario_ui.dart).

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import 'package:jf_innova_app/core/theme/app_theme.dart';
import 'package:jf_innova_app/core/utils/rut_utils.dart';
import 'package:jf_innova_app/shared/services/image_service.dart';
import 'package:jf_innova_app/shared/utils/debouncer.dart';
import '../../../../../shared/widgets/campo_seleccion.dart';
import '../../../../../shared/widgets/formulario_ui.dart';
import '../../../domain/models/buceo_verificacion_model.dart';
import '../../../domain/models/participante_model.dart';
import '../../controllers/inspection_form_controller.dart';

const Color _kColor = AppTheme.primaryBlue;
const Color _kVerde = Color(0xFF1E8E3E);
const Color _kRojo = Color(0xFFC62828);

/// Margen de cada sección del formulario.
const EdgeInsets kMargenSeccion = EdgeInsets.fromLTRB(14, 0, 14, 14);

String _fecha(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

// ------------------------------------------------------------------ Cuadrilla

class BuceoCuadrillaWidget extends StatelessWidget {
  final InspectionFormController controller;
  const BuceoCuadrillaWidget({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final n = controller.participantes.length;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: SeccionFormulario(
        titulo: 'Cuadrilla de personal',
        icono: Icons.groups_2_outlined,
        subtitulo: n == 0
            ? null
            : n == 1
            ? '1 integrante'
            : '$n integrantes',
        margin: kMargenSeccion,
        accion: FilledButton.tonalIcon(
          onPressed: () => _mostrarModalAgregar(context),
          icon: const Icon(Icons.person_add_alt_1_rounded, size: 19),
          label: const Text('Agregar'),
          style: FilledButton.styleFrom(
            foregroundColor: _kColor,
            backgroundColor: _kColor.withValues(alpha: 0.08),
            textStyle: const TextStyle(fontWeight: FontWeight.w700),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        children: [
          if (n == 0)
            _Vacio(
              icono: Icons.person_search_outlined,
              texto: controller.tipoActividad == 'INSPECCION_EMBARCACION'
                  ? 'Todavía no hay personal. Agrega al patrón y la tripulación.'
                  : 'Todavía no hay personal. Agrega al supervisor, los buzos '
                        'y los asistentes.',
              onTap: () => _mostrarModalAgregar(context),
            )
          else
            for (final p in controller.participantes)
              _IntegranteTile(
                participante: p,
                onCondiciones: (v) =>
                    controller.toggleCondicionesBuzo(p.personalId, v),
                onQuitar: () => controller.removerParticipante(p.personalId),
              ),
        ],
      ),
    );
  }

  void _mostrarModalAgregar(BuildContext context) {
    final esEmbarcacion = controller.tipoActividad == 'INSPECCION_EMBARCACION';
    final listaCargos = esEmbarcacion
        ? const ['Patrón', 'Maquinista', 'Tripulante', 'Cocinero', 'Otro']
        : const ['Supervisor', 'Buzo', 'Asistente', 'Personal de Apoyo'];

    final nombreCtrl = TextEditingController();
    final rutCtrl = TextEditingController();
    final matriculaCtrl = TextEditingController();
    final cargoNotifier = ValueNotifier<String>(listaCargos.first);
    final rutError = ValueNotifier<String?>(null);
    final nombreError = ValueNotifier<String?>(null);
    final encontrado = ValueNotifier<bool>(false);
    final debouncer = Debouncer(milliseconds: 500);
    // Si el RUT ya existe se reutiliza su id (mismo integrante histórico).
    String? existingPersonalId;

    void agregar(BuildContext ctx) {
      final nombre = nombreCtrl.text.trim();
      final rut = rutCtrl.text.trim();
      rutError.value = rut.isEmpty
          ? 'Escribe el RUT.'
          : !RutUtils.isValid(rut)
          ? 'RUT inválido, revisa el dígito verificador.'
          : null;
      nombreError.value = nombre.isEmpty ? 'Escribe el nombre.' : null;
      if (rutError.value != null || nombreError.value != null) return;

      controller.agregarParticipante(
        ParticipanteModel(
          personalId: existingPersonalId ?? const Uuid().v4(),
          nombreCompleto: nombre,
          rut: RutUtils.normalize(rut),
          cargo: cargoNotifier.value,
          matricula: matriculaCtrl.text.trim(),
          contratistaId: controller.contratistaId,
          condicionesOptimas: true,
        ),
      );
      Navigator.pop(ctx);
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF4F6F8),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final abajo =
            MediaQuery.of(ctx).viewInsets.bottom +
            MediaQuery.of(ctx).padding.bottom +
            20;
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 12, 20, abajo),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Agregar integrante',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: _kColor,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Escribe el RUT: si ya trabajó antes, sus datos se completan solos.',
                style: TextStyle(fontSize: 13.5, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 18),
              ValueListenableBuilder<String?>(
                valueListenable: rutError,
                builder: (_, error, _) => CampoTexto(
                  etiqueta: 'RUT',
                  icono: Icons.badge_outlined,
                  controller: rutCtrl,
                  hint: '12.345.678-9',
                  errorText: error,
                  formateadores: [RutInputFormatter()],
                  onChanged: (val) {
                    final normalizado = RutUtils.normalize(val);
                    rutError.value =
                        normalizado.length >= 8 && !RutUtils.isValid(val)
                        ? 'RUT inválido'
                        : null;
                    debouncer.run(() async {
                      final p = await controller.buscarBuzoPorRut(val);
                      if (p != null) {
                        nombreCtrl.text = p.nombreCompleto;
                        matriculaCtrl.text = p.matricula;
                        if (listaCargos.contains(p.cargo)) {
                          cargoNotifier.value = p.cargo;
                        }
                        existingPersonalId = p.personalId;
                        nombreError.value = null;
                      } else {
                        existingPersonalId = null;
                      }
                      encontrado.value = p != null;
                    });
                  },
                ),
              ),
              ValueListenableBuilder<bool>(
                valueListenable: encontrado,
                builder: (_, ok, _) => !ok
                    ? const SizedBox(height: 12)
                    : const Padding(
                        padding: EdgeInsets.symmetric(vertical: 10),
                        child: AvisoFormulario(
                          icono: Icons.how_to_reg_rounded,
                          color: _kVerde,
                          texto:
                              'Encontrado en registros anteriores. Revisa que '
                              'los datos estén bien.',
                        ),
                      ),
              ),
              ValueListenableBuilder<String?>(
                valueListenable: nombreError,
                builder: (_, error, _) => CampoTexto(
                  etiqueta: 'Nombre completo',
                  icono: Icons.person_outline_rounded,
                  controller: nombreCtrl,
                  hint: 'Ej: Juan Pérez',
                  errorText: error,
                  mayusculas: TextCapitalization.words,
                  onChanged: (_) {
                    if (nombreError.value != null) nombreError.value = null;
                  },
                ),
              ),
              const SizedBox(height: 12),
              CampoTexto(
                etiqueta: 'N° de matrícula',
                icono: Icons.numbers_rounded,
                controller: matriculaCtrl,
                teclado: TextInputType.number,
                opcional: true,
              ),
              const SizedBox(height: 12),
              ValueListenableBuilder<String>(
                valueListenable: cargoNotifier,
                builder: (_, cargo, _) => CampoSeleccion<String>(
                  etiqueta: 'Cargo',
                  icono: Icons.work_outline_rounded,
                  color: _kColor,
                  hint: 'Elige el cargo',
                  valor: cargo,
                  opciones: [
                    for (final c in listaCargos)
                      OpcionSeleccion(valor: c, titulo: c),
                  ],
                  onChanged: (v) => cargoNotifier.value = v,
                ),
              ),
              const SizedBox(height: 22),
              SizedBox(
                height: 54,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: _kColor,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onPressed: () => agregar(ctx),
                  icon: const Icon(Icons.person_add_alt_1_rounded),
                  label: const Text('Agregar a la cuadrilla'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _IntegranteTile extends StatelessWidget {
  final ParticipanteModel participante;
  final ValueChanged<bool> onCondiciones;
  final VoidCallback onQuitar;
  const _IntegranteTile({
    required this.participante,
    required this.onCondiciones,
    required this.onQuitar,
  });

  @override
  Widget build(BuildContext context) {
    final p = participante;
    final cargo = p.cargo.toLowerCase();
    final esBuzo = cargo.contains('buzo');
    final llevaControlSalud =
        esBuzo || cargo.contains('asistente') || cargo.contains('supervisor');
    final detalle = [
      p.cargo,
      if (p.rut.isNotEmpty) RutUtils.format(p.rut),
      if (p.matricula.isNotEmpty) 'Matrícula ${p.matricula}',
    ].join(' · ');
    final ok = p.condicionesOptimas;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: _kColor.withValues(alpha: esBuzo ? 0.12 : 0.06),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              esBuzo ? Icons.scuba_diving_rounded : Icons.person_rounded,
              size: 22,
              color: _kColor,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.nombreCompleto,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  detalle,
                  style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
                ),
                if (llevaControlSalud) ...[
                  const SizedBox(height: 8),
                  _ChipCondiciones(ok: ok, onTap: () => onCondiciones(!ok)),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: 'Quitar de la cuadrilla',
            icon: Icon(Icons.close_rounded, color: Colors.grey.shade500),
            onPressed: onQuitar,
          ),
        ],
      ),
    );
  }
}

/// "Condiciones óptimas" del integrante: se toca para marcar o desmarcar.
class _ChipCondiciones extends StatelessWidget {
  final bool ok;
  final VoidCallback onTap;
  const _ChipCondiciones({required this.ok, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = ok ? _kVerde : _kRojo;
    return Material(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                ok ? Icons.check_circle_rounded : Icons.cancel_rounded,
                size: 16,
                color: color,
              ),
              const SizedBox(width: 6),
              Text(
                ok ? 'Condiciones óptimas' : 'Sin condiciones óptimas',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Estado vacío de una sección: se toca para agregar.
class _Vacio extends StatelessWidget {
  final IconData icono;
  final String texto;
  final VoidCallback onTap;
  const _Vacio({required this.icono, required this.texto, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFF8F9FB),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(icono, color: Colors.grey.shade500),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  texto,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: Colors.grey.shade700,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ----------------------------------------------------- Horario y N° informe

/// Inicio y término de la inspección (se eligen con el reloj).
class HorarioInspeccion extends StatelessWidget {
  final InspectionFormController controller;
  const HorarioInspeccion({super.key, required this.controller});

  Future<void> _elegir(BuildContext context, bool esInicio) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: controller.getHoraInicialReloj(esInicio),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked != null) controller.actualizarHora(esInicio, picked);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: CampoToque(
            etiqueta: 'Inicio',
            icono: Icons.play_circle_outline_rounded,
            valor: controller.horaInicioController.text,
            vacio: '--:--',
            onTap: () => _elegir(context, true),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: CampoToque(
            etiqueta: 'Término',
            icono: Icons.stop_circle_outlined,
            valor: controller.horaTerminoController.text,
            vacio: '--:--',
            onTap: () => _elegir(context, false),
          ),
        ),
      ],
    );
  }
}

/// N° de informe: el real lo asigna Supabase al finalizar; antes se muestra
/// el estimado (`~N`) si hay.
class NumeroInformeFila extends StatelessWidget {
  final TextEditingController controller;
  const NumeroInformeFila({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final t = controller.text.trim();
        final texto = t.isEmpty
            ? 'N° de informe: se asigna al finalizar'
            : t.startsWith('~')
            ? 'N° de informe estimado: $t (se confirma al finalizar)'
            : 'N° de informe: $t';
        return Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 12),
          child: Row(
            children: [
              Icon(
                Icons.confirmation_number_outlined,
                size: 18,
                color: Colors.grey.shade600,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  texto,
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ------------------------------------------------------- Datos técnicos (buceo)

class BuceoTecnicoWidget extends StatelessWidget {
  final InspectionFormController controller;
  const BuceoTecnicoWidget({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final v = controller.verificacionesBuceo;
    if (v == null) return const SizedBox.shrink();

    return Column(
      children: [
        SeccionFormulario(
          titulo: 'Datos del informe',
          icono: Icons.assignment_outlined,
          margin: kMargenSeccion,
          children: [
            NumeroInformeFila(controller: controller.numeroInformeController),
            HorarioInspeccion(controller: controller),
          ],
        ),
        SeccionFormulario(
          titulo: 'Personal del centro',
          icono: Icons.badge_outlined,
          margin: kMargenSeccion,
          children: [
            CampoTexto(
              etiqueta: 'Encargado de centro',
              icono: Icons.person_outline_rounded,
              controller: controller.encargadoCentroController,
              mayusculas: TextCapitalization.words,
            ),
            const SizedBox(height: 12),
            CampoTexto(
              etiqueta: 'Supervisor de centro',
              icono: Icons.supervisor_account_outlined,
              controller: controller.supervisorCentroController,
              mayusculas: TextCapitalization.words,
            ),
          ],
        ),
        SeccionFormulario(
          titulo: 'Supervisor del contratista',
          icono: Icons.engineering_outlined,
          margin: kMargenSeccion,
          children: [
            CampoTexto(
              etiqueta: 'Nombre',
              icono: Icons.person_outline_rounded,
              controller: controller.supervisorNombreController,
              mayusculas: TextCapitalization.words,
              onChanged: (val) => controller.updateVerificacion(
                (m) => m.supervisorNombre = val,
              ),
            ),
            const SizedBox(height: 12),
            CampoTexto(
              etiqueta: 'RUT',
              icono: Icons.badge_outlined,
              controller: controller.supervisorRutController,
              onChanged: (val) =>
                  controller.updateVerificacion((m) => m.supervisorRut = val),
            ),
          ],
        ),
        SeccionFormulario(
          titulo: 'Equipos y compresores',
          icono: Icons.air_rounded,
          margin: kMargenSeccion,
          children: [
            _Compresor(
              titulo: 'Compresor 1',
              matricula: v.compresor1Matricula,
              vigencia: v.compresor1Vigencia,
              vigenciaPH: v.compresor1VigenciaPH,
              buzos: v.compresor1BuzosCargo,
              onMatricula: (x) => controller.updateVerificacion(
                (m) => m.compresor1Matricula = x,
              ),
              onVigencia: (x) => controller.updateVerificacion(
                (m) => m.compresor1Vigencia = x,
              ),
              onVigenciaPH: (x) => controller.updateVerificacion(
                (m) => m.compresor1VigenciaPH = x,
              ),
              onBuzos: (x) => controller.updateVerificacion(
                (m) => m.compresor1BuzosCargo = int.tryParse(x),
              ),
            ),
            const SizedBox(height: 10),
            _Compresor(
              titulo: 'Compresor 2 · opcional',
              matricula: v.compresor2Matricula,
              vigencia: v.compresor2Vigencia,
              vigenciaPH: v.compresor2VigenciaPH,
              buzos: v.compresor2BuzosCargo,
              onMatricula: (x) => controller.updateVerificacion(
                (m) => m.compresor2Matricula = x,
              ),
              onVigencia: (x) => controller.updateVerificacion(
                (m) => m.compresor2Vigencia = x,
              ),
              onVigenciaPH: (x) => controller.updateVerificacion(
                (m) => m.compresor2VigenciaPH = x,
              ),
              onBuzos: (x) => controller.updateVerificacion(
                (m) => m.compresor2BuzosCargo = int.tryParse(x),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Compresor extends StatelessWidget {
  final String titulo;
  final String? matricula;
  final DateTime? vigencia;
  final DateTime? vigenciaPH;
  final int? buzos;
  final ValueChanged<String> onMatricula;
  final ValueChanged<DateTime> onVigencia;
  final ValueChanged<DateTime> onVigenciaPH;
  final ValueChanged<String> onBuzos;

  const _Compresor({
    required this.titulo,
    required this.matricula,
    required this.vigencia,
    required this.vigenciaPH,
    required this.buzos,
    required this.onMatricula,
    required this.onVigencia,
    required this.onVigenciaPH,
    required this.onBuzos,
  });

  Future<void> _elegirFecha(
    BuildContext context,
    DateTime? actual,
    ValueChanged<DateTime> onChanged,
  ) async {
    final d = await showDatePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      initialDate: actual ?? DateTime.now(),
    );
    if (d != null) onChanged(d);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RotuloFormulario(titulo),
          CampoTexto(
            etiqueta: 'Matrícula',
            icono: Icons.tag_rounded,
            valorInicial: matricula,
            onChanged: onMatricula,
          ),
          const SizedBox(height: 10),
          // Una bajo la otra: lado a lado la fecha no cabe en teléfonos
          // angostos.
          CampoToque(
            etiqueta: 'Vigencia',
            icono: Icons.event_outlined,
            valor: vigencia == null ? null : _fecha(vigencia!),
            onTap: () => _elegirFecha(context, vigencia, onVigencia),
          ),
          const SizedBox(height: 10),
          CampoToque(
            etiqueta: 'Vigencia P.H.',
            icono: Icons.event_available_outlined,
            valor: vigenciaPH == null ? null : _fecha(vigenciaPH!),
            onTap: () => _elegirFecha(context, vigenciaPH, onVigenciaPH),
          ),
          const SizedBox(height: 10),
          CampoTexto(
            etiqueta: 'N° de buzos a cargo',
            icono: Icons.scuba_diving_outlined,
            valorInicial: buzos?.toString(),
            teclado: TextInputType.number,
            formateadores: [FilteringTextInputFormatter.digitsOnly],
            onChanged: onBuzos,
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------- Estado de faena y verificaciones

class BuceoVerificacionesWidget extends StatelessWidget {
  final InspectionFormController controller;
  const BuceoVerificacionesWidget({super.key, required this.controller});

  void _capturarEvidencia(
    BuildContext context,
    String nombreBase,
    void Function(String) onRutaGuardada,
  ) {
    ImageService.mostrarOpciones(
      context,
      soloUna: true,
      onFotoTomada: (File foto) =>
          controller.guardarFotoDetalleBuceo(foto, nombreBase, onRutaGuardada),
      onGaleriaSeleccionada: (List<File> fotos) {
        if (fotos.isNotEmpty) {
          controller.guardarFotoDetalleBuceo(
            fotos.first,
            nombreBase,
            onRutaGuardada,
          );
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final v = controller.verificacionesBuceo;
    if (v == null) return const SizedBox.shrink();

    return Column(
      children: [
        // Formato Searov: sin estado final ni verificaciones IV–VIII.
        if (controller.usaVerificacionesCriticas)
          SeccionFormulario(
            titulo: controller.esPreZarpe
                ? 'Estado del servicio'
                : 'Estado final de faena',
            icono: Icons.verified_user_outlined,
            margin: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            children: [
              _EstadoFaena(controller: controller),
              if (!controller.puertoCerrado && !controller.esPreZarpe) ...[
                const SizedBox(height: 14),
                const RotuloFormulario('Cómo se decide el estado'),
                SegmentosFormulario<String?>(
                  valor: v.estadoManual,
                  opciones: const [
                    (null, 'Automático', Icons.auto_mode_rounded),
                    ('APROBADO', 'Habilitar', Icons.check_circle_outline),
                    ('SUSPENDIDO', 'Suspender', Icons.block_rounded),
                  ],
                  onChanged: (val) => controller.updateVerificacion(
                    (m) => m.estadoManual = val,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              const RotuloFormulario('Verificaciones críticas'),
              _CheckCritico(
                label: 'IV. Autorización de la faena',
                value: v.autorizacionAutoridadMaritima,
                obs: v.obsAutorizacion,
                imgPath: v.imgAutorizacion,
                onChanged: (x) => controller.updateVerificacion(
                  (m) => m.autorizacionAutoridadMaritima = x,
                ),
                onObsChanged: (x) =>
                    controller.updateVerificacion((m) => m.obsAutorizacion = x),
                onCameraTap: () => _capturarEvidencia(
                  context,
                  'autorizacion',
                  (path) => controller.updateVerificacion(
                    (m) => m.imgAutorizacion = path,
                  ),
                ),
              ),
              _CheckCritico(
                label: 'V. Inducción centro de cultivo',
                value: v.induccionCentroCultivo,
                obs: v.obsInduccion,
                imgPath: v.imgInduccion,
                onChanged: (x) => controller.updateVerificacion(
                  (m) => m.induccionCentroCultivo = x,
                ),
                onObsChanged: (x) =>
                    controller.updateVerificacion((m) => m.obsInduccion = x),
                onCameraTap: () => _capturarEvidencia(
                  context,
                  'induccion',
                  (path) => controller.updateVerificacion(
                    (m) => m.imgInduccion = path,
                  ),
                ),
              ),
              _CheckCritico(
                label: 'VI. Permiso de buceo',
                value: v.permisoBuceoCentroCorrecto,
                obs: v.obsPermiso,
                imgPath: v.imgPermiso,
                onChanged: (x) => controller.updateVerificacion(
                  (m) => m.permisoBuceoCentroCorrecto = x,
                ),
                onObsChanged: (x) =>
                    controller.updateVerificacion((m) => m.obsPermiso = x),
                onCameraTap: () => _capturarEvidencia(
                  context,
                  'permiso',
                  (path) =>
                      controller.updateVerificacion((m) => m.imgPermiso = path),
                ),
              ),
              _CheckCritico(
                label: 'VII. Plan de contingencias',
                value: v.planContingenciasCentroOk,
                obs: v.obsPlan,
                imgPath: v.imgPlan,
                onChanged: (x) => controller.updateVerificacion(
                  (m) => m.planContingenciasCentroOk = x,
                ),
                onObsChanged: (x) =>
                    controller.updateVerificacion((m) => m.obsPlan = x),
                onCameraTap: () => _capturarEvidencia(
                  context,
                  'plan',
                  (path) =>
                      controller.updateVerificacion((m) => m.imgPlan = path),
                ),
              ),
              _CheckCritico(
                label: 'VIII. Exámenes ocupacionales',
                value: v.examenesOcupacionalesVigentes,
                obs: v.obsExamenes,
                imgPath: v.imgExamenes,
                onChanged: (x) => controller.updateVerificacion(
                  (m) => m.examenesOcupacionalesVigentes = x,
                ),
                onObsChanged: (x) =>
                    controller.updateVerificacion((m) => m.obsExamenes = x),
                onCameraTap: () => _capturarEvidencia(
                  context,
                  'examenes',
                  (path) => controller.updateVerificacion(
                    (m) => m.imgExamenes = path,
                  ),
                ),
              ),
            ],
          ),
        SeccionFormulario(
          titulo: 'Observaciones generales',
          icono: Icons.notes_rounded,
          margin: controller.usaVerificacionesCriticas
              ? kMargenSeccion
              : const EdgeInsets.fromLTRB(14, 12, 14, 14),
          children: [
            CampoTexto(
              etiqueta: 'Observaciones',
              hint: 'Lo que no quedó en las preguntas',
              valorInicial: v.observacionGeneral,
              opcional: true,
              maxLines: 5,
              minLines: 3,
              mayusculas: TextCapitalization.sentences,
              onChanged: (val) => controller.updateVerificacion(
                (m) => m.observacionGeneral = val,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Estado que quedará en el informe: el mismo cálculo que al finalizar
/// (verificaciones, hallazgos intolerables, forzado manual, pre zarpe y
/// puerto cerrado).
class _EstadoFaena extends StatelessWidget {
  final InspectionFormController controller;
  const _EstadoFaena({required this.controller});

  @override
  Widget build(BuildContext context) {
    final v = controller.verificacionesBuceo!;
    final (titulo, detalle, color, icono) = controller.puertoCerrado
        ? (
            'No aplica',
            'El puerto está cerrado: la faena no se habilita ni se suspende.',
            Colors.blueGrey.shade600,
            Icons.remove_circle_outline_rounded,
          )
        : controller.esPreZarpe
        ? (
            'Servicio habilitado',
            'En pre zarpe el servicio queda habilitado.',
            _kVerde,
            Icons.check_circle_rounded,
          )
        : _calculado(v);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(icono, color: color, size: 32),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  detalle,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Colors.grey.shade800,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  (String, String, Color, IconData) _calculado(BuceoVerificacionModel v) {
    final preview = controller.estadoFaenaPreview;
    final intolerables = controller.totalIntolerables;
    final manual = v.estadoManual != null;
    final String detalle;
    if (manual) {
      detalle = preview.aprobada
          ? 'Habilitada a mano. Así quedará en el informe.'
          : 'Suspendida a mano. Así quedará en el informe.';
    } else if (preview.aprobada) {
      detalle = 'Todas las verificaciones críticas están en regla.';
    } else if (intolerables > 0 && v.faenaHabilitada) {
      detalle = intolerables == 1
          ? 'Hay 1 hallazgo intolerable en las preguntas.'
          : 'Hay $intolerables hallazgos intolerables en las preguntas.';
    } else {
      detalle = 'Falta al menos una verificación crítica.';
    }
    return preview.aprobada
        ? ('Faena habilitada', detalle, _kVerde, Icons.check_circle_rounded)
        : ('Faena suspendida', detalle, _kRojo, Icons.block_rounded);
  }
}

/// Verificación crítica: interruptor Sí/No y, al tocarla, observación y foto.
class _CheckCritico extends StatefulWidget {
  final String label;
  final bool value;
  final String? obs;
  final String? imgPath;
  final ValueChanged<bool> onChanged;
  final ValueChanged<String> onObsChanged;
  final VoidCallback onCameraTap;

  const _CheckCritico({
    required this.label,
    required this.value,
    this.obs,
    this.imgPath,
    required this.onChanged,
    required this.onObsChanged,
    required this.onCameraTap,
  });

  @override
  State<_CheckCritico> createState() => _CheckCriticoState();
}

class _CheckCriticoState extends State<_CheckCritico> {
  bool _abierto = false;

  @override
  Widget build(BuildContext context) {
    final conFoto = widget.imgPath != null && widget.imgPath!.isNotEmpty;
    final conObs = widget.obs != null && widget.obs!.isNotEmpty;
    final ok = widget.value;
    final color = ok ? _kVerde : _kRojo;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: ok ? const Color(0xFFF4FAF6) : const Color(0xFFFDF5F5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => setState(() => _abierto = !_abierto),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.label,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Colors.black87,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Icon(
                              _abierto
                                  ? Icons.expand_less_rounded
                                  : Icons.expand_more_rounded,
                              size: 16,
                              color: Colors.grey.shade600,
                            ),
                            const SizedBox(width: 2),
                            Flexible(
                              child: Text(
                                [
                                  if (conObs) 'Con observación',
                                  if (conFoto) 'Con foto',
                                  if (!conObs && !conFoto)
                                    'Agregar observación o foto',
                                ].join(' · '),
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: conObs || conFoto
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                  color: conObs || conFoto
                                      ? _kColor
                                      : Colors.grey.shade600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Text(
                    ok ? 'Sí' : 'No',
                    style: TextStyle(fontWeight: FontWeight.w800, color: color),
                  ),
                  Switch(
                    value: ok,
                    activeThumbColor: Colors.white,
                    activeTrackColor: _kVerde,
                    onChanged: widget.onChanged,
                  ),
                ],
              ),
            ),
          ),
          if (_abierto)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 2, 12, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: CampoTexto(
                      etiqueta: 'Observación o justificación',
                      valorInicial: widget.obs,
                      maxLines: 3,
                      minLines: 2,
                      mayusculas: TextCapitalization.sentences,
                      onChanged: widget.onObsChanged,
                    ),
                  ),
                  const SizedBox(width: 10),
                  _BotonFoto(
                    path: conFoto ? widget.imgPath : null,
                    onTap: widget.onCameraTap,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _BotonFoto extends StatelessWidget {
  final String? path;
  final VoidCallback onTap;
  const _BotonFoto({required this.path, required this.onTap});

  @override
  Widget build(BuildContext context) {
    const lado = 64.0;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          width: lado,
          height: lado,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _kColor.withValues(alpha: 0.3)),
          ),
          child: path == null
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.add_a_photo_outlined, color: _kColor),
                    const SizedBox(height: 2),
                    Text(
                      'Foto',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: _kColor.withValues(alpha: 0.9),
                      ),
                    ),
                  ],
                )
              : Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.file(File(path!), fit: BoxFit.cover, cacheWidth: 180),
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        width: double.infinity,
                        color: Colors.black54,
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: const Text(
                          'Cambiar',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
