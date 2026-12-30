// El detalle de una actividad (texto que arma la carga del Excel) se separa en
// secciones para mostrarlo ordenado en la ficha: áreas, peligros y el resto.

import 'package:flutter_test/flutter_test.dart';
import 'package:jf_innova_app/features/cronograma/programas/domain/programa.dart';

void main() {
  test('una medida en varias áreas (carga "por medida" de la IPER)', () {
    final s = seccionesDetalle(
      'Áreas (3): Ooficina central, Bodega interna, Sala de fileteo · '
      'Peligros: Desplazamiento descuidado; Pisos resbaladisos / '
      'Desplazamiento descuidado y/o sin EPP',
    );
    expect(s.length, 2);
    expect(s[0].esArea, isTrue);
    expect(s[0].etiqueta, 'Áreas');
    expect(s[0].valores, [
      'Ooficina central',
      'Bodega interna',
      'Sala de fileteo',
    ]);
    expect(s[1].esPeligro, isTrue);
    expect(s[1].valores, [
      'Desplazamiento descuidado',
      'Pisos resbaladisos / Desplazamiento descuidado y/o sin EPP',
    ]);
  });

  test(
    'una fila del Excel: área, columnas de detalle y encabezados en mayúscula',
    () {
      final s = seccionesDetalle(
        'Área: Patio · PELIGROS: Tránsito de vehículos · Modalidad: Presencial',
      );
      expect(s.map((x) => x.etiqueta), ['Área', 'Peligros', 'Modalidad']);
      expect(s[0].valores, ['Patio']);
      expect(s[2].esArea || s[2].esPeligro, isFalse);
      expect(s[2].valores, ['Presencial']);
    },
  );

  test('detalle escrito a mano sin etiqueta queda como texto libre', () {
    final s = seccionesDetalle('Llevar lista de asistencia impresa');
    expect(s.single.etiqueta, '');
    expect(s.single.valores, ['Llevar lista de asistencia impresa']);
    expect(seccionesDetalle('  '), isEmpty);
  });

  test('un ":" dentro del texto libre no se toma como etiqueta', () {
    for (final libre in [
      'Reunión a las 10:30 en bodega',
      'Ver http://x.cl',
      'Esto es una nota bastante larga con muchas palabras: y sigue',
    ]) {
      expect(seccionesDetalle(libre).single.etiqueta, '', reason: libre);
    }
  });

  test('valores vacíos se descartan', () {
    final s = seccionesDetalle('Áreas: Bodega, , Patio · Peligros:  ');
    expect(s.first.valores, ['Bodega', 'Patio']);
  });
}
