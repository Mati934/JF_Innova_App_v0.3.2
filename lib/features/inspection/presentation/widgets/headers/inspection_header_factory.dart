import 'package:flutter/material.dart';
import '../../../../../shared/widgets/formulario_ui.dart';
import '../../controllers/inspection_form_controller.dart';
import 'buceo_header_widget.dart';

class InspectionHeaderFactory {
  static Widget create(
    String tipoActividad,
    InspectionFormController controller,
  ) {
    switch (tipoActividad) {
      case 'INSPECCION_BUCEO':
        return Column(
          children: [
            BuceoCuadrillaWidget(controller: controller),
            BuceoTecnicoWidget(controller: controller),
          ],
        );
      case 'INSPECCION_EMBARCACION':
        return Column(
          children: [
            BuceoCuadrillaWidget(controller: controller),
            EmbarcacionTecnicoWidget(controller: controller),
          ],
        );
      default:
        return const SizedBox.shrink();
    }
  }
}

class EmbarcacionTecnicoWidget extends StatelessWidget {
  final InspectionFormController controller;

  const EmbarcacionTecnicoWidget({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return SeccionFormulario(
      titulo: 'Datos de la embarcación',
      icono: Icons.directions_boat_outlined,
      margin: kMargenSeccion,
      children: [
        NumeroInformeFila(controller: controller.numeroInformeController),
        HorarioInspeccion(controller: controller),
        const SizedBox(height: 12),
        CampoTexto(
          etiqueta: 'N° de zarpe',
          icono: Icons.confirmation_number_outlined,
          controller: controller.numeroZarpeCtrl,
          onChanged: (_) => controller.guardarBorrador(silent: true),
        ),
        const SizedBox(height: 12),
        CampoTexto(
          etiqueta: 'Correo de la empresa de servicios',
          icono: Icons.email_outlined,
          controller: controller.correoEmpresaServiciosCtrl,
          teclado: TextInputType.emailAddress,
          opcional: true,
          onChanged: (_) => controller.guardarBorrador(silent: true),
        ),
      ],
    );
  }
}
