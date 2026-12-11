---
name: firebase-distribucion
description: Distribuye el APK de JF Innova App por Firebase App Distribution - revisa la sesión de Firebase, lista los grupos de testers y pregunta a cuáles subir, propone las notas de la versión escritas para los auditores (sin tecnicismos) y las ajusta con el usuario, sube el APK y deja registro. Usar cuando el usuario diga "sube la actualización a firebase", "distribuye el apk", "manda la versión a los auditores", "app distribution", o como paso de la skill publicar-version.
---

# Distribuir por Firebase App Distribution

Requiere un APK ya compilado (skill `compilar-version`). Proyecto `jf-innova-app`, app Android
`1:1016721545751:android:81bff948439c46163d9a52` (está en `firebase.json`).

## 1. Sesión de Firebase

```bash
firebase login:list
firebase appdistribution:groups:list --project jf-innova-app
```

- Si responde 401 / "invalid authentication credentials", la sesión venció. Solo la renueva el
  usuario, en su terminal: pedirle que escriba `! firebase login --reauth` (abre el navegador) y
  esperar. No intentar otra forma de login ni pedirle tokens.
- Con sesión OK, la segunda línea entrega la lista de grupos (alias, nombre y cantidad de testers).

## 2. A quién se sube

Preguntar con `AskUserQuestion` (multiSelect), con los grupos reales que devolvió el comando
(nombre + cantidad de testers en la descripción). No inventar grupos.

Grupos conocidos (2026-11-29, confirmar con la lista real por si cambian):
- `testeo-yashin` (5): los testers (Mati, su tío, su tía y Yashin). **Recomendado primero** cuando la
  versión trae cosas nuevas sin probar en dispositivo.
- `lanzamiento` (17): todos los auditores de **AquaChile** (producción). El mensaje debe hablar solo de lo
  que tiene AquaChile.
- `solo-yo` (2): pruebas personales de Mati. Si el usuario quiere
agregar personas sueltas, usar `--testers correo1,correo2` (no escribir esos correos en docs ni
commits).

Si los grupos corresponden a empresas, revisar qué módulos tiene cada una (`empresa_modulos`,
Supabase solo lectura) para no anunciar a un grupo algo que su empresa no tiene.

## 3. Notas de la versión (para los auditores)

Fuente: `docs/CHANGELOG.md` desde la última versión subida (comentarios de `pubspec.yaml`) y
`git log` de ese tramo. Borrador en español, para gente de terreno:

- **Nada técnico:** sin "sync", "base de datos", "migración", "SQLite", "Supabase", "caché",
  "índice", "commit", nombres de tablas o archivos. Hablar de lo que ven: botones, pantallas,
  tarjetas, informes, PDF.
- **Solo lo que les sirve:** novedades, cambios en cómo se hace algo, problemas arreglados. Lo
  interno (refactors, scripts, dashboard) no va.
- **Formato:** saludo corto opcional, después secciones `Novedades` / `Mejoras` / `Arreglos` con
  viñetas de una línea cada una, empezando por el beneficio ("Ahora puedes…", "Ya no…"). Máximo
  unas 10 viñetas y ~900 caracteres en total. Si algo es solo para algunas empresas, decirlo
  ("Turno: solo AquaChile y Servimaf").
- **Avisos útiles al final**, cuando apliquen: "Antes de actualizar, sincroniza tus informes
  pendientes" (siempre que la versión cambie la base local) y cómo usar lo nuevo en una frase.
- Mostrar el borrador al usuario y ajustarlo hasta su OK. Guardar el texto final en
  `build/release-notes.txt` (no va al repo).

## 4. Subir

```bash
firebase appdistribution:distribute build/app/outputs/flutter-apk/app-release.apk \
  --app 1:1016721545751:android:81bff948439c46163d9a52 \
  --groups "<alias1>,<alias2>" \
  --release-notes-file build/release-notes.txt \
  --project jf-innova-app
```

- Antes de correrlo, confirmar en una línea: versión, grupos y que el APK es el recién compilado
  (fecha del archivo). Es una acción hacia afuera: los testers reciben correo al instante.
- Reportar el resultado (el comando muestra el enlace de la release en la consola de Firebase).

## 5. Registro

- `pubspec.yaml`: cambiar el comentario de la versión a
  `# X.Y.Z+N DD-MM-AAAA, nueva version subida a produccion (Android: <grupos>).`
- `docs/CHANGELOG.md`: `- [App] Versión X.Y.Z+N subida a Firebase App Distribution (<grupos>).`
  bajo la fecha del día.
- Commit `chore: release X.Y.Z+N` + push (rama `copilot/vscode-mn1xwz2a-sr6r`).
- Recordar al usuario si falta iOS (skill `codemagic-ios`).
