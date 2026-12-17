import 'dart:io';

import 'package:flutter/material.dart';

import '../../domain/ast_hallazgo_vinculo.dart';

/// Color de los avisos de vínculo (ámbar: llama la atención sin ser error).
const Color _kAviso = Color(0xFFB26A00);
const Color _kVinculado = Color(0xFF00695C);

/// Miniatura de la evidencia del hallazgo anterior: URL (ya subida) o ruta
/// local (AST de este teléfono). Sin foto o sin internet, un ícono.
class AstFotoMini extends StatelessWidget {
  final String? foto;
  final double size;
  const AstFotoMini({super.key, required this.foto, this.size = 56});

  @override
  Widget build(BuildContext context) {
    final vacio = Container(
      width: size,
      height: size,
      color: Colors.grey.shade200,
      child: Icon(
        Icons.image_not_supported_outlined,
        color: Colors.grey.shade500,
      ),
    );
    final f = foto;
    if (f == null || f.isEmpty) return _redondear(vacio);
    final img = f.startsWith('http')
        ? Image.network(
            f,
            width: size,
            height: size,
            fit: BoxFit.cover,
            cacheWidth: (size * 3).round(),
            errorBuilder: (_, _, _) => vacio,
          )
        : Image.file(
            File(f),
            width: size,
            height: size,
            fit: BoxFit.cover,
            cacheWidth: (size * 3).round(),
            errorBuilder: (_, _, _) => vacio,
          );
    return _redondear(img);
  }

  Widget _redondear(Widget w) =>
      ClipRRect(borderRadius: BorderRadius.circular(8), child: w);
}

/// Franja del hallazgo ya vinculado: "Repite: «...» · AST-2026-0655 · 29 oct".
class AstVinculadoBanner extends StatelessWidget {
  final String titulo;
  final String? referencia;
  final bool automatico;
  final VoidCallback onQuitar;

  /// Encabezado (en fotos con observación: "Repite una observación pendiente").
  final String etiqueta;

  const AstVinculadoBanner({
    super.key,
    required this.titulo,
    required this.referencia,
    required this.onQuitar,
    this.automatico = false,
    this.etiqueta = 'Repite un hallazgo pendiente',
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
      color: _kVinculado.withValues(alpha: 0.08),
      child: Row(
        children: [
          const Icon(Icons.link_rounded, color: _kVinculado),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  etiqueta,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: _kVinculado,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '«$titulo»',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (referencia != null && referencia!.isNotEmpty)
                  Text(
                    referencia!,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                  ),
                Text(
                  'Se suma al mismo ticket como nueva ocurrencia.',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onQuitar,
            style: TextButton.styleFrom(foregroundColor: _kVinculado),
            child: const Text('Quitar'),
          ),
        ],
      ),
    );
  }
}

/// Sugerencia cuando el auditor escribe algo muy parecido a un hallazgo
/// pendiente del mismo servicio sin haberlo vinculado. Muestra el anterior
/// (título, detalle, foto) para compararlo y deja claro que, si es el mismo,
/// DEBE vincularlo.
class AstSugerenciaVinculo extends StatelessWidget {
  final AstHallazgoAbierto pendiente;
  final VoidCallback onVincular;
  final VoidCallback onNoEsElMismo;

  /// Textos para reutilizarla con fotos con observación.
  final String titulo;
  final String siEsElMismo;
  final String noEsElMismo;

  const AstSugerenciaVinculo({
    super.key,
    required this.pendiente,
    required this.onVincular,
    required this.onNoEsElMismo,
    this.titulo = 'Parece el mismo hallazgo que ya está pendiente',
    this.siEsElMismo = 'Si es el mismo hallazgo, ',
    this.noEsElMismo = 'No es el mismo',
  });

  @override
  Widget build(BuildContext context) {
    final p = pendiente;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      decoration: BoxDecoration(
        color: _kAviso.withValues(alpha: 0.09),
        border: const Border(left: BorderSide(color: _kAviso, width: 4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: _kAviso),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  titulo,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: _kAviso,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AstFotoMini(foto: p.fotoUrl),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.tituloVisible,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    if (p.detalle.trim().isNotEmpty)
                      Text(
                        p.detalle.trim(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Colors.grey.shade800,
                        ),
                      ),
                    const SizedBox(height: 2),
                    Text(
                      _referenciaLarga(p),
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text.rich(
            TextSpan(
              style: TextStyle(fontSize: 13, color: Colors.grey.shade900),
              children: [
                TextSpan(text: siEsElMismo),
                const TextSpan(
                  text: 'debes vincularlo',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                const TextSpan(
                  text:
                      ': así se suma al ticket que ya existe y no se crea '
                      'otro ticket duplicado.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: onNoEsElMismo,
                style: TextButton.styleFrom(
                  foregroundColor: Colors.grey.shade800,
                ),
                child: Text(noEsElMismo),
              ),
              const SizedBox(width: 6),
              FilledButton.icon(
                onPressed: onVincular,
                icon: const Icon(Icons.link_rounded, size: 18),
                label: const Text('Vincular'),
                style: FilledButton.styleFrom(backgroundColor: _kAviso),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

String _referenciaLarga(AstHallazgoAbierto p) {
  final partes = <String>[
    p.referencia,
    if (p.codigoTicket != null) p.codigoTicket!,
    if (p.local)
      'sin ticket aún'
    else if (p.ocurrencias > 1)
      '${p.ocurrencias} ocurrencias',
  ];
  return partes.join(' · ');
}

/// Hoja para elegir el hallazgo pendiente que se repite. Devuelve el elegido.
Future<AstHallazgoAbierto?> elegirHallazgoPendiente(
  BuildContext context, {
  required List<AstHallazgoAbierto> pendientes,
  String? embarcacionId,
  String titulo = 'Repetir hallazgo pendiente',
  String descripcion =
      'Hallazgos de este servicio que siguen abiertos. Si vuelves a '
      'encontrar uno, elígelo: se suma a su ticket en vez de crear otro.',
}) {
  return showModalBottomSheet<AstHallazgoAbierto>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (ctx, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Text(
            titulo,
            style: Theme.of(
              ctx,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(descripcion, style: TextStyle(color: Colors.grey.shade700)),
          const SizedBox(height: 12),
          for (final p in pendientes)
            Card(
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: Colors.grey.shade300),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => Navigator.pop(ctx, p),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AstFotoMini(foto: p.fotoUrl, size: 64),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.tituloVisible,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (p.detalle.trim().isNotEmpty)
                              Text(
                                p.detalle.trim(),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: Colors.grey.shade800,
                                ),
                              ),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  _referenciaLarga(p),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade700,
                                  ),
                                ),
                                if ((p.embarcacionId ?? '') ==
                                        (embarcacionId ?? '') &&
                                    embarcacionId != null)
                                  _Chip('Misma embarcación'),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _Chip extends StatelessWidget {
  final String texto;
  const _Chip(this.texto);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: _kVinculado.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      texto,
      style: const TextStyle(
        fontSize: 11,
        color: _kVinculado,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}
