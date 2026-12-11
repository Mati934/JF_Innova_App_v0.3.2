# Seguimiento de reuniones y pedidos

> **Para qué es:** saber qué está hecho y qué no de lo pedido en las reuniones (17-08, 24-08, 24-09 y 29-10-2026),
> la nota `Por Hacer` (correo de Reporte JF), el correo de acuerdos del tío Jorge, su correo de listas de
> embarcaciones para AquaChile y el plan del dashboard de la reunión 29-10.
> Revisado contra el código, la base de Supabase (solo lectura), el `CHANGELOG.md` y los commits de la app y del
> dashboard el **2026-12-04**.

**Cómo se usa:** este es el archivo de seguimiento. Al terminar algo, cambiar su estado a ✅ y anotar la fecha en
"Detalle" (ej. "✅ 2026-12-10"). Lo nuevo que pidan se agrega en la sección de su reunión o correo. Lo de un
cliente puntual va en **Por empresa**.

Leyenda: ✅ hecho · 🟡 a medias o hecho en código sin publicar · ❌ no hecho · ❓ no se pudo confirmar (ver preguntas al final) · ⏳ esperando material del tío · ⏸ en pausa (stand by) · ⛔ descartado

---

## Resumen

| Estado | Cantidad |
|---|---|
| ✅ Hecho | 32 |
| 🟡 A medias | 13 |
| ❌ Pendiente | 31 |
| ❓ Por confirmar | 8 |
| ⏳ Esperando material | 3 |
| ⏸ En pausa | 7 |
| ⛔ Descartado | 2 |

**Lo más importante que falta** (por impacto en AquaChile, el cliente principal):

1. **Embarcaciones AquaChile: estado final nuevo** (Cumple conforme / Con observaciones / No cumple, umbral 80 %),
   **ponderación por criticidad** y **criticidad fija**. Es el cambio más grande: toca el cálculo del %, el PDF, el
   dashboard y la escala de criticidad (escalable, estas listas usan 4 niveles). Faltan las listas (ver dónde dejarlas)
   y definir nosotros la ponderación.
2. **Buceo: sección "Equipo compresor"** con 8 ítems, hasta 8 fotos y observación final.
3. **Reporte diario / Jornada diaria** (correo Reporte JF): puerto cerrado, sin actividades, novedades, observaciones.
4. **Embajadores**: limpiar campos (centro de trabajo, sin correos, sin obra/faena ni región). Es rápido con una nueva
   versión de sus checklists, salvo "Correo de supervisor", que es fijo del motor.
5. **Prosesso**: quitar el acceso a sus usuarios y deshabilitar la empresa, sin borrar datos (ver Por empresa).
6. **Informe mensual**: márgenes, fotos ordenadas, gráficos que sobran o están pixelados.
7. **Publicar 0.7.9+65 al grupo de lanzamiento** (hoy solo en testers; trae Registro de inmersiones y Turno).

**Lo siguiente que vamos a trabajar: Cronogramas** (ver el registro al final del archivo).

---

## Correo del tío Jorge y nota "Por Hacer"

| Pedido | Estado | Detalle |
|---|---|---|
| Módulo "Reporte JF" que agrupe Turno + Reporte diario | 🟡 | En la **app**: hoy Turno es una tarjeta propia en Inicio, no está dentro de una tarjeta "Reporte JF". Ver pregunta 1. |
| Turno: ingreso y egreso del trabajador | ✅ | Módulo Turno (2026-11-24/29): ingreso, turno activo, salida, Mis turnos, cierre de turno con PDF (oculto hasta publicar). En testers con 0.7.9+65. |
| Reporte diario: Puerto cerrado / Sin actividades | ❌ | Planificado como módulo **Jornada diaria** (`PLAN_TURNO.md` §9). Sin plan propio ni código. |
| Reporte diario: Novedades de la jornada | ❌ | Mismo módulo Jornada diaria. |
| Reporte diario: Observaciones y recomendaciones | ❌ | Mismo módulo Jornada diaria. |
| "Puerto Cerrado" en vez de habilitada / suspendida | ❌ | Va con Jornada diaria. Hoy el cierre de turno pide los puertos cerrados a mano. |
| Terminar registro de actividad | ✅ | Cambios del 2026-11-23/24 (HH sin relator, empresa contratista, centro "Otro"). |
| Pulir tarjeta de tickets (dashboard) | ✅ | Tickets por tipo (Buceo, Embarcación, AST, Solicitud), por profesional e históricos (dashboard Rev.12–15). |
| Cotizar servidor propio | ✅ | Cerrado: Supabase sigue siendo la mejor opción. |
| Arreglar checklist de módulos motor | ❓ | No sé a qué checklist se refiere. Ver pregunta 2. |
| Quitar el podio del dashboard | ❌ | **Decidido (2026-12-04):** que ya no se pueda mostrar el podio (sacar el botón y su vista de `RankingProfesionalesCard`). Si hay lógica reutilizable (cálculo del ranking), se deja; lo que solo sirve para el podio se borra. |

---

## Reunión 17-08-2026

| Pedido | Estado | Detalle |
|---|---|---|
| Extintores: detalle del "No cumple" de cada extintor | ❓ | La ficha del módulo dice "sin pendientes" y el PDF va en v0.4.0, pero no encontré confirmación explícita. Ver pregunta 4. |
| Extintores: arreglar observaciones generales | ❓ | Igual que el anterior. |
| Extintores: agregar correlativo | ❓ | La numeración por empresa (2026-10-29) cubre "Merieux visitas y extintores"; no queda claro si incluye R-004. |
| Registro de visita: anexar o referir una inspección de extintores | ❌ | No hay vínculo visita ↔ extintores en el código. |
| Tema correos | ⛔ | Envío por correo descartado desde 2026-11-08 hasta nuevo aviso. |

---

## Reunión 24-08-2026

| Pedido | Estado | Detalle |
|---|---|---|
| Empresa M&S con 2 usuarios | ✅ | |
| Varios módulos por empresa y tabla de módulos por empresa | ✅ | `empresa_modulos`. |
| Módulos de módulos (grupos) | ✅ | Motor de checklists configurables (2026-09-14), grupo Equipos Críticos. |
| Checklist de M&S "queda feo" porque usa el formato de buceo | ❓ | Puede ser lo mismo que "arreglar checklist de módulos motor". Ver pregunta 2. |
| Pauteo general para todos, no solo M&S | ❓ | No encontré a qué cambio corresponde. Ver pregunta 2. |
| Herramienta para crear listas de chequeo | 🟡 | Se crean por SQL con la skill `nuevo-checklist`; no hay pantalla para que el cliente las cree. Quedó "para un futuro". |
| AST: si se responde "No", exigir medidas de control / observación | ❌ | No encontré esa validación en el AST. |
| Arreglar reposicionamiento por zonas de texto | ✅ | 2026-11-08: las cajas de texto se sueltan al tocar fuera o al desplazar. |
| Criticidad obligatoria | ❌ | El análisis derivó a "criticidad fija por pregunta" (`CRITICIDAD_BACKLOG.md`), sin implementar. |
| Registro de inmersiones vinculado a la inspección de buceo | 🟡 | Hecho en app y Supabase (2026-11-18), carga los buzos de la inspección. Está en testers; falta publicar a todos. |
| Enviar correo desde la app | ⛔ | Descartado (ver arriba). |
| Actividades formativas (relator, oyentes, HH redondeadas a 15 min) | ✅ | Módulo desde 2026-10-18 + ajustes del 2026-11-23. |
| Empresa nueva con solo chequeo de vehículos livianos | 🟡 | Sería **Vaxxinnova** (así está escrita en la base). Existe, con 1 usuario y `VISITA_ACTIVIDADES_VEHICULOS` habilitado. **Ojo:** tiene 20 módulos habilitados (Hidroser, Merieux, Prosesso, correo, cronograma…), no solo vehículos: parece copiada de otra empresa. Ver Por empresa. |
| Registro de visita: conductor arriba, marca y modelo del vehículo | ❌ | No encontré esos campos en la visita (el checklist de vehículos tiene patente y kilometraje). |
| Cronograma automático desde una matriz anual | ❌ | Plan nuevo en `docs/planificacion/02_en_progreso/cronograma/` (2026-12-07), en definición; el módulo actual es parcial y solo online. |

---

## Reunión 24-09-2026

| Pedido | Estado | Detalle |
|---|---|---|
| Demo para empresa nueva con algunos módulos | ✅ | Demo Searov + skill `nueva-empresa-demo`. |
| Sacar las listas de chequeo antiguas, dejar las nuevas | ✅ | 2026-10-22: ocultos los 5 checklists `VISITA_CHEQUEO_*` viejos. |
| Otro cliente de buceo con formato distinto a AquaChile | ✅ | Módulo `INSPECCION_SEAROV` con PDF propio (v0.3.0). |
| Alexis Quiroga, Fabiola Orellana, Pía Villegas – empresa Prosesso | ❌ | **Decidido (2026-12-04):** quitarles el acceso, sin borrar sus datos. Ver Por empresa → Prosesso (en la base no están asociados a Prosesso). |
| Cronograma: planilla propia, solo mensual, X veces por mes, subir archivo o imagen, redirigir a inspección | ❌ | Mismo pendiente del cronograma. |

---

## Reunión 29-10-2026

### Dashboard e informes

| Pedido | Estado | Detalle |
|---|---|---|
| Informe semanal ejecutivo (Typst) | ✅ | Implementado 2026-11-15, hoy en Rev.15. |
| Informe mensual con portada e índice | ✅ | Commit `6499c67` (portada, índice, logo AquaChile, N° correlativo). |
| Formato uniforme, modo oración, títulos centrados, márgenes, encabezado con período | 🟡 | Hecho en lo principal con Typst, pero el plan `PLAN_INFORMES_EJECUTIVOS_REUNION_2026-10-29.md` no tiene nada marcado. Conviene revisarlo y marcarlo. |
| Categorías numeradas (Profesionales → Buceo → Embarcación → AST → Registro de actividad) | 🟡 | Igual que el anterior: confirmar contra el PDF actual. |
| CISNES → Puerto Cisnes, Natales → Puerto Natales | ✅ | Mapeo en los informes (`nombreArea`), sin tocar la tabla `areas`. |
| Inspector → Auditor | ✅ | En el dashboard (commit `a3f5198`). En la app no se cambió. |
| Tarjeta de embarcación: columna Embarcación | ✅ | Commit `a3f5198`. |
| Tarjeta de suspensiones: detalle | ✅ | Commit `bdb3ac5`. |
| Revisar y juntar gráficos | ✅ | Mati cree que sí se hizo (2026-12-04). Se vuelve a revisar con el informe mensual. |
| HH sin relator también en el dashboard | ✅ | Commit `26f4263`. |

### App

| Pedido | Estado | Detalle |
|---|---|---|
| Registro de inmersiones (galería general, vínculo con inspección) | 🟡 | Hecho (2026-11-18), en testers. |
| Buceo AquaChile: anexo del compresor de respaldo con 6–8 fotos | ❌ | Solo existe `PROPUESTA_COMPRESORES.md` (backlog). |
| Cambios a la demo Searov | ⏸ | Movidos a **Por empresa → Searov** (en stand by). |
| Registro de actividad: quitar "Día de la actividad", HH sin relator, empresa contratista como "Servicio" | ✅ | 2026-11-23. |
| Tickets: comentario de cierre | ✅ | 2026-11-23, obligatorio al finalizar. |
| Tickets: revisar el flujo completo | 🟡 | Avanzó mucho (tickets AST, fotos con observación, origen por color), pero no hay un documento que cierre la revisión. |
| Embajadores: color distintivo por tipo de informe | ❌ | No hecho (los tickets sí tienen franja de color por origen, pero eso es otra cosa). |
| Actualizar el filtro | ✅ | 2026-11-23 (Historial, Tickets, Administración). |
| Idea: mejorar a Claude en diseño de informes | ✅ | Skills de diseño instaladas (estudio-diseno, impeccable, dataviz). |

---

## Correo de acuerdos del tío Jorge (después de la reunión 29-10)

| Acuerdo | Estado | Detalle |
|---|---|---|
| Servidor propio: cotizar y evaluar | ✅ | Cerrado por Mati: Supabase sigue siendo la mejor opción. |
| Reporte diario de uso de Sensus y ordenadores, con galería general | 🟡 | Es el **Registro de inmersiones** (2026-11-18): tiene galería general en el PDF. Está en testers (0.7.9+65), falta publicar a todos. Queda pendiente confirmar que sea eso (pregunta 8). |
| Informe mensual del dashboard: enumerado por tema, modo oración, sin mayúsculas, sin gráficos innecesarios ni pixelados, tablas combinadas | 🟡 | Mensual con portada, índice y correlativo (commit `6499c67`). Falta revisar contra la lista: gráficos que sobran, pixelado y combinar tablas. |
| Informe mensual: que los datos coincidan con el origen | ❓ | No hay una prueba de cuadratura informe ↔ datos de la app. Recomendado: un chequeo de totales contra Supabase antes de cerrar el mes. |
| Informe mensual: fotos del final ordenadas, ojalá en marco | ❌ | Sin registro de que se haya hecho. |
| Informe mensual: márgenes parejos (algunas páginas tienen márgenes mayores) | ❌ | Sin registro de que se haya hecho. |
| Registro de actividad formativa: logo JF Innova | ❌ | **Decidido (2026-12-04):** va solo el logo de JF Innova. Hoy el PDF usa el logo de la empresa activa (`EmpresaLogoService` en `formative_activity_pdf_service.dart`). Sube el patch del PDF. |
| Registro de actividad formativa: nombre de la empresa y tipo de faena | 🟡 | Desde 2026-11-23 se puede elegir empresa contratista (sale como "Servicio"). No hay campo "Tipo de faena". |
| Registro de actividad formativa: "Tipo" → "Tipo de actividad" | 🟡 | En el formulario ya dice "Tipo de actividad"; **en el PDF sigue diciendo "TIPO"**. |
| Registro de actividad formativa: HH sin relator | ✅ | 2026-11-23 (app y dashboard). |
| Dashboard: datos de actividades formativas | ✅ | Tarjeta Registro de actividad (commit `26f4263`) y en los informes. |
| Dashboard: datos del registro diario de inmersiones | ✅ | Entran en los informes semanal y ejecutivo (`informe.service.ts`, `semanal.model.ts`). |
| Dashboard: detalle de suspensiones o faenas no autorizadas | ✅ | Commit `bdb3ac5`. |
| Dashboard: en los tickets ver la observación de cierre, no solo las fotos | 🟡 | La app pide el comentario de cierre (2026-11-23) y el dashboard lo muestra en el historial por profesional ("Comentario / observación"). Falta confirmar que se vea en el detalle del ticket. |
| Usuario de Andrea Oyarzún | ✅ | Creado (CONFORME). |
| App en modo prueba para Searov SpA | ⏸ | Ver **Por empresa → Searov**. |
| Embajadores: "Centro" → "Centro de trabajo" | ❌ | |
| Embajadores: transpaleta manual sin "Correo de supervisor" | ❌ | El campo está fijo en el formulario genérico del motor (`configurable_checklist_form_controller.dart:556`): sacarlo afecta a todos los checklists del motor, salvo que se haga configurable. |
| Embajadores: eliminar obra o faena, región y todos los correos | ❌ | Son campos extra de los 3 checklists (`supabase_seed_checklists_equipos_criticos_mb_v1.sql`: `obra_faena`, `region`, `correo_empresa_1/2`). Se resuelve con una nueva versión del checklist (skill `nuevo-checklist`). |
| Embajadores: color o ícono distintivo por temática (opcional) | ❌ | Mismo pendiente de la reunión 29-10. |
| Correo con usuarios y contraseñas de servicios | ✅ | CONFORME. |
| Vaxxinnova: checklist corto de vehículos, como ícono | ⏳ | **Esperando la lista** que va a mandar el tío. La empresa ya existe en la base (ver Por empresa → Vaxxinnova). |
| M&S: últimas solicitudes | ✅ | CONFORME. |
| Buceo: sección desplegable "Equipo compresor" (8 ítems, hasta 8 fotos, observación final) | ❌ | Es el anexo del compresor de respaldo. Ítems: 1. Compresor general backup · 2. Filtros de toma de aire · 3. Manguera de alta · 4. Válvula de alivio del cabezal · 5. Manómetro y válvula de seguridad · 6. Válvula de despiche · 7. Válvula de corte rápido salida del acumulador · 8. Filtro de purificación de aire · + observaciones. Hoy solo existe `PROPUESTA_COMPRESORES.md`. |
| Embarcaciones: pauta breve punto a punto | ⏳ | **Esperando la pauta** del tío. |
| Embarcaciones: encabezado según resultado, sin "Suspendida" | ❌ | Hoy el informe usa `SUSPENDIDA` (`inspection_form_controller.dart:2055`). Se cruza con el correo siguiente (estado final nuevo). |

---

## Correo: listas de chequeo de embarcaciones para AquaChile

| Pedido | Estado | Detalle |
|---|---|---|
| Agregar por separado las listas de embarcaciones | ⏳ | Mati las tiene. **Las listas están en `documentos_checklists/Por Hacer/Embarcaciones AquaChile/`** (carpeta donde Mati las deja; ahí van los checklists por hacer, y pasan a `Hechos/` al cargarlos). |
| Mantener el formato actual del informe | — | Regla para el cambio. |
| Estado final nuevo: **Cumple conforme** / **Cumple con observaciones** / **No cumple** | ❌ | No existe en el código. Reglas: Conforme = sin observaciones o solo tolerables; Con observaciones = tolerables y/o moderadas y ≥ 80 %; No cumple = alguna intolerable o < 80 %. |
| Ponderación distinta por criticidad | ❌ | Hoy todas las preguntas valen lo mismo en el %. **Los pesos los definimos nosotros** cuando se trabaje este punto. |
| Escala de criticidad: Tolerable, Moderado, **Importante**, Intolerable | ❌ | **Decidido (2026-12-04): escala escalable**, que cada lista pueda tener 2, 3, 4 o los niveles que se quieran (con su orden y su peso), en vez de fijar 4 en el código. Estas listas de embarcación usan 4. Hoy inspecciones usan 3 niveles fijos y tickets otra escala: hay que definir cómo se empareja cada nivel con los tickets y el dashboard. |
| Criticidad fija por pregunta (el profesional no la cambia) | ❌ | Ya estaba en backlog (`CRITICIDAD_BACKLOG.md`). Este correo lo confirma para embarcaciones. |
| Comentario siempre disponible | ❓ | Revisar si hoy la observación solo aparece al marcar "No cumple". |

---

## Otros pendientes que salieron en la revisión

- `20261201_fusion_embarcaciones_mismo_servicio.sql` (repo del dashboard): **ya está aplicado en Supabase**
  (revisado 2026-12-04: las 3 embarcaciones duplicadas ya no existen y hay 24 filas de respaldo en
  `respaldo_cambios`). Solo falta hacerle commit en el repo del dashboard.
- `TASKS.md` del dashboard tiene 18 casillas abiertas, varias del rediseño de mayo; conviene limpiarlo.

---

## Por empresa

Lo que es de un cliente puntual. Datos revisados en Supabase (solo lectura) el 2026-12-04.

### Searov SpA — ⏸ en stand by

Empresa en la base con los módulos `INSPECCION_SEAROV` e `HISTORY`, y su usuario. Módulo hecho en código y Supabase
(2026-10-29), sin publicar. **En stand by (2026-12-04): ni sí ni no.** No se trabaja hasta que se retome.

| Pedido (reunión 29-10) | Estado | Detalle |
|---|---|---|
| "Empresa" = empresa contratista que presta el servicio | ⏸ | No verificado. |
| "Embarcación" → "Embarcación de apoyo" | ⏸ | El texto no existe en el código. |
| Secciones desplegables 20 m / 36 m; la que no se usa queda en N/A | ⏸ | El PDF sigue juntando "Faenas hasta 20 y 36 metros". |
| Logo de prueba | ⏸ | El PDF escribe el nombre de la empresa. |
| Publicar el modo prueba | ⏸ | |

### Prosesso — dejar sin acceso

Prosesso ya no trabaja con nosotros. **Decidido (2026-12-04):** quitar el acceso a sus usuarios y a la empresa,
**sin borrar** nada (sus módulos y datos se pueden reutilizar).

Lo que hay en la base hoy:

- Empresa `PROSESSO` con 9 módulos (Mantención Prosesso, Rendiciones, R-003, R-004, Actividades formativas,
  Equipamiento de buceo, Inspección, Admin, Historial) y **1 usuario asociado: José Miguel Muñoz** (activo).
- **Alexis Quiroga** (2 cuentas, una dice "servimaf"), **Fabiola Orellana** y **Pía Villegas** están activos, pero
  **no están asociados a Prosesso**: Alexis está en GNS; Fabiola y Pía en AquaChile. Ver pregunta 6.

Cómo se quita el acceso sin borrar (propuesta, se hace con la skill `migracion-supabase` y OK de Mati):

1. `usuarios.activo = false` para cada usuario. Verificar antes que la app y el dashboard rechacen el login con
   `activo = false`. Si no, además bloquear la cuenta en Supabase Auth (ban).
2. Quitar sus filas de `usuario_empresas` (o dejarlas, si `activo = false` ya basta).
3. Prosesso: deshabilitar sus filas de `empresa_modulos` en vez de borrar la empresa. Los informes quedan.

| Tarea | Estado | Detalle |
|---|---|---|
| Quitar acceso a José Miguel Muñoz (Prosesso) | ❌ | Confirmar que es de Prosesso y no de otra empresa. |
| Quitar acceso a Alexis Quiroga (2 cuentas) | ❌ | Está en GNS, no en Prosesso: confirmar. |
| Quitar acceso a Fabiola Orellana y Pía Villegas | ❌ | Están en **AquaChile**: confirmar antes de sacarlas. |
| Deshabilitar módulos de Prosesso | ❌ | Sin borrar la empresa ni sus informes. |

### Vaxxinnova

- Empresa en la base (`Vaxxinnova`), 1 usuario.
- **Tiene 20 módulos habilitados**: R-003, R-004, Tickets, Actividades formativas, Admin, AST, Equipamiento de
  buceo, Cronograma (2), Correo (3), Hidroser, Historial, Inspección, Mantención Prosesso, Merieux (2), Rendiciones y
  Vehículos livianos. Lo acordado era solo chequeo de vehículos livianos: parece copiada de otra empresa. Ver
  pregunta 5.
- Pendiente: checklist corto de vehículos, como ícono (⏳ esperando la lista del tío).

### MB Embajadores

Los pedidos están en el correo de acuerdos (centro de trabajo, quitar correos, obra/faena y región, colores o íconos).

---

## Preguntas para cerrar los ❓

Abiertas:

1. **Reporte JF (en la app, no en el dashboard):** el correo del tío dice "un módulo que se llame Reporte JF" con Turno
   y Reporte diario adentro. Hoy en la pantalla de Inicio de la app, Turno es una tarjeta suelta. ¿Quieres una sola
   tarjeta "Reporte JF" que al abrirla muestre Turno y Reporte diario (como el grupo Equipos Críticos de Embajadores),
   o dejamos Turno y Reporte diario como dos tarjetas separadas?
2. **Checklist del motor / M&S / pauteo general.** Lo que escribiste, tal cual:
   - En `Por Hacer`: *"Arreglar checklist de modulos motor"*.
   - En la reunión 24-08: *"Tema Modulos esta listo al 90% falta arreglar el tema de que la checklist que ocupa no es
     la misma de buceo por lo mismo queda fea"*.
   - En la reunión 24-08: *"Cambiar pauteo general, para todos, no especificamente para la empresa de M&S"*.

   ¿Los tres son lo mismo? Si sí: ¿el problema es que el checklist de M&S (en el motor) se ve con el diseño de la
   inspección de buceo, y hay que darle un diseño propio que sirva para todas las empresas?
4. **Extintores (R-004).** En la reunión 17-08 anotaste 3 cambios para la inspección de extintores: (a) que el
   informe muestre el detalle de cada "No cumple" de cada extintor, (b) arreglar las observaciones generales y
   (c) que tenga número de informe correlativo. No encontré en el historial cuándo se hicieron. ¿Ya funcionan así, o
   alguno sigue pendiente?
5. **Vaxxinnova:** tiene 20 módulos habilitados. ¿Le dejamos solo vehículos livianos (y Historial), o usa más?
6. **Usuarios a quitar:** Alexis Quiroga está en GNS y Fabiola Orellana y Pía Villegas en AquaChile, no en Prosesso.
   ¿Igual se les quita el acceso? ¿Y a José Miguel Muñoz (el único usuario de Prosesso)?

Pendientes sin respuesta por ahora:

8. **"Reporte diario de uso de Sensus y ordenadores":** ¿es el Registro de inmersiones o el Reporte diario de Reporte
   JF? (Mati: dejarlo pendiente).

Respondidas el 2026-12-04: 3 (podio: sacarlo), 7 (gráficos: sí), Searov (stand by), 9 (logo: solo JF Innova),
10 (listas: carpeta indicada arriba), 11 (ponderación: la definimos nosotros), 12 (escala escalable; estas listas
usan 4).

---

## Próximo: Cronogramas

> Lo siguiente que vamos a trabajar (decidido 2026-12-04). Este registro junta lo pedido y lo que existe, para
> partir desde acá.

### Lo que se pidió

- **Reunión 24-08:** crear cronogramas subiendo una **matriz anual** y que el cronograma se genere solo. Tareas solo
  **mensuales**, **por empresa**, con **% de cumplimiento por empresa y por mes**. Desde la tarea, si es una
  inspección, que lleve a esa inspección y se verifique que se hizo; lo mismo con otros tipos de tarea. Ver qué
  módulos corresponden a cada tarea. Investigar qué plantilla nos tienen que entregar.
- **Reunión 24-09:** subir una planilla **modificada como Mati decida** (formato nuestro), solo mensual, con
  "X cantidad de veces al mes" por tarea. Más adelante, distintos responsables. Dos tipos de cierre: **subir un
  archivo o una imagen** (un solo botón, un archivo) o **redirigir a la inspección**.

### Lo que existe hoy

- Módulo `CRONOGRAMA_EMPRESAS` (operativo) y `CRONOGRAMA_PLANTILLAS` (admin): implementación **parcial y solo
  online**, casi sin datos. Ficha: `docs/modulos/cronograma.md`.
- Habilitado en Servimaf y también en Vaxxinnova (probablemente por la copia de módulos).
- Tablas `cronograma_*` (clientes, plantillas, tareas programadas, historial, evidencias, vínculo con inspección).
- **Actualizado 2026-12-07:** todo quedó en la carpeta `docs/planificacion/02_en_progreso/cronograma/` (requisitos,
  plan vigente, dashboard, Excel). El plan viejo (2026-08-13, ahora `HISTORICO_PLAN_MVP_2026-08.md`) es **anterior** a las
  reuniones de agosto y septiembre: tiene frecuencias diaria a anual, toma de tareas y estados, pero **no** la carga
  desde planilla ni el "solo mensual, X veces al mes". Según la regla de "vale la decisión más reciente", mandan las
  reuniones.

### Por decidir al empezar

1. Formato de la planilla (columnas: empresa, tarea, tipo, mes, veces al mes, módulo destino, responsable).
2. Qué parte del código actual se reutiliza y qué se simplifica (el plan viejo es más amplio que lo pedido).
3. Cómo se verifica que la tarea se hizo: vínculo automático con la inspección del mes o selección manual.
4. ¿Offline o solo online?
5. Dónde se ve el % de cumplimiento: app, dashboard o ambos.
6. Empresas que lo usan (empresas del sistema o clientes propios del módulo, como está hoy).

### Primer paso

Revisar el código y las tablas del cronograma actual, pasar por la base qué está realmente en uso, y escribir un
plan nuevo (o actualizar el MVP) con el alcance de las reuniones. Después, definir el formato de la planilla.
