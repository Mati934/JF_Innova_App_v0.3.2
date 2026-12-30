import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/database/database_helper.dart';
import '../../../core/utils/rut_utils.dart';
import '../../../core/services/user_session.dart';
import '../../../features/inspection/domain/models/foto_evidencia_item_id.dart';
import '../../../features/inspection/services/deferred_pdf_service.dart';
import '../../../features/email/services/email_pending_service.dart';
import '../../../features/ast/data/repositories/local_ast_repository.dart';
import '../../../features/ast/services/ast_evidence_sync_plan.dart';
import '../../../features/inspection/data/repositories/local_nc_abiertos_repository.dart';
import '../../../features/inspection/data/repositories/local_observaciones_pendientes_repository.dart';
import '../../../features/tickets/data/repositories/ticket_ast_repository.dart';
import '../../../features/tickets/data/repositories/ticket_fotos_observacion_repository.dart';
import '../../../features/tickets/data/repositories/ticket_repository.dart';
import '../../../features/tickets/data/services/ticket_module_gate.dart';
import 'sync_execution_gate.dart';
import '../../configurable_checklists/domain/checklist_evidence_sync.dart';
import '../../formative_activities/services/formative_activity_pdf_service.dart';
import '../../formative_activities/data/repositories/local_formative_activity_repository.dart';
import '../../lavado_redes/services/lavado_redes_sync.dart';
import '../../registro_inmersiones/services/registro_inmersion_sync.dart';
import '../../turno/services/turno_sync.dart';
import '../../admin/domain/maestros_reglas.dart';
import 'dart:convert';

class SyncService {
  // El modulo de tickets comenzo a operar el 2026-08-31. Las inspecciones
  // creadas antes de ese momento no se reprocesan automaticamente.
  static final _ticketsLanzamiento = DateTime.utc(2026, 8, 31);

  static final SyncExecutionGate<int> _syncGate = SyncExecutionGate<int>();
  final _supabase = Supabase.instance.client;
  final _dbHelper = DatabaseHelper.instance;

  // Se desactiva sola si la migracion de 'estado_faena' aun no corrio en la nube.
  static bool _estadoFaenaEnNube = true;

  // Igual, para las columnas de vínculo de fotos con observación
  // (supabase_migration_tickets_fotos_observacion_v1.sql).
  static bool _vinculoFotosEnNube = true;

  // Igual, para la criticidad de las fotos con observación
  // (supabase_migration_fotos_observacion_criticidad_v1.sql).
  static bool _criticidadFotosEnNube = true;

  // --- 1. DESCARGAR DATOS MAESTROS (Down-Sync) ---
  // Cada tabla se descarga independientemente: si una falla, las demás se guardan igual.
  Future<List<String>> descargarDatosMaestros() async {
    final empresaId = UserSession().empresaId;
    final userId = UserSession().userId;
    final tablasDescargadas = <String>[];
    final tablasFallidas = <String>[];

    // Helper: descarga una tabla de forma segura, retorna null si falla
    Future<List<Map<String, dynamic>>?> descargarTabla(
      String nombre,
      Future<List<Map<String, dynamic>>> query,
    ) async {
      try {
        final data = await query;
        return data;
      } catch (e, stack) {
        debugPrint("⚠️ Error descargando $nombre: $e");
        FirebaseCrashlytics.instance.recordError(
          e,
          stack,
          reason: 'descargarDatosMaestros: tabla $nombre',
          fatal: false,
        );
        tablasFallidas.add(nombre);
        return null;
      }
    }

    // Lanzar todas las descargas en paralelo (como antes, para velocidad)
    final futures = await Future.wait([
      // 0: areas (global — filtrado se hace via empresa_areas)
      descargarTabla(
        'areas',
        _supabase.from('areas').select('id, nombre, empresa_id'),
      ),
      // 1: centros
      descargarTabla(
        'centros',
        _supabase.from('centros').select('id, nombre, area_id'),
      ),
      // 2: contratistas
      descargarTabla(
        'contratistas',
        _supabase.from('contratistas').select('id, nombre, rut'),
      ),
      // 3: embarcaciones
      descargarTabla(
        'embarcaciones',
        _supabase
            .from('embarcaciones')
            .select('id, nombre, contratista_id, matricula'),
      ),
      // 4: formulario_items
      descargarTabla(
        'formulario_items',
        _supabase
            .from('formulario_items')
            .select()
            .eq('activo', true)
            .order('orden'),
      ),
      // 5: personal_externo
      descargarTabla(
        'personal_externo',
        _supabase.from('personal_externo').select(),
      ),
      // 6: empresas
      descargarTabla(
        'empresas',
        _supabase
            .from('empresas')
            .select('id, nombre, es_administradora, logo_url'),
      ),
      // 7: usuarios
      descargarTabla(
        'usuarios',
        _supabase
            .from('usuarios')
            .select(
              'id, rut, nombre_completo, email, rol_id, telefono, empresa_id, roles (nombre)',
            ),
      ),
      // 8: empresa_modulos (condicional)
      descargarTabla(
        'empresa_modulos',
        empresaId != null
            ? _supabase
                  .from('empresa_modulos')
                  .select('id, empresa_id, modulo_key, habilitado, orden')
                  .eq('empresa_id', empresaId)
            : Future.value(<Map<String, dynamic>>[]),
      ),
      // 9: usuario_empresas (condicional)
      descargarTabla(
        'usuario_empresas',
        userId != null
            ? _supabase
                  .from('usuario_empresas')
                  .select('id, usuario_id, empresa_id')
                  .eq('usuario_id', userId)
            : Future.value(<Map<String, dynamic>>[]),
      ),
      // 10: empresa_areas (condicional — solo para empresa activa)
      descargarTabla(
        'empresa_areas',
        empresaId != null
            ? _supabase
                  .from('empresa_areas')
                  .select('id, empresa_id, area_id')
                  .eq('empresa_id', empresaId)
            : Future.value(<Map<String, dynamic>>[]),
      ),
      // 11: formulario_campos_extra (master data por checklist)
      descargarTabla(
        'formulario_campos_extra',
        _supabase
            .from('formulario_campos_extra')
            .select()
            .eq('activo', true)
            .order('tipo_actividad')
            .order('orden'),
      ),
      // 12: hidroser_listas (catálogo de listas de chequeo del módulo Hidroser)
      descargarTabla(
        'hidroser_listas',
        _supabase
            .from('hidroser_listas')
            .select()
            .eq('activo', true)
            .order('orden'),
      ),
      // 13: buceo_equipamiento_listas (catálogo del módulo Equipamiento de Buceo)
      descargarTabla(
        'buceo_equipamiento_listas',
        _supabase
            .from('buceo_equipamiento_listas')
            .select()
            .eq('activo', true)
            .order('orden'),
      ),
      // 14: buceo_equipamiento_items (preguntas del checklist de buceo)
      descargarTabla(
        'buceo_equipamiento_items',
        _supabase
            .from('buceo_equipamiento_items')
            .select()
            .eq('activo', true)
            .order('lista_codigo')
            .order('orden'),
      ),
      // 15-19: catalogo del motor configurable (publicado y asignado).
      descargarTabla(
        'checklist_form_types',
        _supabase.from('checklist_form_types').select().eq('activo', true),
      ),
      descargarTabla(
        'checklists',
        _supabase.from('checklists').select().eq('activo', true),
      ),
      descargarTabla(
        'checklist_versions',
        _supabase
            .from('checklist_versions')
            .select()
            .inFilter('estado', ['PUBLICADA', 'BORRADOR'])
            .order('version'),
      ),
      descargarTabla(
        'checklist_navigation_nodes',
        empresaId != null
            ? _supabase
                  .from('checklist_navigation_nodes')
                  .select()
                  .eq('empresa_id', empresaId)
                  .order('orden')
            : Future.value(<Map<String, dynamic>>[]),
      ),
      descargarTabla(
        'checklist_permission_grants',
        empresaId != null
            ? _supabase
                  .from('checklist_permission_grants')
                  .select()
                  .eq('empresa_id', empresaId)
            : Future.value(<Map<String, dynamic>>[]),
      ),
    ]);

    // Guardar cada tabla que se descargó exitosamente
    // 0: areas (global — sin scope, se filtra via empresa_areas)
    if (futures[0] != null) {
      try {
        await _dbHelper.guardarMaestros(
          'areas',
          List<Map<String, dynamic>>.from(futures[0]!),
        );
        tablasDescargadas.add('areas');
      } catch (e, stack) {
        debugPrint("⚠️ Error guardando areas en SQLite: $e");
        FirebaseCrashlytics.instance.recordError(
          e,
          stack,
          reason: 'guardarMaestros SQLite: areas',
          fatal: false,
        );
        tablasFallidas.add('areas');
      }
    }

    // 1: centros
    if (futures[1] != null) {
      try {
        await _dbHelper.guardarMaestros(
          'centros',
          List<Map<String, dynamic>>.from(futures[1]!),
        );
        tablasDescargadas.add('centros');
      } catch (e, stack) {
        debugPrint("⚠️ Error guardando centros en SQLite: $e");
        FirebaseCrashlytics.instance.recordError(
          e,
          stack,
          reason: 'guardarMaestros SQLite: centros',
          fatal: false,
        );
        tablasFallidas.add('centros');
      }
    }

    // 2: contratistas
    if (futures[2] != null) {
      try {
        await _dbHelper.guardarMaestros(
          'contratistas',
          List<Map<String, dynamic>>.from(futures[2]!),
        );
        tablasDescargadas.add('contratistas');
      } catch (e, stack) {
        debugPrint("⚠️ Error guardando contratistas en SQLite: $e");
        FirebaseCrashlytics.instance.recordError(
          e,
          stack,
          reason: 'guardarMaestros SQLite: contratistas',
          fatal: false,
        );
        tablasFallidas.add('contratistas');
      }
    }

    // 3: embarcaciones
    if (futures[3] != null) {
      try {
        await _dbHelper.guardarMaestros(
          'embarcaciones',
          List<Map<String, dynamic>>.from(futures[3]!),
        );
        tablasDescargadas.add('embarcaciones');
      } catch (e, stack) {
        debugPrint("⚠️ Error guardando embarcaciones en SQLite: $e");
        FirebaseCrashlytics.instance.recordError(
          e,
          stack,
          reason: 'guardarMaestros SQLite: embarcaciones',
          fatal: false,
        );
        tablasFallidas.add('embarcaciones');
      }
    }

    // 4: formulario_items
    if (futures[4] != null) {
      try {
        await _dbHelper.guardarItemsOffline(
          List<Map<String, dynamic>>.from(futures[4]!),
        );
        tablasDescargadas.add('formulario_items');
      } catch (e, stack) {
        debugPrint("⚠️ Error guardando formulario_items en SQLite: $e");
        FirebaseCrashlytics.instance.recordError(
          e,
          stack,
          reason: 'guardarMaestros SQLite: formulario_items',
          fatal: false,
        );
        tablasFallidas.add('formulario_items');
      }
    }

    // 5: personal_externo
    if (futures[5] != null) {
      try {
        await _dbHelper.guardarMaestros(
          'personal_externo',
          List<Map<String, dynamic>>.from(futures[5]!),
        );
        tablasDescargadas.add('personal_externo');
      } catch (e, stack) {
        debugPrint("⚠️ Error guardando personal_externo en SQLite: $e");
        FirebaseCrashlytics.instance.recordError(
          e,
          stack,
          reason: 'guardarMaestros SQLite: personal_externo',
          fatal: false,
        );
        tablasFallidas.add('personal_externo');
      }
    }

    // 6: empresas
    if (futures[6] != null) {
      try {
        await _dbHelper.guardarMaestros(
          'empresas',
          List<Map<String, dynamic>>.from(futures[6]!),
        );
        tablasDescargadas.add('empresas');
      } catch (e, stack) {
        debugPrint("⚠️ Error guardando empresas en SQLite: $e");
        FirebaseCrashlytics.instance.recordError(
          e,
          stack,
          reason: 'guardarMaestros SQLite: empresas',
          fatal: false,
        );
        tablasFallidas.add('empresas');
      }
    }

    // 7: usuarios
    if (futures[7] != null) {
      try {
        await _dbHelper.guardarMaestros(
          'usuarios',
          List<Map<String, dynamic>>.from(futures[7]!),
        );
        tablasDescargadas.add('usuarios');
      } catch (e, stack) {
        debugPrint("⚠️ Error guardando usuarios en SQLite: $e");
        FirebaseCrashlytics.instance.recordError(
          e,
          stack,
          reason: 'guardarMaestros SQLite: usuarios',
          fatal: false,
        );
        tablasFallidas.add('usuarios');
      }
    }

    // Modulo Tickets: es 100% online (Supabase Realtime, sin tabla de
    // categorias local), no usa cola local de sincronizacion.
    // Ver docs/planificacion/02_en_progreso/PLAN_TICKETS_MVP.md.

    // 8: empresa_modulos (condicional)
    final modulosData = futures[8];
    if (modulosData != null && modulosData.isNotEmpty) {
      try {
        await _dbHelper.guardarMaestros(
          'empresa_modulos',
          List<Map<String, dynamic>>.from(modulosData),
          scopeWhere: empresaId != null ? 'empresa_id = ?' : null,
          scopeArgs: empresaId != null ? [empresaId] : null,
        );
        tablasDescargadas.add('empresa_modulos');
      } catch (e, stack) {
        debugPrint("⚠️ Error guardando empresa_modulos en SQLite: $e");
        FirebaseCrashlytics.instance.recordError(
          e,
          stack,
          reason: 'guardarMaestros SQLite: empresa_modulos',
          fatal: false,
        );
        tablasFallidas.add('empresa_modulos');
      }
    }

    // 9: usuario_empresas (condicional)
    final ueData = futures[9];
    if (ueData != null && ueData.isNotEmpty) {
      try {
        await _dbHelper.guardarMaestros(
          'usuario_empresas',
          List<Map<String, dynamic>>.from(ueData),
          scopeWhere: userId != null ? 'usuario_id = ?' : null,
          scopeArgs: userId != null ? [userId] : null,
        );
        tablasDescargadas.add('usuario_empresas');
        if (userId != null) {
          await UserSession().loadFromSQLite(userId);
        }
      } catch (e, stack) {
        debugPrint("⚠️ Error guardando usuario_empresas en SQLite: $e");
        FirebaseCrashlytics.instance.recordError(
          e,
          stack,
          reason: 'guardarMaestros SQLite: usuario_empresas',
          fatal: false,
        );
        tablasFallidas.add('usuario_empresas');
      }
    }

    // 10: empresa_areas (condicional)
    final eaData = futures[10];
    if (eaData != null && eaData.isNotEmpty) {
      try {
        await _dbHelper.guardarMaestros(
          'empresa_areas',
          List<Map<String, dynamic>>.from(eaData),
          scopeWhere: empresaId != null ? 'empresa_id = ?' : null,
          scopeArgs: empresaId != null ? [empresaId] : null,
        );
        tablasDescargadas.add('empresa_areas');
      } catch (e, stack) {
        debugPrint("⚠️ Error guardando empresa_areas en SQLite: $e");
        FirebaseCrashlytics.instance.recordError(
          e,
          stack,
          reason: 'guardarMaestros SQLite: empresa_areas',
          fatal: false,
        );
        tablasFallidas.add('empresa_areas');
      }
    }

    // 11: formulario_campos_extra
    if (futures.length > 11 && futures[11] != null) {
      try {
        await _dbHelper.guardarCamposExtraOffline(
          List<Map<String, dynamic>>.from(futures[11]!),
        );
        tablasDescargadas.add('formulario_campos_extra');
      } catch (e, stack) {
        debugPrint("⚠️ Error guardando formulario_campos_extra en SQLite: $e");
        FirebaseCrashlytics.instance.recordError(
          e,
          stack,
          reason: 'guardarMaestros SQLite: formulario_campos_extra',
          fatal: false,
        );
        tablasFallidas.add('formulario_campos_extra');
      }
    }

    // 12: hidroser_listas
    if (futures.length > 12 && futures[12] != null) {
      try {
        await _dbHelper.guardarHidroserListasOffline(
          List<Map<String, dynamic>>.from(futures[12]!),
        );
        tablasDescargadas.add('hidroser_listas');
      } catch (e, stack) {
        debugPrint("⚠️ Error guardando hidroser_listas en SQLite: $e");
        FirebaseCrashlytics.instance.recordError(
          e,
          stack,
          reason: 'guardarMaestros SQLite: hidroser_listas',
          fatal: false,
        );
        tablasFallidas.add('hidroser_listas');
      }
    }

    // 13: buceo_equipamiento_listas
    if (futures.length > 13 && futures[13] != null) {
      try {
        await _dbHelper.guardarBuceoEquipamientoListasOffline(
          List<Map<String, dynamic>>.from(futures[13]!),
        );
        tablasDescargadas.add('buceo_equipamiento_listas');
      } catch (e, stack) {
        debugPrint(
          "⚠️ Error guardando buceo_equipamiento_listas en SQLite: $e",
        );
        FirebaseCrashlytics.instance.recordError(
          e,
          stack,
          reason: 'guardarMaestros SQLite: buceo_equipamiento_listas',
          fatal: false,
        );
        tablasFallidas.add('buceo_equipamiento_listas');
      }
    }

    // 14: buceo_equipamiento_items
    if (futures.length > 14 && futures[14] != null) {
      try {
        await _dbHelper.guardarBuceoEquipamientoItemsOffline(
          List<Map<String, dynamic>>.from(futures[14]!),
        );
        tablasDescargadas.add('buceo_equipamiento_items');
      } catch (e, stack) {
        debugPrint("⚠️ Error guardando buceo_equipamiento_items en SQLite: $e");
        FirebaseCrashlytics.instance.recordError(
          e,
          stack,
          reason: 'guardarMaestros SQLite: buceo_equipamiento_items',
          fatal: false,
        );
        tablasFallidas.add('buceo_equipamiento_items');
      }
    }

    if (futures.length > 19 &&
        [15, 16, 17, 18, 19].any((index) => futures[index] != null)) {
      try {
        await _dbHelper.guardarChecklistCatalogoOffline(
          formTypes: List<Map<String, dynamic>>.from(futures[15] ?? const []),
          checklists: List<Map<String, dynamic>>.from(futures[16] ?? const []),
          versions: List<Map<String, dynamic>>.from(futures[17] ?? const []),
          navigationNodes: futures[18] == null
              ? null
              : List<Map<String, dynamic>>.from(futures[18]!),
          permissionGrants: List<Map<String, dynamic>>.from(
            futures[19] ?? const [],
          ),
          empresaId: empresaId,
          usuarioId: userId,
        );
        tablasDescargadas.add('checklist_catalogo');
      } catch (e, stack) {
        debugPrint("⚠️ Error guardando checklist_catalogo en SQLite: $e");
        FirebaseCrashlytics.instance.recordError(
          e,
          stack,
          reason: 'guardarMaestros SQLite: checklist_catalogo',
          fatal: false,
        );
        tablasFallidas.add('checklist_catalogo');
      }
    }

    if (tablasFallidas.isEmpty) {
      debugPrint(
        "✅ Datos maestros actualizados offline (${tablasDescargadas.length} tablas).",
      );
    } else {
      debugPrint(
        "⚠️ Descarga parcial: ${tablasDescargadas.length} OK, ${tablasFallidas.length} fallidas: $tablasFallidas",
      );
    }

    return tablasFallidas;
  }

  // --- 2. SUBIDA DE DATOS (Up-Sync) ---
  // --- 2. SUBIDA DE DATOS (Up-Sync) ---
  Future<int> sincronizarTodo() => _syncGate.run(_sincronizarTodo);

  Future<int> _sincronizarTodo() async {
    int totalSubidas = 0;
    try {
      // 0. Verificar y descargar datos maestros faltantes ANTES de sincronizar
      await _verificarYDescargarFaltantes();

      // 1. Subir datos maestros creados localmente (ANTES de actividades por FK)
      await _sincronizarMaestrosPendientes();

      // 2. Subir Inspecciones (Las que siguen usando la tabla actividades)
      int actividadesSubidas = await _sincronizarActividades();

      // 3. Subir Visitas Técnicas (AHORA SON INDEPENDIENTES)
      int visitasSubidas = await _sincronizarVisitas();

      // 3.b Subir Inspecciones del módulo Hidroser (independientes)
      int hidroserSubidas = await _sincronizarHidroser();

      // 3.b.2 Subir Inspecciones del módulo Equipamiento de Buceo (independientes)
      int buceoSubidas = await _sincronizarBuceoEquipamiento();

      // 3.c Subir informes del módulo AST (independientes)
      int astSubidos = await _sincronizarAst();

      // 3.d Subir registros del módulo Merieux (Visitas + Extintores, independientes)
      int merieuxSubidos = await _sincronizarMerieux();

      // 3.e Subir inspecciones creadas por el motor configurable.
      int checklistsConfigurablesSubidos =
          await _sincronizarChecklistsConfigurables();

      // 3.f Registro de inmersiones (después de actividades: depende de la
      // inspección de buceo y de su N° para el PDF).
      int inmersionesSubidas = await RegistroInmersionSync().sincronizar();

      // 3.f.2 Fichas de lavado de redes (independientes).
      int lavadosSubidos = await LavadoRedesSync().sincronizar();

      // 3.g Turnos del auditor (sube los pendientes y baja los propios).
      int turnosSubidos = await TurnoSync().sincronizar();

      // 4. Subir Hijos (Respuestas y Fotos)
      await _sincronizarRespuestas();
      final actividadesConFotosSincronizadas = await _sincronizarFotos();
      await _sincronizarBajasFotosFormativas();

      // 5. Generar tickets despues de que respuestas y fotos ya esten en nube.
      await _generarTicketsAutomaticosFinalizados(
        actividadesConFotosSincronizadas: actividadesConFotosSincronizadas,
      );
      // 5.b Tickets por hallazgo AST y caché de hallazgos abiertos (offline).
      await _generarTicketsAst();

      // 6. Subir configuración de módulos por empresa
      await _sincronizarEmpresaModulos();

      totalSubidas =
          actividadesSubidas +
          visitasSubidas +
          hidroserSubidas +
          buceoSubidas +
          astSubidos +
          merieuxSubidos +
          checklistsConfigurablesSubidos +
          inmersionesSubidas +
          lavadosSubidos +
          turnosSubidos;
    } catch (e) {
      debugPrint("❌ Error en sincronización global: $e");
      FirebaseCrashlytics.instance.recordError(
        e,
        StackTrace.current,
        reason: 'sincronizarTodo: bloque principal',
        fatal: false,
      );
    }

    // 7. Generar PDFs diferidos SIEMPRE (fuera del try/catch principal)
    // Así se ejecuta aunque otros pasos de sync hayan fallado
    try {
      await _recuperarNumeroReporteFaltante();
      await _generarPdfsDiferidos();
      await _generarPdfsFormativasDiferidos();
    } catch (e) {
      debugPrint("⚠️ Error en generación de PDFs diferidos: $e");
    }

    try {
      final promoted = await EmailPendingService().promoteReadyAfterSync();
      if (promoted > 0) {
        debugPrint(
          "📧 $promoted correos pendientes quedaron listos tras sincronización.",
        );
      }
    } catch (e) {
      debugPrint("⚠️ Error promoviendo cola de correos pendientes: $e");
    }

    try {
      await _sincronizarCorreoEventos();
    } catch (e) {
      debugPrint("⚠️ Error sincronizando métricas de correo: $e");
    }

    return totalSubidas;
  }

  Future<int> _sincronizarCorreoEventos() async {
    final db = await _dbHelper.database;
    final eventos = await db.query('correo_eventos', where: 'subido = 0');
    var sincronizados = 0;
    for (final evento in eventos) {
      try {
        final payload = Map<String, dynamic>.from(evento)
          ..remove('subido')
          ..remove('ultimo_error_sync')
          ..remove('synced_at');
        final rawRecipients = payload['destinatarios_json'];
        if (rawRecipients is String && rawRecipients.trim().isNotEmpty) {
          try {
            payload['destinatarios_json'] = jsonDecode(rawRecipients);
          } catch (_) {}
        }
        await _supabase
            .from('correo_eventos')
            .upsert(payload, onConflict: 'id');
        await db.update(
          'correo_eventos',
          {
            'subido': 1,
            'ultimo_error_sync': null,
            'synced_at': DateTime.now().toIso8601String(),
          },
          where: 'id = ?',
          whereArgs: [evento['id']],
        );
        sincronizados++;
      } catch (e) {
        await db.update(
          'correo_eventos',
          {'ultimo_error_sync': e.toString()},
          where: 'id = ?',
          whereArgs: [evento['id']],
        );
        debugPrint("⚠️ Error subiendo evento de correo ${evento['id']}: $e");
      }
    }
    return sincronizados;
  }

  Future<void> _generarTicketsAutomaticosFinalizados({
    Set<String> actividadesConFotosSincronizadas = const {},
  }) async {
    final empresaId = UserSession().empresaId;
    final usuarioId = UserSession().userId;
    if (empresaId == null || usuarioId == null) return;

    try {
      if (!await isTicketsModuleEnabled()) return;

      // Solo se procesan las inspecciones del PROPIO usuario. Razones:
      //  1) La policy `actividades_owner_write` solo permite UPDATE al dueño
      //     (o admin): procesar actividades ajenas dejaba el UPDATE de
      //     tickets_generados_at bloqueado por RLS (0 filas, sin error), así
      //     que nunca se marcaban y se reprocesaban en cada sync.
      //  2) El ticket quedaba con generado_por = quien sincronizaba, no el
      //     autor de la inspección (confusión reportada 2026-08-21).
      final pendientes = await _supabase
          .from('actividades')
          .select('id, fecha_realizacion')
          .eq('estado_final', 'En Seguimiento')
          .eq('usuario_id', usuarioId)
          .gte('created_at', _ticketsLanzamiento.toIso8601String())
          .inFilter('tipo_actividad', [
            'INSPECCION_BUCEO',
            'INSPECCION_EMBARCACION',
          ])
          .isFilter('tickets_generados_at', null)
          .order('fecha_realizacion')
          .limit(50);

      // Por fecha: una foto con observación de hoy puede repetir una de ayer,
      // y la de ayer tiene que tener su ticket primero.
      final fechaDe = <String, String>{
        for (final actividad in pendientes)
          actividad['id'] as String:
              actividad['fecha_realizacion']?.toString() ?? '',
      };
      final actividadIds = <String>{...fechaDe.keys};
      if (actividadesConFotosSincronizadas.isNotEmpty) {
        final conFotos = await _supabase
            .from('actividades')
            .select('id, fecha_realizacion')
            .eq('estado_final', 'En Seguimiento')
            .eq('usuario_id', usuarioId)
            .gte('created_at', _ticketsLanzamiento.toIso8601String())
            .inFilter('tipo_actividad', [
              'INSPECCION_BUCEO',
              'INSPECCION_EMBARCACION',
            ])
            .inFilter('id', actividadesConFotosSincronizadas.toList());
        for (final actividad in (conFotos as List)) {
          final id = actividad['id'] as String;
          actividadIds.add(id);
          fechaDe[id] = actividad['fecha_realizacion']?.toString() ?? '';
        }
      }

      if (actividadIds.isEmpty) return;

      final ordenadas = actividadIds.toList()
        ..sort((a, b) => (fechaDe[a] ?? '').compareTo(fechaDe[b] ?? ''));
      final tickets = TicketRepository();
      for (final actividadId in ordenadas) {
        try {
          final resultado = await tickets.generarDesdeInspeccionPorHallazgos(
            inspeccionId: actividadId,
            empresaId: empresaId,
            generadoPorId: usuarioId,
          );
          if (!resultado.omitidaPorFaltaEmbarcacion) {
            await _supabase
                .from('actividades')
                .update({
                  'tickets_generados_at': DateTime.now().toIso8601String(),
                })
                .eq('id', actividadId);
          }
          debugPrint(
            '🎫 Tickets automaticos procesados para $actividadId: '
            '${resultado.creados.length} creados, '
            '${resultado.reutilizados.length} reutilizados'
            '${resultado.omitidaPorFaltaEmbarcacion ? ' (sin embarcación, queda pendiente)' : ''}.',
          );
        } catch (e) {
          debugPrint(
            '⚠️ No se pudieron generar tickets automaticos para '
            '$actividadId; se reintentara en el proximo sync: $e',
          );
        }
      }
    } catch (e) {
      debugPrint(
        '⚠️ No se pudo buscar inspecciones para tickets automaticos: $e',
      );
    }
  }

  /// Tickets por hallazgo AST (2026-11-29): para los AST propios de la
  /// empresa activa, finalizados desde el corte, subidos completos y aún sin
  /// procesar. Después baja la caché de hallazgos AST con ticket, que usa el
  /// formulario AST para "Repetir hallazgo pendiente" sin internet.
  Future<void> _generarTicketsAst() async {
    final empresaId = UserSession().empresaId;
    final usuarioId = UserSession().userId;
    if (empresaId == null || usuarioId == null) return;
    try {
      if (!await isTicketsModuleEnabled()) return;
    } catch (_) {
      return;
    }

    final repo = TicketAstRepository();
    try {
      final pendientes = await _supabase
          .from('ast_informes')
          .select('id')
          .eq('estado_final', 'En Seguimiento')
          .eq('usuario_id', usuarioId)
          .eq('empresa_id', empresaId)
          .gte('fecha_realizacion', _ticketsLanzamiento.toIso8601String())
          .isFilter('tickets_generados_at', null)
          // En orden: un hallazgo de hoy puede repetir uno de ayer.
          .order('fecha_realizacion')
          .limit(30);

      // Los que siguen con algo por subir en este teléfono esperan (la foto
      // del hallazgo tiene que estar en la nube antes de pasar al ticket).
      final db = await _dbHelper.database;
      final sinSubir = {
        for (final r in await db.query(
          'ast_informes_pendientes',
          columns: ['id'],
          where: 'subido = 0',
        ))
          r['id'] as String,
      };

      for (final p in (pendientes as List)) {
        final informeId = p['id'] as String;
        if (sinSubir.contains(informeId)) continue;
        try {
          final r = await repo.generarDesdeAst(
            informeId: informeId,
            usuarioId: usuarioId,
          );
          if (!r.pendiente) {
            await _supabase
                .from('ast_informes')
                .update({
                  'tickets_generados_at': DateTime.now()
                      .toUtc()
                      .toIso8601String(),
                })
                .eq('id', informeId);
          }
          debugPrint(
            '🎫 Tickets AST $informeId: ${r.creados} creados, '
            '${r.ocurrencias} ocurrencias (${r.automaticas} automáticas)'
            '${r.pendiente ? ', espera a otro AST' : ''}.',
          );
        } catch (e) {
          debugPrint(
            '⚠️ Tickets AST $informeId: se reintentará en el próximo sync: $e',
          );
        }
      }
    } catch (e) {
      // Incluye "columna tickets_generados_at no existe" si la migración
      // supabase_migration_tickets_ast_v1.sql aún no se aplica.
      debugPrint('⚠️ No se pudieron buscar AST para tickets: $e');
    }

    try {
      final filas = await repo.filasCacheAbiertos(empresaId);
      await LocalAstRepository().guardarCacheAbiertos(empresaId, filas);
    } catch (e) {
      debugPrint('⚠️ No se pudo bajar la caché de hallazgos AST: $e');
    }
    // Caché de fotos con observación con ticket (vínculo offline en la
    // inspección).
    try {
      final filas = await TicketFotosObservacionRepository().filasCache(
        empresaId,
      );
      await LocalObservacionesPendientesRepository().guardarCache(
        empresaId,
        filas,
      );
    } catch (e) {
      debugPrint('⚠️ No se pudo bajar la caché de fotos con observación: $e');
    }
    // Caché de tickets de NC por pregunta abiertos (subsanar en la
    // inspección sin internet, 2026-12-17).
    try {
      final filas = await TicketRepository().filasCacheNcAbiertos(empresaId);
      await LocalNcAbiertosRepository().guardarCache(empresaId, filas);
    } catch (e) {
      debugPrint('⚠️ No se pudo bajar la caché de tickets NC abiertos: $e');
    }
  }

  /// Verifica qué tablas maestras están vacías en SQLite y las descarga.
  /// Solo descarga las que faltan, no todas.
  Future<void> _verificarYDescargarFaltantes() async {
    final db = await _dbHelper.database;
    final empresaId = UserSession().empresaId;

    // Tablas obligatorias que siempre deben tener datos
    final tablasAVerificar = [
      'areas',
      'centros',
      'contratistas',
      'embarcaciones',
      'formulario_items',
      'personal_externo',
      'empresas',
      'usuarios',
    ];

    final tablasVacias = <String>[];
    for (final tabla in tablasAVerificar) {
      final count = Sqflite.firstIntValue(
        await db.rawQuery('SELECT COUNT(*) FROM $tabla'),
      );
      if (count == null || count == 0) {
        tablasVacias.add(tabla);
      }
    }

    if (tablasVacias.isEmpty) {
      return; // Todo OK, no falta nada
    }

    debugPrint(
      "⚠️ Tablas maestras vacías detectadas: $tablasVacias → descargando...",
    );

    // Re-descargar solo las tablas faltantes
    for (final tabla in tablasVacias) {
      try {
        List<Map<String, dynamic>> data;
        switch (tabla) {
          case 'areas':
            data = await _supabase
                .from('areas')
                .select('id, nombre, empresa_id');
            await _dbHelper.guardarMaestros('areas', data);
            break;
          case 'centros':
            data = await _supabase
                .from('centros')
                .select('id, nombre, area_id');
            await _dbHelper.guardarMaestros('centros', data);
            break;
          case 'contratistas':
            data = await _supabase.from('contratistas').select('id, nombre');
            await _dbHelper.guardarMaestros('contratistas', data);
            break;
          case 'embarcaciones':
            data = await _supabase
                .from('embarcaciones')
                .select('id, nombre, contratista_id, matricula');
            await _dbHelper.guardarMaestros('embarcaciones', data);
            break;
          case 'formulario_items':
            data = await _supabase
                .from('formulario_items')
                .select()
                .eq('activo', true)
                .order('orden');
            await _dbHelper.guardarItemsOffline(data);
            break;
          case 'personal_externo':
            data = await _supabase.from('personal_externo').select();
            await _dbHelper.guardarMaestros('personal_externo', data);
            break;
          case 'empresas':
            data = await _supabase
                .from('empresas')
                .select('id, nombre, es_administradora, logo_url');
            await _dbHelper.guardarMaestros('empresas', data);
            break;
          case 'usuarios':
            data = await _supabase
                .from('usuarios')
                .select(
                  'id, rut, nombre_completo, email, rol_id, telefono, empresa_id, roles (nombre)',
                );
            await _dbHelper.guardarMaestros('usuarios', data);
            break;
        }
        debugPrint("✅ Tabla faltante '$tabla' descargada OK");
      } catch (e, stack) {
        debugPrint("⚠️ No se pudo descargar tabla faltante '$tabla': $e");
        FirebaseCrashlytics.instance.recordError(
          e,
          stack,
          reason: 'verificarYDescargarFaltantes: tabla $tabla',
          fatal: false,
        );
      }
    }

    // Verificar tabla condicional: empresa_areas
    if (empresaId != null) {
      final eaCount = Sqflite.firstIntValue(
        await db.rawQuery(
          'SELECT COUNT(*) FROM empresa_areas WHERE empresa_id = ?',
          [empresaId],
        ),
      );
      if (eaCount == null || eaCount == 0) {
        try {
          final eaData = await _supabase
              .from('empresa_areas')
              .select('id, empresa_id, area_id')
              .eq('empresa_id', empresaId);
          if (eaData.isNotEmpty) {
            await _dbHelper.guardarMaestros(
              'empresa_areas',
              eaData,
              scopeWhere: 'empresa_id = ?',
              scopeArgs: [empresaId],
            );
            debugPrint("✅ Tabla faltante 'empresa_areas' descargada OK");
          }
        } catch (e, stack) {
          debugPrint(
            "⚠️ No se pudo descargar tabla faltante 'empresa_areas': $e",
          );
          FirebaseCrashlytics.instance.recordError(
            e,
            stack,
            reason: 'verificarYDescargarFaltantes: empresa_areas',
            fatal: false,
          );
        }
      }
    }
  }

  Future<int> _sincronizarActividades() async {
    final db = await _dbHelper.database;
    final pendientes = await db.query(
      'actividades_pendientes',
      where: 'subido = 0',
    );

    if (pendientes.isEmpty) return 0;

    int count = 0;
    for (var row in pendientes) {
      final activityId = row['id'] as String;
      final tipoActividad = row['tipo_actividad'] as String;
      final estaEliminado = (row['eliminado'] as int?) == 1;

      if (estaEliminado) {
        try {
          debugPrint("🗑️ Eliminando borrador en nube: $activityId");

          await _supabase
              .from('actividades')
              .update({'estado_final': 'Eliminada'})
              .eq('id', activityId);

          // Limpieza profunda local (Hard Delete)
          await db.delete(
            'actividades_pendientes',
            where: 'id = ?',
            whereArgs: [activityId],
          );
          if (tipoActividad == 'ACTIVIDAD_FORMATIVA') {
            await db.delete(
              'actividades_formativas_pendientes',
              where: 'actividad_id = ?',
              whereArgs: [activityId],
            );
          }

          // Limpieza de tablas hijas (BUCEO y EMBARCACIÓN)
          if (tipoActividad == 'INSPECCION_BUCEO') {
            await db.delete(
              'verificaciones_buceo',
              where: 'actividad_id = ?',
              whereArgs: [activityId],
            );
          } else if (tipoActividad == 'INSPECCION_EMBARCACION') {
            await db.delete(
              'verificaciones_embarcacion',
              where: 'actividad_id = ?',
              whereArgs: [activityId],
            );
          }
          // Participantes aplica a AMBOS tipos
          await db.delete(
            'actividad_participantes',
            where: 'actividad_id = ?',
            whereArgs: [activityId],
          );

          await db.delete(
            'fotos_pendientes',
            where: 'actividad_id = ?',
            whereArgs: [activityId],
          );
          await db.delete(
            'inspeccion_respuestas_pendientes',
            where: 'actividad_id = ?',
            whereArgs: [activityId],
          );

          debugPrint("✅ Borrador zombie aniquilado: $activityId");
        } catch (e) {
          debugPrint("❌ Error eliminando zombie en Supabase  (offline?): $e");
        }
        continue;
      }

      try {
        debugPrint("🚀 Sync Actividad ($tipoActividad): $activityId");

        final datosParaNube = Map<String, dynamic>.from(row);
        datosParaNube['puerto_abierto'] = (row['puerto_abierto'] == 1);
        datosParaNube['numero_seguimiento'] = row['numero_seguimiento'] ?? 0;
        datosParaNube.remove('numero_reporte');
        datosParaNube.remove('subido');
        datosParaNube.remove('eliminado');
        datosParaNube.remove('pdf_path_local');
        datosParaNube.remove('app_version');
        // Pre zarpe (2026-12-08, supabase_migration_pre_zarpe_v1.sql):
        // `es_pre_zarpe` solo se envía cuando es true y `area_id` cuando lo hay
        // (las actividades formativas no lo guardan).
        if (row['es_pre_zarpe'] == 1) {
          datosParaNube['es_pre_zarpe'] = true;
        } else {
          datosParaNube.remove('es_pre_zarpe');
        }
        if (row['area_id'] == null) datosParaNube.remove('area_id');
        // Solo las inspecciones de un formato propio (ej. Searov) lo envían;
        // el resto sube igual que antes de existir la columna.
        final formato = row['formato_informe']?.toString();
        if (formato == null || formato.isEmpty || formato == 'ESTANDAR') {
          datosParaNube.remove('formato_informe');
        }
        // Firmas: rutas de archivos del dispositivo, solo locales.
        datosParaNube.remove('firma_inspector_path');
        datosParaNube.remove('firma_recibe_path');
        // Quién realiza / recibe: solo los formatos propios (Searov) los
        // envían, aunque vengan vacíos, para limpiar un valor ya subido.
        if (!datosParaNube.containsKey('formato_informe')) {
          datosParaNube.remove('inspector_nombre');
          datosParaNube.remove('recibe_nombre');
        }
        if (!_estadoFaenaEnNube) {
          datosParaNube.remove('estado_faena');
        }

        // Auto-curación: algunas filas legacy pueden venir sin usuario_id.
        // Si hay sesión activa, lo inyectamos para evitar rechazo por RLS.
        if (datosParaNube['usuario_id'] == null) {
          final activeUserId = _supabase.auth.currentUser?.id;
          if (activeUserId != null) {
            datosParaNube['usuario_id'] = activeUserId;
            await db.update(
              'actividades_pendientes',
              {'usuario_id': activeUserId},
              where: 'id = ?',
              whereArgs: [activityId],
            );
          }
        }
        datosParaNube['empresa_id'] =
            row['empresa_id'] ?? UserSession().empresaId;

        // --- 1. VERIFICACIÓN ESTRICTA EN LA NUBE ---
        final checkNube = await _supabase
            .from('actividades')
            .select('id')
            .eq('id', activityId)
            .maybeSingle();

        if (checkNube != null) {
          datosParaNube.remove('numero_informe');
          await _supabase
              .from('actividades')
              .update(datosParaNube)
              .eq('id', activityId);

          // Si acabamos de finalizar (En Seguimiento), el trigger asignó número
          final estadoActual = row['estado_final']?.toString();
          if (estadoActual == 'En Seguimiento') {
            final updatedRow = await _supabase
                .from('actividades')
                .select('numero_informe')
                .eq('id', activityId)
                .maybeSingle();
            final numFromUpdate = updatedRow?['numero_informe'];
            if (numFromUpdate != null) {
              await db.update(
                'actividades_pendientes',
                {'numero_reporte': numFromUpdate.toString()},
                where: 'id = ?',
                whereArgs: [activityId],
              );
            }
          }
        } else {
          datosParaNube.remove('numero_informe');
          final response = await _supabase
              .from('actividades')
              .insert(datosParaNube)
              .select('numero_informe')
              .single();

          // Solo guardar numero_informe si realmente se asignó (finalizados)
          final nuevoNumero = response['numero_informe'];
          if (nuevoNumero != null) {
            await db.update(
              'actividades_pendientes',
              {'numero_reporte': nuevoNumero.toString()},
              where: 'id = ?',
              whereArgs: [activityId],
            );
          }
        }

        // --- 2. SUBIDA DE DATOS HIJOS ---
        if (tipoActividad == 'INSPECCION_BUCEO') {
          await _sincronizarVerificaciones(db, activityId);
        } else if (tipoActividad == 'INSPECCION_EMBARCACION') {
          await _sincronizarVerificacionesEmbarcacion(db, activityId);
        }

        // ¡IMPORTANTE! Los participantes aplican para AMBOS tipos de inspección
        await _sincronizarParticipantes(db, activityId);
        if (tipoActividad == 'ACTIVIDAD_FORMATIVA') {
          await _sincronizarDetalleActividadFormativa(db, activityId);
        }

        // --- 2.5. SUBIR PDF PENDIENTE SI HAY UNO LOCAL ---
        final pdfPathLocal = row['pdf_path_local'] as String?;
        final pdfUrlActual = row['pdf_url'] as String?;

        if (tipoActividad != 'ACTIVIDAD_FORMATIVA' &&
            pdfPathLocal != null &&
            pdfPathLocal.isNotEmpty &&
            (pdfUrlActual == null || pdfUrlActual.isEmpty)) {
          try {
            final file = File(pdfPathLocal);
            if (file.existsSync()) {
              final pdfBytes = await file.readAsBytes();
              final nombreArchivo = "reporte_${row['numero_reporte']}.pdf";
              final pathStorage = "$activityId/$nombreArchivo";

              debugPrint("☁️ Subiendo PDF pendiente a Storage...");
              await _supabase.storage
                  .from('reportes')
                  .uploadBinary(
                    pathStorage,
                    pdfBytes,
                    fileOptions: const FileOptions(upsert: true),
                  );

              final pdfUrl = _supabase.storage
                  .from('reportes')
                  .getPublicUrl(pathStorage);

              // Actualizar URL en local y en Supabase
              await db.update(
                'actividades_pendientes',
                {'pdf_url': pdfUrl, 'pdf_path_local': null},
                where: 'id = ?',
                whereArgs: [activityId],
              );

              await _supabase
                  .from('actividades')
                  .update({'pdf_url': pdfUrl})
                  .eq('id', activityId);

              debugPrint("✅ PDF pendiente subido: $pdfUrl");
            } else {
              // Archivo local eliminado (reinstalación, clear data, etc.)
              // Limpiar pdf_path_local para que DeferredPdfService lo regenere
              debugPrint(
                "⚠️ PDF local no existe ($pdfPathLocal), limpiando para regenerar...",
              );
              await db.update(
                'actividades_pendientes',
                {'pdf_path_local': null},
                where: 'id = ?',
                whereArgs: [activityId],
              );
            }
          } catch (e) {
            debugPrint("⚠️ Error subiendo PDF pendiente (se reintentará): $e");
            // No fallamos, el PDF se subirá en el próximo sync
          }
        }

        // --- 3. MARCAR COMO SUBIDO LOCALMENTE ---
        // Si hay un PDF local pendiente de subir, dejamos subido=0 para reintento.
        final pdfPendiente =
            tipoActividad != 'ACTIVIDAD_FORMATIVA' &&
            pdfPathLocal != null &&
            pdfPathLocal.isNotEmpty &&
            ((pdfUrlActual == null) || pdfUrlActual.isEmpty);

        if (!pdfPendiente) {
          await db.update(
            'actividades_pendientes',
            {'subido': 1},
            where: 'id = ?',
            whereArgs: [activityId],
          );
        }

        count++;
        debugPrint("✅ Actividad subida OK: $activityId");
      } catch (e) {
        debugPrint("🔥 Error subiendo actividad $activityId: $e");
        if (_estadoFaenaEnNube && e.toString().contains('estado_faena')) {
          _estadoFaenaEnNube = false;
          debugPrint(
            "⚠️ 'estado_faena' no existe en Supabase. Se omitira hasta aplicar la migracion.",
          );
          continue;
        }
        FirebaseCrashlytics.instance.recordError(
          e,
          StackTrace.current,
          reason: 'sincronizarActividades: $activityId',
          fatal: false,
        );
      }
    }
    return count;
  }

  /// Cuenta cabeceras pendientes de sincronizar para evitar mensajes engañosos
  /// de "todo sincronizado" cuando aún hay trabajo en cola.
  /// Los borradores del registro de inmersiones y de lavado de redes no suben
  /// (solo el finalizado): no cuentan como pendientes de sincronizar.
  static String _condicionSoloLocal(String tabla) => switch (tabla) {
    'registros_inmersion_pendientes' =>
      " AND (estado_final <> 'Borrador' OR eliminado = 1)",
    'lavado_redes_fichas_pendientes' => " AND estado_final <> 'Borrador'",
    _ => '',
  };

  Future<int> contarPendientesCabecera() async {
    final db = await _dbHelper.database;
    final tablas = [
      'actividades_pendientes',
      'visitas_tecnicas_pendientes',
      'hidroser_inspecciones_pendientes',
      'buceo_equipamiento_inspecciones_pendientes',
      'ast_informes_pendientes',
      'merieux_visitas_pendientes',
      'registros_inmersion_pendientes',
      'lavado_redes_fichas_pendientes',
      'turnos',
    ];

    int total = 0;
    for (final tabla in tablas) {
      final count = Sqflite.firstIntValue(
        await db.rawQuery(
          'SELECT COUNT(*) FROM $tabla WHERE subido = 0'
          '${_condicionSoloLocal(tabla)}',
        ),
      );
      total += count ?? 0;
    }
    return total;
  }

  /// Lista registros pendientes de sincronización para mostrar una vista
  /// operativa (tipo "Borrador 2.0") en la app.
  Future<List<Map<String, dynamic>>> listarPendientesSincronizacion() async {
    final db = await _dbHelper.database;
    final fuentes = const [
      {'tabla': 'actividades_pendientes', 'modulo': 'INSPECCION'},
      {'tabla': 'visitas_tecnicas_pendientes', 'modulo': 'VISITAS'},
      {'tabla': 'hidroser_inspecciones_pendientes', 'modulo': 'HIDROSER'},
      {
        'tabla': 'buceo_equipamiento_inspecciones_pendientes',
        'modulo': 'BUCEO_EQUIPAMIENTO',
      },
      {'tabla': 'ast_informes_pendientes', 'modulo': 'AST'},
      {'tabla': 'merieux_visitas_pendientes', 'modulo': 'MERIEUX'},
      {
        'tabla': 'registros_inmersion_pendientes',
        'modulo': 'REGISTRO_INMERSIONES',
      },
      {'tabla': 'lavado_redes_fichas_pendientes', 'modulo': 'LAVADO_REDES'},
      {'tabla': 'turnos', 'modulo': 'TURNO'},
    ];

    final items = <Map<String, dynamic>>[];

    for (final f in fuentes) {
      final tabla = f['tabla']!;
      final modulo = f['modulo']!;

      final rows = await db.query(
        tabla,
        where: 'subido = 0${_condicionSoloLocal(tabla)}',
      );

      for (final row in rows) {
        final eliminadoRaw = row['eliminado'];
        final bool eliminado = eliminadoRaw == 1 || eliminadoRaw == true;
        if (eliminado) continue;

        final pdfPathLocal = row['pdf_path_local']?.toString();
        final pdfUrl = row['pdf_url']?.toString();
        final bool pdfPendiente =
            pdfPathLocal != null &&
            pdfPathLocal.isNotEmpty &&
            (pdfUrl == null || pdfUrl.isEmpty);

        items.add({
          'id': row['id']?.toString() ?? '',
          'tabla': tabla,
          'modulo': modulo,
          'tipo_actividad': row['tipo_actividad']?.toString() ?? modulo,
          // Turnos no tienen estado_final ni fecha_realizacion.
          'estado_final':
              (row['estado_final'] ?? row['estado'])?.toString() ?? 'Pendiente',
          'fecha_realizacion':
              (row['fecha_realizacion'] ?? row['ingreso_fecha'])?.toString(),
          'numero_reporte':
              row['numero_reporte']?.toString() ??
              row['correlativo']?.toString(),
          'pdf_pendiente': pdfPendiente,
          'motivo': pdfPendiente
              ? 'PDF pendiente por subir'
              : 'Registro pendiente por sincronizar',
        });
      }
    }

    items.sort((a, b) {
      final da = DateTime.tryParse(a['fecha_realizacion']?.toString() ?? '');
      final dbt = DateTime.tryParse(b['fecha_realizacion']?.toString() ?? '');
      if (da == null && dbt == null) return 0;
      if (da == null) return 1;
      if (dbt == null) return -1;
      return dbt.compareTo(da);
    });

    return items;
  }

  Future<void> _sincronizarVerificacionesEmbarcacion(
    DatabaseExecutor db,
    String activityId,
  ) async {
    final results = await db.query(
      'verificaciones_embarcacion',
      where: 'actividad_id = ?',
      whereArgs: [activityId],
    );

    if (results.isNotEmpty) {
      try {
        final data = Map<String, dynamic>.from(results.first);
        await _supabase
            .from('verificaciones_embarcacion')
            .upsert(data, onConflict: 'actividad_id');
        debugPrint(
          "✅ Verificaciones de embarcación sincronizadas para $activityId",
        );
      } catch (e) {
        debugPrint("⚠️ Error subiendo verificaciones embarcación: $e");
      }
    }
  }

  // --- 🟢 NUEVO MÉTODO EXCLUSIVO PARA VISITAS (DDD) ---
  Future<int> _sincronizarVisitas() async {
    final db = await _dbHelper.database;
    final pendientes = await db.query(
      'visitas_tecnicas_pendientes',
      where: 'subido = 0',
    );

    if (pendientes.isEmpty) return 0;

    int count = 0;
    for (var row in pendientes) {
      final id = row['id'] as String;
      final estaEliminado = (row['eliminado'] as int?) == 1;

      // 1. FLUJO DE BORRADO (ZOMBIES)
      if (estaEliminado) {
        try {
          debugPrint("🗑️ Eliminando Visita zombie en nube: $id");
          await _supabase
              .from('visitas_tecnicas')
              .update({'estado_final': 'Eliminada'})
              .eq('id', id);

          await db.delete(
            'visitas_tecnicas_pendientes',
            where: 'id = ?',
            whereArgs: [id],
          );
          await db.delete(
            'fotos_pendientes',
            where: 'actividad_id = ?',
            whereArgs: [id],
          );
          await db.delete(
            'visitas_checklists_pendientes',
            where: 'visita_id = ?',
            whereArgs: [id],
          );

          debugPrint("✅ Visita zombie aniquilada.");
        } catch (e) {
          debugPrint("❌ Error eliminando Visita zombie (offline?): $e");
        }
        continue;
      }

      // 2. FLUJO DE SUBIDA/UPSERT
      try {
        debugPrint("🚀 Sync Visita Técnica Independiente: $id");

        final datosNube = Map<String, dynamic>.from(row);

        // Limpiamos la basura local y la ruta física del PDF
        datosNube.remove('subido');
        datosNube.remove('eliminado');
        final String? pdfPathLocal = datosNube.remove('pdf_path_local');
        final String? pdfCertPathLocal = datosNube.remove(
          'pdf_certificado_path_local',
        );
        // signature_image es Uint8List local-only (se usa para regenerar el PDF).
        // No se envia a Supabase porque la columna no existe / no es JSON-serializable.
        datosNube.remove('signature_image');

        // Parseamos los booleanos de SQLite (1/0) a PostgreSQL (true/false).
        // Preservamos null si el módulo no usa estos campos (ej: extintores).
        bool? toBool(dynamic v) => v == null ? null : v == 1;
        datosNube['check_reunion'] = toBool(datosNube['check_reunion']);
        datosNube['check_instalacion_senaletica'] = toBool(
          datosNube['check_instalacion_senaletica'],
        );
        datosNube['check_capacitacion'] = toBool(
          datosNube['check_capacitacion'],
        );
        datosNube['check_visita_sso'] = toBool(datosNube['check_visita_sso']);
        datosNube['check_charla'] = toBool(datosNube['check_charla']);
        datosNube['check_investigacion_incidente'] = toBool(
          datosNube['check_investigacion_incidente'],
        );
        datosNube['check_inspeccion_sso'] = toBool(
          datosNube['check_inspeccion_sso'],
        );
        datosNube['check_obs_conductual'] = toBool(
          datosNube['check_obs_conductual'],
        );
        datosNube['check_otro'] = toBool(datosNube['check_otro']);
        // Flag opcional del bloque "Actividades realizadas" en visitas R-003.
        datosNube['incluir_actividades'] = toBool(
          datosNube['incluir_actividades'],
        );

        // campos_extra: en SQLite viaja como String JSON; en Supabase es jsonb.
        final rawCamposExtra = datosNube['campos_extra'];
        if (rawCamposExtra is String) {
          if (rawCamposExtra.trim().isEmpty) {
            datosNube['campos_extra'] = null;
          } else {
            try {
              datosNube['campos_extra'] = jsonDecode(rawCamposExtra);
            } catch (_) {
              datosNube['campos_extra'] = null;
            }
          }
        }

        final sessionActiva = _supabase.auth.currentSession;
        debugPrint(
          "🕵️ [AUDITORÍA AUTH] Token activo: ${sessionActiva != null}",
        );
        debugPrint(
          "🕵️ [AUDITORÍA AUTH] ID Usuario: ${_supabase.auth.currentUser?.id}",
        );
        debugPrint("🕵️ [AUDITORÍA PAYLOAD] Datos a inyectar: $datosNube");

        if (datosNube['usuario_id'] == null) {
          final activeUserId = _supabase.auth.currentUser?.id;
          if (activeUserId != null) {
            datosNube['usuario_id'] = activeUserId;

            // Opcional: Curar también SQLite para que quede consistente
            await db.update(
              'visitas_tecnicas_pendientes',
              {'usuario_id': activeUserId},
              where: 'id = ?',
              whereArgs: [id],
            );
            debugPrint(
              "🩹 [AUTO-FIX] usuario_id nulo curado con la sesión activa.",
            );
          }
        }
        datosNube['empresa_id'] = UserSession().empresaId;

        // 2.A. Hacemos el Upsert directo a Supabase (Data Relacional)
        await _supabase
            .from('visitas_tecnicas')
            .upsert(datosNube, onConflict: 'id');

        // --- 2.A.2 Sincronizar Checklist Dinámico (JSONB) ---
        final checklistResults = await db.query(
          'visitas_checklists_pendientes',
          where: 'visita_id = ?',
          whereArgs: [id],
        );

        if (checklistResults.isNotEmpty) {
          for (var chk in checklistResults) {
            final String tipo = chk['tipo_checklist'] as String;
            final String respuestasStr = chk['respuestas'] as String;

            // Decodificamos el String de SQLite a un Map para que Supabase lo inserte como JSONB
            final payloadChecklist = {
              'visita_id': id,
              'tipo_checklist': tipo,
              'respuestas': jsonDecode(respuestasStr),
            };

            await _supabase
                .from('visitas_checklists')
                .upsert(
                  payloadChecklist,
                  onConflict: 'visita_id, tipo_checklist',
                );
          }
          debugPrint("✅ Checklist dinámico sincronizado para visita: $id");
        }

        // --- 2.A.3 Sincronizar Extintores (solo si es inspección de extintores) ---
        if (row['tipo_actividad'] == 'VISITA_R004') {
          await _sincronizarExtintoresDe(db, id);
        }

        // --- 2.A.4 Sincronizar Mantenciones PROSESSO ---
        if (row['tipo_actividad'] == 'MANTENCION_PROSESSO') {
          await _sincronizarMantencionesProsessoDe(db, id);
        }

        // 2.B. MAGIA CAMINO B: Subida del PDF en Background
        String? pdfUrlNube = row['pdf_url'] as String?;

        debugPrint(
          "🔍 [PDF-DIAG] visita=$id tipo=${row['tipo_actividad']} "
          "estado_final=${row['estado_final']} "
          "pdf_path_local=${pdfPathLocal ?? 'NULL'} "
          "pdf_url=${pdfUrlNube ?? 'NULL'} "
          "pdf_certificado_path_local=${pdfCertPathLocal ?? 'NULL'} "
          "pdf_certificado_url=${row['pdf_certificado_url'] ?? 'NULL'}",
        );

        if (pdfPathLocal != null && pdfUrlNube == null) {
          final file = File(pdfPathLocal);
          final exists = file.existsSync();
          debugPrint(
            "🔍 [PDF-DIAG] Registro file=$pdfPathLocal exists=$exists",
          );
          if (exists) {
            try {
              debugPrint("📤 Subiendo PDF de visita al Storage...");
              final nombreArchivo = 'Visita_$id.pdf';
              final pathStorage = '$id/$nombreArchivo';

              // Subimos al bucket que creaste
              await _supabase.storage
                  .from('pdfs_visitas')
                  .upload(
                    pathStorage,
                    file,
                    fileOptions: const FileOptions(upsert: true),
                  );

              // Obtenemos la URL pública
              pdfUrlNube = _supabase.storage
                  .from('pdfs_visitas')
                  .getPublicUrl(pathStorage);

              // Actualizamos la fila en la tabla con la URL generada
              await _supabase
                  .from('visitas_tecnicas')
                  .update({'pdf_url': pdfUrlNube})
                  .eq('id', id);

              debugPrint("✅ PDF subido y URL enlazada: $pdfUrlNube");
            } catch (e) {
              debugPrint("⚠️ Error subiendo PDF al Storage: $e");
              // OJO: Si el Storage falla por red, no reventamos la transacción.
              // La data relacional ya subió. El PDF se intentará de nuevo después.
            }
          } else {
            debugPrint("⚠️ El archivo PDF local no existe en: $pdfPathLocal");
          }
        }

        // 2.B.2 Subida del Certificado PROSESSO (si existe)
        String? pdfCertUrlNube = row['pdf_certificado_url'] as String?;
        if (pdfCertPathLocal != null && pdfCertUrlNube == null) {
          final certFile = File(pdfCertPathLocal);
          final certExists = certFile.existsSync();
          debugPrint(
            "🔍 [PDF-DIAG] Certificado file=$pdfCertPathLocal exists=$certExists",
          );
          if (certExists) {
            try {
              final pathStorage = '$id/Certificado_$id.pdf';
              await _supabase.storage
                  .from('pdfs_visitas')
                  .upload(
                    pathStorage,
                    certFile,
                    fileOptions: const FileOptions(upsert: true),
                  );
              pdfCertUrlNube = _supabase.storage
                  .from('pdfs_visitas')
                  .getPublicUrl(pathStorage);
              await _supabase
                  .from('visitas_tecnicas')
                  .update({'pdf_certificado_url': pdfCertUrlNube})
                  .eq('id', id);
              debugPrint("✅ Certificado PROSESSO subido: $pdfCertUrlNube");
            } catch (e) {
              debugPrint("⚠️ Error subiendo Certificado PROSESSO: $e");
            }
          }
        }

        // 2.C. Marcamos como subido localmente SOLO si:
        // - No había PDF local que subir, O
        // - El PDF se subió correctamente (pdfUrlNube != null)
        final pdfPendiente = pdfPathLocal != null && pdfUrlNube == null;
        if (!pdfPendiente) {
          await db.update(
            'visitas_tecnicas_pendientes',
            {'subido': 1, if (pdfUrlNube != null) 'pdf_url': pdfUrlNube},
            where: 'id = ?',
            whereArgs: [id],
          );
        } else {
          debugPrint(
            "⚠️ PDF pendiente de subir para visita $id, no se marca como subido",
          );
        }

        count++;
        debugPrint("✅ Visita Técnica (y artefactos) sincronizada OK: $id");
      } catch (e) {
        // 🚨 AQUÍ EL CATCH ESTÁ BLINDADO. NO MODIFICA ESTADO, SOLO ADVIERTE.
        debugPrint("🔥 Error subiendo visita $id: $e");
      }
    }
    return count;
  }

  /// Sube los extintores de una inspección VISITA_R004 a Supabase
  Future<void> _sincronizarExtintoresDe(
    DatabaseExecutor db,
    String visitaId,
  ) async {
    final extintores = await db.query(
      'extintores_pendientes',
      where: 'visita_id = ? AND subido = 0',
      whereArgs: [visitaId],
    );

    if (extintores.isEmpty) return;

    for (final row in extintores) {
      try {
        final payload = {
          'id': row['id'],
          'visita_id': row['visita_id'],
          'numero': row['numero'],
          'matricula': row['matricula'],
          'tipo_extintor': row['tipo_extintor'],
          'peso_extintor': row['peso_extintor'],
          'fecha_ultima_mantencion': row['fecha_ultima_mantencion'],
          'fecha_proxima_mantencion': row['fecha_proxima_mantencion'],
          'fotos_json': row['fotos_json'] != null
              ? jsonDecode(row['fotos_json'] as String)
              : [],
          'respuestas_json': row['respuestas_json'] != null
              ? jsonDecode(row['respuestas_json'] as String)
              : {},
        };

        await _supabase.from('extintores').upsert(payload, onConflict: 'id');

        await db.update(
          'extintores_pendientes',
          {'subido': 1},
          where: 'id = ?',
          whereArgs: [row['id']],
        );
      } catch (e) {
        debugPrint("⚠️ Error sincronizando extintor ${row['id']}: $e");
      }
    }
    debugPrint("✅ Extintores sincronizados para visita $visitaId");
  }

  /// Sube las mantenciones PROSESSO de una visita a Supabase.
  Future<void> _sincronizarMantencionesProsessoDe(
    DatabaseExecutor db,
    String visitaId,
  ) async {
    final mantenciones = await db.query(
      'mantenciones_prosesso_pendientes',
      where: 'visita_id = ? AND subido = 0',
      whereArgs: [visitaId],
    );

    if (mantenciones.isEmpty) return;

    for (final row in mantenciones) {
      try {
        final payload = Map<String, dynamic>.from(row);
        payload.remove('subido');
        payload.remove('eliminado');

        await _supabase
            .from('mantenciones_prosesso')
            .upsert(payload, onConflict: 'id');

        await db.update(
          'mantenciones_prosesso_pendientes',
          {'subido': 1},
          where: 'id = ?',
          whereArgs: [row['id']],
        );
      } catch (e) {
        debugPrint(
          "⚠️ Error sincronizando mantención PROSESSO ${row['id']}: $e",
        );
      }
    }
    debugPrint("✅ Mantenciones PROSESSO sincronizadas para visita $visitaId");
  }

  Future<void> _sincronizarVerificaciones(
    DatabaseExecutor db,
    String activityId,
  ) async {
    // 1. Buscamos el registro en SQLite
    final results = await db.query(
      'verificaciones_buceo',
      where: 'actividad_id = ?',
      whereArgs: [activityId],
    );

    if (results.isNotEmpty) {
      try {
        // 2. Limpieza de datos (Importante)
        // Creamos una copia editable del mapa
        final data = Map<String, dynamic>.from(results.first);

        // Eliminamos columnas que sean SOLO locales (si tienes alguna como 'id_sqlite')
        // Si no tienes columnas extra locales, esto igual asegura que sea un mapa limpio

        // 3. Upsert a Supabase
        // Usamos upsert para que sirva tanto para guardar borrador (insert)
        // como para actualizar cambios finales (update)
        await _supabase
            .from('verificaciones_buceo')
            .upsert(
              data,
              onConflict: 'actividad_id',
            ); // Asegúrate que la PK sea actividad_id o la que definiste

        debugPrint("✅ Verificaciones de buceo sincronizadas para $activityId");
      } catch (e) {
        debugPrint("⚠️ Error subiendo verificaciones buceo: $e");
      }
    }
  }

  // En SyncService.dart

  Future<void> _sincronizarParticipantes(
    DatabaseExecutor db,
    String activityId,
  ) async {
    // 1. Obtener la lista de relaciones locales
    final relaciones = await db.query(
      'actividad_participantes',
      where: 'actividad_id = ?',
      whereArgs: [activityId],
    );

    // --- LIMPIEZA DE HUÉRFANOS (Sin cambios, tu lógica estaba bien) ---
    try {
      final idsVigentes = relaciones.map((r) => r['personal_id']).toList();
      if (idsVigentes.isNotEmpty) {
        await _supabase
            .from('actividad_participantes')
            .delete()
            .eq('actividad_id', activityId)
            .filter('personal_id', 'not.in', '(${idsVigentes.join(',')})');
      } else {
        await _supabase
            .from('actividad_participantes')
            .delete()
            .eq('actividad_id', activityId);
      }
    } catch (e) {
      debugPrint("⚠️ Error limpiando participantes antiguos: $e");
    }
    // ----------------------------------------------------------------

    if (relaciones.isEmpty) return;

    for (var rel in relaciones) {
      final personalId = rel['personal_id'] as String;

      // --- PASO A: Asegurar que la PERSONA exista en Supabase ---
      final personaData = await db.query(
        'personal_externo',
        where: 'id = ?',
        whereArgs: [personalId],
      );

      if (personaData.isNotEmpty) {
        final raw = personaData.first;

        // 1. CREAMOS EL PAQUETE COMPLETO (Incluyendo contratista_id)
        final datosLimpios = {
          'id': raw['id'],
          'rut': RutUtils.normalize(raw['rut'] as String?),
          'nombre_completo': raw['nombre_completo'],
          'cargo': raw['cargo'],
          'activo': (raw['activo'] == 1),
          'matricula': raw['matricula'],
          // ✅ FIX CRÍTICO: Enviamos el ID del contratista padre
          'contratista_id': raw['contratista_id'],
        };

        try {
          await _supabase.from('personal_externo').upsert(datosLimpios);
          // Si pasa aquí, la persona existe en la nube.
        } catch (e) {
          // 🛑 SI FALLA LA PERSONA, ABORTAMOS EL VÍNCULO
          debugPrint(
            "🔥 Error CRÍTICO subiendo persona (${raw['nombre_completo']}): $e",
          );
          debugPrint("Saltando vínculo para evitar crash FK...");
          continue; // Pasamos al siguiente del bucle, no intentamos vincular
        }
      } else {
        debugPrint(
          "⚠️ ALERTA: ID $personalId en relación pero no en tabla personal local.",
        );
        continue;
      }

      // --- PASO B: Subir la RELACIÓN (Solo llegamos aquí si el PASO A funcionó) ---
      try {
        final datosRelacion = Map<String, dynamic>.from(rel);
        if (rel['condiciones_optimas'] is int) {
          datosRelacion['condiciones_optimas'] =
              (rel['condiciones_optimas'] == 1);
        }
        // En SQLite es texto JSON; en Supabase, jsonb.
        final respuestasPersonal = rel['respuestas_personal'];
        if (respuestasPersonal is String && respuestasPersonal.isNotEmpty) {
          datosRelacion['respuestas_personal'] = jsonDecode(respuestasPersonal);
        } else {
          datosRelacion.remove('respuestas_personal');
        }
        await _supabase.from('actividad_participantes').upsert(datosRelacion);
      } catch (e) {
        debugPrint("❌ Error vinculando participante: $e");
      }
    }
    debugPrint("✅ Cuadrilla sincronizada.");
  }

  // --- MÉTODOS EXISTENTES (Sin cambios mayores) ---

  Future<int> _sincronizarRespuestas() async {
    final db = await _dbHelper.database;
    final pendientes = await db.query(
      'inspeccion_respuestas_pendientes',
      where: 'subido = 0',
    );
    if (pendientes.isEmpty) return 0;

    List<Map<String, dynamic>> batchParaNube = [];
    List<int> idsLocales = [];

    for (var row in pendientes) {
      idsLocales.add(row['id'] as int);
      batchParaNube.add({
        'actividad_id': row['actividad_id'],
        'item_id': row['item_id'],
        'estado': row['estado'],
        'observacion': row['observacion'],
        'criticidad_registrada': row['criticidad_registrada'],
        // 2026-12-17: Cumple con foto que subsana el ticket abierto. Siempre se
        // envía (también null), para que apagar "Subsanar el ticket" en un
        // borrador ya subido lo borre en la nube. Requiere
        // supabase_migration_tickets_subsanar_en_inspeccion_v1.sql.
        'subsana_ticket_id': row['subsana_ticket_id'],
      });
    }

    await _supabase
        .from('inspeccion_respuestas')
        .upsert(
          batchParaNube,
          onConflict:
              'actividad_id, item_id', // Asegúrate de tener este constraint en Supabase
        );

    // 2. ACTUALIZAR LOCALMENTE (NO BORRAR)
    for (var id in idsLocales) {
      await db.update(
        'inspeccion_respuestas_pendientes',
        {'subido': 1}, // ✅ MARCAMOS COMO SUBIDO
        where: 'id = ?',
        whereArgs: [id],
      );
    }
    debugPrint(
      "✅ Respuestas sincronizadas y marcadas localmente (${batchParaNube.length})",
    );
    return batchParaNube.length;
  }

  // ---------------------------------------------------------------------------
  // MÓDULO HIDROSER
  // ---------------------------------------------------------------------------

  /// Sube inspecciones Hidroser (cabecera + respuestas + PDF) y devuelve cuántas
  /// se sincronizaron correctamente.
  Future<int> _sincronizarChecklistsConfigurables() async {
    final db = await _dbHelper.database;
    final pending = await db.query(
      'checklist_inspecciones_pendientes',
      where: 'subido = 0',
    );
    var count = 0;

    for (final row in pending) {
      final id = row['id']?.toString();
      if (id == null || id.isEmpty) continue;
      try {
        if (row['eliminado'] == 1) {
          await _supabase
              .from('checklist_inspecciones')
              .update({'estado_final': 'Eliminada', 'eliminado': true})
              .eq('id', id);
          await db.delete(
            'checklist_respuestas_pendientes',
            where: 'inspeccion_id = ?',
            whereArgs: [id],
          );
          await db.delete(
            'checklist_inspecciones_pendientes',
            where: 'id = ?',
            whereArgs: [id],
          );
          continue;
        }

        final payload = Map<String, dynamic>.from(row)
          ..remove('subido')
          ..remove('eliminado')
          ..remove('codigo_error')
          ..remove('firma_local_path')
          ..remove('pdf_path_local')
          ..remove('correlativo');
        for (final key in ['snapshot', 'campos_extra']) {
          final value = payload[key];
          if (value is String) payload[key] = jsonDecode(value);
        }

        final saved = await _supabase
            .from('checklist_inspecciones')
            .upsert(payload, onConflict: 'id')
            .select('correlativo')
            .single();
        final correlativo = saved['correlativo']?.toString();

        final responses = await db.query(
          'checklist_respuestas_pendientes',
          where: 'inspeccion_id = ?',
          whereArgs: [id],
        );
        for (final response in responses) {
          await _supabase
              .from('checklist_respuestas')
              .upsert(
                Map<String, dynamic>.from(response)..remove('subido'),
                onConflict: 'id',
              );
          await db.update(
            'checklist_respuestas_pendientes',
            {'subido': 1},
            where: 'id = ?',
            whereArgs: [response['id']],
          );
        }

        // Campos dinámicos (catálogo checklist_campo_definiciones): valores
        // tipados, listos para agregarse en un dashboard sin parsear JSON.
        final camposValores = await db.query(
          'checklist_campo_valores_pendientes',
          where: 'inspeccion_id = ?',
          whereArgs: [id],
        );
        for (final valor in camposValores) {
          final payload = {
            'id': valor['id'],
            'inspeccion_id': valor['inspeccion_id'],
            'campo_id': valor['campo_id'],
            'valor_texto': valor['valor_texto'],
            'valor_numero': valor['valor_numero'],
            'valor_fecha': valor['valor_fecha'],
            'valor_booleano': valor['valor_booleano'] == null
                ? null
                : valor['valor_booleano'] == 1,
          };
          await _supabase
              .from('checklist_campo_valores')
              .upsert(payload, onConflict: 'id');
          await db.update(
            'checklist_campo_valores_pendientes',
            {'subido': 1},
            where: 'id = ?',
            whereArgs: [valor['id']],
          );
        }

        final evidences = await db.query(
          'checklist_evidencias_pendientes',
          where: 'inspeccion_id = ? AND subido = 0',
          whereArgs: [id],
        );
        final responseIds = {
          for (final response in responses)
            response['item_key'].toString(): response['id'].toString(),
        };
        for (final evidence in evidences) {
          final localPath = evidence['local_path']?.toString();
          if (localPath == null || !await File(localPath).exists()) {
            throw StateError('CHECKLIST_EVIDENCIA_ARCHIVO_REQUERIDO');
          }
          final storagePath = 'checklists/$id/${evidence['id']}.jpg';
          final evidencePayload = buildChecklistEvidencePayload(
            evidence: evidence,
            responseIdsByItemKey: responseIds,
            storagePath: storagePath,
          );
          await _supabase.storage
              .from('evidencias')
              .upload(
                storagePath,
                File(localPath),
                fileOptions: const FileOptions(upsert: true),
              );
          await _supabase
              .from('checklist_evidencias')
              .upsert(evidencePayload, onConflict: 'id');
          await db.update(
            'checklist_evidencias_pendientes',
            {'subido': 1, 'storage_path': storagePath},
            where: 'id = ?',
            whereArgs: [evidence['id']],
          );
        }

        // Firma: se sube como PNG a Storage y se referencia por URL. No se
        // pierde aunque el sync se ejecute varias veces (upsert de archivo).
        final firmaLocalPath = row['firma_local_path'] as String?;
        String? firmaStoragePath;
        if (firmaLocalPath != null && firmaLocalPath.isNotEmpty) {
          final firmaFile = File(firmaLocalPath);
          if (firmaFile.existsSync()) {
            try {
              final pathStorage = '$id/firma_$id.png';
              await _supabase.storage
                  .from('pdfs_visitas')
                  .upload(
                    pathStorage,
                    firmaFile,
                    fileOptions: const FileOptions(upsert: true),
                  );
              firmaStoragePath = _supabase.storage
                  .from('pdfs_visitas')
                  .getPublicUrl(pathStorage);
            } catch (e) {
              debugPrint('⚠️ Error subiendo firma de checklist $id: $e');
            }
          }
        }

        // PDF final (generado al finalizar). Se sube una sola vez.
        final pdfPathLocal = row['pdf_path_local'] as String?;
        String? pdfUrlNube = row['pdf_url'] as String?;
        if (pdfPathLocal != null &&
            pdfPathLocal.isNotEmpty &&
            (pdfUrlNube == null || pdfUrlNube.isEmpty)) {
          final pdfFile = File(pdfPathLocal);
          if (pdfFile.existsSync()) {
            try {
              final pathStorage = '$id/Checklist_$id.pdf';
              await _supabase.storage
                  .from('pdfs_visitas')
                  .upload(
                    pathStorage,
                    pdfFile,
                    fileOptions: const FileOptions(upsert: true),
                  );
              pdfUrlNube = _supabase.storage
                  .from('pdfs_visitas')
                  .getPublicUrl(pathStorage);
            } catch (e) {
              debugPrint('⚠️ Error subiendo PDF de checklist $id: $e');
            }
          }
        }

        if (firmaStoragePath != null || pdfUrlNube != null) {
          await _supabase
              .from('checklist_inspecciones')
              .update({
                if (firmaStoragePath != null)
                  'firma_storage_path': firmaStoragePath,
                if (pdfUrlNube != null) 'pdf_url': pdfUrlNube,
              })
              .eq('id', id);
        }

        final pdfPendiente =
            pdfPathLocal != null &&
            pdfPathLocal.isNotEmpty &&
            (pdfUrlNube == null || pdfUrlNube.isEmpty);
        await db.update(
          'checklist_inspecciones_pendientes',
          {
            if (!pdfPendiente) 'subido': 1,
            if (correlativo != null) 'correlativo': correlativo,
            if (pdfUrlNube != null) 'pdf_url': pdfUrlNube,
          },
          where: 'id = ?',
          whereArgs: [id],
        );
        count++;
      } catch (e) {
        await db.update(
          'checklist_inspecciones_pendientes',
          {'codigo_error': 'CHECKLIST_SYNC_ERROR'},
          where: 'id = ?',
          whereArgs: [id],
        );
        debugPrint('Error CHECKLIST_SYNC_ERROR para $id: $e');
      }
    }
    return count;
  }

  Future<int> _sincronizarHidroser() async {
    final db = await _dbHelper.database;
    final pendientes = await db.query(
      'hidroser_inspecciones_pendientes',
      where: 'subido = 0',
    );
    if (pendientes.isEmpty) return 0;

    int count = 0;
    for (final row in pendientes) {
      final id = row['id'] as String;
      final estaEliminado = (row['eliminado'] as int?) == 1;

      // FLUJO BORRADO ZOMBIE
      if (estaEliminado) {
        try {
          debugPrint("🗑️ Eliminando Hidroser zombie en nube: $id");
          await _supabase
              .from('hidroser_inspecciones')
              .update({'estado_final': 'Eliminada'})
              .eq('id', id);

          await db.delete(
            'hidroser_inspecciones_pendientes',
            where: 'id = ?',
            whereArgs: [id],
          );
          await db.delete(
            'hidroser_respuestas_pendientes',
            where: 'inspeccion_id = ?',
            whereArgs: [id],
          );
        } catch (e) {
          debugPrint("❌ Error eliminando Hidroser zombie (offline?): $e");
        }
        continue;
      }

      try {
        debugPrint("🚀 Sync Hidroser inspección: $id");

        final datosNube = Map<String, dynamic>.from(row);

        // Sanitizar: campos local-only y BLOB no van a Supabase
        datosNube.remove('subido');
        datosNube.remove('eliminado');
        datosNube.remove('firma_supervisor_image');
        datosNube.remove('firma_operador_image');
        final String? pdfPathLocal = datosNube.remove('pdf_path_local');
        // El correlativo lo asigna el trigger en Supabase, no lo pisamos.
        datosNube.remove('correlativo');

        // campos_extra: en SQLite viaja como String JSON; en Supabase es jsonb.
        final rawCamposExtra = datosNube['campos_extra'];
        if (rawCamposExtra is String) {
          if (rawCamposExtra.trim().isEmpty) {
            datosNube['campos_extra'] = <String, dynamic>{};
          } else {
            try {
              datosNube['campos_extra'] = jsonDecode(rawCamposExtra);
            } catch (_) {
              datosNube['campos_extra'] = <String, dynamic>{};
            }
          }
        }

        // Asegurar usuario_id (igual que el patrón de visitas).
        if (datosNube['usuario_id'] == null) {
          final activeUserId = _supabase.auth.currentUser?.id;
          if (activeUserId != null) {
            datosNube['usuario_id'] = activeUserId;
            await db.update(
              'hidroser_inspecciones_pendientes',
              {'usuario_id': activeUserId},
              where: 'id = ?',
              whereArgs: [id],
            );
          }
        }

        // Upsert cabecera (devolvemos correlativo si lo asigna el trigger).
        final upserted = await _supabase
            .from('hidroser_inspecciones')
            .upsert(datosNube, onConflict: 'id')
            .select('correlativo')
            .maybeSingle();

        final correlativoAsignado = upserted?['correlativo']?.toString();
        if (correlativoAsignado != null && correlativoAsignado.isNotEmpty) {
          await db.update(
            'hidroser_inspecciones_pendientes',
            {'correlativo': correlativoAsignado},
            where: 'id = ?',
            whereArgs: [id],
          );
        }

        // Subir respuestas
        final respuestas = await db.query(
          'hidroser_respuestas_pendientes',
          where: 'inspeccion_id = ?',
          whereArgs: [id],
        );
        for (final r in respuestas) {
          final payload = <String, dynamic>{
            'id': r['id'],
            'inspeccion_id': r['inspeccion_id'],
            'item_id': r['item_id'],
            'estado': r['estado'],
            'observacion': r['observacion'],
            'criticidad': r['criticidad'],
            'foto_path': r['foto_path'],
          };
          try {
            await _supabase
                .from('hidroser_respuestas')
                .upsert(payload, onConflict: 'id');
            await db.update(
              'hidroser_respuestas_pendientes',
              {'subido': 1},
              where: 'id = ?',
              whereArgs: [r['id']],
            );
          } catch (e) {
            debugPrint("⚠️ Error subiendo respuesta Hidroser ${r['id']}: $e");
          }
        }

        // Subir PDF (si hay path local y no hay url remota aún)
        String? pdfUrlNube = row['pdf_url'] as String?;
        if (pdfPathLocal != null &&
            (pdfUrlNube == null || pdfUrlNube.isEmpty)) {
          final file = File(pdfPathLocal);
          if (file.existsSync()) {
            try {
              final pathStorage = '$id/Hidroser_$id.pdf';
              await _supabase.storage
                  .from('pdfs_visitas')
                  .upload(
                    pathStorage,
                    file,
                    fileOptions: const FileOptions(upsert: true),
                  );
              pdfUrlNube = _supabase.storage
                  .from('pdfs_visitas')
                  .getPublicUrl(pathStorage);
              await _supabase
                  .from('hidroser_inspecciones')
                  .update({'pdf_url': pdfUrlNube})
                  .eq('id', id);
              debugPrint("✅ PDF Hidroser subido: $pdfUrlNube");
            } catch (e) {
              debugPrint("⚠️ Error subiendo PDF Hidroser: $e");
            }
          }
        }

        // Marcar como subido sólo si no hay PDF pendiente
        final pdfPendiente =
            pdfPathLocal != null && (pdfUrlNube == null || pdfUrlNube.isEmpty);
        if (!pdfPendiente) {
          await db.update(
            'hidroser_inspecciones_pendientes',
            {'subido': 1, if (pdfUrlNube != null) 'pdf_url': pdfUrlNube},
            where: 'id = ?',
            whereArgs: [id],
          );
        }

        count++;
        debugPrint("✅ Hidroser inspección sincronizada OK: $id");
      } catch (e) {
        debugPrint("🔥 Error subiendo Hidroser $id: $e");
      }
    }
    return count;
  }

  /// Sincroniza las inspecciones del módulo Equipamiento de Buceo (tablas
  /// `buceo_equipamiento_inspecciones` y `buceo_equipamiento_respuestas`).
  /// Mismo patrón que `_sincronizarHidroser`.
  Future<int> _sincronizarBuceoEquipamiento() async {
    final db = await _dbHelper.database;
    final pendientes = await db.query(
      'buceo_equipamiento_inspecciones_pendientes',
      where: 'subido = 0',
    );
    if (pendientes.isEmpty) return 0;

    int count = 0;
    for (final row in pendientes) {
      final id = row['id'] as String;
      final estaEliminado = (row['eliminado'] as int?) == 1;
      final estadoFinal = (row['estado_final'] ?? '').toString();

      // FLUJO BORRADO ZOMBIE
      if (estaEliminado) {
        try {
          debugPrint("🗑️ Eliminando Buceo zombie en nube: $id");
          await _supabase
              .from('buceo_equipamiento_inspecciones')
              .update({'estado_final': 'Eliminada'})
              .eq('id', id);

          await db.delete(
            'buceo_equipamiento_inspecciones_pendientes',
            where: 'id = ?',
            whereArgs: [id],
          );
          await db.delete(
            'buceo_equipamiento_respuestas_pendientes',
            where: 'inspeccion_id = ?',
            whereArgs: [id],
          );
        } catch (e) {
          debugPrint("❌ Error eliminando Buceo zombie (offline?): $e");
        }
        continue;
      }

      // En SAL/SAM solo se sincronizan inspecciones finalizadas.
      if (estadoFinal != 'En Seguimiento') {
        debugPrint("⏭️ Buceo $id omitido en sync (estado_final=$estadoFinal).");
        continue;
      }

      try {
        debugPrint("🚀 Sync Buceo inspección: $id");

        final datosNube = Map<String, dynamic>.from(row);

        // Sanitizar: campos local-only y BLOB no van a Supabase
        datosNube.remove('subido');
        datosNube.remove('eliminado');
        datosNube.remove('firma_supervisor_image');
        datosNube.remove('firma_operador_image');
        final String? pdfPathLocal = datosNube.remove('pdf_path_local');
        // El correlativo lo asigna el trigger en Supabase, no lo pisamos.
        datosNube.remove('correlativo');

        // campos_extra: en SQLite viaja como String JSON; en Supabase es jsonb.
        final rawCamposExtra = datosNube['campos_extra'];
        if (rawCamposExtra is String) {
          if (rawCamposExtra.trim().isEmpty) {
            datosNube['campos_extra'] = <String, dynamic>{};
          } else {
            try {
              datosNube['campos_extra'] = jsonDecode(rawCamposExtra);
            } catch (_) {
              datosNube['campos_extra'] = <String, dynamic>{};
            }
          }
        }

        // Asegurar usuario_id (igual que el patrón de visitas).
        if (datosNube['usuario_id'] == null) {
          final activeUserId = _supabase.auth.currentUser?.id;
          if (activeUserId != null) {
            datosNube['usuario_id'] = activeUserId;
            await db.update(
              'buceo_equipamiento_inspecciones_pendientes',
              {'usuario_id': activeUserId},
              where: 'id = ?',
              whereArgs: [id],
            );
          }
        }

        // Upsert cabecera (devolvemos correlativo si lo asigna el trigger).
        final upserted = await _supabase
            .from('buceo_equipamiento_inspecciones')
            .upsert(datosNube, onConflict: 'id')
            .select('correlativo')
            .maybeSingle();

        final correlativoAsignado = upserted?['correlativo']?.toString();
        if (correlativoAsignado != null && correlativoAsignado.isNotEmpty) {
          await db.update(
            'buceo_equipamiento_inspecciones_pendientes',
            {'correlativo': correlativoAsignado},
            where: 'id = ?',
            whereArgs: [id],
          );
        }

        // Subir respuestas
        final respuestas = await db.query(
          'buceo_equipamiento_respuestas_pendientes',
          where: 'inspeccion_id = ?',
          whereArgs: [id],
        );
        for (final r in respuestas) {
          final payload = <String, dynamic>{
            'id': r['id'],
            'inspeccion_id': r['inspeccion_id'],
            'item_id': r['item_id'],
            'estado': r['estado'],
            'observacion': r['observacion'],
            'criticidad': r['criticidad'],
            'foto_path': r['foto_path'],
          };
          try {
            await _supabase
                .from('buceo_equipamiento_respuestas')
                .upsert(payload, onConflict: 'id');
            await db.update(
              'buceo_equipamiento_respuestas_pendientes',
              {'subido': 1},
              where: 'id = ?',
              whereArgs: [r['id']],
            );
          } catch (e) {
            debugPrint("⚠️ Error subiendo respuesta Buceo ${r['id']}: $e");
          }
        }

        // Subir PDF (si hay path local y no hay url remota aún)
        String? pdfUrlNube = row['pdf_url'] as String?;
        if (estadoFinal == 'En Seguimiento' &&
            pdfPathLocal != null &&
            (pdfUrlNube == null || pdfUrlNube.isEmpty)) {
          final file = File(pdfPathLocal);
          if (file.existsSync()) {
            try {
              final pathStorage = '$id/BuceoEquipamiento_$id.pdf';
              await _supabase.storage
                  .from('pdfs_visitas')
                  .upload(
                    pathStorage,
                    file,
                    fileOptions: const FileOptions(upsert: true),
                  );
              pdfUrlNube = _supabase.storage
                  .from('pdfs_visitas')
                  .getPublicUrl(pathStorage);
              await _supabase
                  .from('buceo_equipamiento_inspecciones')
                  .update({'pdf_url': pdfUrlNube})
                  .eq('id', id);
              debugPrint("✅ PDF Buceo subido: $pdfUrlNube");
            } catch (e) {
              debugPrint("⚠️ Error subiendo PDF Buceo: $e");
            }
          }
        }

        // Marcar como subido sólo si no hay PDF pendiente
        final pdfPendiente =
            pdfPathLocal != null && (pdfUrlNube == null || pdfUrlNube.isEmpty);
        if (!pdfPendiente) {
          await db.update(
            'buceo_equipamiento_inspecciones_pendientes',
            {'subido': 1, if (pdfUrlNube != null) 'pdf_url': pdfUrlNube},
            where: 'id = ?',
            whereArgs: [id],
          );
        }

        count++;
        debugPrint("✅ Buceo inspección sincronizada OK: $id");
      } catch (e) {
        debugPrint("🔥 Error subiendo Buceo $id: $e");
      }
    }
    return count;
  }

  /// Sincroniza los informes AST independientes (tablas `ast_informes` y
  /// `ast_hallazgos`). Mismo patrón que `_sincronizarHidroser`.
  Future<int> _sincronizarAst() async {
    final db = await _dbHelper.database;
    final pendientes = await db.query(
      'ast_informes_pendientes',
      where: 'subido = 0',
    );
    if (pendientes.isEmpty) return 0;

    int count = 0;
    for (final row in pendientes) {
      final id = row['id'] as String;
      final estaEliminado = (row['eliminado'] as int?) == 1;

      // FLUJO BORRADO ZOMBIE
      if (estaEliminado) {
        try {
          debugPrint("🗑️ Eliminando AST zombie en nube: $id");
          await _supabase
              .from('ast_informes')
              .update({'estado_final': 'Eliminada'})
              .eq('id', id);

          await db.delete(
            'ast_informes_pendientes',
            where: 'id = ?',
            whereArgs: [id],
          );
          await db.delete(
            'ast_hallazgos_pendientes',
            where: 'informe_id = ?',
            whereArgs: [id],
          );
        } catch (e) {
          debugPrint("❌ Error eliminando AST zombie (offline?): $e");
        }
        continue;
      }

      try {
        debugPrint("🚀 Sync AST informe: $id");

        final datosNube = Map<String, dynamic>.from(row);

        // Sanitizar: campos local-only no van a Supabase.
        datosNube.remove('subido');
        datosNube.remove('eliminado');
        final fotosGeneralesJson = datosNube.remove('fotos_generales');
        final String? pdfPathLocal = datosNube.remove('pdf_path_local');
        // El correlativo lo asigna el trigger en Supabase, no lo pisamos.
        datosNube.remove('correlativo');

        // Asegurar usuario_id (igual que el patrón de visitas).
        if (datosNube['usuario_id'] == null) {
          final activeUserId = _supabase.auth.currentUser?.id;
          if (activeUserId != null) {
            datosNube['usuario_id'] = activeUserId;
            await db.update(
              'ast_informes_pendientes',
              {'usuario_id': activeUserId},
              where: 'id = ?',
              whereArgs: [id],
            );
          }
        }

        // Upsert cabecera (devolvemos correlativo si lo asigna el trigger).
        final upserted = await _supabase
            .from('ast_informes')
            .upsert(datosNube, onConflict: 'id')
            .select('correlativo')
            .maybeSingle();

        final correlativoAsignado = upserted?['correlativo']?.toString();
        if (correlativoAsignado != null && correlativoAsignado.isNotEmpty) {
          await db.update(
            'ast_informes_pendientes',
            {'correlativo': correlativoAsignado},
            where: 'id = ?',
            whereArgs: [id],
          );
        }

        // Subir hallazgos
        final hallazgos = await db.query(
          'ast_hallazgos_pendientes',
          where: 'informe_id = ?',
          whereArgs: [id],
        );
        var hallazgosCompletos = true;
        for (final h in hallazgos) {
          final payload = <String, dynamic>{
            'id': h['id'],
            'informe_id': h['informe_id'],
            'numero': h['numero'],
            'titulo': h['titulo'],
            'detalle': h['detalle'],
            'foto_path': h['foto_path'],
            // Vínculo con el hallazgo que repite (tickets AST). Solo si hay:
            // no pisa el vínculo AUTOMATICO que deja el sync en Supabase.
            'repite_hallazgo_id': ?h['repite_hallazgo_id'],
            'vinculo_tipo': ?h['vinculo_tipo'],
          };
          try {
            await _supabase
                .from('ast_hallazgos')
                .upsert(payload, onConflict: 'id');
            await db.update(
              'ast_hallazgos_pendientes',
              {'subido': 1},
              where: 'id = ?',
              whereArgs: [h['id']],
            );
          } catch (e) {
            hallazgosCompletos = false;
            debugPrint("⚠️ Error subiendo hallazgo AST ${h['id']}: $e");
          }
        }

        var evidenciasCompletas = true;
        final planEvidencias = buildAstEvidenceSyncPlan(
          informeId: id,
          fotosGeneralesJson: fotosGeneralesJson,
          hallazgos: hallazgos,
        );
        for (final evidencia in planEvidencias) {
          final file = File(evidencia.localPath);
          if (!file.existsSync()) {
            evidenciasCompletas = false;
            debugPrint(
              '❌ [AST-EVID-001] Archivo local no encontrado: '
              '${evidencia.localPath}',
            );
            continue;
          }
          try {
            await _supabase.storage
                .from('evidencias')
                .upload(
                  evidencia.storagePath,
                  file,
                  fileOptions: const FileOptions(upsert: true),
                );
            final fotoUrl = _supabase.storage
                .from('evidencias')
                .getPublicUrl(evidencia.storagePath);
            await _supabase.from('ast_evidencias').upsert({
              'storage_path': evidencia.storagePath,
              'informe_id': id,
              'hallazgo_id': evidencia.hallazgoId,
              'tipo': evidencia.tipo,
              'posicion': evidencia.posicion,
              'foto_url': fotoUrl,
              'updated_at': DateTime.now().toIso8601String(),
            }, onConflict: 'storage_path');
            if (evidencia.hallazgoId != null) {
              await _supabase
                  .from('ast_hallazgos')
                  .update({'foto_path': fotoUrl})
                  .eq('id', evidencia.hallazgoId!);
            }
          } catch (e) {
            evidenciasCompletas = false;
            debugPrint(
              '❌ [AST-EVID-002] Error subiendo ${evidencia.storagePath}: $e',
            );
          }
        }

        // Subir PDF (si hay path local y no hay url remota aún)
        String? pdfUrlNube = row['pdf_url'] as String?;
        if (pdfPathLocal != null &&
            (pdfUrlNube == null || pdfUrlNube.isEmpty)) {
          final file = File(pdfPathLocal);
          if (file.existsSync()) {
            try {
              final pathStorage = '$id/AST_$id.pdf';
              await _supabase.storage
                  .from('pdfs_visitas')
                  .upload(
                    pathStorage,
                    file,
                    fileOptions: const FileOptions(upsert: true),
                  );
              pdfUrlNube = _supabase.storage
                  .from('pdfs_visitas')
                  .getPublicUrl(pathStorage);
              await _supabase
                  .from('ast_informes')
                  .update({'pdf_url': pdfUrlNube})
                  .eq('id', id);
              debugPrint("✅ PDF AST subido: $pdfUrlNube");
            } catch (e) {
              debugPrint("⚠️ Error subiendo PDF AST: $e");
            }
          }
        }

        // Marcar como subido sólo si no hay PDF pendiente
        final pdfPendiente =
            pdfPathLocal != null && (pdfUrlNube == null || pdfUrlNube.isEmpty);
        final syncCompleta =
            hallazgosCompletos && evidenciasCompletas && !pdfPendiente;
        if (syncCompleta) {
          await db.update(
            'ast_informes_pendientes',
            {'subido': 1, if (pdfUrlNube != null) 'pdf_url': pdfUrlNube},
            where: 'id = ?',
            whereArgs: [id],
          );
          count++;
          debugPrint("✅ AST informe sincronizado OK: $id");
        } else {
          debugPrint(
            '⚠️ [AST-EVID-003] AST pendiente de reintento: $id '
            '(hallazgos=$hallazgosCompletos, '
            'evidencias=$evidenciasCompletas, pdf=${!pdfPendiente})',
          );
        }
      } catch (e) {
        debugPrint("🔥 Error subiendo AST $id: $e");
      }
    }
    return count;
  }

  /// Sincroniza los 2 submódulos Merieux (Visitas + Extintores), que
  /// comparten cabecera `merieux_visitas`. Mismo patrón que
  /// `_sincronizarHidroser`/`_sincronizarAst`.
  Future<int> _sincronizarMerieux() async {
    final db = await _dbHelper.database;
    final pendientes = await db.query(
      'merieux_visitas_pendientes',
      where: 'subido = 0',
    );
    if (pendientes.isEmpty) return 0;

    int count = 0;
    for (final row in pendientes) {
      final id = row['id'] as String;
      final estaEliminado = (row['eliminado'] as int?) == 1;
      final tipoActividad =
          row['tipo_actividad'] as String? ?? 'MERIEUX_VISITAS';

      if (estaEliminado) {
        try {
          debugPrint("🗑️ Eliminando Merieux zombie en nube: $id");
          await _supabase
              .from('merieux_visitas')
              .update({'estado_final': 'Eliminada', 'eliminado': true})
              .eq('id', id);
          await db.delete(
            'merieux_visitas_pendientes',
            where: 'id = ?',
            whereArgs: [id],
          );
          await db.delete(
            'merieux_visita_respuestas_pendientes',
            where: 'visita_id = ?',
            whereArgs: [id],
          );
          await db.delete(
            'merieux_extintores_pendientes',
            where: 'visita_id = ?',
            whereArgs: [id],
          );
        } catch (e) {
          debugPrint("❌ Error eliminando Merieux zombie (offline?): $e");
        }
        continue;
      }

      try {
        debugPrint("🚀 Sync Merieux ($tipoActividad): $id");

        final datosNube = Map<String, dynamic>.from(row);
        datosNube.remove('subido');
        datosNube.remove('eliminado');
        datosNube.remove('signature_image');
        final String? pdfPathLocal = datosNube.remove('pdf_path_local');
        // El correlativo lo asigna el trigger en Supabase.
        datosNube.remove('correlativo');

        final rawCamposExtra = datosNube['campos_extra'];
        if (rawCamposExtra is String) {
          try {
            datosNube['campos_extra'] = rawCamposExtra.trim().isEmpty
                ? <String, dynamic>{}
                : jsonDecode(rawCamposExtra);
          } catch (_) {
            datosNube['campos_extra'] = <String, dynamic>{};
          }
        }
        datosNube['eliminado'] = false;

        if (datosNube['usuario_id'] == null) {
          final activeUserId = _supabase.auth.currentUser?.id;
          if (activeUserId != null) {
            datosNube['usuario_id'] = activeUserId;
            await db.update(
              'merieux_visitas_pendientes',
              {'usuario_id': activeUserId},
              where: 'id = ?',
              whereArgs: [id],
            );
          }
        }

        final upserted = await _supabase
            .from('merieux_visitas')
            .upsert(datosNube, onConflict: 'id')
            .select('correlativo')
            .maybeSingle();

        final correlativoAsignado = upserted?['correlativo']?.toString();
        if (correlativoAsignado != null && correlativoAsignado.isNotEmpty) {
          await db.update(
            'merieux_visitas_pendientes',
            {'correlativo': correlativoAsignado},
            where: 'id = ?',
            whereArgs: [id],
          );
        }

        if (tipoActividad == 'MERIEUX_EXTINTORES') {
          final extintores = await db.query(
            'merieux_extintores_pendientes',
            where: 'visita_id = ?',
            whereArgs: [id],
          );
          for (final ext in extintores) {
            final payload = Map<String, dynamic>.from(ext);
            payload.remove('subido');
            final rawRespuestas = payload['respuestas_json'];
            if (rawRespuestas is String) {
              try {
                payload['respuestas_json'] = rawRespuestas.trim().isEmpty
                    ? <String, dynamic>{}
                    : jsonDecode(rawRespuestas);
              } catch (_) {
                payload['respuestas_json'] = <String, dynamic>{};
              }
            }
            final rawFotos = payload['fotos_json'];
            if (rawFotos is String) {
              try {
                payload['fotos_json'] = rawFotos.trim().isEmpty
                    ? <String>[]
                    : jsonDecode(rawFotos);
              } catch (_) {
                payload['fotos_json'] = <String>[];
              }
            }
            payload['visita_id'] = id;
            try {
              await _supabase
                  .from('merieux_extintores')
                  .upsert(payload, onConflict: 'id');
            } catch (e) {
              debugPrint("⚠️ Error subiendo extintor Merieux ${ext['id']}: $e");
            }
          }
        } else {
          final respuestas = await db.query(
            'merieux_visita_respuestas_pendientes',
            where: 'visita_id = ?',
            whereArgs: [id],
          );
          for (final r in respuestas) {
            final payload = <String, dynamic>{
              'id': r['id'],
              'visita_id': r['visita_id'],
              'item_id': r['item_id'],
              'estado': r['estado'],
              'observacion': r['observacion'],
              'criticidad': r['criticidad'],
              'foto_path': r['foto_path'],
            };
            try {
              await _supabase
                  .from('merieux_visita_respuestas')
                  .upsert(payload, onConflict: 'id');
              await db.update(
                'merieux_visita_respuestas_pendientes',
                {'subido': 1},
                where: 'id = ?',
                whereArgs: [r['id']],
              );
            } catch (e) {
              debugPrint("⚠️ Error subiendo respuesta Merieux ${r['id']}: $e");
            }
          }
        }

        String? pdfUrlNube = row['pdf_url'] as String?;
        if (pdfPathLocal != null &&
            (pdfUrlNube == null || pdfUrlNube.isEmpty)) {
          final file = File(pdfPathLocal);
          if (file.existsSync()) {
            try {
              final pathStorage = '$id/Merieux_$id.pdf';
              await _supabase.storage
                  .from('pdfs_visitas')
                  .upload(
                    pathStorage,
                    file,
                    fileOptions: const FileOptions(upsert: true),
                  );
              pdfUrlNube = _supabase.storage
                  .from('pdfs_visitas')
                  .getPublicUrl(pathStorage);
              await _supabase
                  .from('merieux_visitas')
                  .update({'pdf_url': pdfUrlNube})
                  .eq('id', id);
              debugPrint("✅ PDF Merieux subido: $pdfUrlNube");
            } catch (e) {
              debugPrint("⚠️ Error subiendo PDF Merieux: $e");
            }
          }
        }

        final pdfPendiente =
            pdfPathLocal != null && (pdfUrlNube == null || pdfUrlNube.isEmpty);
        if (!pdfPendiente) {
          await db.update(
            'merieux_visitas_pendientes',
            {'subido': 1, if (pdfUrlNube != null) 'pdf_url': pdfUrlNube},
            where: 'id = ?',
            whereArgs: [id],
          );
        }

        count++;
        debugPrint("✅ Merieux sincronizado OK: $id");
      } catch (e) {
        debugPrint("🔥 Error subiendo Merieux $id: $e");
      }
    }
    return count;
  }

  Future<Set<String>> _sincronizarFotos() async {
    final db = await _dbHelper.database;
    final fotosPendientes = await db.query(
      'fotos_pendientes',
      where: 'subido = 0',
    );
    if (fotosPendientes.isEmpty) return {};

    final actividadesConFotosSincronizadas = <String>{};

    for (var row in fotosPendientes) {
      final localId = row['id'] as int;
      final localPath = row['local_path'] as String;
      final actividadId = row['actividad_id'] as String;
      final itemId =
          row['item_id'] as String?; // Puede ser null si es foto general
      final descripcion = row['descripcion'] as String?;
      final parent = await db.query(
        'actividades_pendientes',
        columns: ['tipo_actividad', 'subido', 'eliminado'],
        where: 'id = ?',
        whereArgs: [actividadId],
        limit: 1,
      );
      final isFormative =
          parent.isNotEmpty &&
          parent.first['tipo_actividad'] == 'ACTIVIDAD_FORMATIVA';
      if (isFormative &&
          (parent.first['subido'] != 1 || parent.first['eliminado'] == 1)) {
        continue;
      }

      final file = File(localPath);
      if (!file.existsSync()) {
        // Keep formative evidence pending rather than publish an incomplete PDF.
        if (isFormative) continue;
        // Limpieza de basura: Si el archivo no existe, borramos el registro
        await db.delete(
          'fotos_pendientes',
          where: 'id = ?',
          whereArgs: [localId],
        );
        continue;
      }

      try {
        // 1. BUSQUEDA DE ID PADRE (CRÍTICO)
        // ✅ CORRECCIÓN: El ID de la tabla inspeccion_respuestas en Supabase es un UUID (String), no un int.
        String? respuestaIdNube;
        var esObservacionLibre = false;

        if (itemId != null &&
            itemId != FotoEvidenciaItemId.visitaGeneral &&
            !FotoEvidenciaItemId.esVerificacion(itemId) &&
            !FotoEvidenciaItemId.esObligatoria(itemId)) {
          final respuestaData = await _supabase
              .from('inspeccion_respuestas')
              .select('id')
              .eq('actividad_id', actividadId)
              .eq('item_id', itemId)
              .maybeSingle();

          if (respuestaData != null) {
            // Asignamos el String directamente
            respuestaIdNube = respuestaData['id'] as String;
          } else {
            // ¿El item_id corresponde a una pregunta real del formulario?
            // Si sí, la respuesta aún no sincronizó: reintentar más tarde.
            // Si no, es una "foto con observación" libre (UUID local
            // generado por agregarFotosConObservacion, no una pregunta) y
            // debe subirse igual, sin vínculo a inspeccion_respuestas, para
            // no perderla silenciosamente.
            final esPreguntaReal = await _supabase
                .from('formulario_items')
                .select('id')
                .eq('id', itemId)
                .maybeSingle();

            if (esPreguntaReal != null) {
              debugPrint(
                "⚠️ Foto huérfana para item $itemId. Saltando hasta sync de respuestas.",
              );
              continue;
            }
            // Foto con observación libre: se sube sin inspeccion_respuesta_id.
            esObservacionLibre = true;
          }
        }

        // 2. SUBIDA AL STORAGE
        final nombreArchivoReal = file.uri.pathSegments.last;
        final pathStorage = '$actividadId/$nombreArchivoReal';

        await _supabase.storage
            .from('evidencias')
            .upload(
              pathStorage,
              file,
              fileOptions: const FileOptions(upsert: true),
            );

        final publicUrl = _supabase.storage
            .from('evidencias')
            .getPublicUrl(pathStorage);

        // 3. INSERT EN BASE DE DATOS (CON VÍNCULO)
        // Usamos upsert para evitar duplicados si se corta internet a mitad de camino
        final datosFoto = {
          'actividad_id': actividadId,
          'foto_url': publicUrl,
          'descripcion': descripcion ?? '',
        };

        // ✅ CORRECCIÓN: Si tenemos el ID de la respuesta, lo inyectamos al Map
        if (respuestaIdNube != null) {
          datosFoto['inspeccion_respuesta_id'] = respuestaIdNube;
        }

        // Continuidad de tickets de fotos con observación (2026-11-29): id
        // local de la foto y vínculo con la observación pendiente que repite.
        // Se mandan siempre (también null) para que quitar un vínculo en un
        // borrador ya subido se refleje en la nube.
        final vinculoFoto = <String, dynamic>{
          if (esObservacionLibre) ...{
            'foto_local_id': itemId,
            'repite_ticket_id': row['repite_ticket_id'],
            'repite_foto_id': row['repite_foto_id'],
            'vinculo_tipo': row['vinculo_tipo'],
          },
        };
        if (_vinculoFotosEnNube && vinculoFoto.isNotEmpty) {
          try {
            await _supabase.from('registro_fotografico').upsert({
              ...datosFoto,
              ...vinculoFoto,
            }, onConflict: 'foto_url');
          } on PostgrestException catch (e) {
            // La migración de fotos con observación aún no corre: se sube
            // igual sin el vínculo y no se vuelve a intentar en esta sesión.
            if (e.code != 'PGRST204' && e.code != '42703') rethrow;
            _vinculoFotosEnNube = false;
            await _supabase
                .from('registro_fotografico')
                .upsert(datosFoto, onConflict: 'foto_url');
          }
        } else {
          await _supabase
              .from('registro_fotografico')
              .upsert(datosFoto, onConflict: 'foto_url');
        }

        // Criticidad de la foto con observación (descuenta del % de
        // cumplimiento). Aparte, para no perder el vínculo si falta la columna.
        if (esObservacionLibre && _criticidadFotosEnNube) {
          try {
            await _supabase
                .from('registro_fotografico')
                .update({'criticidad': row['criticidad']})
                .eq('foto_url', publicUrl);
          } on PostgrestException catch (e) {
            // Sin la columna: no se reintenta en esta sesión. Otro error: la
            // foto ya subió y su criticidad está en el teléfono y el PDF; no se
            // vuelve a subir la foto entera por esto.
            if (e.code == 'PGRST204' || e.code == '42703') {
              _criticidadFotosEnNube = false;
            } else {
              debugPrint('⚠️ Criticidad de foto $localId sin subir: $e');
            }
          }
        }

        // 4. ACTUALIZAR LOCALMENTE
        await db.update(
          'fotos_pendientes',
          {'subido': 1},
          where: 'id = ?',
          whereArgs: [localId],
        );

        actividadesConFotosSincronizadas.add(actividadId);
        debugPrint("✅ Foto subida exitosamente y enlazada.");
      } catch (e) {
        debugPrint("❌ Error subiendo foto $localId: $e");
      }
    }
    return actividadesConFotosSincronizadas;
  }

  Future<void> _sincronizarBajasFotosFormativas() async {
    final db = await _dbHelper.database;
    final rows = await db.query('formativa_fotos_eliminadas');
    for (final row in rows) {
      try {
        final activityId = row['actividad_id'] as String;
        final path = row['local_path'] as String;
        final storagePath = '$activityId/${File(path).uri.pathSegments.last}';
        final url = _supabase.storage
            .from('evidencias')
            .getPublicUrl(storagePath);
        await _supabase
            .from('registro_fotografico')
            .delete()
            .eq('actividad_id', activityId)
            .eq('foto_url', url);
        await _supabase.storage.from('evidencias').remove([storagePath]);
        await db.transaction((txn) async {
          await txn.delete(
            'formativa_fotos_eliminadas',
            where: 'actividad_id = ? AND local_path = ?',
            whereArgs: [activityId, path],
          );
          // A photo restored while this request was in flight must be uploaded again.
          final restored = await txn.update(
            'fotos_pendientes',
            {'subido': 0},
            where: 'actividad_id = ? AND local_path = ? AND item_id IS NULL',
            whereArgs: [activityId, path],
          );
          if (restored > 0) {
            await txn.update(
              'actividades_pendientes',
              {'subido': 0, 'pdf_url': null},
              where: 'id = ?',
              whereArgs: [activityId],
            );
          }
        });
      } catch (e) {
        debugPrint('⚠️ Baja de foto formativa pendiente: $e');
      }
    }
  }

  // --- 0. INICIALIZACIÓN CRÍTICA (NUEVO) ---
  Future<void> hidratarContextoInicial(String userId) async {
    try {
      debugPrint("🔄 Iniciando hidratación de contexto para usuario: $userId");

      // 1. OBTENER PERFIL DEL USUARIO (Evita que el PDF salga en blanco)
      final userData = await _supabase
          .from('usuarios')
          .select(
            'id, rut, nombre_completo, email, rol_id, telefono, empresa_id, roles(nombre)',
          )
          .eq('id', userId)
          .maybeSingle();

      if (userData != null) {
        final db = await _dbHelper.database;
        final String? nombreRol = userData['roles'] != null
            ? userData['roles']['nombre']
            : null;
        await db.insert('usuarios', {
          'id': userData['id'],
          'rut': userData['rut'],
          'nombre_completo': userData['nombre_completo'],
          'email': userData['email'],
          'rol_id': userData['rol_id'],
          'telefono': userData['telefono'],
          'empresa_id': userData['empresa_id'],
          'nombre_rol': nombreRol,
        }, conflictAlgorithm: ConflictAlgorithm.replace);

        debugPrint(
          "✅ Perfil hidratado en SQLite. Rol detectado: ${nombreRol ?? 'Ninguno'}",
        );

        debugPrint(
          "✅ Perfil de usuario hidratado en SQLite desde SyncService.",
        );

        // Cargar UserSession singleton para acceso rápido en toda la app
        await UserSession().loadFromSQLite(userId);
      } else {
        throw Exception("Perfil de usuario no encontrado en la base de datos.");
      }

      // 2. DESCARGAR MAESTROS Y FORMULARIOS
      await descargarDatosMaestros();

      // 3. INTENTAR SUBIR PENDIENTES (Up-Sync silencioso)
      // Lo lanzamos sin hacer await para no bloquear el inicio de la app más de lo necesario
      sincronizarTodo().then((subidos) {
        if (subidos > 0) {
          debugPrint("✅ $subidos registros pendientes subidos al iniciar.");
        }
      });
    } catch (e) {
      debugPrint("🔥 Error crítico en hidratación inicial: $e");
      rethrow; // Lanzamos el error para que el AuthGate lo atrape y cierre sesión si es necesario
    }
  }

  // --- 5. SINCRONIZACIÓN DE MÓDULOS POR EMPRESA ---

  /// Método público para sincronizar módulos desde la pantalla de admin.
  Future<void> sincronizarEmpresaModulos() => _sincronizarEmpresaModulos();

  Future<void> _sincronizarEmpresaModulos() async {
    try {
      final db = await _dbHelper.database;
      final pendientes = await db.query('empresa_modulos', where: 'subido = 0');

      if (pendientes.isEmpty) return;

      for (var row in pendientes) {
        try {
          // onConflict en (empresa_id, modulo_key) porque Supabase tiene
          // UNIQUE constraint en esa combinación, y el id local puede diferir
          await _supabase.from('empresa_modulos').upsert({
            'empresa_id': row['empresa_id'],
            'modulo_key': row['modulo_key'],
            'habilitado': (row['habilitado'] as int) == 1,
            'orden': row['orden'],
          }, onConflict: 'empresa_id,modulo_key');

          await db.update(
            'empresa_modulos',
            {'subido': 1},
            where: 'id = ?',
            whereArgs: [row['id']],
          );
        } catch (e) {
          debugPrint("⚠️ Error sincronizando módulo ${row['modulo_key']}: $e");
        }
      }

      debugPrint("✅ ${pendientes.length} módulos de empresa sincronizados.");
    } catch (e) {
      debugPrint("⚠️ Error en _sincronizarEmpresaModulos: $e");
    }
  }

  /// Sube solo datos maestros (contratistas, centros, embarcaciones) creados localmente.
  /// Retorna mapa con resultados por tabla. Más liviano que sincronizarTodo().
  Future<Map<String, ({int exitosos, int fallidos, String? ultimoError})>>
  sincronizarMaestros() async {
    return _sincronizarMaestrosPendientes();
  }

  /// Eliminar un registro maestro de Supabase por tabla e id.
  Future<void> eliminarMaestro(String tabla, String id) async {
    await _supabase.from(tabla).delete().eq('id', id);
  }

  /// Sube centros, contratistas y embarcaciones creados localmente (subido=0).
  Future<Map<String, ({int exitosos, int fallidos, String? ultimoError})>>
  _sincronizarMaestrosPendientes() async {
    final resultados =
        <String, ({int exitosos, int fallidos, String? ultimoError})>{};
    try {
      // Contratistas primero (embarcaciones dependen de ellos)
      resultados['contratistas'] = await _syncTabla('contratistas', [
        'id',
        'nombre',
        'rut',
      ]);
      // Centros
      resultados['centros'] = await _syncTabla('centros', [
        'id',
        'nombre',
        'area_id',
      ]);
      // Embarcaciones
      resultados['embarcaciones'] = await _syncTabla('embarcaciones', [
        'id',
        'nombre',
        'contratista_id',
        'matricula',
      ]);
    } catch (e) {
      debugPrint("⚠️ Error en _sincronizarMaestrosPendientes: $e");
    }
    return resultados;
  }

  Future<({int exitosos, int fallidos, String? ultimoError})> _syncTabla(
    String tabla,
    List<String> campos,
  ) async {
    final pendientes = await _dbHelper.getPendingMasterData(tabla);
    debugPrint(
      '🔍 DEBUG-SYNC [_syncTabla] $tabla: ${pendientes.length} pendientes encontrados',
    );
    if (pendientes.isEmpty) {
      return (exitosos: 0, fallidos: 0, ultimoError: null);
    }

    int exitosos = 0;
    int fallidos = 0;
    String? ultimoError;
    for (var row in pendientes) {
      try {
        final payload = <String, dynamic>{};
        for (final campo in campos) {
          payload[campo] = row[campo];
        }
        // Safety net: contratistas requiere rut NOT NULL en Supabase
        if (tabla == 'contratistas' &&
            (payload['rut'] == null || (payload['rut'] as String).isEmpty)) {
          payload['rut'] = 'PENDIENTE-${(row['id'] as String).substring(0, 8)}';
        }
        debugPrint(
          '🔍 DEBUG-SYNC [_syncTabla] $tabla upsert payload: $payload',
        );
        await _supabase.from(tabla).upsert(payload);
        debugPrint('🔍 DEBUG-SYNC [_syncTabla] $tabla upsert ✅ OK: $payload');
        await _dbHelper.markMasterDataSynced(tabla, row['id'] as String);
        exitosos++;
      } catch (e) {
        if (esErrorDuplicado(e) && await _adoptarMaestroExistente(tabla, row)) {
          exitosos++;
          continue;
        }
        fallidos++;
        ultimoError = e.toString();
        debugPrint("🔍 DEBUG-SYNC [_syncTabla] $tabla upsert ❌ FALLÓ: $e");
      }
    }
    debugPrint(
      "🔍 DEBUG-SYNC [_syncTabla] $tabla RESUMEN: $exitosos/${pendientes.length} OK, $fallidos fallidos",
    );
    return (exitosos: exitosos, fallidos: fallidos, ultimoError: ultimoError);
  }

  /// Un maestro creado sin conexión chocó con un índice único: si en Supabase ya está el mismo registro (mismo
  /// nombre en el mismo área/contratista, o mismo RUT) creado por otro, el teléfono se queda con ese y le pasa lo que
  /// apuntaba al id local. No aplica a ediciones (el id ya existe en Supabase) ni a choques solo de matrícula: esos
  /// quedan fallidos para que el usuario los corrija.
  Future<bool> _adoptarMaestroExistente(
    String tabla,
    Map<String, dynamic> row,
  ) async {
    try {
      final id = row['id'] as String;
      final columnas = DatabaseHelper.columnasMaestro[tabla]!.join(', ');
      final propio = await _supabase
          .from(tabla)
          .select('id')
          .eq('id', id)
          .maybeSingle();
      if (propio != null) return false;

      var query = _supabase.from(tabla).select(columnas);
      if (tabla == 'centros') query = query.eq('area_id', row['area_id']);
      if (tabla == 'embarcaciones') {
        query = query.eq('contratista_id', row['contratista_id']);
      }
      final candidatos = List<Map<String, dynamic>>.from(await query);
      final dup = buscarDuplicado(tabla, candidatos, row);
      if (dup == null || !dup.mismoRegistro) return false;

      await _dbHelper.reasignarIdMaestro(tabla, id, dup.existente);
      debugPrint(
        '🔁 $tabla "${row['nombre']}": ya existía en Supabase, se usa ${dup.existente['id']}',
      );
      return true;
    } catch (e) {
      debugPrint('⚠️ No se pudo resolver el duplicado de $tabla: $e');
      return false;
    }
  }

  // --- 5.5. RECUPERAR numero_reporte FALTANTE ---
  // Inspecciones "En Seguimiento" que se sincronizaron pero nunca leyeron
  // el numero_informe de vuelta (ej: sync parcial, trigger retrasado).
  Future<void> _recuperarNumeroReporteFaltante() async {
    try {
      final db = await _dbHelper.database;
      final stuck = await db.query(
        'actividades_pendientes',
        columns: ['id'],
        where:
            "estado_final = 'En Seguimiento' AND "
            "(numero_reporte IS NULL OR numero_reporte = '') AND "
            "eliminado = 0",
      );

      if (stuck.isEmpty) return;

      debugPrint(
        "🔍 ${stuck.length} inspecciones sin numero_reporte, consultando Supabase...",
      );

      for (var row in stuck) {
        final activityId = row['id'] as String;
        try {
          final remote = await _supabase
              .from('actividades')
              .select('numero_informe')
              .eq('id', activityId)
              .maybeSingle();

          final numero = remote?['numero_informe'];
          if (numero != null && numero.toString().isNotEmpty) {
            await db.update(
              'actividades_pendientes',
              {'numero_reporte': numero.toString()},
              where: 'id = ?',
              whereArgs: [activityId],
            );
            debugPrint("✅ numero_reporte recuperado para $activityId: $numero");
          }
        } catch (e) {
          debugPrint(
            "⚠️ Error recuperando numero_reporte para $activityId: $e",
          );
        }
      }
    } catch (e) {
      debugPrint("⚠️ Error en _recuperarNumeroReporteFaltante: $e");
    }
  }

  Future<void> _sincronizarDetalleActividadFormativa(
    Database db,
    String activityId,
  ) async {
    final rows = await db.query(
      'actividades_formativas_pendientes',
      where: 'actividad_id = ?',
      whereArgs: [activityId],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw StateError('Falta el detalle local de la actividad $activityId.');
    }

    final detail = rows.first;
    final firma = detail['firma_relator_image'];
    var firmaUrl = detail['firma_relator_url']?.toString();
    if (firma is List<int> && firma.isNotEmpty) {
      final path = '$activityId/firma_relator.png';
      await _supabase.storage
          .from('reportes')
          .uploadBinary(
            path,
            Uint8List.fromList(firma),
            fileOptions: const FileOptions(
              contentType: 'image/png',
              upsert: true,
            ),
          );
      firmaUrl = _supabase.storage.from('reportes').getPublicUrl(path);
      await db.update(
        'actividades_formativas_pendientes',
        {'firma_relator_url': firmaUrl},
        where: 'actividad_id = ?',
        whereArgs: [activityId],
      );
    }

    final payload = Map<String, dynamic>.from(detail)
      ..remove('firma_relator_image')
      ..remove('subido')
      ..remove('created_at')
      ..['firma_relator_url'] = firmaUrl;
    await _supabase
        .from('actividad_formativa_registros')
        .upsert(payload, onConflict: 'actividad_id');
    await db.update(
      'actividades_formativas_pendientes',
      {'subido': 1},
      where: 'actividad_id = ?',
      whereArgs: [activityId],
    );
  }

  Future<void> _generarPdfsFormativasDiferidos() async {
    final db = await _dbHelper.database;
    final pendientes = await db.rawQuery('''
            SELECT a.*, e.nombre AS empresa_nombre, COALESCE(c.nombre, f.centro_nombre) AS nombre_centro,
                   f.area_nombre, f.area_otro,
                   f.tipo_actividad AS actividad_formativa_tipo, f.tipo_otro,
                   f.descripcion, f.hora_inicio, f.hora_termino, f.asistentes,
                   f.duracion_real_minutos, f.duracion_contabilizada_minutos,
                   f.hh_sin_relator, f.hh_con_relator, f.relator_nombre,
                   f.firma_relator_image, ct.nombre AS contratista_nombre
              FROM actividades_pendientes a
              JOIN actividades_formativas_pendientes f ON f.actividad_id = a.id
              LEFT JOIN empresas e ON e.id = a.empresa_id
              LEFT JOIN contratistas ct ON ct.id = a.contratista_id
              LEFT JOIN centros c ON c.id = a.centro_id
             WHERE a.tipo_actividad = 'ACTIVIDAD_FORMATIVA'
               AND a.estado_final = 'En Seguimiento'
               AND a.eliminado = 0
               AND a.numero_reporte IS NOT NULL
               AND a.numero_reporte != ''
               AND a.numero_reporte NOT LIKE 'PROV-%'
               AND a.numero_reporte NOT LIKE '~%'
               AND CAST(a.numero_reporte AS INTEGER) > 0
               AND f.subido = 1
               AND NOT EXISTS (
                 SELECT 1 FROM fotos_pendientes p
                  WHERE p.actividad_id = a.id AND p.subido = 0
               )
               AND NOT EXISTS (
                 SELECT 1 FROM formativa_fotos_eliminadas d
                  WHERE d.actividad_id = a.id
               )
               AND (a.pdf_url IS NULL OR a.pdf_url = '')
          ''');

    for (final row in pendientes) {
      final activityId = row['id'].toString();
      final numero = row['numero_reporte'].toString();
      try {
        final signature = row['firma_relator_image'];
        final signatureBytes = signature is List<int>
            ? Uint8List.fromList(signature)
            : null;
        final bytes = await FormativeActivityPdfService().generate(
          data: row,
          signatureBytes: signatureBytes,
          photoPaths: await LocalFormativeActivityRepository().getPhotoPaths(
            activityId,
          ),
        );
        final directory = await getApplicationDocumentsDirectory();
        final path =
            '${directory.path}${Platform.pathSeparator}'
            'actividad_formativa_$activityId.pdf';
        await File(path).writeAsBytes(bytes, flush: true);

        final storagePath = '$activityId/reporte_$numero.pdf';
        await _supabase.storage
            .from('reportes')
            .uploadBinary(
              storagePath,
              bytes,
              fileOptions: const FileOptions(
                contentType: 'application/pdf',
                upsert: true,
              ),
            );
        final pdfUrl = _supabase.storage
            .from('reportes')
            .getPublicUrl(storagePath);
        await _supabase
            .from('actividades')
            .update({'pdf_url': pdfUrl})
            .eq('id', activityId);
        await db.update(
          'actividades_pendientes',
          {'pdf_url': pdfUrl, 'pdf_path_local': path, 'subido': 1},
          where: 'id = ?',
          whereArgs: [activityId],
        );
      } catch (e) {
        debugPrint(
          '⚠️ Error generando/subiendo PDF de actividad formativa $activityId: $e',
        );
        await db.update(
          'actividades_pendientes',
          {'subido': 0},
          where: 'id = ?',
          whereArgs: [activityId],
        );
      }
    }
  }

  // --- 6. GENERACIÓN DE PDFs DIFERIDOS (Opción C) ---
  Future<void> _generarPdfsDiferidos() async {
    try {
      final db = await _dbHelper.database;
      final pendientes = await db.query(
        'actividades_pendientes',
        where:
            "estado_final = 'En Seguimiento' AND "
            "tipo_actividad != 'ACTIVIDAD_FORMATIVA' AND "
            "(pdf_path_local IS NULL OR pdf_path_local = '') AND "
            "(pdf_url IS NULL OR pdf_url = '') AND "
            "eliminado = 0 AND "
            "numero_reporte IS NOT NULL AND numero_reporte != '' AND "
            "numero_reporte NOT LIKE 'PROV-%' AND "
            "numero_reporte NOT LIKE '~%'",
      );

      if (pendientes.isEmpty) return;

      debugPrint(
        "📄 Detectadas ${pendientes.length} inspecciones con PDF pendiente.",
      );

      final pdfService = DeferredPdfService();
      for (var row in pendientes) {
        final activityId = row['id'] as String;
        try {
          final ok = await pdfService.generarPdfDiferido(activityId);
          if (ok) {
            debugPrint("✅ PDF diferido generado para $activityId");
          }
        } catch (e) {
          debugPrint("⚠️ Error generando PDF diferido para $activityId: $e");
        }
      }
    } catch (e) {
      debugPrint("⚠️ Error en _generarPdfsDiferidos: $e");
    }
  }
}
