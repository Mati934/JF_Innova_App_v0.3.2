---
name: compilar-version
description: Sube la versión de JF Innova App en pubspec.yaml (versión + build number, con su comentario de fecha) y compila el APK de Android listo para distribuir, verificando antes que el código esté limpio, probado y con las migraciones Supabase aplicadas. Usar cuando el usuario diga "sube la versión", "compila el apk", "genera el apk", "build de la app", o como primer paso de la skill publicar-version.
---

# Compilar versión

Paso previo a distribuir. No distribuye: eso lo hace `firebase-distribucion` (Android) o
`codemagic-ios` (iOS). Para el flujo completo usar `publicar-version`.

## 1. Chequeos antes de subir la versión

Correr y reportar en una tabla corta (OK / problema). Si algo falla, parar y preguntar.

1. **Rama y commits:** rama `copilot/vscode-mn1xwz2a-sr6r` (memoria `rama-principal`),
   `git status` limpio y sin commits sin push. Si hay cambios sin commit, preguntar si se commitean primero.
2. **Análisis y tests:** `flutter analyze` sin errores nuevos y `flutter test`. El fallo conocido de
   `multi_empresa_test` (subtítulo vacío de un módulo) no bloquea; cualquier otro sí.
3. **Migraciones Supabase:** buscar en `docs/` "pendiente de ejecutar" / "falta ejecutar" y los
   `supabase_*.sql` agregados desde el último release (`git log --diff-filter=A --name-only <commit del
   último release>..HEAD -- 'supabase_*.sql'`). Por cada uno, verificar en Supabase (MCP `supabase`, solo
   lectura) que su cambio exista (columna, check, índice). **Publicar una app que usa columnas que no
   existen rompe el sync** (pasó con tickets AST y turno). Si falta alguno: parar y avisar; ejecutarlo es
   tarea de `migracion-supabase` con OK explícito.
4. **Base local:** si cambió `_dbVersion` en `lib/core/database/database_helper.dart`, confirmar que
   los tests de upgrade (`*_upgrade_test.dart`) esperan esa versión.

## 2. Subir la versión

- Formato `X.Y.Z+N` en `version:` de `pubspec.yaml`. El build number `N` **siempre sube en 1**
  (Android e iOS rechazan uno repetido; iOS además exige mayor que el último en TestFlight).
- Versión: proponer según el cambio y confirmar con el usuario en una línea:
  - patch (`0.7.8` → `0.7.9`): arreglos y mejoras de módulos existentes (lo habitual en este proyecto);
  - minor (`0.7.x` → `0.8.0`): solo si el usuario lo pide (ej. hito o cambio grande).
- Agregar el comentario bajo los anteriores, mismo estilo:
  `# X.Y.Z+N DD-MM-AAAA, compilada (<2–4 cosas principales>). Pendiente de subir.`
  Al distribuir, `firebase-distribucion` lo cambia a "subida a produccion".

## 3. Compilar

```bash
flutter build apk --release --target-platform android-arm64
```

- Correrlo en segundo plano (tarda varios minutos) y esperar el aviso.
- Salida: `build/app/outputs/flutter-apk/app-release.apk`. Reportar ruta, tamaño y versión.
- **Firma:** hoy el release se firma con la clave *debug* de este PC (`android/app/build.gradle.kts`,
  sin `key.properties`). Los auditores solo pueden actualizar encima si el APK se firma con la misma
  clave: no compilar para distribuir desde otro PC sin copiar `~/.android/debug.keystore`. Si algún
  día se crea un keystore de release, la primera instalación exigirá desinstalar la app (avisar antes).
- Si falla por Gradle/caché: `flutter clean` + `flutter pub get` y reintentar una vez; si vuelve a
  fallar, mostrar el error y parar.

## 4. Cerrar

- Commit solo de `pubspec.yaml`: `chore: version X.Y.Z+N` (con la línea Co-Authored-By que indique el
  sistema) y push, salvo que el usuario diga lo contrario.
- No agregar el APK al repo.
- Entregar: versión, ruta del APK, tamaño y si los chequeos pasaron.
