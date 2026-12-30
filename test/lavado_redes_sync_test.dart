// Subida de una ficha de lavado de redes contra un Supabase simulado. En su
// propio archivo porque DatabaseHelper guarda una sola base por proceso.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jf_innova_app/core/database/database_helper.dart';
import 'package:jf_innova_app/features/lavado_redes/data/lavado_redes_repository.dart';
import 'package:jf_innova_app/features/lavado_redes/services/lavado_redes_sync.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'lavado_redes_test.dart' show fichaCompleta;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('subida: si falla el PDF queda pendiente y se reintenta', () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final dir = await Directory.systemTemp.createTemp('lavado_sync_');
    await databaseFactory.setDatabasesPath(dir.path);
    final db = await DatabaseHelper.instance.database;
    var fallaPdf = true;
    final pedidos = <String>[];
    final cliente = SupabaseClient(
      'http://localhost',
      'k',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((r) async {
        final ruta = r.url.path;
        pedidos.add('${r.method} ${ruta.split('/').last}');
        http.Response json(Object? o, [int c = 200]) => http.Response(
          jsonEncode(o),
          c,
          request: r,
          headers: {'content-type': 'application/json'},
        );
        if (ruta.contains('/storage/')) {
          return fallaPdf
              ? json({'message': 'x', 'error': 'x', 'statusCode': '500'}, 500)
              : json({'Key': 'k', 'Id': 'i'});
        }
        if (ruta.endsWith('lavado_redes_fichas') && r.method == 'POST') {
          return json({'correlativo': 'LR-0007', 'empresa_id': 'e1'}, 201);
        }
        return http.Response('', 201, request: r);
      }),
    );
    try {
      String b64(Object o) =>
          base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
      final exp = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600;
      final jwt =
          '${b64({'alg': 'HS256', 'typ': 'JWT'})}.${b64({'sub': 'u1', 'exp': exp})}.${b64('x')}';
      await cliente.auth.recoverSession(
        jsonEncode({
          'access_token': jwt,
          'token_type': 'bearer',
          'expires_in': 3600,
          'expires_at': exp,
          'refresh_token': 'r',
          'user': {
            'id': 'u1',
            'aud': 'authenticated',
            'app_metadata': <String, dynamic>{},
            'user_metadata': <String, dynamic>{},
            'created_at': '2026-01-01T00:00:00Z',
          },
        }),
      );
      final repo = LavadoRedesRepository();
      await repo.guardar(fichaCompleta());
      final sync = LavadoRedesSync(supabase: cliente);

      expect(await sync.sincronizar(), 0);
      expect(
        (await db.query(LavadoRedesRepository.tFichas)).single['subido'],
        0,
      );

      fallaPdf = false;
      expect(await sync.sincronizar(), 1);
      final f = (await repo.getFicha('f1'))!;
      expect(f.correlativo, 'LR-0007');
      expect(f.pdfUrl, contains('LavadoRedes_LR-0007.pdf'));
      expect(
        (await db.query(LavadoRedesRepository.tFichas)).single['subido'],
        1,
      );

      pedidos.clear();
      expect(await sync.sincronizar(), 0); // ya subida: no repite nada
      expect(pedidos, isEmpty);
    } finally {
      await cliente.dispose();
      await db.close();
      await dir.delete(recursive: true);
    }
  });
}
