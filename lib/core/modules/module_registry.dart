import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import '../../core/theme/app_theme.dart';
import 'hidroser_checklists.dart';
import '../../features/inspection/domain/formato_inspeccion.dart';
import '../../features/inspection/presentation/screens/inspection_setup_screen.dart';
import '../../features/visits/presentation/screens/visit_form_screen.dart';
import '../../features/extintores/presentation/screens/extintor_form_screen.dart';
import '../../features/prosesso/presentation/screens/prosesso_form_screen.dart';
import '../../features/hidroser/presentation/screens/hidroser_module_screen.dart';
import '../../features/ast/presentation/screens/ast_module_screen.dart';
import '../../features/registro_inmersiones/presentation/screens/registro_inmersion_module_screen.dart';
import '../../features/turno/presentation/screens/turno_module_screen.dart';
import '../../features/buceo_equipment/presentation/screens/buceo_equipment_module_screen.dart';

import '../../features/admin/presentation/screens/master_data_admin_screen.dart';
import '../../features/history/presentation/screens/history_screen.dart';
import '../../features/tickets/presentation/screens/ticket_list_screen.dart';
import '../../features/merieux/presentation/screens/merieux_visita_module_screen.dart';
import '../../features/merieux/presentation/screens/merieux_extintores_module_screen.dart';
import '../../features/email/presentation/screens/email_setup_screen.dart';
import '../../features/email/presentation/screens/email_outbox_screen.dart';
import '../../features/email/presentation/screens/email_admin_screen.dart';
import '../../features/cronograma/programas/presentation/screens/programas_screen.dart';
import '../../features/cronograma/presentation/screens/cronograma_empresas_screen.dart';
import '../../features/cronograma/presentation/screens/cronograma_templates_admin_screen.dart';
import '../../features/formative_activities/presentation/screens/formative_activity_module_screen.dart';

const Color kMerieuxColor = Color(0xFF1B3B6F);

class ModuleDefinition {
  final String moduleKey;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final bool requiresAdmin;
  final bool isPlaceholder;
  final Widget Function(BuildContext) screenBuilder;

  /// Nombre solo para Administración, cuando dos módulos comparten [title].
  final String? adminTitle;

  const ModuleDefinition({
    required this.moduleKey,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.screenBuilder,
    this.requiresAdmin = false,
    this.isPlaceholder = false,
    this.adminTitle,
  });
}

class ModuleRegistry {
  ModuleRegistry._();

  static final List<ModuleDefinition> _all = [
    ModuleDefinition(
      moduleKey: 'INSPECCION',
      title: 'Nueva Inspección',
      subtitle: 'Barcos / Buceo',
      icon: Icons.assignment_turned_in,
      color: AppTheme.primaryBlue,
      screenBuilder: (_) => const InspectionSetupScreen(),
    ),
    // Módulo propio de Searov SpA: mismo flujo que Inspección, con sus
    // preguntas y su PDF. La clave no se muestra; el título es el mismo.
    ModuleDefinition(
      moduleKey: 'INSPECCION_SEAROV',
      title: 'Nueva Inspección',
      adminTitle: 'Nueva Inspección · Searov',
      subtitle: 'Barcos / Buceo',
      icon: Icons.assignment_turned_in,
      color: AppTheme.primaryBlue,
      screenBuilder: (_) =>
          const InspectionSetupScreen(formato: FormatoInspeccion.searov),
    ),
    ModuleDefinition(
      moduleKey: 'VISITA_R003',
      title: 'Registro de Visita',
      subtitle: 'R-003',
      icon: Icons.location_city,
      color: Colors.teal,
      screenBuilder: (_) => const VisitFormScreen(),
    ),
    ModuleDefinition(
      moduleKey: 'VISITA_R004',
      title: 'Inspección Extintores',
      subtitle: 'VISITA-R004',
      icon: Icons.fire_extinguisher,
      color: Colors.red.shade700,
      screenBuilder: (_) => const ExtintorFormScreen(),
    ),
    ModuleDefinition(
      moduleKey: 'VISITA_ACTIVIDADES_VEHICULOS',
      title: 'Registro de Actividades',
      subtitle: 'Checklist Vehículos Livianos',
      icon: Icons.directions_car_filled,
      color: Colors.indigo,
      screenBuilder: (_) => const VisitFormScreen(
        onlyChecklistTypes: ['VISITA_R008'],
        customTitle: 'Registro de Actividades',
        customSubtitle: 'Checklist Vehículos Livianos',
        originLabel: 'Origen de la actividad',
        documentTitle: 'INFORME DE ACTIVIDAD',
        brandColor: Colors.indigo,
        brandColorDark: Color(0xFF283593),
        brandIcon: Icons.directions_car_filled,
      ),
    ),
    ModuleDefinition(
      moduleKey: 'MANTENCION_PROSESSO',
      title: 'Mantención',
      subtitle: 'Servicio de Extintores',
      icon: Icons.build_circle,
      color: const Color(0xFFC8102E),
      screenBuilder: (_) => const ProsessoFormScreen(),
    ),
    ModuleDefinition(
      moduleKey: 'HIDROSER',
      title: 'Hidroser',
      subtitle: 'Listas de chequeo',
      icon: Icons.engineering,
      color: kHidroserColor,
      screenBuilder: (_) => const HidroserModuleScreen(),
    ),
    ModuleDefinition(
      moduleKey: 'AST',
      title: 'AST',
      subtitle: 'Análisis Seguro de Trabajo',
      icon: Icons.health_and_safety,
      color: const Color(0xFF003366),
      screenBuilder: (_) => const AstModuleScreen(),
    ),
    ModuleDefinition(
      moduleKey: 'ACTIVIDADES_FORMATIVAS',
      title: 'Registro de Actividad',
      subtitle: '',
      icon: Icons.groups_outlined,
      color: const Color(0xFF1B3B6F),
      screenBuilder: (_) => const FormativeActivityModuleScreen(),
    ),
    ModuleDefinition(
      moduleKey: 'BUCEO_EQUIPAMIENTO',
      title: 'Eq. Buceo',
      subtitle: 'SAL / SAM',
      icon: Icons.scuba_diving,
      color: const Color(0xFF005B8A),
      screenBuilder: (_) => const BuceoEquipmentModuleScreen(),
    ),
    ModuleDefinition(
      moduleKey: 'REGISTRO_INMERSIONES',
      title: 'Registro de inmersiones',
      subtitle: 'Profundidad y tiempo por buzo',
      icon: Icons.scuba_diving,
      color: const Color(0xFF00507A),
      screenBuilder: (_) => const RegistroInmersionModuleScreen(),
    ),
    ModuleDefinition(
      moduleKey: 'TURNO',
      title: 'Turno',
      subtitle: 'Ingreso y salida',
      icon: Icons.badge_outlined,
      color: kTurnoColor,
      screenBuilder: (_) => const TurnoModuleScreen(),
    ),
    ModuleDefinition(
      moduleKey: 'ADMIN',
      title: 'Admin Maestros',
      subtitle: 'Datos Maestros',
      icon: Icons.admin_panel_settings,
      color: Colors.red.shade700,
      requiresAdmin: true,
      screenBuilder: (_) => const MasterDataAdminScreen(),
    ),
    ModuleDefinition(
      moduleKey: 'HISTORY',
      title: 'Historial',
      subtitle: 'Informes',
      icon: Icons.history,
      color: Colors.blueGrey,
      screenBuilder: (_) => const HistoryScreen(),
    ),
    ModuleDefinition(
      moduleKey: 'TICKETS',
      title: 'Tickets',
      subtitle: 'Seguimiento de observaciones',
      icon: Icons.confirmation_number_outlined,
      color: const Color(0xFFB23B00),
      screenBuilder: (_) => const TicketListScreen(),
    ),
    ModuleDefinition(
      moduleKey: 'MERIEUX_VISITAS',
      title: 'Merieux · Visitas',
      subtitle: 'Registro de Visita',
      icon: Icons.assignment_outlined,
      color: kMerieuxColor,
      screenBuilder: (_) => const MerieuxVisitaModuleScreen(),
    ),
    ModuleDefinition(
      moduleKey: 'MERIEUX_EXTINTORES',
      title: 'Merieux · Extintores',
      subtitle: 'Mantención de Extintores',
      icon: Icons.fire_extinguisher,
      color: kMerieuxColor,
      screenBuilder: (_) => const MerieuxExtintoresModuleScreen(),
    ),
    if (kDebugMode)
      ModuleDefinition(
        moduleKey: 'EMAIL_TEST',
        title: 'Correo prueba',
        subtitle: 'Caso base de correo',
        icon: Icons.email_outlined,
        color: Colors.indigo,
        screenBuilder: (_) => const EmailSetupScreen(),
      ),
    ModuleDefinition(
      moduleKey: 'EMAIL_OUTBOX',
      title: 'Bandeja correos',
      subtitle: 'Pendientes y sincronización',
      icon: Icons.outbox_outlined,
      color: Colors.indigo,
      screenBuilder: (_) => const EmailOutboxScreen(),
    ),
    ModuleDefinition(
      moduleKey: 'EMAIL_ADMIN',
      title: 'Admin Correos',
      subtitle: 'Plantillas y listas',
      icon: Icons.mark_email_read_outlined,
      color: Colors.indigo.shade700,
      requiresAdmin: true,
      screenBuilder: (_) => const EmailAdminScreen(),
    ),
    // Programas de trabajo (PGR, Supabase) todavía sin publicar (decisión de
    // Mati, 2026-12-08): el APK publicado (release) sigue con la pantalla de
    // la 0.7.10; con `flutter run` (debug) se ve el módulo nuevo. Al
    // publicarlo, dejar solo la rama de ProgramasScreen.
    if (kReleaseMode)
      ModuleDefinition(
        moduleKey: 'CRONOGRAMA_EMPRESAS',
        title: 'Cronograma',
        subtitle: 'Tareas programadas por empresa',
        icon: Icons.calendar_month_outlined,
        color: Colors.teal.shade700,
        screenBuilder: (_) => const CronogramaEmpresasScreen(),
      )
    else
      ModuleDefinition(
        moduleKey: 'CRONOGRAMA_EMPRESAS',
        title: 'Programa de trabajo',
        subtitle: 'Actividades por cliente',
        icon: Icons.calendar_month_outlined,
        color: Colors.teal.shade700,
        screenBuilder: (_) => const ProgramasScreen(),
      ),
    ModuleDefinition(
      moduleKey: 'CRONOGRAMA_PLANTILLAS',
      title: 'Plantillas Cronograma',
      subtitle: 'Administración de plantillas',
      icon: Icons.event_note,
      color: Colors.amber.shade700,
      requiresAdmin: true,
      screenBuilder: (_) => const CronogramaTemplatesAdminScreen(),
    ),
    ModuleDefinition(
      moduleKey: 'RENDICIONES',
      title: 'Rendiciones',
      subtitle: 'Gastos',
      icon: Icons.receipt_long,
      color: Colors.orange,
      isPlaceholder: true,
      screenBuilder: (_) => const SizedBox(), // Placeholder
    ),
  ];

  static List<ModuleDefinition> get all => List.unmodifiable(_all);

  static ModuleDefinition? byKey(String key) {
    try {
      return _all.firstWhere((m) => m.moduleKey == key);
    } catch (_) {
      return null;
    }
  }

  /// Módulos default cuando no hay configuración por empresa.
  static const List<String> defaultModuleKeys = [
    'INSPECCION',
    'VISITA_R003',
    'VISITA_ACTIVIDADES_VEHICULOS',
    'VISITA_R004',
    'EMAIL_OUTBOX',
    'RENDICIONES',
  ];
}
