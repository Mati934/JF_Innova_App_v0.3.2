import 'package:flutter/material.dart';
import 'package:jf_innova_app/shared/services/image_service.dart';
import 'dart:io';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/formulario_ui.dart';
import '../controllers/inspection_form_controller.dart';
import '../../domain/descuento_fotos.dart';
import '../../../ast/domain/ast_hallazgo_vinculo.dart';
import '../../../ast/presentation/widgets/ast_vinculo_widgets.dart';

class FotosConObservacionWidget extends StatelessWidget {
  final InspectionFormController controller;

  const FotosConObservacionWidget({super.key, required this.controller});

  void _agregar(BuildContext context) {
    ImageService.mostrarOpciones(
      context,
      soloUna: false,
      onFotoTomada: (File foto) =>
          controller.agregarFotosConObservacion([foto]),
      onGaleriaSeleccionada: (List<File> fotos) =>
          controller.agregarFotosConObservacion(fotos),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fotos = controller.fotosConObservacion;
    return SeccionFormulario(
      titulo: 'Fotos con observación',
      icono: Icons.add_photo_alternate_outlined,
      subtitulo: fotos.isEmpty
          ? null
          : fotos.length == 1
          ? '1 foto'
          : '${fotos.length} fotos',
      margin: const EdgeInsets.symmetric(horizontal: 14),
      accion: FilledButton.tonalIcon(
        onPressed: () => _agregar(context),
        icon: const Icon(Icons.add_a_photo_outlined, size: 19),
        label: const Text('Agregar'),
        style: FilledButton.styleFrom(
          foregroundColor: AppTheme.primaryBlue,
          backgroundColor: AppTheme.primaryBlue.withValues(alpha: 0.08),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      children: [
        if (fotos.isEmpty)
          Text(
            'Sin fotos con observación. Úsalas para dejar registro de algo '
            'puntual con su comentario.',
            style: TextStyle(fontSize: 13.5, color: Colors.grey.shade600),
          )
        else
          for (final item in fotos) _foto(context, item),
      ],
    );
  }

  Widget _foto(BuildContext context, Map<String, dynamic> item) {
    final File file = item['file'];
    final String id = item['id'];
    final vinculo = _vinculo(context, item, id);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.file(
                  file,
                  width: 84,
                  height: 84,
                  fit: BoxFit.cover,
                  cacheWidth: 220,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CampoTexto(
                  // Cambia al vincular: así muestra el texto que se copió de
                  // la observación anterior.
                  key: ValueKey('obs-$id-${item['repite_titulo'] ?? ''}'),
                  etiqueta: 'Observación',
                  hint: 'Qué se ve en la foto',
                  valorInicial: item['observacion'],
                  maxLines: 3,
                  minLines: 2,
                  mayusculas: TextCapitalization.sentences,
                  onChanged: (val) =>
                      controller.actualizarTextoFotoObservacion(id, val),
                ),
              ),
              IconButton(
                tooltip: 'Quitar foto',
                icon: Icon(Icons.close_rounded, color: Colors.grey.shade500),
                onPressed: () => controller.eliminarFotoObservacion(id),
              ),
            ],
          ),
          if (controller.pideCriticidadFotos) ...[
            const SizedBox(height: 8),
            _criticidad(item, id),
          ],
          if (vinculo != null) ...[
            const SizedBox(height: 8),
            ClipRRect(borderRadius: BorderRadius.circular(10), child: vinculo),
          ],
        ],
      ),
    );
  }

  /// Criticidad de la foto (obligatoria para finalizar): descuenta del % de
  /// cumplimiento (ver DescuentoFotos).
  Widget _criticidad(Map<String, dynamic> item, String id) {
    final actual = item['criticidad'] as String?;
    Color color(String nivel) => switch (nivel) {
      'Intolerable' => const Color(0xFFDE4407),
      'Importante' => Colors.deepOrange.shade600,
      'Moderado' => const Color(0xFFF8A408),
      _ => Colors.green.shade700,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          actual == null ? 'Criticidad (obligatoria)' : 'Criticidad',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: actual == null
                ? Colors.red.shade700
                : Colors.blueGrey.shade700,
          ),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final nivel in DescuentoFotos.criticidades)
              ChoiceChip(
                label: Text(nivel),
                selected: actual == nivel,
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
                selectedColor: color(nivel),
                labelStyle: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: actual == nivel ? Colors.white : color(nivel),
                ),
                side: BorderSide(color: color(nivel).withValues(alpha: 0.5)),
                backgroundColor: Colors.white,
                onSelected: (_) =>
                    controller.setCriticidadFotoObservacion(id, nivel),
              ),
          ],
        ),
      ],
    );
  }

  /// Vínculo con una observación pendiente de inspecciones anteriores
  /// (2026-11-29): vinculada, sugerencia o botón para vincular.
  Widget? _vinculo(BuildContext context, Map<String, dynamic> item, String id) {
    if (item['repite_ticket_id'] != null || item['repite_foto_id'] != null) {
      return AstVinculadoBanner(
        titulo: item['repite_titulo']?.toString() ?? 'Observación anterior',
        referencia: item['repite_ref']?.toString(),
        etiqueta: 'Repite una observación pendiente',
        onQuitar: () => controller.quitarVinculoFotoObservacion(id),
      );
    }
    final sugerencia = controller.sugerenciaFoto(id);
    if (sugerencia != null) {
      return AstSugerenciaVinculo(
        pendiente: sugerencia,
        titulo: 'Parece la misma observación que ya está pendiente',
        siEsElMismo: 'Si es la misma observación, ',
        noEsElMismo: 'No es la misma',
        onVincular: () => controller.vincularFotoObservacion(
          id,
          sugerencia,
          AstVinculoTipo.sugerencia,
        ),
        onNoEsElMismo: () => controller.descartarSugerenciaFoto(id),
      );
    }
    final disponibles = controller.observacionesDisponibles(paraFotoId: id);
    if (disponibles.isEmpty) return null;
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: () async {
          final p = await elegirHallazgoPendiente(
            context,
            pendientes: disponibles,
            titulo: 'Observaciones pendientes',
            descripcion:
                'Observaciones de inspecciones anteriores de esta embarcación '
                'que siguen abiertas. Si es la misma, elígela: se suma a su '
                'ticket en vez de crear otro.',
          );
          if (p != null) {
            controller.vincularFotoObservacion(id, p, AstVinculoTipo.manual);
          }
        },
        icon: const Icon(Icons.link_rounded, size: 18),
        label: Text(
          '¿Es una observación pendiente? Vincular (${disponibles.length})',
        ),
      ),
    );
  }
}
