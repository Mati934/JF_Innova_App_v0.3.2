// Datos maestros: reglas de duplicados (iguales a los índices únicos de Supabase) y adopción del registro del
// servidor cuando uno creado sin conexión ya existía (caso "Servimar I" en SERVIMAR, 2026-12-09).

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:jf_innova_app/core/database/database_helper.dart';
import 'package:jf_innova_app/features/admin/domain/maestros_reglas.dart';

void main() {
  group('buscarDuplicado', () {
    final embarcaciones = [
      {
        'id': 'e1',
        'nombre': 'Servimar I',
        'contratista_id': 'servimar',
        'matricula': null,
      },
      {
        'id': 'e2',
        'nombre': 'Agua Marina',
        'contratista_id': 'brisa',
        'matricula': 'PM-123',
      },
    ];

    test(
      'misma embarcación en el mismo contratista, sin importar mayúsculas ni espacios',
      () {
        final dup = buscarDuplicado('embarcaciones', embarcaciones, {
          'nombre': '  SERVIMAR   i ',
          'contratista_id': 'servimar',
          'matricula': null,
        });
        expect(dup, isNotNull);
        expect(dup!.existente['id'], 'e1');
        expect(dup.mismoRegistro, isTrue);
        expect(dup.motivo, contains('Servimar I'));
      },
    );

    test('mismo nombre en otro contratista no es duplicado', () {
      expect(
        buscarDuplicado('embarcaciones', embarcaciones, {
          'nombre': 'Servimar I',
          'contratista_id': 'otro',
        }),
        isNull,
      );
    });

    test('sin matrícula no choca con otras sin matrícula', () {
      expect(
        buscarDuplicado('embarcaciones', embarcaciones, {
          'nombre': 'Servimar II',
          'contratista_id': 'servimar',
          'matricula': null,
        }),
        isNull,
      );
    });

    test('matrícula repetida choca, pero no es el mismo registro', () {
      final dup = buscarDuplicado('embarcaciones', embarcaciones, {
        'nombre': 'Otra',
        'contratista_id': 'servimar',
        'matricula': 'pm 123',
      });
      expect(dup, isNotNull);
      expect(dup!.mismoRegistro, isFalse);
    });

    test('al editar no choca consigo mismo', () {
      expect(
        buscarDuplicado('embarcaciones', embarcaciones, {
          'nombre': 'Servimar I',
          'contratista_id': 'servimar',
        }, excluirId: 'e1'),
        isNull,
      );
    });

    test('centros: mismo nombre solo choca en la misma área', () {
      final centros = [
        {'id': 'c1', 'nombre': 'Punta Arenas', 'area_id': 'a1'},
      ];
      expect(
        buscarDuplicado('centros', centros, {
          'nombre': 'punta arenas',
          'area_id': 'a1',
        }),
        isNotNull,
      );
      expect(
        buscarDuplicado('centros', centros, {
          'nombre': 'punta arenas',
          'area_id': 'a2',
        }),
        isNull,
      );
    });

    test('contratistas: nombre con punto final y RUT repetido', () {
      final contratistas = [
        {'id': 'k1', 'nombre': 'Redmar Ltda.', 'rut': '788235208'},
        {'id': 'k2', 'nombre': 'Sin Rut', 'rut': 'PENDIENTE-abcd1234'},
      ];
      expect(
        buscarDuplicado('contratistas', contratistas, {
          'nombre': 'REDMAR LTDA',
        }),
        isNotNull,
      );
      expect(
        buscarDuplicado('contratistas', contratistas, {
          'nombre': 'Otro',
          'rut': '78.823.520-8',
        })?.existente['id'],
        'k1',
      );
      // Los RUT placeholder no cuentan como RUT.
      expect(
        buscarDuplicado('contratistas', contratistas, {
          'nombre': 'Otro',
          'rut': 'PENDIENTE-abcd1234',
        }),
        isNull,
      );
    });
  });

  group('buscarDuplicado · prioridad', () {
    test(
      'el choque de nombre gana sobre uno de matrícula que aparece antes',
      () {
        final dup = buscarDuplicado(
          'embarcaciones',
          [
            {
              'id': 'm',
              'nombre': 'Otra',
              'contratista_id': 's',
              'matricula': 'X1',
            },
            {
              'id': 'n',
              'nombre': 'Servimar I',
              'contratista_id': 's',
              'matricula': null,
            },
          ],
          {'nombre': 'Servimar I', 'contratista_id': 's', 'matricula': 'X1'},
        );
        expect(dup!.existente['id'], 'n');
        expect(dup.mismoRegistro, isTrue);
      },
    );

    test('RUT repetido con otro nombre choca pero no se adopta', () {
      final dup = buscarDuplicado(
        'contratistas',
        [
          {'id': 'k1', 'nombre': 'Redmar', 'rut': '788235208'},
        ],
        {'nombre': 'Otro', 'rut': '78.823.520-8'},
      );
      expect(dup!.mismoRegistro, isFalse);
    });
  });

  group('clasificación de errores', () {
    test('23505 es duplicado y no es de red', () {
      const e = PostgrestException(message: 'duplicate key', code: '23505');
      expect(esErrorDuplicado(e), isTrue);
      expect(esErrorDeRed(e), isFalse);
    });

    test('23503 es registro en uso', () {
      const e = PostgrestException(message: 'fk', code: '23503');
      expect(esErrorEnUso(e), isTrue);
    });

    test('sin conexión es de red', () {
      expect(
        esErrorDeRed(Exception('SocketException: Failed host lookup')),
        isTrue,
      );
      expect(esErrorDeRed(Exception('TimeoutException after 0:00:12')), isTrue);
    });
  });

  group('reasignarIdMaestro', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });

    test(
      'se queda con el registro del servidor y mueve lo que apuntaba al local',
      () async {
        final helper = DatabaseHelper.instance;
        final db = await helper.database;
        await db.delete('contratistas', where: "id IN ('k-local','k-srv')");
        await db.delete('embarcaciones', where: "id = 'e-1'");
        await db.delete('personal_externo', where: "id = 'p-1'");

        await helper.guardarMaestroLocal('contratistas', {
          'id': 'k-local',
          'nombre': 'Servimar',
          'rut': null,
        }, subido: false);
        await helper.guardarMaestroLocal('embarcaciones', {
          'id': 'e-1',
          'nombre': 'Servimar I',
          'contratista_id': 'k-local',
          'matricula': null,
        }, subido: false);
        await db.insert('personal_externo', {
          'id': 'p-1',
          'nombre_completo': 'Buzo',
          'contratista_id': 'k-local',
        });

        await helper.reasignarIdMaestro('contratistas', 'k-local', {
          'id': 'k-srv',
          'nombre': 'SERVIMAR',
          'rut': '788235208',
        });

        final ks = await db.query(
          'contratistas',
          where: "id IN ('k-local','k-srv')",
        );
        expect(ks.map((k) => k['id']), ['k-srv']);
        expect(ks.single['subido'], 1);
        expect(ks.single['rut'], '788235208');

        final barco = await db.query('embarcaciones', where: "id = 'e-1'");
        expect(barco.single['contratista_id'], 'k-srv');
        // La embarcación sigue pendiente de subir (ahora con el contratista correcto).
        expect(barco.single['subido'], 0);

        final persona = await db.query('personal_externo', where: "id = 'p-1'");
        expect(persona.single['contratista_id'], 'k-srv');
      },
    );

    test(
      'toda tabla local con columna de maestro está en referenciasMaestro',
      () async {
        final db = await DatabaseHelper.instance.database;
        final tablas = await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'",
        );
        for (final entry in DatabaseHelper.referenciasMaestro.entries) {
          final (fk, lista) = entry.value;
          for (final t in tablas) {
            final nombre = t['name'] as String;
            final cols = await db.rawQuery('PRAGMA table_info("$nombre")');
            if (cols.any((c) => c['name'] == fk)) {
              expect(
                lista,
                contains(nombre),
                reason: '$nombre.$fk no está en referenciasMaestro',
              );
            }
          }
        }
      },
    );
  });
}
