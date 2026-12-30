// Lector mínimo de archivos .xlsx (un zip con XML).
// Devuelve el texto de cada celda por hoja. Para las celdas con fórmula usa
// el valor que Excel dejó calculado, así una actividad escrita como
// ='Listado de medidas de control'!D4 llega con su nombre real.
// Se escribió propio porque el paquete `excel` no es compatible con la
// versión de `archive` que usa la app.

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

class CeldaXlsx {
  final String texto;
  final String? formula;
  const CeldaXlsx(this.texto, this.formula);
}

class HojaXlsx {
  final String nombre;

  /// Celdas por (fila, columna), ambas desde 1.
  final Map<(int, int), CeldaXlsx> celdas;
  final int maxFila;
  final int maxColumna;

  const HojaXlsx({
    required this.nombre,
    required this.celdas,
    required this.maxFila,
    required this.maxColumna,
  });

  String texto(int fila, int col) => celdas[(fila, col)]?.texto ?? '';
  String? formula(int fila, int col) => celdas[(fila, col)]?.formula;
}

class FormatoXlsxInvalido implements Exception {
  final String mensaje;
  const FormatoXlsxInvalido(this.mensaje);
  @override
  String toString() => mensaje;
}

/// Límites de lectura: una celda perdida lejos (ej. XFD1048576) no debe
/// congelar el recorrido de la hoja. Un PGR real usa ~100 filas y ~25 columnas.
const maxFilasXlsx = 2000;
const maxColumnasXlsx = 120;

/// Lee todas las hojas de un .xlsx.
List<HojaXlsx> leerXlsx(Uint8List bytes) {
  try {
    return _leerXlsx(bytes);
  } on FormatoXlsxInvalido {
    rethrow;
  } on XmlException {
    throw const FormatoXlsxInvalido(
      'El Excel está dañado o protegido con contraseña. Ábrelo, quita la '
      'protección y guárdalo de nuevo como .xlsx.',
    );
  }
}

/// Texto de un `<si>` o `<is>`, sin la guía fonética (`<rPh>`).
String _textoRico(XmlElement e) => e
    .findAllElements('t')
    .where(
      (t) => !t.ancestors.whereType<XmlElement>().any(
        (a) => a.name.local == 'rPh',
      ),
    )
    .map((t) => t.innerText)
    .join();

List<HojaXlsx> _leerXlsx(Uint8List bytes) {
  final Archive zip;
  try {
    zip = ZipDecoder().decodeBytes(bytes);
  } catch (_) {
    throw const FormatoXlsxInvalido(
      'El archivo no es un Excel .xlsx válido. Si es .xls (Excel antiguo), '
      'ábrelo y guárdalo como .xlsx.',
    );
  }

  String? leer(String ruta) {
    final f = zip.findFile(ruta);
    return f == null ? null : utf8.decode(f.content, allowMalformed: true);
  }

  final workbook = leer('xl/workbook.xml');
  if (workbook == null) {
    throw const FormatoXlsxInvalido('El archivo no tiene hojas de Excel.');
  }

  // rId -> ruta de la hoja.
  final rutas = <String, String>{};
  final rels = leer('xl/_rels/workbook.xml.rels');
  if (rels != null) {
    for (final r in XmlDocument.parse(rels).findAllElements('Relationship')) {
      final id = r.getAttribute('Id');
      var target = r.getAttribute('Target');
      if (id == null || target == null) continue;
      target = target.startsWith('/') ? target.substring(1) : 'xl/$target';
      rutas[id] = target;
    }
  }

  // Textos compartidos.
  final compartidos = <String>[];
  final ss = leer('xl/sharedStrings.xml');
  if (ss != null) {
    for (final si in XmlDocument.parse(ss).findAllElements('si')) {
      compartidos.add(_textoRico(si));
    }
  }

  final hojas = <HojaXlsx>[];
  var i = 0;
  for (final s in XmlDocument.parse(workbook).findAllElements('sheet')) {
    i++;
    final nombre = s.getAttribute('name') ?? 'Hoja $i';
    final rid = s.getAttribute('r:id') ?? s.getAttribute('id');
    final ruta = rutas[rid] ?? 'xl/worksheets/sheet$i.xml';
    final xml = leer(ruta);
    if (xml == null) continue;
    hojas.add(_leerHoja(nombre, xml, compartidos));
  }
  return hojas;
}

HojaXlsx _leerHoja(String nombre, String xml, List<String> compartidos) {
  final celdas = <(int, int), CeldaXlsx>{};
  var maxF = 0, maxC = 0;
  for (final c in XmlDocument.parse(xml).findAllElements('c')) {
    final ref = c.getAttribute('r');
    if (ref == null) continue;
    final pos = referencia(ref);
    if (pos == null || pos.$1 > maxFilasXlsx || pos.$2 > maxColumnasXlsx) {
      continue;
    }
    final tipo = c.getAttribute('t');
    final v = c.getElement('v')?.innerText;
    final f = c.getElement('f')?.innerText;
    String texto;
    switch (tipo) {
      case 's':
        final idx = int.tryParse(v ?? '');
        texto = idx != null && idx < compartidos.length ? compartidos[idx] : '';
      case 'inlineStr':
        texto = _textoRico(c);
      case 'e':
        texto = ''; // error de fórmula (#REF!, #N/A…)
      case 'b':
        texto = v == '1' ? 'VERDADERO' : 'FALSO';
      default:
        texto = v ?? '';
    }
    texto = texto.trim();
    if (texto.isEmpty && f == null) continue;
    celdas[pos] = CeldaXlsx(texto, f);
    if (pos.$1 > maxF) maxF = pos.$1;
    if (pos.$2 > maxC) maxC = pos.$2;
  }
  return HojaXlsx(
    nombre: nombre,
    celdas: celdas,
    maxFila: maxF,
    maxColumna: maxC,
  );
}

/// "B7" -> (7, 2).
(int, int)? referencia(String ref) {
  final m = RegExp(r'^\$?([A-Z]+)\$?(\d+)$').firstMatch(ref.toUpperCase());
  if (m == null) return null;
  var col = 0;
  for (final ch in m.group(1)!.codeUnits) {
    col = col * 26 + (ch - 64);
  }
  return (int.parse(m.group(2)!), col);
}
