# Actualizar la interfaz de una pantalla

> **Para qué es:** El estilo actual de las pantallas de la app y los pasos para pasar una pantalla vieja a ese estilo.
> Cuando Mati diga "actualiza la interfaz de X" o "déjala como Turno", se sigue esta guía sin tener que explicarlo.
> Al cambiar el estilo de referencia, actualizar esta guía.

Pantallas de referencia (2026-12-08):

- `lib/features/turno/presentation/screens/turno_module_screen.dart` (`_FormularioIngreso`): primera en usar el estilo.
- `lib/features/inspection/presentation/screens/inspection_setup_screen.dart`: formulario de configuración con secciones,
  segmentos y campos que dependen de otros.

## 1. Piezas

| Pieza | Dónde | Cuándo |
|---|---|---|
| `CampoSeleccion<T>` + `OpcionSeleccion` | `lib/shared/widgets/campo_seleccion.dart` | **Toda lista desplegable.** Abre una hoja inferior y muestra buscador si hay más de 8 opciones. Trabaja con ids, no con textos (dos opciones con el mismo nombre no se confunden). Reemplaza a `CustomDropdown`. |
| Segmentos (2–3 botones grandes con ícono) | `_Segmentos` en `inspection_setup_screen.dart` | Opciones cortas y fijas (Abierto/Cerrado, Inicial/Consecutiva/Pre zarpe). Se tocan sin abrir nada y funcionan con guantes. |
| Sección | `_Seccion` en `inspection_setup_screen.dart` | Bloque blanco con borde suave y título en el color del módulo. Una sección por tema. |
| Aviso | `_Aviso` en `inspection_setup_screen.dart`, avisos en `_FormularioIngreso` | Fondo del color al 8 %, ícono y texto en negrita. Verde = información/OK, naranjo = atención, rojo = error. |
| Botón principal | `FilledButton.icon`, alto 54, radio 14, texto 16 w700 | Uno por pantalla, al final. Se deshabilita mientras falten datos. El texto dice qué hace ("Comenzar inspección", "Guardar bitácora"). |

`_Segmentos`, `_Seccion` y `_Aviso` son privados de esa pantalla. **Cuando otra pantalla los necesite, moverlos a
`lib/shared/widgets/`** (no copiarlos).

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
- Sin `Provider` nuevo: la pantalla crea y dispone su controller (las pantallas viejas que ya lo usan se dejan así).
- Errores: `SnackBar` rojo, y limpiar el error en el controller para que no se repita en cada `build`.

## 3. Pasos para actualizar una pantalla

1. Leer la pantalla y su controller. Anotar qué campos dependen de otros y qué reglas de negocio tiene.
2. No cambiar qué se guarda: solo cómo se ve y el orden. Si hay que cambiar la lógica, decirlo aparte.
3. Reemplazar cada `CustomDropdown`/`DropdownButton` por `CampoSeleccion` (con ids).
4. Agrupar en `_Seccion` y reordenar según las dependencias.
5. Opciones cortas → segmentos. Códigos → nombres legibles.
6. `flutter analyze` y probar en el teléfono: listas largas con buscador, campos deshabilitados, teclado abierto.
