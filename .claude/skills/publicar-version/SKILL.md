---
name: publicar-version
description: Flujo completo para publicar una nueva versión de JF Innova App a los auditores - chequeos, subir versión y compilar el APK (compilar-version), distribuir por Firebase eligiendo grupos y con notas para los auditores (firebase-distribucion) y, si se pide, la build iOS por Codemagic (codemagic-ios). Usar cuando el usuario diga "publica la versión", "sube la actualización", "saca una nueva versión", "release", "/publicar-version".
---

# Publicar versión

Orquesta tres skills, en orden. Es una skill (no un agente) porque necesita preguntarle al
usuario en el camino (versión, grupos, mensaje) y los subagentes no pueden hacerlo.

1. **`compilar-version`**: chequeos (rama limpia, tests, migraciones Supabase aplicadas), versión
   y APK. Si un chequeo falla, parar aquí.
2. **`firebase-distribucion`**: sesión de Firebase, grupos (pregunta), notas para los auditores
   (borrador → OK del usuario), subida y registro.
3. **`codemagic-ios`**: solo si el usuario quiere iOS en esta versión. Preguntarlo al inicio,
   junto con la versión, para no interrumpir al final.

Al empezar, en una sola pregunta (`AskUserQuestion`): versión propuesta (patch por defecto) y si
va también iOS. Al terminar, un resumen de 4 líneas: versión, APK, grupos que la recibieron, estado
de iOS, y qué quedó pendiente (por ejemplo, agregar la build al grupo en TestFlight).

Reglas:
- Nada sale hacia afuera (Firebase, Codemagic) sin confirmación explícita del usuario en este flujo.
- Si el usuario solo pide compilar, usar solo `compilar-version`.
