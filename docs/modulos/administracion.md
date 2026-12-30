# Administración

> **Para qué es:** Ficha del módulo Administración: qué hace hoy, reglas de negocio, tablas, pantallas y pendientes.

> Clave: `ADMIN` (requiere rol admin) · Estado: en producción · Última revisión: 2026-12-09
> Empresas con el módulo (2026-10-22): Servimaf.

## Qué hace

Pantalla "Administración" con pestañas:

1. **Datos maestros**: crear, editar y eliminar centros (con área), contratistas (RUT opcional) y
   embarcaciones (con contratista, matrícula opcional). Segmentos Centros/Contratistas/Embarcaciones,
   buscador (también por RUT o matrícula) y lista directa: tocar un registro lo abre para editar.
2. **Módulos**: habilitar/deshabilitar y ordenar los módulos de cada empresa (`empresa_modulos`). El módulo
   `INSPECCION_SEAROV` se muestra aquí como "Nueva Inspección · Searov" (en
   Inicio se llama igual que Inspección).
3. **Checklists**: administrar nodos de navegación y permisos de los
   [checklists configurables](checklists-configurables.md).
4. **Usuarios**: gestión de usuarios y sus empresas (visible según permisos).

## Reglas de negocio

- Solo usuarios admin ven la tarjeta.
- Datos maestros (desde 2026-12-09): al abrir se muestra lo del teléfono y en seguida se actualiza desde Supabase
  (primero sube lo pendiente). Crear y editar escriben primero en Supabase y luego en el teléfono; sin conexión se
  guardan en el teléfono con `subido = 0` ("Sin subir") y los sube el sync. Eliminar borra en Supabase y necesita
  conexión. Los otros dispositivos ven los cambios en su siguiente sync.
- Duplicados: se revisan antes de guardar con las mismas reglas que los índices únicos de Supabase, sin distinguir
  mayúsculas ni espacios: centro (área + nombre), contratista (nombre y RUT), embarcación (contratista + nombre y
  matrícula). Una embarcación sin matrícula no choca con otras sin matrícula.
- Si un maestro creado sin conexión ya existía en Supabase, el sync se queda con el del servidor y pasa al id del
  servidor lo que apuntaba al local (`reasignarIdMaestro`). No aplica a ediciones ni a choques solo de matrícula.
- Eliminar un contratista borra en Supabase sus embarcaciones (`ON DELETE CASCADE`); la app avisa cuántas.
- Contratistas y embarcaciones son compartidos entre empresas.
- Desde 2026-11-17 los nombres de centros, contratistas y embarcaciones se guardan con la regla de nombres
  (`core/utils/nombre_propio.dart`, igual que el dashboard): "REDMAR CORDILLERA LTDA" → "Redmar Cordillera Ltda.".
  Solo al crear o al cambiar el nombre: editar el RUT, la matrícula, el área o el servicio no lo reescribe.
- Pendiente de confirmar: qué distingue la pestaña Usuarios (se muestra condicionalmente).

## Datos

`centros`, `areas`, `contratistas`, `embarcaciones`, `personal_externo`,
`usuarios`, `usuario_empresas`, `empresas`, `empresa_modulos`,
`checklist_navigation_nodes`, `checklist_permission_grants`.

## Archivos principales

- `lib/features/admin/presentation/screens/master_data_admin_screen.dart`
- `lib/features/admin/presentation/screens/empresa_modulos_screen.dart`
- `lib/features/admin/presentation/screens/checklist_nodes_admin_screen.dart`
- `lib/features/admin/presentation/controllers/admin_crud_controller.dart`
- `lib/features/admin/domain/maestros_reglas.dart` (duplicados) y `data/maestros_remotos.dart` (Supabase)

## Pendientes

- Código muerto conocido (no extender): `BatchDraftController`,
  `MasterDataBatchService`, `DependencyGraph`, `presentation/examples/`.
