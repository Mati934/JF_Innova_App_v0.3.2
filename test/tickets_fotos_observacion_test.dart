// Tests de continuidad de tickets de fotos con observación (2026-11-29).
//
// Reglas verificadas:
// 1. Parecido con casos reales de inspecciones: la misma observación escrita
//    igual días seguidos alcanza el vínculo automático; reescrita con
//    "(pdte …)" solo sugiere.
// 2. Pendientes de la inspección: caché de tickets abiertos de la misma
//    embarcación y tipo + fotos con observación de inspecciones propias sin
//    ticket. Nunca cerrados, de otra embarcación o tipo, de la propia
//    inspección, fotos de pregunta, generales ni "Fotografía anexa"; una
//    foto que ya está en un ticket no se ofrece suelta; varias fotos con la
//    misma observación = una opción.
// 3. Fila de caché y "hallazgo único" para tickets de fotos.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:jf_innova_app/core/database/database_helper.dart';
import 'package:jf_innova_app/features/ast/domain/ast_hallazgo_vinculo.dart';
import 'package:jf_innova_app/features/inspection/data/repositories/local_observaciones_pendientes_repository.dart';
import 'package:jf_innova_app/features/tickets/data/repositories/ticket_fotos_observacion_repository.dart';
import 'package:jf_innova_app/features/tickets/domain/models/ticket_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    // Base propia: la compartida se bloquea con otros tests en paralelo.
    dir = await Directory.systemTemp.createTemp('fotos_obs_');
    await databaseFactory.setDatabasesPath(dir.path);
  });

  tearDownAll(() async {
    await (await DatabaseHelper.instance.database).close();
    await dir.delete(recursive: true);
  });

  group('Parecido (casos reales de fotos con observación)', () {
    test('misma observación días seguidos: automático', () {
      final p = AstVinculo.parecido(
        'Manual de primeros auxilios sin anillar',
        'manual de primeros auxilios sin anillar',
      );
      expect(p, 1);
    });

    test('reescrita con "(pdte …)": sugiere', () {
      final p = AstVinculo.parecido(
        'Se evidencia un par de aletas con desgaste en base de correas. '
            '(pdte 30 10 2026)',
        'Se evidencia un par de aletas con desgaste en conectores de '
            'correas. (obs pdt 30 10 2026)',
      );
      expect(p, greaterThanOrEqualTo(AstVinculo.umbralSugerencia));
    });

    test('observaciones distintas de la misma nave no se parecen', () {
      expect(
        AstVinculo.parecido(
          'Manual de primeros auxilios sin anillar',
          'Correa de mascarilla desgastada',
        ),
        lessThan(AstVinculo.umbralSugerencia),
      );
    });
  });

  group('Pendientes de la inspección', () {
    late LocalObservacionesPendientesRepository repo;
    final ahora = DateTime.now();
    final ayer = ahora.subtract(const Duration(days: 1)).toIso8601String();

    Map<String, dynamic> cache(
      String ticket,
      String obs, {
      String estado = 'ABIERTO',
      String emb = 'tfo-e1',
      String tipo = 'INSPECCION_BUCEO',
      List<String> locales = const [],
    }) => {
      'ticket_id': ticket,
      'codigo_ticket': 'TCK-$ticket',
      'estado': estado,
      'empresa_id': 'tfo-emp',
      'tipo_inspeccion': tipo,
      'embarcacion_id': emb,
      'observacion': obs,
      'ultimo_informe': 'Informe N° 120',
      'ultima_fecha': '2026-11-21T10:00:00',
      'ocurrencias': 1,
      'ids_locales': '[${locales.map((l) => '"$l"').join(',')}]',
    };

    Future<void> actividad(
      Database db,
      String id, {
      String emb = 'tfo-e1',
      String estado = 'En Seguimiento',
    }) => db.insert('actividades_pendientes', {
      'id': id,
      'empresa_id': 'tfo-emp',
      'tipo_actividad': 'INSPECCION_BUCEO',
      'embarcacion_id': emb,
      'fecha_realizacion': ayer,
      'estado_final': estado,
      'numero_reporte': '130',
      'eliminado': 0,
      'subido': 1,
    }, conflictAlgorithm: ConflictAlgorithm.replace);

    Future<void> foto(
      Database db,
      String actividadId,
      String? itemId,
      String descripcion,
    ) => db.insert('fotos_pendientes', {
      'actividad_id': actividadId,
      'item_id': itemId,
      'local_path': '/tmp/$itemId.jpg',
      'descripcion': descripcion,
      'subido': 1,
    });

    setUp(() async {
      repo = LocalObservacionesPendientesRepository();
      final db = await DatabaseHelper.instance.database;
      // Solo filas propias (otros tests usan la misma base en paralelo).
      await db.delete(
        'fotos_pendientes',
        where: "actividad_id LIKE 'tfo-%'",
      );
      await db.delete(
        'actividades_pendientes',
        where: "id LIKE 'tfo-%'",
      );
      await db.insert('formulario_items', {
        'id': 'preg-1',
        'tipo_actividad': 'INSPECCION_BUCEO',
        'pregunta': 'P1',
        'activo': 1,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await repo.guardarCache('tfo-emp', [
        cache('t1', 'Manual de primeros auxilios sin anillar'),
        cache(
          't2',
          'Correa de mascarilla desgastada',
          estado: 'CERRADO',
          locales: ['loc-cerrada'],
        ),
        cache('t3', 'Otra nave', emb: 'tfo-e2'),
        cache('t4', 'Otro tipo', tipo: 'INSPECCION_EMBARCACION'),
      ]);
      await actividad(db, 'tfo-ayer');
      await foto(db, 'tfo-ayer', 'loc-1', 'Aletas con desgaste');
      await foto(db, 'tfo-ayer', 'loc-1b', 'Aletas con desgaste');
      await foto(db, 'tfo-ayer', 'loc-cerrada', 'Correa de mascarilla desgastada');
      await foto(db, 'tfo-ayer', 'preg-1', 'Item preg-1');
      await foto(db, 'tfo-ayer', null, '');
      await foto(db, 'tfo-ayer', 'loc-anexa', 'Fotografía anexa');
      await actividad(db, 'tfo-otra-nave', emb: 'tfo-e2');
      await foto(db, 'tfo-otra-nave', 'loc-2', 'Aletas con desgaste');
      await actividad(db, 'tfo-borrador', estado: 'En Progreso');
      await foto(db, 'tfo-borrador', 'loc-3', 'Aletas con desgaste');
      await actividad(db, 'tfo-hoy');
      await foto(db, 'tfo-hoy', 'loc-hoy', 'Propia de esta inspección');
    });

    test(
      'caché abierta + inspecciones propias sin ticket, filtradas',
      () async {
        final lista = await repo.getPendientes(
          tipoActividad: 'INSPECCION_BUCEO',
          embarcacionId: 'tfo-e1',
          empresaId: 'tfo-emp',
          excluirActividadId: 'tfo-hoy',
          ahora: ahora,
        );
        expect(lista.map((p) => p.hallazgoId).toList(), ['t1', 'loc-1']);
        final t1 = lista.first;
        expect(t1.ticketId, 't1');
        expect(t1.local, isFalse);
        expect(t1.referencia, contains('Informe N° 120'));
        final local = lista.last;
        expect(local.local, isTrue);
        expect(local.correlativo, 'Informe N° 130');
      },
    );
  });

  group('Caché y modelo', () {
    test('fila de caché con ids locales de las fotos', () {
      final t = TicketModel.fromMap({
        'id': 't1',
        'codigo_ticket': 'TCK-2026-0200',
        'empresa_id': 'tfo-emp',
        'origen': 'INSPECCION',
        'tipo_ticket': 'REVISION_OBSERVACIONES',
        'tipo_inspeccion': 'INSPECCION_BUCEO',
        'embarcacion_id': 'tfo-e1',
        'numero_informe': '131',
        'generado_por_id': 'u',
        'campos_extra_json': {'automatico_tipo': 'FOTOS_OBSERVACION'},
      });
      expect(t.esHallazgoUnico, isTrue);
      final fila = TicketFotosObservacionRepository.filaCache(
        t,
        [
          {
            'referencia_id': 'rf2',
            'descripcion': 'Manual sin anillar (pdte)',
            'foto_original_url': null,
            'orden': 1,
          },
          {
            'referencia_id': 'rf1',
            'descripcion': 'Manual de primeros auxilios sin anillar',
            'foto_original_url': 'https://x/1.jpg',
            'orden': 0,
          },
        ],
        idsLocales: {'rf1': 'loc-a', 'rf2': 'loc-b'},
        ultimaFecha: '2026-11-21',
      );
      expect(fila['observacion'], 'Manual de primeros auxilios sin anillar');
      expect(fila['observacion_ultima'], 'Manual sin anillar (pdte)');
      expect(fila['ultimo_informe'], 'Informe N° 131');
      expect(fila['ocurrencias'], 2);
      expect(fila['ids_locales'], '["loc-a","loc-b"]');
      expect(fila['foto_url'], 'https://x/1.jpg');
    });
  });
}
