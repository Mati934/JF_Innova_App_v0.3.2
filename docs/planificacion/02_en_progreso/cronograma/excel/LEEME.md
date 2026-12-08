# Excel del cronograma

> **Para qué es:** Carpeta donde se deja el Excel del programa de trabajo (el que manda el tío o el cliente) para
> revisarlo y definir el formato de la plantilla.

- Deja aquí el archivo tal como llegó, ej. `cronograma_CIBA_2026.xlsx`. No hace falta limpiarlo.
- Para mandar al tío o a un cliente: `EJEMPLO_PROGRAMA_TRABAJO.xlsx` (programa ficticio completo, con TIPO, REGISTRO EN
  APP, período, una fila con varias acciones que se carga como grupo y una hoja "Cómo llenar"). `PLANTILLA_PROGRAMA_TRABAJO.xlsx` es la versión corta que usan los tests.
- **Los archivos de clientes no se suben a git** (el repo es público): `.gitignore` deja fuera todo lo de esta
  carpeta salvo `LEEME.md`, `ANALISIS_EXCEL.md`, `PLANTILLA_PROGRAMA_TRABAJO.xlsx` y `EJEMPLO_PROGRAMA_TRABAJO.xlsx` (2026-12-07). Los tests que usan
  el PGR real se saltan si el archivo no está.
