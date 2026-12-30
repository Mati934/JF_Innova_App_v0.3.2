# AST – Análisis Seguro de Trabajo

> **Para qué es:** Ficha del módulo AST – Análisis Seguro de Trabajo: qué hace hoy, reglas de negocio, tablas, pantallas y pendientes.

> Clave: `AST` · Estado: en producción · Última revisión: 2026-11-29
> Empresas con el módulo (2026-10-22): AquaChile, JF Innova, Servimaf.

## Qué hace

Registra un **AST**: descripción del trabajo, **hallazgos** (cada uno con título,
detalle y foto), observaciones y galería general. Genera un PDF con correlativo propio.

## Reglas de negocio

- Configuración inicial: área, centro y contratista obligatorios. Embarcación opcional: desde 2026-11-17 se
  elige entre **todas** (primero las del contratista; las demás como "nombre · servicio"). `embarcacion_nombre`
  guarda el nombre real, no la etiqueta.
- Hallazgos numerados 1, 2, 3… dentro del informe.
- **Tickets** (2026-11-29): cada hallazgo genera un ticket en el sync, salvo que repita uno pendiente del
  mismo servicio; entonces se suma a ese ticket. En el formulario: "Repetir hallazgo pendiente (N)" crea un
  hallazgo ya vinculado (copia el título); en cada hallazgo, "¿Es un hallazgo pendiente? Vincular". Si se
  escribe un título muy parecido a uno pendiente sin vincular, aparece el anterior (título, detalle, foto) con
  "Si es el mismo hallazgo, debes vincularlo" y los botones Vincular / No es el mismo. Funciona offline: los
  pendientes salen de una caché que baja el sync y de los AST propios del teléfono (últimos 45 días) sin
  ticket. Ver [Tickets](tickets.md) y la [decisión](../decisiones/tickets-ast-vinculo-hallazgo.md).
- Al finalizar pasa a `En Seguimiento`; Supabase asigna el correlativo AST
  (por empresa y año desde 2026-10-29, contador `numeradores_informe`), se
  genera el PDF y se sincroniza.
- El PDF usa **siempre el logo de AquaChile**, sin importar la empresa.
- Las fotos se copian al almacenamiento permanente de la app antes de guardarse.
- Es independiente de visitas e inspecciones (tablas propias).

## Datos

`ast_informes` (`tickets_generados_at`), `ast_hallazgos` (`repite_hallazgo_id`, `vinculo_tipo`),
`ast_evidencias`, `numeradores_informe`; local `ast_hallazgos_abiertos` (caché, v69)
(`ast_correlativo_counters` queda solo como respaldo).

## Pantallas

`AstModuleScreen` → `AstSetupScreen` (datos iniciales) → `AstFormScreen`.

## Archivos principales

- `lib/features/ast/presentation/controllers/ast_form_controller.dart`
- `lib/features/ast/services/ast_pdf_generator_service.dart` (PDF v1.0.0)
- `lib/features/ast/services/ast_evidence_sync_plan.dart`
- `lib/features/ast/domain/ast_hallazgo_vinculo.dart` (vínculo y parecido de texto)

## Pendientes

- Tickets por hallazgo AST implementados en la app (2026-11-29); scripts Supabase ejecutados el 2026-11-29
  (60 tickets históricos, ver [Tickets](tickets.md#pendientes)). Falta publicar la app.
- Pendiente de confirmar: si el logo fijo de AquaChile debe cambiar para otras empresas.
