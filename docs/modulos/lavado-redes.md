# Lavado de redes

> **Para qué es:** Ficha del módulo Lavado de redes: qué hace hoy, reglas de negocio, tablas, pantallas y pendientes.

> Clave: `LAVADO_REDES` · Estado: en desarrollo (migración ejecutada 2026-12-30; falta probar en teléfono y publicar) · Última revisión: 2026-12-30
> Empresas con el módulo (2026-12-30): Servimaf y JF Innova, para probar.

## Qué hace

Ficha diaria del lavado de redes de un centro: quiénes trabajaron, qué redes se lavaron y cuántos m², con firma del
servicio y del centro. Reemplaza una planilla en papel que se mandaba por foto. Al finalizar crea un PDF (casi siempre de una hoja),
listo para compartir. Requisitos y plan: [carpeta del piloto](../planificacion/02_en_progreso/lavado_redes/README.md).

## Reglas de negocio

- La tarjeta de Inicio abre directo una ficha nueva. **Hora de ingreso** = la de abrir el módulo; **hora de salida** = la de
  finalizar. Ambas se pueden cambiar (queda `hora_*_editada`). Si la ficha es de otro día, la salida es obligatoria.
- **m² = ancho × paredes × profundidad.** Pecera: 40 × 4 × 10 (1.600). Lobera: 40 × 1 × 10 (400). Todo es editable, y los
  m² se pueden escribir a mano (`m2_manual`). En "Otra" no se supone ninguna medida.
- **Cada red nueva copia la anterior** (tipo, parte, lavado y medidas): solo faltan jaula y código.
- Tipo, parte, lavado y estado del puerto tienen "Otro", que obliga a escribir cuál.
- **Sugerencias**: salen de las fichas anteriores de la empresa, no de tablas maestras. Centros, personas, quién firma por el
  centro y el último código de red por centro + jaula + tipo + parte. Funcionan sin señal con lo último descargado.
- **Centro**: si solo cambian mayúsculas, tildes o espacios se usa el existente. Con 1 letra distinta (2 en nombres de 8 o más)
  pregunta "¿Quisiste decir…?". Si cambia un número ("Centro 1" y "Centro 2") no pregunta.
- **Personal**: RUT válido y nombre. El nombre se completa con fichas anteriores o `personal_externo` (no se escribe en él).
- Para finalizar: centro, una persona, una red con jaula y m² (jaula opcional en "Otra"), y nombre y firma de ambos. El código
  es opcional. Avisa, sin impedir, si la jornada dura menos de 30 minutos, la salida es antes del ingreso o se repite una red.
- **Borradores**: solo en el teléfono y en Inicio; se guardan solos. Una ficha sin nada escrito no deja borrador.
- Finalizada no se puede modificar. Al finalizar intenta subir de inmediato; sin conexión, el número y el PDF salen al sincronizar.
- Número `LR-NNNN` por empresa (contador `LAVADO_REDES`), asignado por Supabase. El **N° de planilla** es el impreso en su papel ("Planilla de Trabajo Diario N°"); es opcional y se guarda en `numero_talonario`.
- En el Historial, la persona es quien firmó por el servicio: la cuenta puede ser compartida.
- Sin tickets, correo ni fotos.

## Datos

Supabase: `lavado_redes_fichas`, `lavado_redes_operarios`, `lavado_redes_detalle` (una fila por red) y la función
`lavado_redes_sugerencias`. Locales: las mismas con sufijo `_pendientes`, más `lavado_redes_sugerencias` (copia descargada).
Las firmas quedan en el teléfono y en el PDF; no suben como dato. PDF en el bucket `pdfs_visitas`.
Detalle en [esquema por módulo](../base-de-datos/esquema-por-modulo.md#lavado-de-redes).

## Pantallas

- `LavadoRedesFormScreen`: jornada, personal, redes, observaciones y firmas; barra fija con el total de m² y "Finalizar".
- PDF (v0.2.0): un bloque por trabajo (tipo de red + lavado + medidas) con sus jaulas y códigos, total, personal y firmas al
  final. La hoja mide lo que ocupa el contenido, hasta una A4; si no cabe se aprieta y después pasa a varias hojas.
- Historial: usa la tarjeta nueva `TarjetaHistorial` (centro, m², cuántas redes de cada tipo y con qué se
  lavaron, ver y compartir). No muestra la empresa. El desglose por lavado viene en `detalle.grupos` 
  (`supabase_migration_lavado_redes_v2_historial.sql`, ejecutada el 2026-12-30).

## Archivos principales

- `lib/features/lavado_redes/domain/lavado_redes_models.dart`
- `lib/features/lavado_redes/presentation/controllers/lavado_redes_form_controller.dart`
- `lib/features/lavado_redes/data/lavado_redes_repository.dart`
- `lib/features/lavado_redes/services/` (sync y PDF)
- `supabase_migration_lavado_redes_v1.sql` · `test/lavado_redes_test.dart`

## Pendientes

- Probar en teléfono y publicar una versión para la prueba.
- Crear la empresa y el usuario del cliente (falta nombre y logo). Hoy el PDF sale con el logo de la empresa del usuario.
- Corrección de una ficha finalizada por un administrador: fuera del piloto.
- Confirmar con el cliente el ancho de la lobera y el cálculo del cielo.
