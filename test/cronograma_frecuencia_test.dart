// Frecuencia de las actividades del programa de trabajo (columna FRECUENCIA
// del Excel y selector del formulario): texto → frecuencia, metas generadas
// y el programa de San Agustín (archivo de cliente; se salta si no está).

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jf_innova_app/features/cronograma/programas/data/lector_pgr.dart';
import 'package:jf_innova_app/features/cronograma/programas/domain/programa.dart';

const _sanAgustin =
    'docs/planificacion/02_en_progreso/cronograma/excel/'
    'PROGRAMA_TRABAJO_SAN_AGUSTIN_2026-2027.xlsx';

void main() {
  group('frecuenciaPorTexto', () {
    final casos = {
      'Diaria': Frecuencia.diaria,
      'diario': Frecuencia.diaria,
      'Todos los días': Frecuencia.diaria,
      'Permanente': Frecuencia.diaria,
      'Semanal': Frecuencia.semanal,
      'Quincenal': Frecuencia.quincenal,
      'mensual': Frecuencia.mensual,
      '1 vez al mes': Frecuencia.mensual,
      'Cada 3 meses': Frecuencia.trimestral,
      'Trimestral': Frecuencia.trimestral,
      'Cada 6 meses': Frecuencia.semestral,
      'Anual': Frecuencia.anual,
      '1 vez al año': Frecuencia.anual,
      'Una vez': Frecuencia.unica,
      'Única': Frecuencia.unica,
      'UNICA': Frecuencia.unica,
    };
    for (final e in casos.entries) {
      test('"${e.key}"', () => expect(frecuenciaPorTexto(e.key), e.value));
    }
    test('vacío o desconocido = null', () {
      expect(frecuenciaPorTexto(''), isNull);
      expect(frecuenciaPorTexto('Según protocolo'), isNull);
      expect(frecuenciaPorTexto('Cada 5 meses'), isNull);
    });
    test('valores iguales al check de Supabase (v3)', () {
      expect(Frecuencia.values.map((f) => f.valor), [
        'DIARIA',
        'SEMANAL',
        'QUINCENAL',
        'MENSUAL',
        'BIMESTRAL',
        'TRIMESTRAL',
        'CUATRIMESTRAL',
        'SEMESTRAL',
        'ANUAL',
        'UNICA',
      ]);
    });
  });

  group('generarPlan', () {
    test('diaria = 1 registro al mes (no uno por día)', () {
      expect(Frecuencia.diaria.generarPlan(4), [1, 1, 1, 1]);
    });
    test('semanal 4 y quincenal 2 por mes', () {
      expect(Frecuencia.semanal.generarPlan(3), [4, 4, 4]);
      expect(Frecuencia.quincenal.generarPlan(2), [2, 2]);
    });
    test('trimestral desde el mes 1', () {
      expect(Frecuencia.trimestral.generarPlan(8, desde: 1), [
        0,
        1,
        0,
        0,
        1,
        0,
        0,
        1,
      ]);
    });
    test('anual en 14 meses: 2 veces', () {
      final p = Frecuencia.anual.generarPlan(14);
      expect(p[0], 1);
      expect(p[12], 1);
      expect(p.fold(0, (a, b) => a + b), 2);
    });
    test('una vez: solo en el mes de inicio', () {
      expect(Frecuencia.unica.generarPlan(5, desde: 3), [0, 0, 0, 1, 0]);
    });
    test('desde fuera de rango se ajusta', () {
      expect(Frecuencia.unica.generarPlan(3, desde: 9), [0, 0, 1]);
    });
  });

  group('ubicarFila con frecuencia', () {
    FilaPgr fila({
      Frecuencia? f,
      int? mesTexto,
      List<int>? plan,
      bool m = false,
    }) => FilaPgr(
      fila: 7,
      numero: 1,
      nombre: 'Inspección orden y aseo',
      tipo: TipoActividad.inspeccion,
      destino: null,
      destinoDelExcel: true,
      responsable: '',
      expuestos: '',
      evidencia: '',
      plan: plan ?? List.filled(12, 0),
      real: List.filled(12, 0),
      mesTexto: mesTexto,
      frecuencia: f,
      mesesMarcados: m,
    );

    test('recorre períodos de más de 12 meses desde el MES', () {
      final inicio = claveMes(2026, 9);
      final u = ubicarFila(
        fila(f: Frecuencia.mensual, mesTexto: claveMes(2027, 1)),
        inicio,
        14,
      );
      expect(u.metas.length, 10); // ene..oct 2027
      expect(u.metas.keys.first, claveMes(2027, 1));
      expect(u.metas[claveMes(2026, 12)], isNull);
    });

    test('realizado en un mes sin meta suma su meta', () {
      final real = List.filled(12, 0)..[1] = 1; // febrero
      final f = FilaPgr(
        fila: 8,
        numero: 2,
        nombre: 'Inspección señalización',
        tipo: TipoActividad.inspeccion,
        destino: null,
        destinoDelExcel: true,
        responsable: '',
        expuestos: '',
        evidencia: '',
        plan: List.filled(12, 0),
        real: real,
        frecuencia: Frecuencia.trimestral,
      );
      final u = ubicarFila(f, claveMes(2027, 1), 12);
      expect(u.metas[claveMes(2027, 2)], 1);
      expect(u.real, {claveMes(2027, 2): 1});
    });

    test('matriz con meses marcados: mandan los meses', () {
      final plan = List.filled(12, 0)..[2] = 3;
      final u = ubicarFila(
        fila(f: Frecuencia.mensual, plan: plan, m: true),
        claveMes(2027, 1),
        12,
      );
      expect(u.metas, {claveMes(2027, 3): 3});
    });
  });

  final archivo = File(_sanAgustin);
  test(
    'Excel de San Agustín: carga completa y sin avisos de formato',
    () {
      final h = leerExcelPgr(archivo.readAsBytesSync(), 'sa.xlsx').mejor!;
      expect(h.formato, FormatoHoja.filas);
      expect(h.filas.length, 44);
      expect(h.omitidas, 0);
      expect(h.periodo, (DateTime(2026, 9, 1), DateTime(2027, 10, 31)));
      expect(h.filas.every((f) => f.frecuencia != null), isTrue);
      expect(h.filas.every((f) => f.partes.isEmpty), isTrue);
      expect(h.filas.every((f) => f.tipoDesconocido.isEmpty), isTrue);
      expect(h.filas.every((f) => f.destinoDesconocido.isEmpty), isTrue);
      expect(h.filas.every((f) => f.destinoDelExcel), isTrue);

      final (ini, fin) = h.periodo!;
      final avisos = validarCarga(h, ini, fin);
      expect(avisos.where((a) => a.contains('fuera del período')), isEmpty);
      expect(avisos.where((a) => a.contains('no se reconoce')), isEmpty);
      expect(avisos.where((a) => a.contains('antes del inicio')), isEmpty);

      final c0 = claveDe(ini), n = claveDe(fin) - c0 + 1;
      Map<int, int> metas(String empieza) => ubicarFila(
        h.filas.firstWhere((f) => f.nombre.startsWith(empieza)),
        c0,
        n,
      ).metas;
      // Diaria: 1 al mes de enero a octubre 2027.
      final diaria = metas('Chequeo permanente de la sierra');
      expect(diaria.length, 10);
      expect(diaria.values.toSet(), {1});
      // Semanal: 4 al mes.
      expect(metas('Inspección orden y aseo').values.toSet(), {4});
      // Una vez con fecha: en su mes (corregida a 2027).
      expect(metas('Capacitación Selladora'), {claveMes(2027, 2): 1});
      // Realizada sin fecha programada: en el MES de la fila.
      final sierra = h.filas.firstWhere(
        (f) => f.nombre.startsWith('Capacitación Sierra de huincha (oper'),
      );
      expect(ubicarFila(sierra, c0, n).real, {claveMes(2026, 9): 1});
    },
    skip: !archivo.existsSync(),
  );
}
