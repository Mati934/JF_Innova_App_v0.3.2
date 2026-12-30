import 'dart:convert';

import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/database/database_helper.dart';
import '../../../core/services/user_session.dart';
import '../data/lavado_redes_repository.dart';
import '../domain/lavado_redes_models.dart';
import 'lavado_redes_pdf_service.dart';

/// Cabecera para Supabase: sin columnas solo locales ni el correlativo (lo
/// pone el trigger) y con booleanos reales.
Map<String, dynamic> fichaLavadoPayload(Map<String, dynamic> row) =>
    Map<String, dynamic>.from(row)
      ..remove('subido')
      ..remove('firma_servicio_image')
      ..remove('firma_centro_image')
      ..remove('correlativo')
      ..['hora_ingreso_editada'] = row['hora_ingreso_editada'] == 1
      ..['hora_salida_editada'] = row['hora_salida_editada'] == 1;

Map<String, dynamic> redLavadaPayload(Map<String, dynamic> row) =>
    Map<String, dynamic>.from(row)..['m2_manual'] = row['m2_manual'] == 1;

/// Sube las fichas finalizadas, genera su PDF con el número real y baja las
/// sugerencias de la empresa.
class LavadoRedesSync {
  final SupabaseClient _supabase;
  final DatabaseHelper _dbHelper;
  final LavadoRedesRepository _repo;

  LavadoRedesSync({SupabaseClient? supabase, DatabaseHelper? dbHelper})
    : _supabase = supabase ?? Supabase.instance.client,
      _dbHelper = dbHelper ?? DatabaseHelper.instance,
      _repo = LavadoRedesRepository(db: dbHelper);

  /// Una subida a la vez: la pantalla (al finalizar) y la sincronización
  /// general pueden coincidir, y subir dos veces una ficha nueva gastaría un
  /// número.
  static Future<int>? _enCurso;

  Future<int> sincronizar() async {
    while (_enCurso != null) {
      try {
        await _enCurso;
      } catch (_) {}
    }
    final actual = _enCurso = _sincronizar();
    try {
      return await actual;
    } finally {
      _enCurso = null;
    }
  }

  Future<int> _sincronizar() async {
    final usuarioId = _supabase.auth.currentUser?.id;
    if (usuarioId == null) return 0;
    final db = await _dbHelper.database;
    final ids = await db.query(
      LavadoRedesRepository.tFichas,
      columns: ['id'],
      where: 'subido = 0 AND estado_final = ? AND usuario_id = ?',
      whereArgs: [LavadoEstado.finalizado, usuarioId],
      orderBy: 'created_at',
    );
    var count = 0;
    for (final r in ids) {
      final id = r['id'].toString();
      try {
        await _subir(id);
        count++;
      } catch (e, st) {
        debugPrint('🔥 Error sincronizando lavado de redes $id: $e');
        _registrar(e, st, 'LavadoRedesSync: $id');
      }
    }
    await actualizarSugerencias();
    return count;
  }

  /// Sube cabecera e hijos y después el PDF. Si algo falla, la ficha queda
  /// pendiente y se reintenta completa (todo es upsert por id).
  Future<void> _subir(String id) async {
    final db = await _dbHelper.database;
    final row = (await db.query(
      LavadoRedesRepository.tFichas,
      where: 'id = ?',
      whereArgs: [id],
    )).first;
    final payload = fichaLavadoPayload(row);
    // Si ya tiene PDF arriba no se pisa con null.
    if (payload['pdf_url'] == null) payload.remove('pdf_url');
    final saved = await _supabase
        .from('lavado_redes_fichas')
        .upsert(payload, onConflict: 'id')
        .select('correlativo, empresa_id')
        .single();
    final correlativo = saved['correlativo']?.toString();
    if (correlativo == null) throw StateError('LR-SYNC-001: ficha sin número');
    await db.update(
      LavadoRedesRepository.tFichas,
      {'correlativo': correlativo, 'empresa_id': saved['empresa_id']},
      where: 'id = ?',
      whereArgs: [id],
    );

    for (final (local, remota, mapear) in [
      (
        LavadoRedesRepository.tOperarios,
        'lavado_redes_operarios',
        (Map<String, dynamic> r) => r,
      ),
      (
        LavadoRedesRepository.tDetalle,
        'lavado_redes_detalle',
        redLavadaPayload,
      ),
    ]) {
      final hijos = await db.query(
        local,
        where: 'ficha_id = ?',
        whereArgs: [id],
      );
      await _supabase
          .from(remota)
          .upsert(hijos.map(mapear).toList(), onConflict: 'id');
    }

    if ((row['pdf_url'] ?? '').toString().isEmpty) {
      await _subirPdf((await _repo.getFicha(id))!);
    }
    await db.update(
      LavadoRedesRepository.tFichas,
      {'subido': 1},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> _subirPdf(FichaLavado ficha) async {
    final bytes = await const LavadoRedesPdfService().generar(ficha);
    final path = '${ficha.id}/LavadoRedes_${ficha.correlativo}.pdf';
    final storage = _supabase.storage.from('pdfs_visitas');
    await storage.uploadBinary(
      path,
      bytes,
      fileOptions: const FileOptions(
        upsert: true,
        contentType: 'application/pdf',
      ),
    );
    final url = storage.getPublicUrl(path);
    await _supabase
        .from('lavado_redes_fichas')
        .update({'pdf_url': url, 'pdf_version': kLavadoRedesPdfVersion})
        .eq('id', ficha.id);
    final db = await _dbHelper.database;
    await db.update(
      LavadoRedesRepository.tFichas,
      {'pdf_url': url},
      where: 'id = ?',
      whereArgs: [ficha.id],
    );
  }

  /// Baja lo escrito en las fichas de la empresa (de todos los teléfonos).
  Future<void> actualizarSugerencias() async {
    final empresaId = UserSession().empresaId;
    if (empresaId == null) return;
    try {
      if (!await _repo.moduloHabilitado(empresaId)) return;
      final json = await _supabase.rpc(
        'lavado_redes_sugerencias',
        params: {'p_empresa_id': empresaId},
      );
      if (json != null) {
        await _repo.guardarSugerencias(empresaId, jsonEncode(json));
      }
    } catch (e) {
      // Sin conexión es normal: se usan las guardadas.
      debugPrint('⚠️ Sugerencias de lavado de redes no actualizadas: $e');
    }
  }

  void _registrar(Object e, StackTrace st, String motivo) {
    try {
      FirebaseCrashlytics.instance
          .recordError(e, st, reason: motivo, fatal: false)
          .ignore();
    } catch (_) {}
  }
}
