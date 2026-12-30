# Plan: Cronograma / Programa de trabajo

> **Para qué es:** Plan vigente del módulo Cronograma: modelo, flujo de admin y auditor, carga del Excel,
> autocompletar, comportamiento sin conexión, tablas y fases. Reemplaza a
> [HISTORICO_PLAN_MVP_2026-08.md](HISTORICO_PLAN_MVP_2026-08.md). Requisitos: [REQUISITOS.md](REQUISITOS.md).

Fecha: 2026-12-07 · Estado: en definición (falta revisar el Excel real, §4).

> **Manda §0** (rediseño del 2026-12-07, segunda parte) sobre lo que diga el resto del plan: período libre en vez de
> año, tipo de actividad, destinos, dos formatos de Excel y sin autocompletar configurable. Lo implementado está en la
> [ficha del módulo](../../../modulos/cronograma.md).

## 0. Rediseño 2026-12-07: período libre, tipos y destinos

Pedido de Mati ([TRASPASO_SIGUIENTE_CHAT.md](TRASPASO_SIGUIENTE_CHAT.md)) y análisis de los formatos de clientes
(PGR del tío: matriz ENE…DIC; San Agustín: una fila por actividad con fecha, "Septiembre 2026 – Septiembre 2027").

1. **Período en vez de año**: `fecha_inicio`/`fecha_fin` (propuesta: 12 meses completos desde el mes actual,
   editable siempre, máx. 24 meses). Metas y cumplimientos por (año, mes). Cambiar el período no borra nada: lo que queda fuera se avisa y
   vuelve si se amplía.
2. **Tipo ≠ destino**. Tipo (`CHARLA`, `CAPACITACION`, `INSPECCION`, `PROTOCOLO`, `CHEQUEO`, `MEDIDA`, `OTRO`) dice
   qué es; destino dice dónde se registra: Registro de Actividad, Registro de Visita, Inspección Extintores,
   Checklist Vehículos, AST o Evidencia. El destino se propone por el tipo y el nombre; solo se ofrecen módulos
   habilitados para la empresa. Checklists configurables quedan fuera: JF Innova no los tiene.
3. **Un solo cierre genérico** (Evidencia) con texto de ayuda según el tipo, en vez de varias pantallas genéricas.
4. **Sin autocompletar configurable** (§3.2 queda descartado por ahora): el Registro de Actividad se abre con tipo y
   tema puestos, y queda vinculado al registro (`registro_id`) al finalizarlo. Los demás módulos siguen con
   "¿Quedó registrada?". Se elimina la columna `autocompletar`.
5. **Excel**: formato matriz (PGR) y formato filas (fecha programada o mes). Columnas opcionales TIPO y REGISTRO EN
   APP y período en el encabezado (FECHA INICIO / FECHA TÉRMINO). Encabezados por sinónimos; avisos de revisión en
   vez de rechazar. Asignar columnas a mano queda para después (los sinónimos cubren los dos formatos vistos; un
   PDF no se puede leer: pedir el Excel). Plantilla: [excel/PLANTILLA_PROGRAMA_TRABAJO.xlsx](excel/PLANTILLA_PROGRAMA_TRABAJO.xlsx).
6. **Permisos**: "Realizar" para todos; "Modificar" (actividad) y "Modificar programa" (Info) para admin. Un no
   admin solo puede anular sus registros (trigger). `updated_by` guarda quién modificó.
7. **Respuestas de Mati (2026-12-07)**: período de 12 meses completos; inspección sin módulo = check + evidencia
   (no Registro de Visita por defecto); historial de cambios (`cronograma_cambios`, por triggers); visibilidad por
   cliente se deja como está; habilitar solo `CRONOGRAMA_EMPRESAS` para JF Innova (no Checklist Vehículos).
8. **Grupos y subtareas** (pedido de Mati, 2026-12-07, para programas como el de San Agustín, donde cada medida de
   control junta varias acciones): la fila es un grupo (`es_grupo`, sin metas) y cada acción una subtarea
   (`tarea_padre_id`) con su tipo, registro, meses y cumplimientos. Un solo nivel; el % cuenta subtareas. Se separa
   por línea o por " / ", " + ", " ; " si lo que sigue empieza con una acción; en la vista previa se puede no separar.
   Migración `supabase_migration_cronograma_programas_v2.sql` (aplicada 2026-12-07). Alternativa descartada: pedir
   una fila por acción (pierde el vínculo con la medida y obliga a reescribir la IPER).
9. **Pendiente**: vincular un registro ya hecho (borrador finalizado desde Inicio).

---

## 1. Modelo en una frase

Un **cronograma** (o programa; el tío usa "PGR, Programa de Gestión de Riesgos") es el programa anual que JF
Innova ofrece a un **cliente** (ej. "Empresa Benji"). Lo ven y lo ejecutan las **empresas del sistema** que tienen
el módulo (hoy solo JF Innova). Tiene **tareas** (actividades); cada tarea tiene una **meta por mes** (X veces) y
se cumple con **registros de cumplimiento** (evidencia + comentario, o un registro hecho en un módulo).

```mermaid
erDiagram
    cronograma_clientes ||--o{ cronogramas : tiene
    empresas |o--o| cronograma_clientes : "se vincula si existe"
    cronogramas ||--o{ cronograma_accesos : "quién lo ve (opcional)"
    cronogramas ||--o{ cronograma_tareas : tiene
    cronograma_tareas ||--|{ cronograma_tarea_metas : "meta por mes"
    cronograma_tareas ||--o{ cronograma_cumplimientos : "se cumple con"
    cronogramas ||--o{ cronograma_importaciones : "cargas de Excel"
```

## 2. Quién ve qué

- **Cliente** (`cronograma_clientes`): el dueño de las tareas. Si existe como empresa del sistema (ej. "Laboratorio
  CIBA" ya existe en `empresas`), se vincula con `empresa_id`. Así, más adelante, el propio cliente podría ver su
  cumplimiento sin duplicar datos.
- **Quién lo ve** (decidido 2026-12-07): por defecto, **todas las empresas con el módulo** `CRONOGRAMA_EMPRESAS`
  ven **todos los programas activos**. El admin puede restringir un programa: elegir qué empresas lo ven y, si
  hiciera falta, qué personas dentro de una empresa.
  - `cronogramas.visibilidad = 'TODAS'` (por defecto) o `'RESTRINGIDA'`.
  - Si es `RESTRINGIDA`, se ve solo según `cronograma_accesos`: una fila con `empresa_id` y `usuario_id` nulo = toda
    esa empresa; con `usuario_id` = solo esa persona.
  - Hoy solo JF Innova tiene el módulo, pero la tabla queda desde el inicio para no rehacer nada después. La pantalla
    para restringir se hace en la fase 2 si es simple; si no, la tabla queda lista y se agrega la pantalla cuando haga
    falta.
- **Permisos** (decidido 2026-12-07): quien tiene **rol admin** crea y edita programas, carga el Excel y restringe
  accesos. Quien tiene el **módulo activo** ve los programas que le corresponden y cumple tareas.

## 3. Flujo

### 3.1 Admin

1. **Crear cronograma**: elegir el cliente (o crearlo; si existe en `empresas`, buscarlo y vincularlo), el año, un
   nombre y, opcionalmente, código, versión y "elaborado por" (como el encabezado del PGR). Visibilidad por defecto:
   todas las empresas con el módulo.
2. **Cargar Excel** (botón visible solo para admin dentro del módulo, en la app web/Android y en el dashboard):
   1. Elegir el archivo.
   2. **Vista previa**: tabla con lo reconocido por fila (tarea, tipo de cierre, módulo, metas de enero a diciembre) y
      los errores marcados (módulo desconocido, número inválido, fila sin nombre…). Nada se guarda todavía.
   3. **Confirmar** → se crean las tareas y sus metas, y se guarda el Excel original y un resumen en
      `cronograma_importaciones`.
3. **Editar a mano**: agregar, editar, desactivar o eliminar tareas y cambiar las metas de cualquier mes. Las tareas
   cargadas por Excel quedan con `origen = 'EXCEL'` y se editan igual que las manuales.
4. **Volver a cargar el Excel** sobre un cronograma con tareas: la vista previa muestra las diferencias (tareas
   nuevas, metas cambiadas, tareas que ya no vienen). Regla: **no se tocan los meses que ya tienen cumplimientos**,
   y una tarea con cumplimientos nunca se borra: se desactiva.
5. **Descargar plantilla**: botón que baja el Excel vacío con nuestro formato.

### 3.2 Configurar una tarea que abre un módulo (autocompletar)

Al crear o editar una tarea:

1. **Tipo de cierre**: `MODULO` (con un registro de un módulo que ya existe) o `EVIDENCIA` (**cierre general**:
   una foto o archivo y un comentario, para lo que no tiene módulo; idea de Mati, 2026-12-07). Regla: si la
   evidencia del Excel apunta a algo que la app todavía no tiene (ej. "Informe de Inspección" sin checklist
   creado), se usa `EVIDENCIA`. Cuando exista el módulo, el admin cambia el cierre de esa tarea.
2. Si es `MODULO`: elegir el **módulo**. Se listan los módulos habilitados para las empresas que verán el programa.
3. Se muestran los **campos que ese módulo permite autocompletar** (ej. inspección de buceo: centro, área,
   contratista; checklist configurable: qué checklist; extintores: área y centro). El admin marca cuáles quiere y
   con qué valor, y si el auditor puede cambiarlos o quedan fijos. Se guarda en `autocompletar_json`.
4. **Vista previa**: un resumen de cómo abrirá el módulo ("Abre Inspección de Buceo con centro X y área Y").

Alcance técnico: hoy los módulos se abren sin parámetros (`ModuleRegistry.screenBuilder(BuildContext)`), así que
**el autocompletar se agrega módulo por módulo**: cada módulo recibe un `prefill` opcional y declara qué campos
acepta. Los módulos que todavía no lo soporten abren en blanco y el vínculo con la tarea funciona igual. Se parte
por los módulos que use el primer Excel real. Abrir el formulario completo como vista previa desde el admin queda
para después (arriesga crear borradores de prueba).

### 3.3 Auditor (pantalla estilo Tickets)

1. **Inicio → Cronograma**: selector de mes (por defecto el actual) y un resumen arriba (programadas, realizadas,
   % del mes por cliente).
2. **Lista de tareas** en tarjetas con barra de avance ("Inspección extintores 1/3") y franja de color:
   cumplida (verde), en curso o con borrador (ámbar), pendiente (gris) y **atrasada** (rojo: el mes terminó sin
   cumplir). Dentro del mes no hay fecha límite. Una tarea atrasada **se puede seguir haciendo**; cómo cuenta en el
   % queda para la reunión (PREGUNTAS_REUNION #1).
   Filtros por cliente, estado y tipo de cierre.
3. **Detalle de la tarea**: meta del mes, lista de cumplimientos (quién, cuándo, archivo o registro con su número de
   informe) y la acción:
   - `EVIDENCIA` → **"Registrar evidencia"**: un formulario corto con una foto o archivo (cámara, galería o archivo;
     uno por registro) y un comentario. Cada registro suma 1. ¿Foto y comentario obligatorios los dos? Pregunta #19.
   - `MODULO` → **"Ir a <módulo>"**: abre el módulo con el autocompletar. Al finalizar ese registro, suma 1.
   - `MODULO` → **"Vincular un registro ya hecho"**: para cuando el auditor hizo la inspección sin pasar por la tarea.
     Muestra los registros finalizados de ese módulo en el mes que todavía no están vinculados a otra tarea.
4. Un cumplimiento se puede **anular** (autor o admin), con motivo; no se borra.

## 4. Formato del Excel (el mismo PGR del tío)

Análisis completo: [excel/ANALISIS_EXCEL.md](excel/ANALISIS_EXCEL.md). Decisión: **se carga el formato que el tío ya
usa**, sin inventar otro. La app busca en la hoja la fila con "ACTIVIDAD" y los meses ENE…DIC y lee:

| Columna del PGR | Se guarda como |
|---|---|
| N° | `numero` de la tarea |
| Actividad | `nombre` |
| Responsable | `responsable_texto` (es un cargo, ej. "Experto en Prevención de Riesgos") |
| Expuestos | `expuestos` |
| Evidencia | `evidencia_esperada`; además propone el tipo de cierre (ej. "Registro de Actividad" → módulo Registro de Actividad) |
| Fila `Planificado`, ENE…DIC | metas por mes (X veces; vacío = 0) |
| Fila `Realizado`, ENE…DIC | opcional: cumplimientos "importados" (por decidir, PREGUNTAS_REUNION #24) |
| Encabezado: código, versión, fecha, elaborado por | datos del cronograma |
| Columna nueva opcional **Módulo** | fija el cierre; si no viene, se usa lo propuesto por la Evidencia |

Para poder cargarla, la planilla debe tener los nombres como **texto** (sin fórmulas a otra hoja) y una actividad por
par de filas. La plantilla descargable es el mismo PGR limpio. Si un archivo trae varias hojas PGR, la vista previa
pide elegir cuál.

Validación: **una sola regla para la app y el dashboard**. Cada uno lee el Excel en su lado (Dart y TypeScript) y
manda las filas a una función de Supabase `cronograma_importar(cronograma_id, filas jsonb, solo_validar bool)` que
valida y guarda en una transacción. Con `solo_validar = true` devuelve la vista previa sin escribir. Así no hay dos
validaciones distintas que se desalineen.

## 5. Cómo se verifica que se hizo

- **Archivo**: el cumplimiento es el archivo subido (Supabase Storage), con usuario y fecha.
- **Módulo**: el cumplimiento apunta al **id del registro del módulo** (`registro_id` + `modulo_key`). No se deduce
  por empresa ni por fecha, así que no importa con qué `empresa_id` quede guardada la inspección.
- Cuenta solo cuando el registro está **finalizado**. Un borrador deja la tarea "en curso".
- Un registro sirve para **una sola tarea y un solo mes** (índice único sobre `registro_id`).
- Si el registro se elimina (borrado lógico), su cumplimiento queda anulado.

## 6. Sin conexión: qué funciona y qué no

Todos los módulos crean el id de su registro en el teléfono (UUID), así que es el mismo en SQLite y en Supabase. Eso
permite crear el vínculo tarea → registro sin conexión y subirlo después.

| Acción | ¿Sin conexión? | Cómo |
|---|---|---|
| Crear cronograma, cargar Excel, editar tareas | No | Solo admin, online. |
| Ver las tareas del mes | Sí, solo lectura | Se guarda una copia local al abrir el módulo con internet (como los maestros). Muestra "actualizado el …". |
| Cerrar una tarea de tipo `MODULO` | **Sí** | Ver los casos de abajo. |
| Cerrar una tarea de tipo `EVIDENCIA` | No, en la primera versión | Pide internet con un mensaje claro. Ponerla en cola es la fase 5. |
| Ver el % de cumplimiento | Con la copia local | Puede no incluir lo que hicieron otros auditores desde la última actualización. |

Casos de una tarea `MODULO` hecha sin conexión:

1. **Abre el módulo desde la tarea sin conexión** → se guarda en SQLite un cumplimiento pendiente (`tarea_id`, año,
   mes, `modulo_key`, `registro_id`, usuario, fecha, `subido = 0`).
2. **Lo deja en borrador** → la tarea se ve "en curso" en ese teléfono; no suma.
3. **Lo finaliza sin conexión** → en ese teléfono la tarea suma 1 de inmediato (marcada "por sincronizar").
4. **Sincroniza** → `SyncService` sube primero el registro del módulo (como hoy) y después el cumplimiento. Si el
   registro todavía no subió, el cumplimiento espera al siguiente sync.
5. **Mes que cuenta**: el de la tarea desde la que se abrió, no el día en que sincronizó. Finalizó el 30-nov y
   sincronizó el 2-dic → cuenta para noviembre.
6. **Dos auditores cumplen la misma meta sin conexión** → se guardan los dos; el % por tarea tiene tope de 100% y el
   extra se ve como "+1".
7. **El admin edita o borra la tarea mientras alguien está sin conexión** → el cumplimiento se sube igual y queda
   asociado a la tarea desactivada; nunca se pierde lo hecho.
8. **Hizo el módulo sin pasar por la tarea** → no suma solo; se usa "Vincular un registro ya hecho" (§3.3), que sí
   necesita conexión.
9. **Nunca abrió el cronograma con internet** → no hay copia local; se muestra que hace falta conexión una vez.

## 7. Tablas propuestas (Supabase)

> 2026-12-07: escritas en `supabase_migration_cronograma_programas_v1.sql` (pendiente de aplicar). La carga del Excel
> se hace desde la app en pasos (no con una función `cronograma_importar`); si falla a mitad, lo creado se elimina (lógico).

Nuevas y simples. Las 15 tablas actuales están vacías (§8). Todo con RLS; los scripts se hacen con la skill
`migracion-supabase`, sin ejecutar nada sin OK.

1. `cronograma_clientes` (se puede reutilizar `cronograma_clientes_empresas` agregándole la columna):
   `id`, `nombre`, `rut`, `empresa_id` (nullable, FK `empresas`), `activo`, fechas.
2. `cronogramas`: `id`, `cliente_id`, `anio`, `nombre`, `codigo`, `version`, `fecha_documento`, `elaborado_por`,
   `visibilidad` (`TODAS` | `RESTRINGIDA`), `activo`, `eliminado`, `created_by`, fechas.
   Único (`cliente_id`, `anio`, `nombre`).
2b. `cronograma_accesos`: `id`, `cronograma_id`, `empresa_id`, `usuario_id` (nullable = toda la empresa), `activo`,
   `created_by`, fechas. Solo se usa con `visibilidad = 'RESTRINGIDA'`.
3. `cronograma_tareas`: `id`, `cronograma_id`, `numero`, `nombre`, `descripcion`, `responsable_texto`, `expuestos`,
   `evidencia_esperada`, `tipo_cierre` (`EVIDENCIA` | `MODULO`),
   `modulo_key`, `autocompletar_json`, `responsable_usuario_id` (nullable, para después), `orden`,
   `origen` (`EXCEL` | `MANUAL`), `importacion_id`, `activo`, `eliminado`, fechas.
4. `cronograma_tarea_metas`: `tarea_id`, `mes` (1–12), `veces` (≥ 0). Único (`tarea_id`, `mes`). Una fila por mes, y
   no 12 columnas, para que el dashboard pueda sumar y filtrar sin transformar.
5. `cronograma_cumplimientos`: `id` (UUID creado en el teléfono), `tarea_id`, `anio`, `mes`, `usuario_id`,
   `realizado_at`, `tipo` (`EVIDENCIA` | `MODULO`), `comentario`, `archivo_path`, `archivo_mime`, `modulo_key`, `registro_id`,
   `estado` (`VALIDO` | `ANULADO`), `motivo_anulacion`, `origen` (`DESDE_TAREA` | `VINCULADO` | `IMPORTADO`),
   `fuera_de_plazo` (bool), fechas.
   Único parcial sobre `registro_id` cuando no es nulo.
6. `cronograma_importaciones`: `id`, `cronograma_id`, `archivo_nombre`, `archivo_path` (Excel original en
   Storage), `filas_ok`, `filas_error`, `resumen_json`, `usuario_id`, `created_at`.

SQLite: copia local de lectura de cronogramas, tareas, metas y cumplimientos del año, más los cumplimientos
pendientes con `subido`. La migración va en `onUpgrade` y sube `_dbVersion`.

Estados y claves nuevas (`EVIDENCIA`, `MODULO`, `VALIDO`, `ANULADO`, `EXCEL`, `MANUAL`…) van al
[glosario](../../../glosario.md) con el mismo valor en Supabase y en el código.

## 8. Qué pasa con lo que existe

- **Datos**: no hay datos reales (2026-12-07: 1 cliente "Prueba", 1 plan, 0 tareas, 0 historial). Se puede cambiar
  libremente.
- **Tablas viejas**: se dejan de usar y se eliminan al final (fase 6), con OK.
- **Código**: se reutilizan la entrada de los módulos (`CRONOGRAMA_EMPRESAS` y `CRONOGRAMA_PLANTILLAS`), el CRUD de
  clientes y el patrón de pantallas. Las pantallas de plantillas, asignaciones, frecuencias, grupos y toma se
  reemplazan.
- **`empresa_modulos`**: hoy el módulo está habilitado en 7 empresas (Aquachile, Hidroser, JF Innova, Laboratorio
  CIBA, M&S, Servimaf y Vaxxinnova), al parecer por copias. Al publicar, dejarlo solo en las que corresponda (por
  definir; ver §10).

## 9. Fases

| Fase | Qué | Depende de |
|---|---|---|
| 0 | Revisar el Excel real, cerrar el formato y generar la plantilla descargable. | Excel en [excel/](excel/) |
| 1 | SQL: tablas, RLS, Storage y la función `cronograma_importar`. | Fase 0 + OK para ejecutar |
| 2 | Admin en la app: clientes (con vínculo a `empresas`), crear cronograma, cargar Excel con vista previa, editar tareas y metas. | Fase 1 |
| 3 | Auditor: lista del mes estilo Tickets, detalle, cierre `EVIDENCIA` (online), cierre `MODULO` desde la tarea y vinculando, copia local y cumplimiento pendiente en sync. | Fase 2 |
| 4 | Autocompletar: `prefill` módulo por módulo, partiendo por los del primer Excel. | Fase 3 |
| 5 | Cola sin conexión para el cierre `EVIDENCIA`; % de cumplimiento más completo en la app. | Fase 3 |
| 6 | Dashboard ([DASHBOARD.md](DASHBOARD.md)); limpieza de tablas viejas y de `empresa_modulos`. | Fase 3 |
| Después | Responsables por tarea, notificaciones, vínculo con Tickets. | Pedido |

## 10. Preguntas abiertas

Las preguntas de negocio para el tío están en [PREGUNTAS_REUNION.md](PREGUNTAS_REUNION.md) (reunión del 2026-12-08).

Respondidas el 2026-12-07:

1. Formato del Excel → es el PGR del tío; se carga ese mismo formato (§4).
2. Empresas con el módulo → **solo JF Innova** por ahora. CIBA era solo un ejemplo.
3. Clientes → el tío ofrece el programa como servicio a empresas. Para el prototipo se usa un cliente de ejemplo,
   **"Empresa Benji"** (solo ejemplo, no es real).
4. Permisos → rol admin crea y edita; módulo activo cumple tareas; por defecto se ven todos los programas activos,
   con restricción opcional por empresa y por persona (§2).
5. Mes sin cumplir → queda **atrasada** y se puede seguir haciendo; cómo cuenta en el %, en la reunión.
