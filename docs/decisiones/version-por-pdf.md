# Versión independiente por cada PDF

> **Para qué es:** Decisión: cada generador de PDF tiene su propia versión y la sube con cada cambio.

- **Fecha:** pendiente de confirmar
- **Estado:** vigente (regla en `.github/copilot-instructions.md`)

## Qué se decidió

Cada generador de PDF tiene su propia versión, independiente de la app. Todo
cambio de contenido o diseño de ese PDF sube su patch (`0.1.0` → `0.1.1`).
Antes de crear un PDF nuevo se pregunta si lleva el pie "Generado por Servimaf".

## Por qué

Saber con qué diseño se generó cada informe entregado a clientes, aunque la app
cambie de versión por otros motivos.

## Alternativas

- Usar la versión de la app: descartada (cambia por motivos ajenos al PDF).

## Versiones actuales (2026-12-08)

| PDF | Versión |
|---|---|
| Inspección buceo/embarcación | 0.2.5 (2026-12-08: pre zarpe en 0.2.2; resultado de pautas en 0.2.3; NO APLICA con puerto cerrado en 0.2.4. 2026-12-15: % con descuento por fotos con observación y su criticidad en 0.2.5) |
| Registro de Visita | 0.1.0 |
| Extintores R-004 | 0.4.0 |
| PROSESSO | 1.0 |
| Hidroser (también Merieux) | 0.1.0 |
| AST | 1.0.0 |
| Checklists configurables | 0.1.0 |
| Actividades formativas | 0.1.5 |
| Equipamiento de buceo | 0.1.0 (versión agregada 2026-10-22, visible en el pie) |
| Inspección Searov (buceo y embarcación) | 0.3.0 (2026-10-29) |
| Registro de inmersiones | 0.1.2 (2026-11-18: resumen y una ficha por persona con sus fotos al lado) |
| Lavado de redes | 0.2.0 (2026-12-30: agrupado por trabajo y hoja del alto del contenido); 0.1.1 (2026-12-30: el número del papel se llama "Planilla N°"); 0.1.0 (2026-12-30: una hoja, total de m² arriba y firmas al pie) |
| Cierre de turno | 0.1.0 (2026-11-25, en pruebas) |
