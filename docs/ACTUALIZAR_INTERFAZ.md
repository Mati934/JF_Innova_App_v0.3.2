# Actualizar la interfaz de una pantalla

> **Para qué es:** El estilo actual de las pantallas de la app y los pasos para pasar una pantalla vieja a ese estilo.
> Cuando Mati diga "actualiza la interfaz de X" o "déjala como Turno", se sigue esta guía sin tener que explicarlo.
> Al cambiar el estilo de referencia, actualizar esta guía.

Pantallas de referencia (2026-12-08):

- `lib/features/turno/presentation/screens/turno_module_screen.dart` (`_FormularioIngreso`): primera en usar el estilo.
- `lib/features/inspection/presentation/screens/inspection_setup_screen.dart`: formulario de configuración con secciones,
  segmentos y campos que dependen de otros.
- Formulario de inspección (`inspection_form_screen.dart` y `widgets/headers/buceo_header_widget.dart`): formulario
  largo con listas que se agregan (cuadrilla), campos de texto, fechas y horas, interruptores con detalle y fotos.
  Las tarjetas de preguntas (`QuestionCard`) y las cabeceras de categoría tienen su propio estilo y no se tocan.
- Administración > Datos maestros (`master_data_admin_screen.dart`, 2026-12-09): pantalla de lista con segmentos,
  buscador, filas tocables, botón flotante "Nuevo…", franja de estado del servidor y formulario en hoja inferior
  (aviso de duplicado y "¿Es alguno de estos?").

## 1. Piezas

Todas las piezas, salvo `CampoSeleccion`, están en `lib/shared/widgets/formulario_ui.dart`.

| Pieza | Cuándo |
|---|---|
| `CampoSeleccion<T>` + `OpcionSeleccion` (`campo_seleccion.dart`) | **Toda lista desplegable.** Abre una hoja inferior y muestra buscador si hay más de 8 opciones. Trabaja con ids, no con textos. Reemplaza a `CustomDropdown` y `DropdownButton`. |
| `CampoTexto` | Todo campo de texto. Mismo aspecto que `CampoSeleccion`: fondo blanco, radio 14, ícono en el color del módulo, `opcional: true` agrega "· opcional", `errorText` para validar. Acepta `controller` o `valorInicial`. |
| `CampoToque` | Campo que se toca para elegir fecha u hora (abre el selector). Muestra el valor en grande, o `vacio` en gris. |
| `elegirHora` (`selector_hora.dart`) | Hora con dos ruedas (minutos de 5 en 5) y botón "Ahora", en vez del reloj de Material. Se estrenó en Lavado de redes. |
| `CampoSugerencias` (`campo_sugerencias.dart`) | Texto libre que ofrece lo ya usado y pregunta "¿Quisiste decir…?". |
| `SegmentosFormulario<T>` | 2–3 opciones cortas y fijas (Abierto/Cerrado, Automático/Habilitar/Suspender). Se tocan sin abrir nada y funcionan con guantes. Acepta `null` como opción. |
| `SeccionFormulario` | Bloque blanco con borde suave y título en el color del módulo. Una sección por tema. Opcionales: `icono` (cuadrito de color a la izquierda), `subtitulo` (ej. "3 integrantes") y `accion` (botón a la derecha, ej. "Agregar" con `FilledButton.tonalIcon`). |
| `RotuloFormulario` | Rótulo chico dentro de una sección para separar subgrupos ("Compresor 1", "Verificaciones críticas"). |
| `AvisoFormulario` | Fondo del color al 8 %, ícono y texto en negrita. Verde = información/OK, naranjo = atención, rojo = error. |
| Botón principal | `FilledButton.icon`, alto 54, radio 14, texto 16 w700. Uno por pantalla, al final. El texto dice qué hace ("Comenzar inspección", "Finalizar inspección"). Verde solo para finalizar. |

**Elementos que se repiten dentro de una sección** (integrantes, fotos, compresores): tarjeta `0xFFF8F9FB` con borde
`grey.shade200`, radio 14. Quitar con una ✕ gris (`Icons.close_rounded`), no con un tacho rojo.
**Estado vacío**: una frase que dice qué agregar ("Todavía no hay personal. Agrega al supervisor…"), y si se puede,
que al tocarla haga la acción.
**Estado calculado** (ej. estado de faena): mostrar el mismo cálculo que se guarda en el informe, nunca uno parecido,
y explicar en una línea por qué quedó así.

## 2. Reglas

- **Nunca mostrar códigos** (`INSPECCION_BUCEO`, `PRE_INSPECCION`). Cada código tiene su nombre legible en un mapa
  (ej. `lib/features/inspection/domain/tipos_inspeccion.dart`). El código se sigue guardando tal cual.
- **Orden según dependencias**: lo que cambia otros campos va primero (ej. pre zarpe antes que el centro, área antes
  que el centro, servicio antes que la embarcación).
- **Campo que depende de otro**: deshabilitado con `ayuda` que dice qué falta ("Primero elige el área.").
  Al cambiar el padre se limpia el hijo.
- **Campo opcional**: `opcional: true` (muestra "· opcional"). Si "ninguno" es válido, una opción con `valor: null`
  y un texto claro ("Sin centro" + subtítulo).
- **Lista vacía**: decir por qué y qué hacer (ej. "Este servicio no tiene embarcaciones. Si está en otro servicio,
  reasígnala en Administración.").
- **Color del módulo**: una constante por pantalla (`kTurnoColor`, `_kColor`), usada en AppBar, campos, segmentos y
  botón. Fondo de la pantalla `0xFFF4F6F8`.
- **Texto**: oraciones normales, sin MAYÚSCULAS ni emojis. Títulos en w800.
- **Nombres**: "Contratista" para la empresa que presta el servicio (no "Naviera"); "Empresa de buceo" se mantiene en buceo.
- Sin `Provider` nuevo: la pantalla crea y dispone su controller (las pantallas viejas que ya lo usan se dejan así).
- Errores: `SnackBar` rojo, y limpiar el error en el controller para que no se repita en cada `build`.

## 3. Pasos para actualizar una pantalla

1. Leer la pantalla y su controller. Anotar qué campos dependen de otros y qué reglas de negocio tiene.
2. No cambiar qué se guarda: solo cómo se ve y el orden. Si hay que cambiar la lógica, decirlo aparte.
3. Reemplazar cada `CustomDropdown`/`DropdownButton` por `CampoSeleccion` (con ids), cada `TextFormField` con
   `InputDecoration` propio por `CampoTexto`, y fechas/horas por `CampoToque`.
4. Agrupar en `SeccionFormulario` y reordenar según las dependencias. Cambiar `Card`, `ExpansionTile` y bandas de
   color con título en MAYÚSCULAS por secciones.
5. Opciones cortas → segmentos. Códigos → nombres legibles.
6. `flutter analyze` y probar en el teléfono: listas largas con buscador, campos deshabilitados, teclado abierto.
