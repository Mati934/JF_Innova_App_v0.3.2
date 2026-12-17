---
name: codemagic-ios
description: Lanza y sigue la build iOS de JF Innova App en Codemagic (sin Mac), que la sube a App Store Connect/TestFlight, y diagnostica los fallos conocidos (acuerdo de Apple vencido, build number repetido, firma). Usar cuando el usuario diga "sube la versión de iOS", "build de iPhone", "codemagic", "testflight", o como paso opcional de publicar-version.
---

# Build iOS por Codemagic

Contexto e historia completos en la memoria `ios-codemagic` (ids, credenciales, fallos pasados).

## Antes de lanzar

- La versión ya subida en `pubspec.yaml` y **pusheada** (Codemagic compila desde GitHub, rama
  `copilot/vscode-mn1xwz2a-sr6r`). El build number debe ser mayor que el último en TestFlight.
- Credenciales en `C:\Users\matip\.codemagic\jf_innova.env`: cargar con `set -a; . archivo; set +a`.
  **Nunca imprimir el token** ni ponerlo en comandos visibles con `echo`.

## Lanzar y seguir

```bash
# POST https://api.codemagic.io/builds  {appId, workflowId, branch}
# appId 6ac513f5c3ec26932a9fc25d · workflowId 6ac513f5c3ec26932a9fc25c (Default Workflow)
# header: x-auth-token: $CM_API_TOKEN
```

- Es una acción hacia afuera (sube a Apple): confirmar con el usuario antes de lanzar.
- Seguir con `GET /builds/<id>` cada pocos minutos (dura ~7 min). Si falla, leer el log del paso
  fallido (`buildActions[].logUrl`, mismo header) y mostrar la causa.

## Fallos conocidos

- **403 "A required agreement is missing or has expired"**: Apple pide aceptar un acuerdo. Solo lo
  acepta el titular (Mati) en developer.apple.com/account → "Revisar el acuerdo"; la API tarda
  ~15 min en reconocerlo. Después, relanzar.
- **Build number repetido**: subir `N` en `pubspec.yaml` (skill `compilar-version`), push y relanzar.
- **Firma**: el perfil debe ser App Store (no Development) y el bundle `com.jfInnova.app`.

## Después

- "Submit to beta groups" está apagado: avisar al usuario que agregue la build al grupo de testers
  en TestFlight a mano.
- Actualizar la memoria `ios-codemagic` con la build (id, versión, resultado) y el comentario de la
  versión en `pubspec.yaml` ("iOS por Codemagic").
