import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../shared/utils/compartir_pdf.dart';

/// Tarjeta nueva del Historial: primero dónde y cuánto, después el detalle, y
/// dos acciones (ver y compartir el PDF). Se estrena en Lavado de redes; está
/// hecha sin nada propio del módulo para pasar las demás a este diseño.
class TarjetaHistorial extends StatefulWidget {
  final String tipo;
  final IconData icono;
  final Color color;
  final String titulo;
  final DateTime? fecha;
  final String? folio;

  /// Lo más importante del registro, en grande (ej. "3.200 m²").
  final String? cifra;
  final String? detalle;
  final String? persona;
  final String? pdfUrl;
  final bool pendiente;

  const TarjetaHistorial({
    super.key,
    required this.tipo,
    required this.icono,
    required this.color,
    required this.titulo,
    this.fecha,
    this.folio,
    this.cifra,
    this.detalle,
    this.persona,
    this.pdfUrl,
    this.pendiente = false,
  });

  @override
  State<TarjetaHistorial> createState() => _TarjetaHistorialState();
}

class _TarjetaHistorialState extends State<TarjetaHistorial> {
  bool _ocupado = false;

  Future<void> _hacer(Future<void> Function() accion, String error) async {
    setState(() => _ocupado = true);
    try {
      await accion();
    } catch (e) {
      debugPrint('⚠️ $error $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error)));
      }
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final gris = TextStyle(fontSize: 13, color: Colors.grey.shade700);
    final conPdf = !w.pendiente && (w.pdfUrl ?? '').isNotEmpty;
    final persona = w.persona?.trim() ?? '';
    final linea = Divider(height: 1, color: Colors.grey.shade300);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade300),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(w.icono, size: 18, color: w.color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  [w.tipo, if ((w.folio ?? '').isNotEmpty) w.folio].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: w.color,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                w.fecha == null
                    ? 'Sin fecha'
                    : DateFormat('dd/MM/yyyy').format(w.fecha!),
                style: gris,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      w.titulo,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                      ),
                    ),
                    if (persona.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        persona,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: gris,
                      ),
                    ],
                  ],
                ),
              ),
              if (w.cifra != null) ...[
                const SizedBox(width: 12),
                Text(
                  w.cifra!,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                    color: w.color,
                  ),
                ),
              ],
            ],
          ),
          if ((w.detalle ?? '').isNotEmpty) ...[
            const SizedBox(height: 10),
            linea,
            const SizedBox(height: 10),
            Text(w.detalle!, style: gris.copyWith(height: 1.45)),
          ],
          const SizedBox(height: 10),
          linea,
          if (conPdf)
            Row(
              children: [
                Expanded(
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: w.color,
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: _ocupado
                        ? null
                        : () => _hacer(() async {
                            final ok = await launchUrl(
                              Uri.parse(w.pdfUrl!),
                              mode: LaunchMode.externalApplication,
                            );
                            if (!ok) throw StateError('launchUrl');
                          }, 'No se pudo abrir el PDF.'),
                    icon: const Icon(Icons.picture_as_pdf_outlined, size: 20),
                    label: const Text('Ver PDF'),
                  ),
                ),
                Expanded(
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: w.color,
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: _ocupado
                        ? null
                        : () => _hacer(
                            () => compartirPdf(
                              w.pdfUrl!,
                              [
                                    w.tipo,
                                    if ((w.folio ?? '').isNotEmpty) w.folio,
                                    '.pdf',
                                  ]
                                  .join('_')
                                  .replaceAll(' ', '_')
                                  .replaceAll('_.pdf', '.pdf'),
                            ),
                            'No se pudo compartir el PDF.',
                          ),
                    icon: const Icon(Icons.share_outlined, size: 20),
                    label: const Text('Compartir'),
                  ),
                ),
              ],
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  Icon(
                    w.pendiente
                        ? Icons.cloud_upload_outlined
                        : Icons.hourglass_empty_rounded,
                    size: 18,
                    color: Colors.orange.shade800,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      w.pendiente
                          ? 'En este teléfono. El PDF sale al sincronizar.'
                          : 'El PDF todavía no está listo.',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.orange.shade900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
