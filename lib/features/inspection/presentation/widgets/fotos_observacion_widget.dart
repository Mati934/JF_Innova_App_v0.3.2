import 'package:flutter/material.dart';
import 'package:jf_innova_app/shared/services/image_service.dart';
import 'dart:io';
// Ajusta las rutas a tu proyecto
import '../controllers/inspection_form_controller.dart';
import '../../../ast/domain/ast_hallazgo_vinculo.dart';
import '../../../ast/presentation/widgets/ast_vinculo_widgets.dart';

class FotosConObservacionWidget extends StatelessWidget {
  final InspectionFormController controller;

  const FotosConObservacionWidget({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      elevation: 2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // CABECERA
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.amber.shade50,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(12),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.camera_alt_outlined,
                      color: Colors.amber,
                      size: 20,
                    ),
                    SizedBox(width: 8),
                    Text(
                      "FOTOGRAFÍAS CON OBSERVACIÓN",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.amber,
                      ),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.add_a_photo, color: Colors.amber),
                  onPressed: () {
                    // 1. Usamos tu servicio centralizado
                    ImageService.mostrarOpciones(
                      context,
                      soloUna: false,
                      onFotoTomada: (File foto) {
                        controller.agregarFotosConObservacion([foto]);
                      },
                      onGaleriaSeleccionada: (List<File> fotos) {
                        controller.agregarFotosConObservacion(fotos);
                      },
                    );
                  },
                ),
              ],
            ),
          ),

          // LISTA DE FOTOS
          if (controller.fotosConObservacion.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16.0),
              child: Text(
                "No hay fotografías adicionales.",
                style: TextStyle(color: Colors.grey, fontSize: 13),
              ),
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: controller.fotosConObservacion.length,
              itemBuilder: (context, index) {
                final item = controller.fotosConObservacion[index];
                final File file = item['file'];
                final String id = item['id'];

                final vinculo = _vinculo(context, item, id);
                return Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // MINIATURA
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.file(
                              file,
                              width: 80,
                              height: 80,
                              fit: BoxFit.cover,
                              cacheWidth: 200, // Optimización de memoria
                            ),
                          ),
                          const SizedBox(width: 12),

                          // TEXTFIELD OBSERVACIÓN
                          Expanded(
                            child: TextFormField(
                              // Cambia al vincular: así muestra el texto que
                              // se copió de la observación anterior.
                              key: ValueKey(
                                'obs-$id-${item['repite_titulo'] ?? ''}',
                              ),
                              initialValue: item['observacion'],
                              decoration: const InputDecoration(
                                hintText: "Escriba la observación aquí...",
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              maxLines: 3,
                              minLines: 2,
                              style: const TextStyle(fontSize: 13),
                              onChanged: (val) => controller
                                  .actualizarTextoFotoObservacion(id, val),
                            ),
                          ),

                          // BOTÓN ELIMINAR
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.red,
                            ),
                            onPressed: () =>
                                controller.eliminarFotoObservacion(id),
                          ),
                        ],
                      ),
                      if (vinculo != null) ...[
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: vinculo,
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
        ],
      ),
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
