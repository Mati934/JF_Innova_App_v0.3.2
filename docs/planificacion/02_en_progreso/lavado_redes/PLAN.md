# Plan: módulo Lavado de redes

> **Para qué es:** Definición del módulo en la app: pantalla, reglas, datos, PDF, Historial y orden de trabajo.

Estado (2026-12-30): **aprobado y programado**; falta probar en teléfono. Lo que hace hoy está en la
[ficha del módulo](../../../modulos/lavado-redes.md), que manda si algo difiere. Origen: idea de Mati (2026-12-30) + respuestas de Vicente
(2026-12-28). Reemplaza a la maqueta como diseño; de ella queda el cálculo de m².

## Definición

| Campo | Valor |
|---|---|
| Nombre visible / `moduleKey` | Lavado de redes / `LAVADO_REDES` |
| Tablas | `lavado_redes_fichas`, `lavado_redes_operarios`, `lavado_redes_detalle` (en SQLite con sufijo `_pendientes`) |
| Código | `lib/features/lavado_redes/` |
| Empresas | La del cliente (falta crearla) y Servimaf para probar |
| Número | `LR-0001`, por empresa, con `next_numero_informe` |
| Entregables | PDF con dos firmas, Historial |
| Tickets, correo, checklist | No |

## Pantalla: un solo formulario, de arriba hacia abajo

La tarjeta de Inicio abre directo la ficha nueva. Sin paso "Iniciar jornada". El borrador se guarda solo.

| # | Sección | Campos | Automático |
|---|---|---|---|
| 1 | Datos | Fecha · Centro · Estado del puerto (Normal, Cerrado, Otro + texto) · N° de talonario (opcional) | Fecha de hoy; puerto Normal |
| 2 | Personal | RUT y nombre por persona, "Agregar" | RUT con formato y validado; nombre se completa si ya existe |
| 3 | Redes lavadas | Una tarjeta por red, "Agregar red" | Ver abajo |
| 4 | Horario (dentro de Datos) | Hora de ingreso y de salida | Ingreso al abrir el módulo; salida al finalizar |
| 5 | Observaciones | Texto libre, opcional | |
| 6 | Firmas | Servicio y centro: nombre + pizarra | |
| 7 | Finalizar | Resumen: total m², por método, cantidad de redes | |

Si llenan la ficha al final del día, el ingreso quedaría a esa hora: al finalizar avisa cuando la jornada dura menos de 30 minutos.

### Tarjeta de una red

| Campo | Pecera | Lobera | Otra |
|---|---|---|---|
| Tipo de red (`CampoSeleccion`) | ✓ | ✓ | ✓ + texto obligatorio |
| Jaula | ✓ | ✓ | opcional |
| Parte (Lateral, Tapa frontal, Cielo, Otra) | — | ✓ | — |
| Código de la red | sugerido | sugerido | opcional |
| Método (Disco, Lanza, Otro + texto) | ✓ | ✓ | ✓ |
| Profundidad | ✓ | ✓ | opcional |
| Ancho | 40, editable | 40, editable | opcional |
| Paredes | 4, editable | 1, editable | opcional |
| m² | calculado | calculado | se escribe |

- `m² = ancho × paredes × profundidad`. "Largo" no va: en estas redes es la profundidad.
- Los m² se pueden corregir a mano; queda `m2_manual = true` para distinguirlos del cálculo.
- "Agregar red" copia tipo, método, medidas y profundidad de la red anterior. No copia jaula ni código.
- Jaula y código siempre a la vista; tipo, lavado y medidas van en una línea que se abre con "Cambiar".
- Aviso, sin bloquear, si se repite la misma jaula, tipo y parte.

### Sugerencias que la app aprende

Salen de las fichas anteriores de la empresa; **no hay tablas nuevas de maestros**. Una función de Supabase
(`lavado_redes_sugerencias`) las entrega y se guardan en el teléfono para usarlas sin señal:

- **Centros** ya escritos.
- **Último código** por centro + jaula + tipo + parte. Al cambiar la red (cada 6 meses) se corrige una vez.
- **Personas** (RUT y nombre): primero `personal_externo`, después las fichas anteriores.
- **Nombre de quien firma** por el centro.

### Centro: "¿Quisiste decir…?"

1. Al escribir se muestran los centros parecidos; se toca uno para elegirlo.
2. Si solo cambian mayúsculas, tildes o espacios, se usa el existente sin preguntar.
3. Si se parece mucho (1 letra de diferencia, 2 en nombres de 8 o más), pregunta: "¿Quisiste decir **Jorge**?" →
   *Sí, usar Jorge* / *No, es otro centro*.
4. Si los números son distintos ("Centro 1" y "Centro 2") no pregunta: son centros diferentes.

Administración ya tiene "¿Es alguno de estos?", pero solo detecta un nombre contenido en otro: no detecta
"Jorje" y "Jorge". Se reutiliza `claveNombre` y se agrega la comparación por letras. Un error que igual pase se corrige
con un `UPDATE` de las fichas, y la sugerencia se corrige sola.

### Firmas

Hay **una pizarra compartida**, `TapToSignField` (hoy la usa Merieux), y **siete copias** dentro de módulos:

| Dónde | Trazo | Pide nombre junto a la firma |
|---|---|---|
| `TapToSignField` (compartida) | 2,5 | No |
| Inspección Searov | 2,5 | Sí |
| Hidroser | 2,5 | Sí |
| Checklists configurables | 2,5 | Sí |
| Equipamiento de buceo | 2,5 | — |
| Mantención Prosesso | 2 | — |
| Registro de visita | 3 | — |
| Actividades formativas | 3 | — |

Todas usan el mismo paquete (`signature`); cambian el grosor, el marco y si piden nombre. Aquí se usa la compartida con un
`CampoTexto` de nombre arriba. **No se unifican las otras** en este trabajo: son módulos en uso.

La firma del servicio propone el nombre de la primera persona del Personal. Ese nombre identifica quién hizo la ficha.

## Usuario compartido

Una sola cuenta para todos los operarios, como Searov. Sirve para el piloto, con estos límites:

- Todos ven las fichas de todos en el Historial (comparten usuario).
- Si alguien se va, hay que cambiar la clave a todos.
- Quién hizo la ficha depende del nombre escrito; no hay forma de comprobarlo.
- Los borradores quedan en el teléfono donde se empezaron.

El diseño no cambia si después se crean cuentas por persona.

## Para finalizar

Obligatorio: centro, una persona, una red, m² mayores que 0 en cada red, método, jaula en pecera y lobera, horas, y nombre y
firma de ambos. Salida posterior al ingreso (o avisa que cruzó la medianoche). Finalizada no se puede cambiar.

## Historial

| Lugar | Muestra |
|---|---|
| Título | Lavado de redes LR-0001 |
| Ubicación | Centro |
| Persona | Quien firmó por el servicio (no el usuario compartido) |
| Resumen | **3.200 m²** · 2 redes: 2 peceras |
| Fecha | Fecha del trabajo |

El resumen no existe hoy en el Historial: `historial_unificado` y `historial_autorizado` no tienen dónde llevarlo. Se
agregó una columna general `detalle` (jsonb), vacía en los demás módulos.

## Datos

- **Ficha:** empresa, usuario, fecha, centro_nombre, puerto y puerto_otro, talonario, hora_ingreso, hora_salida,
  observaciones, nombres y firmas, total_m2, correlativo, estado, pdf_url.
- **Operario:** ficha, orden, rut normalizado, nombre, personal_id opcional.
- **Detalle:** ficha, orden, tipo y tipo_otro, parte y parte_otra, jaula, codigo, metodo y metodo_otro, ancho, paredes,
  profundidad, m2, m2_manual.

Una fila por red permite sacar después m² por mes, centro, método o jaula sin cambiar la app. El precio por método **no** se
guarda: falta que Vicente lo confirme y no afecta estas tablas.

## Orden de trabajo

1. Migración Supabase: tablas, RLS, número, sugerencias, Historial. La ejecuta Mati o se ejecuta con su OK.
2. SQLite: versión 74 (hoy 73), tablas en instalación nueva, actualización y reparación.
3. Reglas puras con tests: cálculo de m², parecido de centros, validación.
4. Pantalla y borradores en Inicio.
5. Sincronización y PDF v0.1.0.
6. Historial.
7. `flutter analyze`, tests, agente `revisor-cambios`, prueba en teléfono, `documentar-app`.

Patrón a copiar: [Registro de inmersiones](../../../modulos/registro-inmersiones.md) (encabezado, personas, sync, PDF) y
tarjetas de extintores.

## Falta decidir

| # | Pregunta | Quién | ¿Bloquea? |
|---|---|---|---|
| 1 | Empresa: ¿Manaris o Sociedad Comercial ACMV SpA? Nombre, RUT y logo para el PDF | Vicente | Solo habilitar y el PDF |
| 2 | Ancho de la lobera y cálculo del cielo lobero | Vicente | No: son editables |
| 3 | ¿El centro acepta firmar en el celular? | Vicente | No |
| 4 | ¿Usan iPhone o Android? | Vicente | Solo la entrega |
| 5 | Corregir una ficha finalizada: un administrador, después del piloto | Mati | No |

Fuera de la primera versión: precios y cobro, fotos, reportes, conexión con la máquina, acceso para el centro.
