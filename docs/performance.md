# DOS 1.0.0-dev.3 · pruebas de respuesta

En una Advanced Computer, elige **F1 → Settings → Profile → Performance**. Es el perfil inicial de las instalaciones nuevas. Las preferencias anteriores se conservan como **Custom**. Los cambios se aplican durante la sesión.

| Perfil | Superficie del fondo | Muestreo | Objetivo de DFR |
|---|---|---|---|
| Performance | Nativa, estática | Vecino más cercano | 30 Hz |
| Balanced | Nativa | Área al reducir, bilineal al ampliar | 20 Hz |
| Quality | Alta | Área y tramado ordenado | 15 Hz |
| Custom | Elegida por el usuario | Filtro y tramado independientes | 10, 15, 20, 30 o 60 Hz |

**Comprobación en el juego**

1. Guarda tus documentos. Vuelve a DSH con F12, ejecuta `dpx calibrate`, pulsa en las cuatro esquinas y arrastra por los bordes. En 51 × 19, la esquina inferior derecha debe indicar 51,19 y el bloque empieza en 101,55. Sal con Q. La herramienta muestra las coordenadas recibidas, sin inventar posiciones entre celdas.
2. Ejecuta `startx`. Abre **Performance** desde F1. Arrastra una ventana por el centro de la barra de título, suéltala y comprueba el punto de agarre. Los bordes laterales activan el ajuste a media pantalla. Arrastra la esquina inferior derecha y prueba F9. Cambia el tamaño de la pantalla y repite.
3. Compara Performance y Balanced con el mismo fondo y tamaño de ventana. Anota versión, dimensiones, perfil, carga del servidor y valores de composición, presentación y fotogramas con escrituras. Para medir reposo cierra el panel de rendimiento, porque se actualiza una vez por segundo. Repite con Browser esperando una respuesta y F2 para abrir Terminal.

## Qué cambia

DWM conserva las filas de cada ventana y una copia del fondo y las ventanas inferiores. Durante un arrastre normal recompone las filas afectadas y compara las celdas entre la posición anterior y la nueva. Puede sobrescribir una celda intermedia para unir dos llamadas a `term.blit`. Cambiar foco, paleta, dimensiones, contenidos o menús invalida la capa reutilizable. Los cambios de tamaño pueden requerir recomposición completa. DPX conserva las filas RGB compactas, la caché de fondos y el doble búfer. Añade una caché de 512 patrones por conversión nativa y puntos precalculados para la tipografía de 3 × 5.

DFR reacciona al coste de composición y presentación. Prioriza la entrada inicial y la liberación y agrupa presentaciones intermedias del arrastre. Si un fotograma supera el intervalo objetivo reduce la frecuencia, con mínimo de 10 Hz. Tras ocho fotogramas con margen aumenta hasta 5 Hz por paso. Durante una sobrecarga omite la rotación del fondo. Las ventanas ocultas aplazan el dibujo. Un escritorio estático duerme entre eventos. Los relojes, notificaciones y tareas activas pueden provocar actualizaciones.

**Compose** cuenta composiciones de software. **Present** cuenta entregas a DPX. **With changes** cuenta las entregas que escribieron celdas. La entrada inmediata puede adelantar una entrega. El objetivo de DFR orienta el ritmo del trabajo diferible. Estas cifras no miden los FPS de Minecraft, el tiempo de GPU ni la demora de la red.

## Comparación reproducible

Medianas de tres ejecuciones alternadas con texlua, dispositivos simulados y una terminal de 51 × 19. Cada versión usa sus preferencias iniciales. Los tiempos corresponden al PR 6. El espacio se volvió a medir después de corregir el caso de APT sin cambios pendientes. Los tiempos son de CPU del intérprete local, salvo los intervalos identificados como simulados. Se mueve la misma terminal de 27 × 9 durante 400 entradas separadas por 100 ms simulados. El ensayo no mide saturación a 60 Hz.

| Indicador | dev.2 | dev.3 |
|---|---:|---:|
| Inicio del escritorio | 78.28 ms | 72.11 ms |
| Primera ventana | 4.06 ms | 5.74 ms |
| Composición DWM acumulada en el arrastre | 35.82 ms | 4.49 ms |
| Arrastre completo, eventos y presentación incluidos | 167.72 ms | 47.64 ms |
| Coste medio por entrada | 0.419 ms | 0.119 ms |
| Presentaciones en 10 s de reposo | 10 | 0 |
| Presentaciones en 40 s de movimiento | 400 | 400 |
| Presentaciones con escrituras | 399 | 400 |
| Celdas por presentación | 94.9 | 97.1 |
| Llamadas blit por presentación | 20.5 | 18.6 |
| Abrir PNG de prueba | 32.95 ms | 20.96 ms |
| CPU para atender F2 con HTTP pendiente | 0.13 ms | 0.51 ms |
| Espera simulada hasta escribir tras F2, pasos de 50 ms | 100 ms | Mismo evento |
| Disco al final del escenario antes de cerrar | 346 315 B | 369 135 B |

La composición de DWM bajó 87.5 % y el coste del arrastre completo bajó 71.6 %. La medición de composición aísla el método del gestor de ventanas y su ruta rápida. La cifra completa incluye el despacho, los temporizadores y la entrega al terminal. Ambas versiones presentaron 10 veces por segundo al recibir 10 entradas por segundo. El nuevo manejo de F2 incluye trabajo de dibujo inmediato. Crecieron el coste de abrir la primera ventana, las celdas enviadas y el espacio ocupado. En reposo se evitaron diez intentos de presentar, aunque el comparador anterior ya evitaba escrituras idénticas.

En una pantalla de 51 × 19 hay 969 celdas. Los patrones de 2 × 3 representan 102 × 57 posiciones, con dos tintas por celda y hasta 16 en la paleta. La prueba reconstruyó las 64 máscaras binarias. En 256 parches sintéticos de gris, buscar un par de colores entre los candidatos locales redujo el error cuadrático acumulado de 1 693 488 a 1 650 053 frente al ajuste rápido. La ganancia depende de la imagen y el perfil. La resolución física se mantiene.

### Repetición local

Ejecuta los comandos en la raíz del repositorio. Usa una copia de confianza del instalador archivado de dev.2 como argumento. Las pruebas ejecutan ese archivo como código. El script de rendimiento utiliza el reloj de CPU de texlua.

~~~sh
python3 tools/check.py
texlua tests/performance.lua ../dos-offline-dev2.lua
texlua tests/performance.lua
texlua tests/upgrade.lua ../dos-offline-dev2.lua
~~~

La simulación de actualización conservó cuenta y contraseña, archivo personal, preferencias, escritorio y `hello`. El disco de 1 000 000 bytes pasó de 617 958 a 981 696 bytes con el instalador antiguo y el respaldo presentes. Quedaron **18 304 bytes**. El uso real depende de los archivos existentes. Comprueba `df` y guarda una copia externa antes de actualizar. La [guía de instalación](es.md) explica cómo volver a iniciar DOS. Consulta los [estudios técnicos](extensions.md) y las [pruebas pendientes en Minecraft](validation.md).
