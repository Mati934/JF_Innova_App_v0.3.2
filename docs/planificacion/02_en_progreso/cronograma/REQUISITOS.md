# Requisitos del cronograma

> **Para qué es:** Lo pedido sobre cronogramas con las palabras originales, de dónde sale cada cosa y cómo se
> entiende. El plan que lo implementa está en [PLAN.md](PLAN.md).

Regla: si dos fuentes se contradicen, vale la más reciente.

## 1. Lo pedido, textual

### Reunión 24-08-2026

Fuente: [REUNION-24-08-2026.md:28-29](../../../1.%20Cosas/REUNIONES/REUNION-24-08-2026.md)

> "Para crear cronogramas se requiere que se suba una matriz anual y de ahi se genere el cronograma
> automaticamente, debo investigar como hacerlo"

> "Debo investigar como hacer la plantilla que me deben entregar para hacer los cronogramas automaticos, las tareas
> son solo mensual, va por empresa, % de cumplimiento por empresa y de cada mes especifico, lo ideal seria que uno va
> a la tarea, en caso de que sea una inspeccion lo redirige a esta y si la hace se deberia de alguna forma verificar
> que la hizo, al igual que otro tipo de tareas, ver que modulos se deberian haecer que correspondan"

### Reunión 24-09-2026

Fuente: [REUNION-24-09-2026.md:13](../../../1.%20Cosas/REUNIONES/REUNION-24-09-2026.md)

> "Tema de Cronograma, subir planilla modificada como yo decida para mejor implementación, solo mensual y hacer un
> xCantidad de veces que se hacer en el mes, proximamente ver distintos responsables, tener 2 tipos subida de
> archivos y redireccion a inspección, un solo boton que permita subir un archivo o una imagen una nomas"

### Conversación con Claude, 2026-12-07

> "mi tio quiere q se cargue un excel y de ahi los programas de trabajo, es por empresa pero, me refiero a por
> ejemplo este cronograma es de la empresa ciba, me refiero a que estas tareas son de ciba pero en la app lo ve la
> empresa jf innova"

> "deberiamos hacer algo para crear cronogramas y de ahi que se pueda cargar un excel, entonces, al cargar las
> tareas y todo eso, se puedan crear y editar la que se hicieron automaticamente"

> "segun yo las tareas son mensuales pero es para todo el año"

> (resp. 1) "deberia ser una tabla nueva o algo asi […] en ciertas tareas, ya sea que rediriga a un modulo o no,
> deberia haber una opcion en la configuracion de la tarea si es que prefiere que se autocompleten ciertos campos
> […] que en la misma creacion de la tarea se muestre el modulo o que si desea autocompletar ciertos campos"

> (resp. 2) "en caso de que la empresa exista en la vaina de empresa se vincula"

> (resp. 3) "que se pueda de las 2 maneras, pero quiero que cargue desde el mismo modulo de cronograma, si es que se
> es admin nomas sipo, al igual que en el dashboard"

> (resp. 4) "dejemoslo como tu recomiendes por ahora, con internet, pero que es con internet, el avanzar las tareas?
> porque si una tarea se redirecciona a un modulo, y se hace el modulo offline que pasa"

> (resp. 5) "en ambos, solo que en el dashboard haremos algo mas sofisticado, en la app la idea seria algo asi como
> la de tickets"

## 2. Requisitos, ordenados

| # | Requisito | Fuente |
|---|---|---|
| R1 | El cronograma se genera cargando una **matriz anual** (Excel). | 24-08, 2026-12-07 |
| R2 | El **formato de la planilla lo decidimos nosotros**; se entrega una plantilla. | 24-08, 24-09 |
| R3 | Tareas **solo mensuales**, cada una con **X veces al mes**, para todo el año. | 24-08, 24-09, 2026-12-07 |
| R4 | Va **por empresa**: el cronograma es de un **cliente** (CIBA) y lo ve una **empresa del sistema** (JF Innova). | 24-08, 2026-12-07 |
| R5 | **% de cumplimiento** por empresa y por mes. | 24-08 |
| R6 | Desde la tarea, si es una inspección, **lleva al módulo** y se **verifica** que se hizo. | 24-08, 24-09 |
| R7 | Otro tipo de cierre: **un solo botón** para subir **un** archivo o imagen. | 24-09 |
| R8 | Primero se **crea el cronograma**, después se carga el Excel, y las tareas se pueden **crear y editar** a mano. | 2026-12-07 |
| R9 | Cada cumplimiento queda registrado en **una tabla propia**. | 2026-12-07 (resp. 1) |
| R10 | Al configurar una tarea con módulo, opción de **autocompletar campos** del módulo. | 2026-12-07 (resp. 1) |
| R11 | Si el cliente existe en `empresas`, **se vincula**. | 2026-12-07 (resp. 2) |
| R12 | El Excel se carga desde **el módulo en la app (solo admin)** y desde **el dashboard**. | 2026-12-07 (resp. 3) |
| R13 | Avanzar una tarea de tipo módulo debe funcionar si el módulo se hizo **sin conexión**. | 2026-12-07 (resp. 4) |
| R14 | Cumplimiento visible en la **app (estilo Tickets)** y en el **dashboard (más completo)**. | 2026-12-07 (resp. 5) |
| Después | **Distintos responsables** por tarea. | 24-09 ("proximamente") |
| Después | Notificaciones; vínculo con Tickets. | Plan viejo; no se volvió a pedir |

## 3. Cómo se entiende

Es un **programa de trabajo anual** por cliente, como los programas de prevención de riesgos que se manejan en Chile:
una fila por actividad, columnas de enero a diciembre, y en cada celda cuántas veces toca ese mes. El cumplimiento
es realizado ÷ programado.

- **Cliente** (ej. "Empresa Benji"): la empresa a la que el tío le ofrece el programa; dueña de las tareas.
- **Quién lo ve y lo hace**: las empresas del sistema con el módulo (hoy solo JF Innova); el admin puede restringir
  por empresa o por persona (actualizado 2026-12-07, resp. 4).
- Un **cronograma** = cliente + año (+ nombre).
- Una **tarea** = una fila del Excel: nombre, tipo de cierre (archivo o módulo), módulo de destino y una meta por mes.
- La matriz cubre todas las frecuencias sin configurarlas: una tarea trimestral tiene 1 en marzo, junio, septiembre y
  diciembre y 0 en el resto. Por eso **se eliminan las frecuencias** del plan viejo.
- Dentro del mes no hay fechas fijas: la meta vence a fin de mes.

## 4. Qué cambia respecto del plan viejo

| Plan viejo (2026-08-13) | Ahora |
|---|---|
| Frecuencias diaria → anual, periodo personalizado | Solo meta mensual (X veces por mes) |
| Plantillas, asignaciones y planes | Cronograma por cliente y año + carga de Excel |
| Tomar y soltar, 5 estados | Sin toma: cada cumplimiento suma 1 |
| Grupos de usuarios | Lo ven las empresas con el módulo; restricción opcional por empresa o persona |
| Sin carga desde planilla | Carga de Excel con vista previa |
