import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../shared/widgets/campo_seleccion.dart';
import '../../../../shared/widgets/formulario_ui.dart';
import '../../domain/formato_inspeccion.dart';
import '../../domain/tipos_inspeccion.dart';
import '../controllers/inspection_setup_controller.dart';
import 'inspection_form_screen.dart';

/// Color del módulo de inspecciones.
const Color _kColor = Color(0xFF003366);

/// Datos antes de comenzar una inspección (o una bitácora con puerto cerrado).
/// Orden: puerto → inspección y tipo de informe → ubicación → servicio, para
/// que el pre zarpe se elija antes que el centro (pre zarpe no lleva centro).
class InspectionSetupScreen extends StatelessWidget {
  /// Formato interno del informe (`FormatoInspeccion`): lo fija el módulo.
  final String formato;

  const InspectionSetupScreen({
    super.key,
    this.formato = FormatoInspeccion.estandar,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => InspectionSetupController(formato: formato),
      child: const _InspectionSetupView(),
    );
  }
}

class _InspectionSetupView extends StatelessWidget {
  const _InspectionSetupView();

  Future<void> _comenzar(
    BuildContext context,
    InspectionSetupController c,
  ) async {
    final success = await c.guardarActividad();
    if (!success || !context.mounted) return;
    if (c.esInspeccionCompleta) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => InspectionFormScreen(
            activityId: c.createdActivityId!,
            tipoActividad: c.finalActivityType!,
            nombreCentro: c.finalCentroNombre,
            numeroInformeInicial: c.numeroInformeController.text,
          ),
        ),
      );
    } else {
      Navigator.pop(context);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Bitácora guardada.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Provider.of<InspectionSetupController>(context);

    final error = c.errorMessage;
    if (error != null) {
      c.limpiarError();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error), backgroundColor: Colors.red),
        );
      });
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F8),
      appBar: AppBar(
        title: const Text('Nueva inspección'),
        backgroundColor: _kColor,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: c.isLoading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              top: false,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: [
                  SeccionFormulario(
                    color: _kColor,
                    titulo: 'Puerto',
                    children: [
                      SegmentosFormulario<String>(
                        valor: c.estadoPuerto ?? 'ABIERTO',
                        opciones: const [
                          ('ABIERTO', 'Abierto', Icons.lock_open_rounded),
                          ('CERRADO', 'Cerrado', Icons.lock_outline_rounded),
                        ],
                        onChanged: c.setEstadoPuerto,
                      ),
                      if (c.estadoPuerto == 'CERRADO') ...[
                        const SizedBox(height: 12),
                        CampoSeleccion<String>(
                          etiqueta: 'Actividad realizada',
                          icono: Icons.event_note_outlined,
                          color: Colors.deepOrange,
                          hint: 'Elige la actividad',
                          valor: c.actividadPuertoCerrado,
                          ayuda:
                              c.actividadPuertoCerrado == null ||
                                  c.requiereInspeccion
                              ? null
                              : 'Se guarda como bitácora, sin inspección.',
                          opciones: [
                            for (final e in actividadesPuertoCerrado.entries)
                              OpcionSeleccion(valor: e.key, titulo: e.value),
                          ],
                          onChanged: c.setActividadPuertoCerrado,
                        ),
                      ],
                    ],
                  ),

                  if (c.requiereInspeccion)
                    SeccionFormulario(
                      color: _kColor,
                      titulo: 'Inspección',
                      children: [
                        CampoSeleccion<String>(
                          etiqueta: 'Tipo de inspección',
                          icono: Icons.fact_check_outlined,
                          color: _kColor,
                          hint: 'Elige el tipo',
                          valor: c.opcionTipo,
                          opciones: [
                            for (final o in c.opcionesTipo)
                              OpcionSeleccion(
                                valor: o.clave,
                                titulo: o.etiqueta,
                                subtitulo: o.descripcion.isEmpty
                                    ? null
                                    : o.descripcion,
                              ),
                          ],
                          onChanged: c.setOpcionTipo,
                        ),
                        if (c.eligeTipoInforme) ...[
                          const SizedBox(height: 14),
                          const RotuloFormulario('Tipo de informe'),
                          SegmentosFormulario<TipoInforme>(
                            valor: c.tipoInforme,
                            opciones: const [
                              (
                                TipoInforme.inicial,
                                'Inicial',
                                Icons.flag_outlined,
                              ),
                              (
                                TipoInforme.consecutiva,
                                'Consecutiva',
                                Icons.repeat_rounded,
                              ),
                              (
                                TipoInforme.preZarpe,
                                'Pre zarpe',
                                Icons.sailing_outlined,
                              ),
                            ],
                            onChanged: c.setTipoInforme,
                          ),
                          if (c.esPreZarpe) ...[
                            const SizedBox(height: 10),
                            const AvisoFormulario(
                              icono: Icons.verified_outlined,
                              color: Color(0xFF2E7D32),
                              texto:
                                  'Pre zarpe: va sin centro y el servicio '
                                  'queda como "Servicio Habilitado".',
                            ),
                          ],
                        ],
                      ],
                    ),

                  SeccionFormulario(
                    color: _kColor,
                    titulo: 'Ubicación',
                    children: [
                      CampoSeleccion<String>(
                        etiqueta: 'Área',
                        icono: Icons.place_outlined,
                        color: _kColor,
                        hint: 'Elige el área',
                        valor: c.areaId,
                        opciones: [
                          for (final a in c.areas)
                            OpcionSeleccion(
                              valor: a['id'].toString(),
                              titulo: a['nombre']?.toString() ?? '',
                            ),
                        ],
                        onChanged: (v) {
                          if (v != c.areaId) c.setArea(v);
                        },
                      ),
                      const SizedBox(height: 12),
                      CampoSeleccion<String>(
                        etiqueta: 'Centro',
                        icono: Icons.factory_outlined,
                        color: _kColor,
                        hint: c.esPreZarpe ? 'Sin centro' : 'Elige el centro',
                        habilitado: c.areaId != null && !c.esPreZarpe,
                        ayuda: c.esPreZarpe
                            ? 'El pre zarpe no lleva centro.'
                            : c.areaId == null
                            ? 'Primero elige el área.'
                            : null,
                        valor: c.esPreZarpe ? null : c.centroId,
                        opciones: [
                          for (final x in c.centros)
                            OpcionSeleccion(
                              valor: x['id'].toString(),
                              titulo: x['nombre']?.toString() ?? '',
                            ),
                        ],
                        onChanged: c.setCentro,
                      ),
                    ],
                  ),

                  if (c.requiereInspeccion && c.tipoActividad != null)
                    SeccionFormulario(
                      color: _kColor,
                      titulo: 'Servicio',
                      children: [
                        CampoSeleccion<String>(
                          etiqueta: c.tipoActividad == TipoInspeccion.buceo
                              ? 'Empresa de buceo'
                              : 'Contratista',
                          icono: Icons.business_outlined,
                          color: _kColor,
                          hint: 'Elige el servicio',
                          valor: c.contratistaId,
                          opciones: [
                            for (final x in c.contratistas)
                              OpcionSeleccion(
                                valor: x['id'].toString(),
                                titulo: x['nombre']?.toString() ?? '',
                              ),
                          ],
                          onChanged: (v) {
                            if (v != c.contratistaId) c.setContratista(v);
                          },
                        ),
                        const SizedBox(height: 12),
                        // Solo las embarcaciones del servicio elegido.
                        CampoSeleccion<String>(
                          etiqueta: 'Embarcación',
                          icono: Icons.directions_boat_outlined,
                          color: _kColor,
                          opcional: true,
                          hint: 'Elige la embarcación',
                          habilitado: c.contratistaId != null,
                          ayuda: c.contratistaId == null
                              ? 'Primero elige el servicio.'
                              : c.embarcaciones.isEmpty
                              ? 'Este servicio no tiene embarcaciones. Si está '
                                    'en otro servicio, reasígnala en '
                                    'Administración.'
                              : null,
                          valor: c.embarcacionId,
                          opciones: [
                            for (final x in c.embarcaciones)
                              OpcionSeleccion(
                                valor: x['id'].toString(),
                                titulo: x['nombre']?.toString() ?? '',
                              ),
                          ],
                          onChanged: c.setEmbarcacion,
                        ),
                        const SizedBox(height: 14),
                        _NumeroInforme(texto: c.numeroInformeController.text),
                      ],
                    ),

                  const SizedBox(height: 8),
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
                      onPressed: c.isSaving || !c.validarFormulario()
                          ? null
                          : () => _comenzar(context, c),
                      icon: c.isSaving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : Icon(
                              c.requiereInspeccion
                                  ? Icons.arrow_forward_rounded
                                  : Icons.save_outlined,
                            ),
                      label: Text(
                        c.isSaving
                            ? 'Guardando…'
                            : c.requiereInspeccion
                            ? 'Comenzar inspección'
                            : 'Guardar bitácora',
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

/// Bloque blanco con título.
/// El número real lo asigna Supabase al finalizar; aquí solo se muestra el
/// estimado (`~N`) si hay.
class _NumeroInforme extends StatelessWidget {
  final String texto;
  const _NumeroInforme({required this.texto});

  @override
  Widget build(BuildContext context) {
    final estimado = texto.trim();
    return Row(
      children: [
        Icon(
          Icons.confirmation_number_outlined,
          size: 18,
          color: Colors.grey.shade600,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            estimado.isEmpty
                ? 'N° de informe: se asigna al finalizar'
                : 'N° de informe estimado: $estimado (se confirma al finalizar)',
            style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
          ),
        ),
      ],
    );
  }
}
