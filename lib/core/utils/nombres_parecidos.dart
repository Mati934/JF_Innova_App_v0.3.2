/// Comparación de nombres escritos a mano ("¿Quisiste decir…?").
library;

/// Sin mayúsculas, tildes, signos ni espacios repetidos.
String claveComparable(String texto) {
  const con = 'áàäâéèëêíìïîóòöôúùüûñ';
  const sin = 'aaaaeeeeiiiioooouuuun';
  final b = StringBuffer();
  for (final c in texto.toLowerCase().split('')) {
    final i = con.indexOf(c);
    b.write(i < 0 ? c : sin[i]);
  }
  return b.toString().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
}

/// Cantidad de letras que hay que agregar, quitar, cambiar o intercambiar
/// (dos seguidas) para pasar de [a] a [b].
int distanciaLetras(String a, String b) {
  final d = List.generate(
    a.length + 1,
    (i) => List.generate(b.length + 1, (j) => i == 0 ? j : (j == 0 ? i : 0)),
  );
  for (var i = 1; i <= a.length; i++) {
    for (var j = 1; j <= b.length; j++) {
      final costo = a[i - 1] == b[j - 1] ? 0 : 1;
      var v = d[i - 1][j - 1] + costo;
      if (d[i - 1][j] + 1 < v) v = d[i - 1][j] + 1;
      if (d[i][j - 1] + 1 < v) v = d[i][j - 1] + 1;
      if (i > 1 &&
          j > 1 &&
          a[i - 1] == b[j - 2] &&
          a[i - 2] == b[j - 1] &&
          d[i - 2][j - 2] + 1 < v) {
        v = d[i - 2][j - 2] + 1;
      }
      d[i][j] = v;
    }
  }
  return d[a.length][b.length];
}

/// El de [existentes] que es el mismo nombre salvo mayúsculas, tildes o
/// espacios.
String? mismoNombre(String texto, Iterable<String> existentes) {
  final c = claveComparable(texto);
  if (c.isEmpty) return null;
  for (final e in existentes) {
    if (claveComparable(e) == c) return e;
  }
  return null;
}

/// El de [existentes] que probablemente quisieron escribir: 1 letra de
/// diferencia (2 si el nombre tiene 8 o más). Null si ya existe tal cual, si
/// es muy corto o si solo cambia el número ("Centro 1" y "Centro 2").
String? quisisteDecir(String texto, Iterable<String> existentes) {
  final c = claveComparable(texto);
  if (c.length < 4 || mismoNombre(texto, existentes) != null) return null;
  final max = c.length >= 8 ? 2 : 1;
  String numeros(String s) => s.replaceAll(RegExp(r'[^0-9]+'), ' ').trim();
  String? mejor;
  var menor = max + 1;
  for (final e in existentes) {
    final ce = claveComparable(e);
    if (numeros(ce) != numeros(c) || (ce.length - c.length).abs() > max) {
      continue;
    }
    final d = distanciaLetras(c, ce);
    if (d < menor) {
      menor = d;
      mejor = e;
    }
  }
  return mejor;
}
