# Fotos con observación descuentan del % de cumplimiento

- **Fecha:** 2026-12-15
- **Estado:** vigente
- **Fuente:** pedido de Mati (le comentaron que las fotos con observación deberían influir en el %), conversación del 2026-12-15.

## Qué se decidió

- Cada foto con observación de buceo y embarcación (todas las pautas) lleva una criticidad que elige el auditor:
  Tolerable, Moderado, Importante o Intolerable. Es obligatoria para finalizar, también en borradores abiertos
  antes del cambio. En el formato Searov no se pide, porque su PDF no muestra el %.
- La foto resta **puntos fijos** del % de cumplimiento:

| Criticidad | Resta |
|---|---:|
| Tolerable | 0,5 |
| Moderado | 1 |
| Importante | 1,5 |
| Intolerable | 2 |

- Entre todas las fotos restan como **máximo 10 puntos**.
- Si el % de las preguntas era **80 % o más, las fotos no lo bajan de 80**. Si ya era menor, siguen restando.
- **Solo cambia el %**. El resultado de la pauta (Cumple conforme / Con observaciones / No cumple), el estado de la
  faena (Habilitada / Suspendida) y el resultado por potencialidad se calculan igual que antes.
- Las fotos anteriores, sin criticidad, no restan. Los informes ya emitidos no se recalculan.

Cálculo: `lib/features/inspection/domain/descuento_fotos.dart` (usado por `InspectionReportData.porcentajeCumplimiento`).

## Por qué

- **Puntos fijos y no peso proporcional.** Primero se propuso que cada foto pesara como media pregunta (0,5 a 2) en
  el total. Se simuló con las inspecciones finalizadas de buceo (813, de las cuales 387 tienen fotos con
  observación): las preguntas de buceo pesan 1 y aplican unas 32, así que con fotos Moderadas el % bajaba 15,8
  puntos en promedio, y el tope de 10 se activaba en 310 de las 387. Con puntos fijos el promedio baja de 98,1 % a
  91,8 %, y el tope solo se activa en 13 (las que tienen más de 10 fotos).
- **Tope de 10.** Las inspecciones de buceo con fotos traen 6,4 en promedio (p90: 8, máximo: 18). Así el tope corta
  solo los casos extremos.
- **Piso de 80.** El resultado de las pautas Seguridad y Habitabilidad usa "< 80 % = No cumple". Si las fotos
  pudieran cruzar el 80, el PDF mostraría, por ejemplo, 78 % con "Cumple con observaciones". Mati prefirió que no
  existiera esa inconsistencia.

## Alternativas

- Peso proporcional en el total (media pregunta por foto): demasiado fuerte en buceo (ver arriba).
- Que las fotos Importantes e Intolerables sí pudieran bajar de 80: genera la inconsistencia con el resultado.
- Que las fotos cambiaran el resultado o el estado de la faena: descartado, eso ya estaba cerrado.

## Consecuencias

- Columna `criticidad` en `registro_fotografico` (Supabase, `supabase_migration_fotos_observacion_criticidad_v1.sql`)
  y en `fotos_pendientes` (local, v72). El SQL se aplicó el 2026-12-15, antes de publicar la versión. La app sube la
  criticidad aparte (lo permite la política `registro_fotografico_owner_all`) y deja de intentarlo si la columna no
  existe.
- El % del PDF de buceo y embarcación (v0.2.5) incluye el descuento, y cada foto muestra su criticidad. "No cumple %"
  pasa a ser el resto (100 − cumple).
- Para el dashboard: % = pesos de preguntas C ÷ (C + NC) × 100, menos el descuento de las fotos de la actividad que
  tienen `criticidad`. El % no se guarda en `actividades`.
- Pendiente: usar la criticidad de la foto en la criticidad de su ticket (hoy los ítems de fotos no la llevan).
