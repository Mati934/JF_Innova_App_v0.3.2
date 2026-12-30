# Changelog

> Registro de cambios funcionales por fecha (más reciente arriba). Reconstruido el
> 2026-10-22 desde el historial de git, `pubspec.yaml` y `docs/planificacion/`.
> Desde esa fecha se mantiene con la skill `documentar-app`.
> Formato: `## AAAA-MM-DD` + líneas `- [Módulo] qué cambió para el usuario`.

## 2026-12-30

- [App] Versión 0.8.4+71 subida a Firebase App Distribution (ahora-si-solo-yo, solo prueba de Mati) y a App Store Connect por Codemagic.
- [Lavado de redes] Módulo nuevo, por ahora solo en Servimaf y JF Innova para probar: ficha diaria con personal, redes lavadas, m² calculados y firmas del servicio y del centro. Cada red nueva sale igual a la anterior y solo pide jaula y código. La hora de ingreso se pone sola al abrir y la de salida al finalizar. Al terminar crea un PDF de una hoja (LR-NNNN) para compartir. Funciona sin señal.
- [Historial] Lavado de redes estrena una tarjeta más simple, con los m² en grande y botones para ver y compartir el PDF. Los demás módulos siguen igual.
- [Historial] La tarjeta de Lavado de redes dice cuántas redes de cada tipo se lavaron y con qué ("2 peceras con disco"), separa mejor sus partes y ya no muestra la empresa.
- [Lavado de redes] PDF nuevo: agrupa por trabajo ("Red pecera, lavada con disco") y debajo pone solo jaula y código, como la planilla en papel. La hoja termina donde termina el contenido. El número del papel se llama ahora "N° de planilla".

## 2026-12-28

- [App] Versión 0.8.3+70 subida a Firebase App Distribution (testeo-yashin). Incluye lo de la 0.8.2, que ese grupo no había recibido.
- [Programa de trabajo] **Crear un programa** ahora son 3 pasos (cliente, fechas, actividades), con Excel o a mano, y nada se guarda hasta el final: cancelar ya no deja un programa vacío. Con Excel, la app muestra primero las actividades dudosas y por qué, y se corrigen antes de cargar (antes había que cargar y modificar una por una). Avisa cuando el Excel no dice las fechas y el año es una suposición.
- [Programa de trabajo] Agregar una actividad son tres preguntas (qué se hace, cada cuánto, cómo se registra); parte en Mensual y el tipo se propone solo. "Evidencia" se llama ahora "Foto o archivo" en la app; en el Excel se sigue escribiendo igual.
- [Programa de trabajo] El programa de cada cliente ya no se ve mes a mes: la pestaña **Por hacer** muestra las atrasadas (una tarjeta por actividad, con los meses que faltan), lo que toca ahora con su plazo, lo que viene y lo hecho este mes. **Actividades** (antes "Período") lista todas con buscador y una frase de avance en vez de cuadritos por mes. El gráfico por mes pasó a Info y los meses de cada actividad se ven en su ficha, ahora con la leyenda de colores.
- [Programa de trabajo] En la lista, cada programa dice cuántas actividades tiene atrasadas y cuántas por hacer ahora, en vez de la tira de meses. "Atrasadas" cuenta actividades: antes una actividad con 3 meses sin hacer contaba 3. El % no cambia.

## 2026-12-17

- [App] Versión 0.8.2+69 subida a Firebase App Distribution (ahora-si-solo-yo, solo prueba de Mati).
- [Inspección] Si una pregunta tiene un **ticket abierto** en la misma embarcación, la tarjeta lo muestra ("Ticket abierto · TCK-… · desde 12 nov"), también sin internet. Si ahora **cumple** y el auditor agrega una foto, el ticket se **subsana con esa inspección** al sincronizar y pasa a revisión del administrador (no se cierra solo). Sin foto el ticket sigue abierto; se puede apagar con "Subsanar el ticket". Si vuelve a no cumplir, se avisa que se suma al mismo ticket. Requiere `supabase_migration_tickets_subsanar_en_inspeccion_v1.sql` (aplicada 2026-12-17).
- [Tickets] Un ítem subsanado desde una inspección se ve como "Subsanado en inspección" y el historial muestra "Subsanó en inspección (envió a revisión)". La base guarda cómo se subsanó (`subsanado_via`: `TICKET` o `INSPECCION`).
- [Dashboard] Distingue lo subsanado en inspección: "· N en inspección" junto a las observaciones corregidas y la etapa "Subsanados en inspección" en Profesionales.
- [Programa de trabajo] Se escondió la tarjeta vieja "Plantillas Cronograma" (`CRONOGRAMA_PLANTILLAS`), que reemplazó Programa de trabajo y confundía. La veían los superadmin.

## 2026-12-15

- [Inspección] Cada foto con observación (buceo y embarcación; no en Searov) pide su **criticidad**: Tolerable, Moderado, Importante o Intolerable. Es obligatoria para finalizar y sale en el PDF junto a la foto. Resta del % de cumplimiento 0,5 / 1 / 1,5 / 2 puntos, con un máximo de 10 entre todas, y si las preguntas daban 80 % o más no lo baja de 80. El resultado de la pauta y el estado de la faena no cambian. PDF v0.2.5. Requiere `supabase_migration_fotos_observacion_criticidad_v1.sql` (aplicada 2026-12-15).

## 2026-12-11

- [Programa de trabajo] Las actividades **diarias** se siguen por día: en el mes en curso la tarjeta muestra "Hoy 0/1" ("Hecha hoy", "Pendiente hoy" o "Hoy no corresponde") y cuántos días lleva ("14 de 22 días"), y al día siguiente vuelve a pendientes. La ficha muestra los días del mes marcados. En el % del programa siguen pesando como 1 vez al mes, cumplida según los días hechos (antes bastaba 1 registro en el mes). En cada actividad diaria se elige qué días corresponden: lunes a viernes (por defecto), lunes a sábado o todos los días (`supabase_migration_cronograma_programas_v4.sql`, aplicada 2026-12-11).
- [Programa de trabajo] Las **semanales** cuentan 1 por semana (días 1–7, 8–14, 15–21, 22 a fin de mes) y las **quincenales** 1 por quincena: dos registros en la misma semana ya no cubren otra. En el mes en curso se ve "Pendiente esta semana · 2 de 4 semanas".
- [Programa de trabajo] El aviso "actividades pendientes este mes" cuenta actividades, no veces.

## 2026-12-10

- [Programa de trabajo] La ficha de una actividad (y la de un grupo) muestra el detalle ordenado en una sección "Dónde aplica": las áreas como fichas y los peligros como lista, acortadas con "Ver todo". Antes todo el texto ("Áreas (14): … · Peligros: …") salía en una sola etiqueta difícil de leer.

## 2026-12-09

- [Programa de trabajo] La tarjeta abre el módulo nuevo de programas de trabajo también en el APK release (antes solo en `flutter run`); la pantalla vieja de la 0.7.10 ya no se abre. Llegará a los usuarios con la próxima versión publicada.
- [Programa de trabajo] Cada actividad tiene **frecuencia** (Diaria, Semanal, Quincenal, Mensual, Bimestral, Trimestral, Cuatrimestral, Semestral, Anual, Una vez) y la app genera sola los meses que tocan. En el formulario reemplaza a los atajos "Todos los meses / Cada 3 / Cada 6" ("¿Cada cuánto se hace?"; tocar un mes a mano la deja en "Elegir meses"). **Diaria se registra 1 vez al mes** (la revisión de los registros diarios del mes) para que lo diario no se coma el % del programa. La ficha, la lista del mes y la vista previa del Excel muestran la frecuencia. Requiere `supabase_migration_cronograma_programas_v3.sql` (aplicada 2026-12-09).
- [Programa de trabajo] El Excel acepta la columna **FRECUENCIA** (también "Cada 3 meses", "1 vez al año", "Permanente"…), con MES o FECHA PROGRAMADA como mes de inicio; las metas se generan en todo el período aunque dure más de 12 meses.
- [Programa de trabajo] Se puede cargar una **matriz IPER** tal cual (columna MEDIDA DE CONTROL), agregándole solo REGISTRO EN APP y FRECUENCIA (una línea por medida; sin frecuencia queda Mensual). Al cargar, la app analiza el Excel y ofrece **3 formas**: una actividad por medida (sin repetir), lo mismo agrupado por tipo, o como está el Excel (una fila = un grupo), con lo que deja cada una, por qué y cuál recomienda. Las subtareas de un grupo pueden tener frecuencias distintas.
- [Programa de trabajo] IPER de San Agustín con las 2 columnas para la app agregadas al original (archivo de cliente, fuera de git).
- [Programa de trabajo] Excel listo para cargar el programa de San Agustín (sept 2026–oct 2027): 16 actividades del programa de formación y 28 medidas de control de la IPER con frecuencia propuesta (archivo de cliente, fuera de git).

- [Administración] Datos maestros: crear, editar y eliminar centros, contratistas y embarcaciones va directo al servidor, y al abrir la pestaña la lista se actualiza desde el servidor (antes quedaba la lista vieja del teléfono hasta el siguiente sync). Antes de guardar avisa si ya existe (mismo nombre en la misma área o contratista, RUT o matrícula repetidos) y muestra nombres parecidos. Sin conexión se guarda en el teléfono como "Sin subir"; eliminar necesita conexión. Al eliminar un contratista avisa cuántas embarcaciones se borran con él.
- [Sincronización] Un centro, contratista o embarcación creado sin conexión que ya existía en el servidor (lo agregó otra persona) ya no queda trabado con "Registro duplicado": el teléfono se queda con el del servidor y le pasa lo que apuntaba al registro local. Caso real: "Servimar I" en SERVIMAR.
- [Administración] Datos maestros con la interfaz nueva: pestañas Centros/Contratistas/Embarcaciones, buscador y lista directa (tocar para editar), botón para agregar, estado de actualización y deslizar para actualizar.
- [App] Versión 0.8.1+68 subida a Firebase App Distribution (testeo-yashin, lanzamiento) y build iOS por Codemagic: filtros de Tickets e Historial por pauta de embarcación y tipo de informe.

## 2026-12-08

- [Tickets] Filtro **Origen** separa embarcación por pauta (todas, Original, Seguridad, Habitabilidad) y nuevo filtro **Tipo de informe** (Inicial, Consecutiva, Pre zarpe). Confirmado: las pautas y el pre zarpe generan tickets automáticos igual que la embarcación original.
- [Historial] El filtro **Tipo** separa embarcación por pauta y hay un filtro nuevo **Tipo de informe** (Inicial, Consecutiva, Pre zarpe). Verificado: `supabase_migration_historial_pre_zarpe_v1.sql` ya estaba aplicada, así que el historial en línea muestra pre zarpe y pauta.
- [Inspección] Confirmado: Original, Seguridad, Habitabilidad (y pre zarpe) comparten el correlativo de embarcación de cada empresa y siguen desde el último número de embarcación.
- [App] Versión 0.8.0+67 subida a Firebase App Distribution (testeo-yashin, lanzamiento) y build iOS por Codemagic. El Cronograma nuevo (programas de trabajo) queda oculto en la versión publicada: la tarjeta abre la pantalla de la 0.7.10.
- [Inspección] Formulario con la interfaz nueva (la de Turno y "Nueva inspección"): cuadrilla, datos del informe, personal del centro, supervisor del contratista, compresores, estado de faena, verificaciones críticas, observaciones, fotos, firmas y botón Finalizar. Las tarjetas de preguntas no cambian. Agregar integrante valida RUT y nombre y avisa si lo encontró en registros anteriores. El recuadro de estado de faena ahora muestra el mismo estado que queda en el informe (antes no consideraba los hallazgos intolerables) y dice por qué. "Naviera" pasa a llamarse "Contratista" en Nueva inspección. Se guardan los mismos datos que antes.
- [Programa de trabajo] El grupo se distingue más de sus subtareas (cabecera teñida con barra de avance, subtareas con sangría y línea guía) y al tocar una tarjeta se achica apenas y se tiñe del color de su estado.
- [Inspección] Con el **puerto cerrado** la faena ya no queda Habilitada ni Suspendida: queda **No aplica** (pantalla, PDF v0.2.4 en gris y `estado_faena`), también en pre zarpe. Las actividades con puerto cerrado quedan solo Pre inspección, Sin actividad y Otras labores.
- [Inspección] Nuevas pautas de embarcación **Seguridad** (34 preguntas, 7 áreas) y **Habitabilidad** (24 preguntas, 4 áreas), de las hojas "Lista de chequeo" del Excel del cliente. Se eligen en "Nueva inspección" como "Embarcación · Seguridad" / "Embarcación · Habitabilidad"; mismo PDF de embarcación (v0.2.3) con un resultado ponderado: pesos 1-2-3-4 por criticidad (Tolerable, Moderado/Importante, Alto, Intolerable), umbral 80 %. Resultado: **Cumple conforme**, **Cumple con observaciones** o **No cumple** (un Intolerable o menos de 80 %). La criticidad de cada pregunta es fija (se ve al marcar No cumple, no se edita). No se puede finalizar si todo queda en No aplica. Nueva criticidad `Importante` (equivale a Alto en tickets). Migración `supabase_migration_pautas_embarcacion_v1.sql` aplicada el 2026-12-08. Detalle: `docs/planificacion/02_en_progreso/embarcaciones/PESOS_Y_RESULTADO.md`.
- [Historial] La tarjeta muestra la pauta ("EMBARCACION · SEGURIDAD") y el chip PRE ZARPE también en el historial en línea, con `supabase_migration_historial_pre_zarpe_v1.sql`.
- [Inspección] Nuevo tipo de informe **Pre zarpe** (junto a Inicial y Consecutiva) en buceo y embarcación: va sin centro (si se había elegido uno, se quita) y el servicio queda siempre "Servicio Habilitado" (pantalla, PDF e historial local). Se guarda el área elegida. PDF de inspección v0.2.2. Migración `supabase_migration_pre_zarpe_v1.sql` aplicada el 2026-12-08.
- [Inspección] Pantalla "Nueva inspección" rehecha con el estilo de Turno: listas con buscador, secciones Puerto → Inspección → Ubicación → Servicio, nombres legibles ("Inspección de buceo", "Embarcación · Original", "Pre inspección"…) en vez de códigos, y aviso cuando el servicio no tiene embarcaciones.
- [Inspección] Arreglado: al guardar o finalizar una inspección se perdía "puerto abierto" (y la observación de puerto cerrado), y subía como puerto cerrado. Las inspecciones anteriores quedaron así en Supabase (872 de 905 de buceo y 87 de 92 de embarcación con `puerto_abierto = false`); no se corrigieron.
- [Docs] Guía `docs/ACTUALIZAR_INTERFAZ.md` (estilo actual de pantallas) y carpeta `docs/planificacion/02_en_progreso/embarcaciones/` (pautas Seguridad y Habitabilidad, pesos y resultado para revisar con el tío).

## 2026-12-07

- [Programa de trabajo] Actividades agrupadas: una fila del Excel con varias acciones (como las medidas de control de la matriz IPER, una por línea) se carga como un grupo con una subtarea por acción, cada una con su tipo, su registro y sus meses. En Mes las subtareas van juntas en la tarjeta de su grupo y en Período bajo su encabezado; el % cuenta las subtareas. El admin también puede crear grupos, agregarles subtareas y mover actividades a un grupo. El Excel de ejemplo trae una fila así. Migración `supabase_migration_cronograma_programas_v2.sql` aplicada el 2026-12-07. Sin publicar.
- [Programa de trabajo] El módulo Cronograma se llama ahora **Programa de trabajo**. Cada programa tiene un período libre (por defecto hoy → un año, editable después con "Modificar programa", máximo 24 meses) en vez de un año calendario. Cada actividad tiene un tipo (charla, capacitación, inspección, protocolo, chequeo, medida, otro) y un lugar donde se registra (Registro de Actividad, Registro de Visita, Inspección Extintores, Checklist Vehículos, AST o evidencia), propuestos solos. "Realizar" para todos y "Modificar" para admin. Charlas y capacitaciones abren el Registro de Actividad con tipo y tema puestos y quedan vinculadas al registro al finalizarlo. Las actividades de meses pasados se muestran "Atrasada" y se pueden hacer igual. El Excel acepta el formato matriz (PGR) y uno de una fila por actividad con fecha, columnas opcionales TIPO y REGISTRO EN APP y período en el encabezado, con avisos de revisión. Nueva plantilla Excel para clientes. Migración v1 reescrita y aplicada en Supabase el 2026-12-07. Sin publicar.
- [Programa de trabajo] Ajustes tras la revisión con Mati: el período propuesto son 12 meses completos desde el mes actual; una inspección sin módulo propio se cierra marcando "Se realizó" y adjuntando foto o archivo; nuevo "Historial de cambios" en Info (qué se modificó, quién y cuándo); solo el admin de una empresa con el módulo (o el superadmin) administra programas.
- [Cronograma] El módulo deja de ser prototipo: programas de trabajo guardados en Supabase (crear por cliente y año, cargar el Excel PGR real eligiendo el archivo, editar actividades y elegir si se cumplen con un módulo o con evidencia, registrar evidencia con foto/archivo y comentario, anular registros, eliminar programas con confirmación y borrado lógico). Pestaña Info con todos los datos del programa. Requiere aplicar `supabase_migration_cronograma_programas_v1.sql`. Sin publicar.
- [Cronograma] Nuevo plan en `docs/planificacion/02_en_progreso/cronograma/` (Excel PGR del tío, metas mensuales, cierre por archivo o módulo). Prototipo de pantallas en memoria (parte vacío; crear programa, cargar Excel simulado, registrar evidencia con foto y comentario); la tarjeta Cronograma abre el prototipo (no publicar así).

## 2026-12-05

- [App] Versión 0.7.10+66 subida a Firebase App Distribution (testeo-yashin, lanzamiento).
- [Tickets] Arreglado el error "No se pudieron cargar los tickets: Bad Request (400)" al entrar a Tickets.
  Pasaba con más de ~520 tickets (había 549): la app pedía los ítems de todos los tickets en una sola
  consulta y Supabase la rechazaba por larga. Ahora se piden en lotes de 100.

## 2026-11-29

- [App] Versión 0.7.9+65 subida a Firebase App Distribution (testeo-yashin). Pendiente: grupo lanzamiento.
- [Inspección] Fotos con observación con continuidad: en cada foto se puede vincular una observación pendiente
  de inspecciones anteriores de la misma embarcación (también offline); si se escribe algo muy parecido, la app
  la muestra y pide vincularla si es la misma; si se olvida, el sync la vincula solo con texto casi idéntico.
  Así la misma observación repetida días seguidos queda en un solo ticket. Base local v70. Script
  `supabase_migration_tickets_fotos_observacion_v1.sql` ejecutado el 2026-11-29.

- [Tickets] Los hallazgos de AST generan tickets (origen AST). Un ticket por hallazgo real: si se repite en
  otro AST se suma como ocurrencia al mismo ticket. Desde AST finalizados el 2026-08-31 en adelante.
- [AST] "Repetir hallazgo pendiente" y "¿Es un hallazgo pendiente? Vincular" para marcar que un hallazgo es
  el mismo de un AST anterior del servicio (también offline). Si se escribe algo muy parecido sin vincular,
  la app muestra el anterior y pide vincularlo si es el mismo. Si se olvida, el sync lo vincula solo cuando
  el título es casi idéntico. Base local v69.
- [Tickets] La lista distingue el origen con una franja de color (AST cian, inspección azul, solicitud gris)
  y la tarjeta muestra más datos para identificar el hallazgo: N° de informe/AST, servicio, embarcación,
  centro, foto en miniatura y cuántas veces se detectó. Filtro "Origen" con opción AST.
- [Turno] Las fechas de ingreso y salida se pueden elegir libremente (siguen saliendo automáticas: hoy y
  +13 días). Solo avisa si el ingreso es futuro o se cruza con el turno anterior.
- [Turno] Cierre de turno con PDF oculto hasta su publicación.
- [Supabase] Ejecutados el 2026-11-29: `supabase_migration_turno_v4.sql` (check de egreso sin tope),
  `supabase_migration_tickets_ast_v1.sql` (columnas, checks e índices de tickets AST) y
  `supabase_fix_tickets_ast_historicos_v1.sql` (60 tickets AST, 66 ítems, 6 repeticiones, 218 AST marcados).
- [Dashboard] Los tickets se separan por tipo (Buceo, Embarcación, AST, Solicitud): tarjeta, explorador con
  filtro "Tipo" y tabla por tipo, listado con el detalle del hallazgo AST (servicio, embarcación, centro, AST de
  la última detección, veces detectado y PDF) e informes semanal, mensual y ejecutivo (repo del dashboard, sin commit).

## 2026-11-25

- [Turno] Cierre de turno (en pruebas): desde "Mis turnos" (o "⋯" en el turno activo) se arma el cierre con los
  datos de la app (folios, resumen, tickets del turno, actividades por centro, faenas suspendidas, informes con
  observaciones, hallazgos Intolerables, directorio) y se completa lo manual (puertos cerrados, bitácora, EPP/Cil.).
  Todo editable; genera un PDF propio (v0.1.0) que se ve desde el turno. Base local v68.
- [Turno] Migración Supabase v3 ejecutada: tablas `turno_cierres` y `contratista_contactos` con RLS.
- [Turno] El área del primer turno se propone desde la última inspección o AST guardada en el teléfono.

- [Turno] Nuevo diseño de "Registrar ingreso": tarjetas de fecha Ingreso → Salida, listas de área y centro con
  el selector nuevo y respeto del borde inferior del teléfono (SafeArea). La salida estimada sale automática
  (14 días) pero se puede acortar para un turno extra. Se quitaron "Ingreso extraordinario" y la observación
  del ingreso.
- [Turno] Nuevo diseño de la tarjeta del turno activo (regla de días, cuánto falta, fechas en tarjetitas) y
  eliminar pasa a "⋯ → Opciones del turno", con confirmación que muestra el turno que se borra.
- [Turno] Migración Supabase v2 ejecutada: la salida estimada acepta entre el ingreso e ingreso + 13.

## 2026-11-24

- [Turno] Módulo nuevo (AquaChile y Servimaf): el auditor registra su
  ingreso (área, centro opcional), ve su turno activo ("Día X de 14", salida estimada) y confirma la salida con la
  fecha real, aunque sea días después. "Mis turnos" muestra los anteriores. Aviso en Inicio con el turno activo o
  "Confirma tu salida" si ya pasó el día 14. Base local v67.
- [Turno] Migración Supabase ejecutada: tabla `turnos` creada y módulo habilitado para AquaChile y Servimaf.
- [Inspección] Al elegir la embarcación vuelven a salir solo las del servicio contratista elegido (como antes
  del 2026-11-17). En AST se mantiene la lista con todas.
- [Registro de actividad] El centro tiene "Otro (especificar)" para escribir un centro que no está en la
  lista, igual que el área. El PDF ya no dice "Sin relator" bajo Asistentes / Oyentes (las HH siguen
  siendo solo de los oyentes).

## 2026-11-23

- [Registro de actividad] Las HH del formulario y del PDF cuentan solo a los oyentes (sin el relator).
  El PDF ya no dice "Día de la actividad". Se puede elegir una empresa contratista (opcional), que sale en
  el PDF como "Servicio". PDF v0.1.5.
- [Tickets] Al finalizar un ticket hay que escribir un comentario de cierre, que ve quien lo revisa.
  El ticket ya no se finaliza solo al subsanar la última observación: se pulsa "Finalizar".
- [Tickets] La tarjeta del listado muestra el texto del no cumple, sin tener que entrar al ticket.
  Filtros nuevos: Plazo (vencido, vence pronto, al día) y Responsable (tomados por mí).
- [Historial] El filtro Tipo incluye todos los tipos de informe (antes solo Inspección y Visita Técnica).
  Los filtros de Área y Contratista funcionan (antes nunca encontraban nada). Los informes guardados en el
  teléfono respetan los filtros y ya no aparecen los eliminados. Cada filtro ofrece solo valores con informes.
- [Administración] El buscador encuentra un RUT escrito con o sin puntos y guion.

## 2026-11-18

- [Registro de inmersiones] Módulo nuevo para AquaChile: una fila por buzo con cargo, si buceó, profundidad
  máxima, desde–hasta (una inmersión por defecto, se pueden agregar más), nota y fotos opcionales. Se ofrece al
  finalizar la inspección de buceo o desde su tarjeta en Inicio, y funciona sin señal. Si un buzo supera la
  profundidad autorizada, la app pregunta si se marca en rojo. Número propio `RI-NNNN` y PDF v0.1.0 con el N° de
  la inspección. Aparece en borradores e Historial.
- [App] Base local v65 (tablas del registro de inmersiones).
- [Registro de inmersiones] Migración Supabase ejecutada: tablas, número `RI-NNNN`, baja en cascada, permisos,
  entrada en el Historial y módulo habilitado para AquaChile. Falta probar en el teléfono y publicar la versión.
- [Registro de inmersiones] "Nuevo registro" en la pantalla del módulo: pregunta si se vincula a una inspección de
  buceo (carga sus buzos) o se hace sin inspección. Un borrador sin inspección se puede vincular después. PDF v0.1.1.
  Requiere ejecutar `supabase_migration_registro_inmersiones_v2_sin_inspeccion.sql` (ejecutado en Supabase el 2026-11-18).
- [App] Base local v66 (`actividad_id` opcional en el registro de inmersiones).
- [Registro de inmersiones] PDF v0.1.2: datos generales sin rejilla, franja de resumen (personas, bucearon,
  profundidad máxima, cuántos superaron la autorizada) y una ficha por persona con sus fotos al lado; el RUT ya no
  alarga las filas. Formulario: centro y contratista en listas desplegables (el contratista también escrito a mano),
  agregar persona por RUT con autocompletado como en la cuadrilla, horas de borde a borde, equipo ordenado
  (profundímetro marca y serie, serie del registrador) y botones que ya no quedan bajo la barra de Android.

## 2026-11-08

- [Toda la app] Las cajas de texto se sueltan al tocar fuera de ellas o al
  desplazar la pantalla con el dedo (en Android/iOS antes no se soltaban). Ya no
  hay que cerrar una observación para salir de ella, y la pantalla deja de
  volver a la caja de más arriba cuando uno está más abajo.
- [Equipamiento de buceo] Los campos de compresores y buzos ya no pierden el
  cursor ni lo escrito cuando la pantalla se redibuja.

## 2026-10-29

- [Inspección Searov] Buceo sin "Estado final de faena", sin verificaciones
  críticas IV–VIII y sin registro fotográfico complementario (no están en el
  formato de Searov). PDF v0.1.1: el checklist muestra una sola columna
  "Estado" (Cumple / No cumple / N/A) en vez de tres columnas marcadas con X.
- [Inspección Searov] PDF v0.3.0: fotos de cada pregunta solo en el checklist y
  más grandes (el anexo final queda con fotos con observación y galería general);
  estado como píldora de color; firmas lado a lado con línea y nombre debajo;
  tabla de compresores en buceo.
- [Inspección Searov] PDF v0.2.0: checklist con la estructura del PDF estándar de
  buceo (observación bajo la pregunta, fotos a la derecha, estado) y diseño
  Searov; sin Inicial / Consecutiva. Nueva sección Firmas en el formulario:
  quién realiza (obligatorio) y quién recibe la inspección, con firma en
  pizarra. Base local v64; Supabase `actividades.inspector_nombre` y `recibe_nombre`.
- [Inspección Searov] Módulo nuevo `INSPECCION_SEAROV` para Searov SpA (en
  desarrollo, sin publicar): inspección de buceo con checklist por buzo e
  inspección de embarcación con potencialidad ALTA/MEDIA, cada una con PDF propio
  (v0.1.0). Inspección (AquaChile) no cambia.
- [Herramientas] Skill `nueva-empresa-demo`: SQL de alta de empresa + módulos y
  diagnóstico de qué le falta a una empresa para usar la app.
- [Todos los informes] El número de informe es propio de cada empresa y de cada
  tipo de informe (buceo, embarcación, formativa, AST, Hidroser, Merieux visitas y
  extintores, equipamiento de buceo, checklists). AquaChile sigue su numeración;
  una empresa nueva parte en 1. Un número ya no se reutiliza al borrar un informe.
- [AST, Hidroser y otros] Reintentar la sincronización ya no deja saltos en la numeración.
- [Inspección Buceo/Embarcación] El N° estimado antes de finalizar usa la empresa activa.

## 2026-10-28

- [Inspección Buceo/Embarcación] El PDF de embarcación generado en diferido
  (cuando el número de informe llega después de finalizar) vuelve a mostrar la
  dotación y el diseño de embarcación. Fallaba desde 2026-03-31. PDF v0.2.1.
- [Herramientas] Skill `diagnosticar-error` para reportes de errores
  (evidencia real, causa, alcance y plan antes de arreglar).
- [Herramientas] El agente `revisor-cambios` se lanza siempre antes de cerrar un
  cambio de código o SQL, compara caminos paralelos y corre analyze y tests.

## 2026-10-22

- [App] Versión `0.7.6+62` subida a producción.
- [Registro de Visita] Se ocultan del desplegable los 5 checklists de
  herramientas viejos (`VISITA_CHEQUEO_*`); se usan los del motor configurable.
- [Equipamiento de Buceo] El PDF muestra su versión (v0.1.0) en el pie.
- [Docs] Glosario/traductor de códigos (`docs/glosario.md`).
- [Checklists Configurables] MB Embajadores: permisos por rol PREVENCIONISTA en
  sus 3 checklists de Equipos Críticos (antes su usuario no veía las tarjetas).
- [Herramientas] MCP de Dart (`dart mcp-server`), hook de `dart format`, skill
  `migracion-supabase` y agente `revisor-cambios` para Claude Code.
- [Herramientas] Skills `nuevo-checklist` (con plantillas SQL de checklist y
  nueva versión, permisos por rol) y `nuevo-modulo`.
- [Docs] Nueva estructura de documentación en `docs/` (índice, arquitectura,
  base de datos, módulos, checklists, decisiones, changelog) y skill `documentar-app`.

## 2026-10-21

- [Actividades Formativas] El PDF incluye galería de fotos (PDF 0.1.4).

## 2026-10-18

- [Actividades Formativas] Incorporación del módulo con correlativo independiente.

## 2026-10-08

- [App] Versión `0.7.6+61` subida a producción.

## 2026-10-07

- [App] Versión `0.7.6+60` subida a producción.

## 2026-10-06

- [App] Versión `0.7.6+59` subida a producción.
- [Checklists Configurables] Grupo **Equipos Críticos** para MB Embajadores:
  Equipo Crítico, Paradas de Emergencia de Cintas, Transpaleta Manual.
- [iOS] Bundle id `com.jfInnova.app`.

## 2026-09-21

- [AST] Ajuste en la verificación del correlativo.

## 2026-09-16

- [Checklists Configurables] Corrección de permisos de checklists por empresa.

## 2026-09-14

- [Checklists Configurables] Motor de checklists configurables con 5 checklists
  de Herramientas y Equipos (manuales, soldadora al arco, taladro, esmeril,
  extensión eléctrica) y campos dinámicos.

## 2026-09-03

- [Tickets] Hallazgo único por embarcación, un ticket por observación
  fotográfica, sin tickets vacíos, corte de reprocesamiento 2026-08-31.

## 2026-09-02

- [AST, Tickets] Mejor sincronización y persistencia de evidencias.

## 2026-08-24

- [iOS] Preparación de build para TestFlight.
- [Correo, Hidroser, Tickets] Ajustes varios.

## 2026-08-19

- [Correo] Correcciones. [Inspección] Diseño del PDF de buceo. [Tickets] Finalización de tickets.

## 2026-08-17

- [Cronograma] Mejoras del módulo.

## 2026-08-13 – 2026-08-14

- [Inspección] Rediseño del informe de buceo; mejora al finalizar y al guardar el estado de faena.

## 2026-08-11

- [Correo] Creación de plantillas de correo.

## 2026-08-09

- [Seguridad] Se elimina la service role de Supabase del cliente.

## 2026-08-03

- [Tickets] Versión 0.3.0. [Sync] Corrección de subida de PDF.

## 2026-07-20 – 2026-07-26

- [Seguridad] Medidas de seguridad (RLS y permisos; detalle pendiente de confirmar).

## 2026-07-04 – 2026-07-08

- [Tickets] Primera versión del módulo (v0.1.1).
- [Merieux] Demo de Visitas y Extintores.

## 2026-06-26

- [Equipamiento de Buceo] Nuevo módulo SAL (20 m) y SAM (36 m).

## 2026-06-22

- [Correo] Plan MVP aprobado (correo preparado, envío manual).

## 2026-06-09

- [AST] Módulo AST terminado.

## 2026-06-02

- [Hidroser] Módulo propio (antes variante del Registro de Visita).

## 2026-05-26

- [Checklists] Verificación de Grúas Horquillas (`VISITA_R012`).

## 2026-05-20

- [Checklists] Vehículos Livianos (`VISITA_R008`) y Máquina Soldadora (`VISITA_R011`).

## 2026-05-12

- [App] Confirmación de seguridad al finalizar un módulo.

## 2026-04-17 – 2026-04-22

- [Multiempresa] Configuración de módulos por empresa, rediseño de borradores y
  de la app, mejora del Historial.
- [Extintores] Mejora del PDF.

## 2026-04-05 – 2026-04-09

- [Multiempresa] Primera versión multiempresa. "App lista" el 2026-04-09.

## 2026-03-29 – 2026-03-31

- [Inspección] Número de informe por trigger, autoguardado de borradores, refactor Supabase.
- [Historial] Corrección de configuración.

## 2026-03-26

- [Extintores] Chequeo de extintores (R-004). [Criticidad] Corrección de escala.
- [Registro de Visita] Tipos de actividad.

## 2026-03-15

- [Tickets] Primera versión (app 0.6.4).

## 2026-03-09

- [Inspección] Inspección de Embarcación habilitada; firma mejorada.

## 2026-02-20 – 2026-02-26

- [Registro de Visita] Módulo completado con borradores.
- [Inspección] Inspección de Embarcación con rediseño visual.

## 2026-01-12 – 2026-01-30

- [Inspección] Inicio del proyecto: inspección de buceo (DPR24), cuadrilla,
  verificaciones, PDF y número de informe.
