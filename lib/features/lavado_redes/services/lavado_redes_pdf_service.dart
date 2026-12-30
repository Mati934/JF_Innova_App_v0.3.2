import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/database/database_helper.dart';
import '../../../core/services/empresa_logo_service.dart';
import '../../../core/utils/rut_utils.dart';
import '../domain/lavado_redes_models.dart';

/// Versión del generador: todo cambio de contenido o diseño sube su patch.
const String kLavadoRedesPdfVersion = '0.2.0';

typedef LavadoRedesPdfParams = ({
  FichaLavado ficha,
  Uint8List fontRegular,
  Uint8List fontBold,
  Uint8List? logo,
  String? empresa,
});

/// Entry point para `compute()`.
Future<Uint8List> generateLavadoRedesPdfEntryPoint(LavadoRedesPdfParams p) =>
    LavadoRedesPdfService._generar(p);

/// Redes con el mismo tipo, lavado y medidas: se escriben una sola vez.
typedef _Grupo = List<RedLavada>;

/// PDF de la ficha diaria, en una hoja que termina donde termina el contenido:
/// dónde y cuándo, un bloque por trabajo (tipo de red y lavado) con sus
/// jaulas, el total, quiénes trabajaron y las firmas al final. Si no cabe en
/// una A4 se aprieta, y si aun así no cabe pasa a varias hojas.
class LavadoRedesPdfService {
  const LavadoRedesPdfService();

  static const _marca = PdfColor.fromInt(0xFF00697A);
  static const _marcaSuave = PdfColor.fromInt(0xFFE8F2F4);
  static const _tinta = PdfColor.fromInt(0xFF1F2A30);
  static const _gris = PdfColor.fromInt(0xFF5C6B73);
  static const _linea = PdfColor.fromInt(0xFFC9D3D7);
  static const _borde = pw.BorderSide(color: _linea, width: 0.8);
  static const _radio = pw.Radius.circular(5);

  // Escala: 7.5 (rótulos) · 9.5 (cuerpo) · 11 (trabajo) · 15 (título) · 22.
  static const _rotulo = pw.TextStyle(fontSize: 7.5, color: _gris);
  static const _cuerpo = pw.TextStyle(fontSize: 9.5, color: _tinta);
  static final _fuerte = _cuerpo.copyWith(fontWeight: pw.FontWeight.bold);
  static final _trabajo = _fuerte.copyWith(fontSize: 11);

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
    String? empresa;
    try {
      final db = await DatabaseHelper.instance.database;
      final filas = await db.query(
        'empresas',
        columns: ['nombre'],
        where: 'id = ?',
        whereArgs: [ficha.empresaId ?? ''],
      );
      if (filas.isNotEmpty) empresa = filas.first['nombre']?.toString();
    } catch (_) {}
    return compute(generateLavadoRedesPdfEntryPoint, (
      ficha: ficha,
      fontRegular: reg.buffer.asUint8List(),
      fontBold: bold.buffer.asUint8List(),
      logo: logo,
      empresa: empresa,
    ));
  }

  static Future<Uint8List> _generar(LavadoRedesPdfParams p) async {
    final tema = pw.ThemeData.withFont(
      base: pw.Font.ttf(p.fontRegular.buffer.asByteData()),
      bold: pw.Font.ttf(p.fontBold.buffer.asByteData()),
    );
    pw.PageTheme hoja(PdfPageFormat formato) => pw.PageTheme(
      pageFormat: formato,
      margin: const pw.EdgeInsets.fromLTRB(44, 36, 44, 32),
      theme: tema,
    );
    pw.Document nuevo() => pw.Document(
      title: 'Lavado de redes ${p.ficha.correlativo ?? ''}'.trim(),
    );

    const a4 = PdfPageFormat.a4;
    for (final compacta in [false, true]) {
      final una = nuevo()
        ..addPage(
          pw.Page(
            pageTheme: hoja(PdfPageFormat(a4.width, double.infinity)),
            build: (_) => pw.Column(
              mainAxisSize: pw.MainAxisSize.min,
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                _encabezado(p),
                ..._contenido(p.ficha, compacta: compacta),
                pw.SizedBox(height: compacta ? 8 : 14),
                _firmas(p.ficha, compacta: compacta),
                _pie(1, 1),
              ],
            ),
          ),
        );
      final bytes = await una.save();
      // El alto se conoce recién al armar la hoja.
      final alto = una.document.pdfPageList.pages.first.pageFormat.height;
      if (alto <= a4.height) return bytes;
    }

    final varias = nuevo()
      ..addPage(
        pw.MultiPage(
          pageTheme: hoja(a4),
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          header: (_) => _encabezado(p),
          footer: (ctx) => _pie(ctx.pageNumber, ctx.pagesCount),
          build: (_) => [
            ..._contenido(p.ficha, cortable: true),
            pw.SizedBox(height: 14),
            pw.Spacer(),
            pw.Inseparable(child: _firmas(p.ficha)),
          ],
        ),
      );
    return varias.save();
  }

  /// [cortable]: en piezas sueltas, para que pase de una hoja a otra.
  static List<pw.Widget> _contenido(
    FichaLavado f, {
    bool compacta = false,
    bool cortable = false,
  }) {
    final obs = f.observaciones.trim();
    final columnas = f.operarios.length > 3 ? 2 : 1;
    final personas = [
      for (var i = 0; i < f.operarios.length; i += columnas)
        pw.Row(
          children: [
            for (var c = i; c < i + columnas; c++)
              pw.Expanded(
                child: c < f.operarios.length
                    ? _persona(f.operarios[c], compacta: compacta)
                    : pw.SizedBox(),
              ),
          ],
        ),
    ];
    final aire = compacta ? 7.0 : 14.0;
    return [
      _jornada(f),
      pw.SizedBox(height: aire),
      pw.Text('Trabajo realizado', style: _trabajo.copyWith(color: _marca)),
      pw.SizedBox(height: 6),
      for (final g in _agrupar(f.redes)) ...[
        for (var i = 0; i < g.length; i += _redesPorBloque)
          _bloqueTrabajo(
            g,
            g.sublist(i, math.min(i + _redesPorBloque, g.length)),
            total: f.redes.length,
            conTitulo: i == 0,
            continua: cortable && i > 0,
            compacta: compacta,
          ),
        pw.SizedBox(height: compacta ? 5 : 10),
      ],
      _total(f),
      pw.SizedBox(height: aire),
      if (cortable) ...[
        _titulo('Personal'),
        ...personas,
      ] else
        _caja('Personal', personas),
      if (obs.isNotEmpty) ...[
        pw.SizedBox(height: aire),
        if (cortable) ...[
          _titulo('Observaciones'),
          pw.Text(obs, style: _cuerpo, overflow: pw.TextOverflow.span),
        ] else
          _caja('Observaciones', [
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 8,
              ),
              child: pw.Text(obs, style: _cuerpo),
            ),
          ]),
      ],
    ];
  }

  static pw.Widget _encabezado(LavadoRedesPdfParams p) {
    final f = p.ficha;
    final empresa = p.empresa?.trim() ?? '';
    final planilla = f.numeroTalonario.trim();
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 12),
      padding: const pw.EdgeInsets.only(bottom: 10),
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: _marca, width: 1.5)),
      ),
      child: pw.Row(
        children: [
          if (p.logo != null) ...[
            pw.ConstrainedBox(
              constraints: const pw.BoxConstraints(
                maxWidth: 110,
                maxHeight: 40,
              ),
              child: pw.Image(pw.MemoryImage(p.logo!), fit: pw.BoxFit.contain),
            ),
            pw.SizedBox(width: 12),
          ],
          pw.Expanded(child: pw.Text(empresa, style: _trabajo)),
          pw.SizedBox(width: 12),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                'Lavado de redes',
                style: _trabajo.copyWith(fontSize: 15, color: _marca),
              ),
              pw.Row(
                mainAxisSize: pw.MainAxisSize.min,
                children: [
                  pw.Text(f.correlativo ?? 'Vista previa', style: _trabajo),
                  if (planilla.isNotEmpty)
                    pw.Text('  ·  Planilla N° $planilla', style: _rotulo),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _jornada(FichaLavado f) {
    pw.Widget dato(int flex, String rotulo, String valor) => pw.Expanded(
      flex: flex,
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(rotulo, style: _rotulo),
          pw.Text(valor, style: _fuerte),
        ],
      ),
    );
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        dato(13, 'Centro', f.centro),
        pw.SizedBox(width: 12),
        dato(13, 'Fecha', _fecha(f.fecha)),
        pw.SizedBox(width: 12),
        dato(13, 'Horario', _horario(f)),
        pw.SizedBox(width: 12),
        dato(9, 'Puerto', f.nombrePuerto),
      ],
    );
  }

  static List<_Grupo> _agrupar(List<RedLavada> redes) {
    final out = <String, _Grupo>{};
    for (final r in redes) {
      final clave = '${r.nombreCompleto}|${r.nombreMetodo}|${r.medidas}';
      (out[clave] ??= []).add(r);
    }
    return out.values.toList();
  }

  static const _redesPorBloque = 20;

  /// Un trabajo: qué red, con qué se lavó y sus medidas en el título; debajo,
  /// solo jaula y código. Los m² van por red si son pocas o si se escribieron
  /// a mano (ahí cada una puede ser distinta).
  static pw.Widget _bloqueTrabajo(
    _Grupo grupo,
    _Grupo redes, {
    required int total,
    required bool conTitulo,
    required bool continua,
    required bool compacta,
  }) {
    final r = grupo.first;
    final trabajo =
        '${r.nombreCompleto}, lavada con ${r.nombreMetodo.toLowerCase()}';
    final n = grupo.length;
    final pocas = total <= 4;
    final columnas = math.min(n, pocas ? 2 : (total <= 10 ? 3 : 4));
    final aire = compacta ? 2.5 : (pocas ? 12.0 : (total <= 10 ? 7.0 : 4.0));
    final m2 = grupo.fold(0.0, (a, x) => a + (x.m2 ?? 0));
    final conM2 = n > 1 && (pocas || r.medidas.isEmpty);

    pw.Widget celda(RedLavada x) {
      final jaula = x.jaula.trim();
      final codigo = x.codigo.trim();
      return pw.Padding(
        padding: pw.EdgeInsets.symmetric(horizontal: 12, vertical: aire),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            pw.Flexible(
              child: pw.FittedBox(
                fit: pw.BoxFit.scaleDown,
                child: pw.RichText(
                  text: pw.TextSpan(
                    children: [
                      pw.TextSpan(
                        text: jaula.isEmpty ? 'Sin jaula' : 'Jaula ',
                        style: _rotulo,
                      ),
                      pw.TextSpan(
                        text: jaula,
                        style: _trabajo.copyWith(fontSize: pocas ? 20 : 11),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Un texto vacío dentro de un FittedBox hace fallar el PDF.
            if (codigo.isNotEmpty || conM2) ...[
              pw.SizedBox(width: 6),
              pw.Flexible(
                child: pw.FittedBox(
                  fit: pw.BoxFit.scaleDown,
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      if (codigo.isNotEmpty)
                        pw.Text(codigo, style: _cuerpo.copyWith(color: _gris)),
                      if (conM2)
                        pw.Text(
                          '${formatoNumero(x.m2 ?? 0)} m²',
                          style: _fuerte,
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    }

    final bloque = pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: _linea, width: 0.8),
        borderRadius: const pw.BorderRadius.all(_radio),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          if (continua)
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 3,
              ),
              decoration: _fondoTitulo,
              child: pw.Text('$trabajo (continúa)', style: _rotulo),
            ),
          if (conTitulo)
            pw.Container(
              padding: pw.EdgeInsets.symmetric(
                horizontal: 12,
                vertical: compacta ? 3 : 7,
              ),
              decoration: _fondoTitulo,
              child: pw.Row(
                children: [
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(trabajo, style: _trabajo),
                        pw.Text(
                          r.medidas.isEmpty
                              ? '${_nRedes(n)}, ${r.aMano ? 'm² escritos a mano' : 'faltan las medidas'}'
                              : '${_nRedes(n)} de ${r.medidas} '
                                    '(ancho × paredes × profundidad)',
                          style: _rotulo,
                        ),
                      ],
                    ),
                  ),
                  pw.SizedBox(width: 12),
                  pw.Text(
                    '${formatoNumero(m2)} m²',
                    style: _trabajo.copyWith(fontSize: 15, color: _marca),
                  ),
                ],
              ),
            ),
          pw.Table(
            columnWidths: {
              for (var c = 0; c < columnas; c++) c: const pw.FlexColumnWidth(),
            },
            border: const pw.TableBorder(
              horizontalInside: _borde,
              verticalInside: _borde,
            ),
            children: [
              for (var i = 0; i < redes.length; i += columnas)
                pw.TableRow(
                  children: [
                    for (var c = i; c < i + columnas; c++)
                      c < redes.length ? celda(redes[c]) : pw.SizedBox(),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
    return pw.Inseparable(child: bloque);
  }

  static String _nRedes(int n) => n == 1 ? '1 red' : '$n redes';

  static pw.Widget _total(FichaLavado f) => pw.Container(
    padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: const pw.BoxDecoration(
      color: _marca,
      borderRadius: pw.BorderRadius.all(_radio),
    ),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(
          'Total lavado · ${_nRedes(f.redes.length)}',
          style: _trabajo.copyWith(color: PdfColors.white),
        ),
        pw.Text(
          '${formatoNumero(f.totalM2)} m²',
          style: _trabajo.copyWith(fontSize: 22, color: PdfColors.white),
        ),
      ],
    ),
  );

  static const _fondoTitulo = pw.BoxDecoration(
    color: _marcaSuave,
    borderRadius: pw.BorderRadius.vertical(top: _radio),
  );

  static pw.Widget _titulo(String t) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 5),
    child: pw.Text(t, style: _fuerte.copyWith(color: _marca)),
  );

  static pw.Widget _caja(String titulo, List<pw.Widget> filas) => pw.Container(
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: _linea, width: 0.8),
      borderRadius: const pw.BorderRadius.all(_radio),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: _fondoTitulo,
          child: pw.Text(titulo, style: _fuerte),
        ),
        for (var i = 0; i < filas.length; i++) ...[
          if (i > 0) pw.Container(height: 0.6, color: _linea),
          filas[i],
        ],
      ],
    ),
  );

  static pw.Widget _persona(OperarioLavado o, {bool compacta = false}) =>
      pw.Padding(
        padding: pw.EdgeInsets.symmetric(
          horizontal: 12,
          vertical: compacta ? 2 : 5,
        ),
        child: pw.Row(
          children: [
            pw.Expanded(child: pw.Text(o.nombre, style: _cuerpo)),
            pw.SizedBox(width: 6),
            pw.Text(
              RutUtils.format(o.rut),
              style: _cuerpo.copyWith(color: _gris),
            ),
          ],
        ),
      );

  static pw.Widget _firmas(FichaLavado f, {bool compacta = false}) {
    pw.Widget firma(String rol, String nombre, Uint8List? img) => pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.fromLTRB(16, 8, 16, 8),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: _linea, width: 0.8),
          borderRadius: const pw.BorderRadius.all(_radio),
        ),
        child: pw.Column(
          children: [
            pw.SizedBox(
              height: compacta ? 50 : 70,
              child: img == null
                  ? null
                  : pw.Image(pw.MemoryImage(img), fit: pw.BoxFit.contain),
            ),
            pw.Container(
              margin: const pw.EdgeInsets.only(top: 2, bottom: 4),
              height: 0.8,
              color: _tinta,
            ),
            pw.FittedBox(
              fit: pw.BoxFit.scaleDown,
              child: pw.Text(
                nombre.trim().isEmpty ? 'Sin nombre' : nombre.trim(),
                style: _fuerte,
              ),
            ),
            pw.Text(rol, style: _rotulo),
          ],
        ),
      ),
    );
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        firma('Por el servicio', f.firmaServicioNombre, f.firmaServicio),
        pw.SizedBox(width: 14),
        firma('Por el centro', f.firmaCentroNombre, f.firmaCentro),
      ],
    );
  }

  static pw.Widget _pie(int pagina, int paginas) => pw.Container(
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
        pw.Text('Página $pagina de $paginas', style: _rotulo),
      ],
    ),
  );

  static String _fecha(DateTime d) {
    const dias = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
    const meses = [
      'ene', 'feb', 'mar', 'abr', 'may', 'jun', //
      'jul', 'ago', 'sep', 'oct', 'nov', 'dic',
    ];
    return '${dias[d.weekday - 1]} ${d.day} de ${meses[d.month - 1]} de ${d.year}';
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
