import 'package:http/http.dart' as http;
import 'package:printing/printing.dart';

/// Descarga el PDF y abre el menú de compartir del teléfono (WhatsApp, etc.);
/// en la web lo descarga. Lanza una excepción si no se pudo descargar.
Future<void> compartirPdf(String url, String nombre) async {
  final r = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 30));
  if (r.statusCode != 200) throw StateError('PDF: HTTP ${r.statusCode}');
  await Printing.sharePdf(bytes: r.bodyBytes, filename: nombre);
}
