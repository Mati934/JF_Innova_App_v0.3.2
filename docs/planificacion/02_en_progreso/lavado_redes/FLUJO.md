# Flujo: lavado de redes

> **Para qué es:** Cómo trabajan hoy y cómo sería con la app. Lo marcado con (?) no está confirmado.

## Hoy

1. El equipo llega al centro y anota la hora de ingreso (?).
2. Lava las redes de una o más jaulas (?).
3. Al final de la jornada, alguien (?) llena una sola ficha a mano y detalla las mallas en Observaciones.
4. Firman el supervisor del servicio y el del centro.
5. Le sacan una foto y la mandan por WhatsApp a (?).
6. Quien la recibe hace (?): la archiva, la pasa a Excel, cobra con ella.

## Con la app (borrador)

1. **Nueva planilla.** Fecha de hoy y el usuario como supervisor del servicio, ya puestos. Se elige centro, faena y
   estado del puerto.
2. **Equipo.** Se marcan los operarios; quedan guardados para la próxima vez. El supervisor puede ser operario.
3. **Horas.** Un ingreso y un egreso; "+ agregar otro tramo" solo si se usa.
4. **Redes lavadas.** Una fila por red: jaula, parte (malla, lateral lobera, tapa…), código, método, profundidad y m².
   "Duplicar fila" para no reescribir. El total se suma solo.
5. **Observaciones.** Texto libre, solo para lo que no cabe arriba. Fotos opcionales si las piden.
6. **Firmas.** Supervisor del servicio y supervisor del centro (nombre + firma en pantalla).
7. **Finalizar.** Al haber conexión se sincroniza, recibe su número y se genera el PDF, que se comparte por WhatsApp.

Hasta finalizar queda como borrador en el teléfono, también sin señal.

**Punto a resolver:** en la app el número lo asigna Supabase y el PDF solo sale con número real. Si en el centro no
hay señal, no podrían mandar el PDF hasta tener conexión. La foto por WhatsApp hoy también necesita señal, así que
puede no ser problema, pero hay que preguntarlo.
