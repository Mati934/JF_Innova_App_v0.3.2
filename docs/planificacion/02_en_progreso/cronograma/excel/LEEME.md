# Excel del cronograma

> **Para qué es:** Carpeta donde se deja el Excel del programa de trabajo (el que manda el tío o el cliente) para
> revisarlo y definir el formato de la plantilla.

- Deja aquí el archivo tal como llegó, ej. `cronograma_CIBA_2026.xlsx`. No hace falta limpiarlo.
- Para mandar al tío o a un cliente: `EJEMPLO_PROGRAMA_TRABAJO.xlsx` (programa ficticio completo, con TIPO, REGISTRO EN
  APP, período, una fila con varias acciones que se carga como grupo y una hoja "Cómo llenar"). `PLANTILLA_PROGRAMA_TRABAJO.xlsx` es la versión corta que usan los tests.
- `PROGRAMA_TRABAJO_SAN_AGUSTIN_2026-2027.xlsx` (2026-12-09): el programa de San Agustín listo para cargar (formación +
  medidas de la IPER con FRECUENCIA). Las frecuencias de la IPER son propuesta: ver su hoja "Notas". Es de cliente: no va a git.
- `Matriz IPER San Agustín Según DS 44 - con columnas app.xlsx` (2026-12-09): la IPER original de San Agustín con
  solo 2 columnas nuevas (V REGISTRO EN APP y W FRECUENCIA, una línea por medida, Mensual por defecto) y una nota
  arriba. Se carga directo en la app, que ofrece 3 formas de armar las actividades. Se genera con
  `agregar_columnas_app_iper.py` desde el `.xlsm` original, editando el XML (openpyxl pierde el logo). Es de cliente: no va a git.
- **Los archivos de clientes no se suben a git** (el repo es público): `.gitignore` deja fuera todo lo de esta
  carpeta salvo `LEEME.md`, `ANALISIS_EXCEL.md`, `PLANTILLA_PROGRAMA_TRABAJO.xlsx`, `EJEMPLO_PROGRAMA_TRABAJO.xlsx` y `agregar_columnas_app_iper.py` (2026-12-07). Los tests que usan
  el PGR real se saltan si el archivo no está.
