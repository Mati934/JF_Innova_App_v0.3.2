import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/services/empresa_logo_service.dart';
import '../../../core/utils/rut_utils.dart';
import '../domain/lavado_redes_models.dart';

/// Versión del generador: todo cambio de contenido o diseño sube su patch.
const String kLavadoRedesPdfVersion = '0.1.0';

typedef LavadoRedesPdfParams = ({
  FichaLavado ficha,
  Uint8List fontRegular,
  Uint8List fontBold,
  Uint8List? logo,
});

/// Entry point para `compute()`.
Future<Uint8List> generateLavadoRedesPdfEntryPoint(LavadoRedesPdfParams p) =>
    LavadoRedesPdfService._generar(p);

/// PDF de la ficha diaria, en una hoja: cuánto se lavó (lo primero que se
/// lee), dónde y cuándo, el detalle por red, quiénes trabajaron y las firmas
/// siempre al final de la hoja.
class LavadoRedesPdfService {
  const LavadoRedesPdfService();

  static const _marca = PdfColor.fromInt(0xFF00697A);
  static const _marcaSuave = PdfColor.fromInt(0xFFE8F2F4);
  static const _tinta = PdfColor.fromInt(0xFF1F2A30);
  static const _gris = PdfColor.fromInt(0xFF5C6B73);
  static const _linea = PdfColor.fromInt(0xFFD3DBDE);

  // Escala: 7.5 (rótulos) · 9.5 (cuerpo) · 15 (título) · 34 (total).
  static const _rotulo = pw.TextStyle(fontSize: 7.5, color: _gris);
  static const _cuerpo = pw.TextStyle(fontSize: 9.5, color: _tinta);
  static final _fuerte = _cuerpo.copyWith(fontWeight: pw.FontWeight.bold);

  Future<Uint8List> generar(FichaLavado ficha) async {
    final reg = await rootBundle.load('assets/fonts/OpenSans-Regular.ttf');
    final bold = await rootBundle.load('assets/fonts/OpenSans-Bold.ttf');
    Uint8List? logo;
    try {
      logo = await EmpresaLogoService.instance.getLogoForEmpresa(
        empresaId: ficha.empresaId,
        fallbackAsset: null,
      );
    } catch (_) {}
    return compute(generateLavadoRedesPdfEntryPoint, (
      ficha: ficha,
      fontRegular: reg.buffer.asUint8List(),
      fontBold: bold.buffer.asUint8List(),
      logo: logo,
    ));
  }

  static Future<Uint8List> _generar(LavadoRedesPdfParams p) async {
    final f = p.ficha;
    final logo = p.logo == null ? null : pw.MemoryImage(p.logo!);
    final doc = pw.Document(
      title: 'Lavado de redes ${f.correlativo ?? ''}'.trim(),
    );
    doc.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.fromLTRB(44, 36, 44, 32),
          theme: pw.ThemeData.withFont(
            base: pw.Font.ttf(p.fontRegular.buffer.asByteData()),
            bold: pw.Font.ttf(p.fontBold.buffer.asByteData()),
          ),
        ),
        header: (ctx) => _encabezado(f, logo),
        footer: _pie,
        build: (_) => [
          _resumen(f),
          pw.SizedBox(height: 16),
          _titulo('Redes lavadas'),
          _tablaRedes(f),
          pw.SizedBox(height: 16),
          _titulo('Personal'),
          _personal(f),
          if (f.observaciones.trim().isNotEmpty) ...[
            pw.SizedBox(height: 14),
            _titulo('Observaciones'),
            pw.Text(
              f.observaciones.trim(),
              style: _cuerpo,
              overflow: pw.TextOverflow.span,
            ),
          ],
          pw.SizedBox(height: 16),
          pw.Spacer(),
          _firmas(f),
        ],
      ),
    );
    return doc.save();
  }

  static pw.Widget _encabezado(FichaLavado f, pw.MemoryImage? logo) =>
      pw.Container(
        margin: const pw.EdgeInsets.only(bottom: 16),
        padding: const pw.EdgeInsets.only(bottom: 10),
        decoration: const pw.BoxDecoration(
          border: pw.Border(bottom: pw.BorderSide(color: _marca, width: 1.5)),
        ),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            if (logo != null) ...[
              pw.ConstrainedBox(
                constraints: const pw.BoxConstraints(
                  maxWidth: 110,
                  maxHeight: 40,
                ),
                child: pw.Image(logo, fit: pw.BoxFit.contain),
              ),
              pw.SizedBox(width: 14),
            ],
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'Lavado de redes',
                    style: pw.TextStyle(
                      fontSize: 15,
                      fontWeight: pw.FontWeight.bold,
                      color: _marca,
                    ),
                  ),
                  pw.Text('Ficha de trabajo diario', style: _rotulo),
                ],
              ),
            ),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text(
                  f.correlativo ?? 'Vista previa',
                  style: pw.TextStyle(
                    fontSize: 15,
                    fontWeight: pw.FontWeight.bold,
                    color: _tinta,
                  ),
                ),
                if (f.numeroTalonario.trim().isNotEmpty)
                  pw.Text(
                    'Talonario N° ${f.numeroTalonario.trim()}',
                    style: _rotulo,
                  ),
              ],
            ),
          ],
        ),
      );

  /// Lo que hay que entender en 30 segundos: cuánto, dónde y cuándo.
  static pw.Widget _resumen(FichaLavado f) {
    final n = f.redes.length;
    final metodos = f.m2PorMetodo;
    return pw.Container(
      padding: const pw.EdgeInsets.all(16),
      decoration: pw.BoxDecoration(
        color: _marcaSuave,
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            flex: 5,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('Total lavado', style: _rotulo),
                pw.FittedBox(
                  fit: pw.BoxFit.scaleDown,
                  alignment: pw.Alignment.centerLeft,
                  child: pw.Text(
                    '${formatoNumero(f.totalM2)} m²',
                    style: pw.TextStyle(
                      fontSize: 34,
                      fontWeight: pw.FontWeight.bold,
                      color: _marca,
                    ),
                  ),
                ),
                pw.Text(
                  metodos.length == 1
                      ? '${n == 1 ? '1 red' : '$n redes'} · ${metodos.keys.first}'
                      : (n == 1 ? '1 red' : '$n redes'),
                  style: _cuerpo,
                ),
                if (metodos.length > 1) ...[
                  pw.SizedBox(height: 6),
                  _reparto(metodos, f.totalM2),
                ],
              ],
            ),
          ),
          pw.SizedBox(width: 20),
          pw.Expanded(
            flex: 6,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                _dato('Centro', f.centro),
                _dato('Fecha', _fecha(f.fecha)),
                _dato('Horario', _horario(f)),
                _dato('Puerto', f.nombrePuerto, ultimo: true),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Barra partida por método, con su cantidad escrita (se lee en gris).
  static pw.Widget _reparto(Map<String, double> metodos, double total) {
    const tonos = [
      _marca,
      PdfColor.fromInt(0xFF7FB5BE),
      PdfColor.fromInt(0xFFB9C4C8),
    ];
    final entradas = metodos.entries.toList();
    PdfColor tono(int i) => tonos[math.min(i, tonos.length - 1)];
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Row(
          children: [
            for (var i = 0; i < entradas.length; i++)
              pw.Expanded(
                flex: math.max(1, (entradas[i].value * 1000 / total).round()),
                child: pw.Container(
                  height: 6,
                  margin: pw.EdgeInsets.only(left: i == 0 ? 0 : 1.5),
                  color: tono(i),
                ),
              ),
          ],
        ),
        pw.SizedBox(height: 4),
        pw.Wrap(
          spacing: 10,
          runSpacing: 2,
          children: [
            for (var i = 0; i < entradas.length; i++)
              pw.Row(
                mainAxisSize: pw.MainAxisSize.min,
                children: [
                  pw.Container(width: 6, height: 6, color: tono(i)),
                  pw.SizedBox(width: 4),
                  pw.Text(
                    '${entradas[i].key} ${formatoNumero(entradas[i].value)} m²',
                    style: _rotulo.copyWith(color: _tinta),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }

  static pw.Widget _dato(String rotulo, String valor, {bool ultimo = false}) =>
      pw.Container(
        padding: pw.EdgeInsets.only(top: 3, bottom: ultimo ? 0 : 4),
        decoration: ultimo
            ? null
            : const pw.BoxDecoration(
                border: pw.Border(
                  bottom: pw.BorderSide(color: _linea, width: 0.6),
                ),
              ),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.SizedBox(
              width: 52,
              child: pw.Text(rotulo, style: _cuerpo.copyWith(color: _gris)),
            ),
            pw.Expanded(child: pw.Text(valor, style: _fuerte)),
          ],
        ),
      );

  static pw.Widget _titulo(String t) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 5),
    child: pw.Text(t, style: _fuerte.copyWith(color: _marca)),
  );

  /// Una fila por red. Con muchas redes se aprietan las filas para que la
  /// ficha siga en una hoja.
  static pw.Widget _tablaRedes(FichaLavado f) {
    final n = f.redes.length;
    final aire = n <= 10 ? 5.0 : (n <= 18 ? 2.6 : 0.8);
    final compacta = n > 18;
    final base = compacta ? _cuerpo.copyWith(fontSize: 7.5) : _cuerpo;
    pw.Widget celda(String t, {bool der = false, pw.TextStyle? estilo}) =>
        pw.Padding(
          padding: pw.EdgeInsets.symmetric(vertical: aire, horizontal: 4),
          child: pw.Text(
            t.isEmpty ? '—' : t,
            style: estilo ?? base,
            textAlign: der ? pw.TextAlign.right : pw.TextAlign.left,
          ),
        );
    const borde = pw.BorderSide(color: _linea, width: 0.6);
    return pw.Table(
      columnWidths: const {
        0: pw.FlexColumnWidth(1.1),
        1: pw.FlexColumnWidth(1.7),
        2: pw.FlexColumnWidth(3),
        3: pw.FlexColumnWidth(1.4),
        4: pw.FlexColumnWidth(2.1),
        5: pw.FlexColumnWidth(1.3),
      },
      children: [
        pw.TableRow(
          repeat: true,
          decoration: const pw.BoxDecoration(
            border: pw.Border(bottom: pw.BorderSide(color: _marca, width: 1)),
          ),
          children: [
            for (final (t, der) in const [
              ('Jaula', false),
              ('Código', false),
              ('Red', false),
              ('Lavado', false),
              ('Ancho × paredes × prof.', true),
              ('m²', true),
            ])
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(
                  vertical: 3,
                  horizontal: 4,
                ),
                child: pw.Text(
                  t,
                  style: _rotulo,
                  textAlign: der ? pw.TextAlign.right : pw.TextAlign.left,
                ),
              ),
          ],
        ),
        for (final r in f.redes)
          pw.TableRow(
            verticalAlignment: pw.TableCellVerticalAlignment.middle,
            decoration: const pw.BoxDecoration(
              border: pw.Border(bottom: borde),
            ),
            children: [
              celda(
                r.jaula.trim(),
                estilo: base.copyWith(fontWeight: pw.FontWeight.bold),
              ),
              celda(r.codigo.trim()),
              celda(r.nombreCompleto),
              celda(r.nombreMetodo),
              celda(r.medidas, der: true),
              celda(
                formatoNumero(r.m2),
                der: true,
                estilo: base.copyWith(fontWeight: pw.FontWeight.bold),
              ),
            ],
          ),
      ],
    );
  }

  static pw.Widget _personal(FichaLavado f) => pw.Wrap(
    spacing: 16,
    runSpacing: 5,
    children: [
      for (final o in f.operarios)
        pw.SizedBox(
          width: 245,
          child: pw.Row(
            children: [
              pw.Expanded(child: pw.Text(o.nombre, style: _cuerpo)),
              pw.SizedBox(width: 6),
              pw.Text(RutUtils.format(o.rut), style: _rotulo),
            ],
          ),
        ),
    ],
  );

  static pw.Widget _firmas(FichaLavado f) {
    pw.Widget firma(String rol, String nombre, Uint8List? img) => pw.Expanded(
      child: pw.Column(
        children: [
          pw.SizedBox(
            height: 58,
            child: img == null
                ? null
                : pw.Image(pw.MemoryImage(img), fit: pw.BoxFit.contain),
          ),
          pw.Container(
            margin: const pw.EdgeInsets.only(top: 2, bottom: 4),
            height: 0.8,
            color: _tinta,
          ),
          pw.Text(nombre, style: _fuerte, textAlign: pw.TextAlign.center),
          pw.Text(rol, style: _rotulo),
        ],
      ),
    );
    return pw.Inseparable(
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          firma('Por el servicio', f.firmaServicioNombre, f.firmaServicio),
          pw.SizedBox(width: 48),
          firma('Por el centro', f.firmaCentroNombre, f.firmaCentro),
        ],
      ),
    );
  }

  static pw.Widget _pie(pw.Context ctx) => pw.Container(
    margin: const pw.EdgeInsets.only(top: 14),
    padding: const pw.EdgeInsets.only(top: 5),
    decoration: const pw.BoxDecoration(
      border: pw.Border(top: pw.BorderSide(color: _linea, width: 0.6)),
    ),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(
          'Generado por Servimaf  |  +56 9 8383 3177  |  v$kLavadoRedesPdfVersion',
          style: _rotulo,
        ),
        pw.Text(
          'Página ${ctx.pageNumber} de ${ctx.pagesCount}',
          style: _rotulo,
        ),
      ],
    ),
  );

  static String _fecha(DateTime d) {
    const dias = [
      'lunes',
      'martes',
      'miércoles',
      'jueves',
      'viernes',
      'sábado',
      'domingo', //
    ];
    const meses = [
      'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', //
      'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre',
    ];
    final dia = dias[d.weekday - 1];
    return '${dia[0].toUpperCase()}${dia.substring(1)} ${d.day} de '
        '${meses[d.month - 1]} de ${d.year}';
  }

  /// "08:00 a 17:30 (9 h 30 min)".
  static String _horario(FichaLavado f) {
    final salida = f.horaSalida;
    if (salida == null) return 'Desde las ${f.horaIngreso}';
    int min(String h) =>
        int.parse(h.substring(0, 2)) * 60 + int.parse(h.substring(3));
    final d = min(salida) - min(f.horaIngreso);
    final base = '${f.horaIngreso} a $salida';
    if (d <= 0) return base;
    final h = d ~/ 60, m = d % 60;
    return '$base (${[if (h > 0) '$h h', if (m > 0) '$m min'].join(' ')})';
  }
}
