import 'package:flutter_test/flutter_test.dart';
import 'package:jf_innova_app/features/inspection/domain/tipos_inspeccion.dart';

void main() {
  group('Puerto cerrado (2026-12-08)', () {
    test('habilitada y suspendida pasan a NO APLICA', () {
      expect(
        estadoFaenaSegunPuerto('HABILITADA', puertoCerrado: true),
        estadoFaenaNoAplica,
      );
      expect(
        estadoFaenaSegunPuerto('SUSPENDIDA', puertoCerrado: true),
        estadoFaenaNoAplica,
      );
    });

    test('con puerto abierto no cambia nada', () {
      expect(
        estadoFaenaSegunPuerto('HABILITADA', puertoCerrado: false),
        'HABILITADA',
      );
      expect(
        estadoFaenaSegunPuerto('SUSPENDIDA', puertoCerrado: false),
        'SUSPENDIDA',
      );
    });

    test('resultados de pauta, Searov y embarcación no cambian', () {
      for (final e in [
        'CUMPLE CONFORME',
        'NO CUMPLE',
        'FAENA AUTORIZADA',
        'RECHAZADA',
        'REALIZADA',
      ]) {
        expect(estadoFaenaSegunPuerto(e, puertoCerrado: true), e);
      }
    });

    test('actividades con puerto cerrado: solo tres', () {
      expect(actividadesPuertoCerrado.keys, [
        'PRE_INSPECCION',
        'SIN_ACTIVIDAD',
        'OTRAS_LABORES',
      ]);
    });
  });
}
