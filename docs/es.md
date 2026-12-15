# DOS en español · 1.0.0-dev.3

Esta compilación de desarrollo instala DOS en una computadora dentro de Minecraft. El escritorio DDE es opcional. Si usas **dev.2**, ve al paso 4 y después elige **Settings → Profile → Performance**. Si ya tienes **dev.1**, entra directamente al paso 1. Si la computadora está vacía, ve al paso 2. En ambos casos continúa con el paso 3.

## Preparación y respaldo

- Usa Minecraft Java 1.20.1, [Fabric Loader](https://fabricmc.net/use/installer/) compatible desde 0.14.21, [Fabric API](https://modrinth.com/mod/fabric-api/versions?g=1.20.1) para 1.20.1 desde 0.86.1 y [CC:Tweaked 1.116.1 para Fabric](https://modrinth.com/mod/cc-tweaked/version/CYNo3gyS). El [manifiesto del mod](https://github.com/cc-tweaked/CC-Tweaked/blob/018ce7c8a5cab989204d8dfd8c00cb2daae523e2/projects/fabric/src/main/resources/fabric.mod.json) detalla las dependencias. Pon los dos archivos JAR de los mods en la carpeta `mods` de la instancia Fabric. Usa versiones compatibles en cliente y servidor.
- Coloca una **Advanced Computer** y ábrela. El Speaker y el Advanced Monitor son opcionales. Prueba primero en una copia del mundo. Antes de actualizar, guarda los documentos, anota el identificador de la computadora y haz una copia del mundo con Minecraft o el servidor detenido. En multijugador coordina el respaldo con el administrador.
- Para instalar en línea el servidor debe permitir HTTPS a `raw.githubusercontent.com`. Las conexiones salen del servidor de Minecraft. Los permisos de DOS no cambian las restricciones del servidor. Si HTTP está bloqueado, usa el paso 5.
- `df` en DOS indica el espacio libre. La actualización necesita espacio para otra copia de DOS, incluidos tus archivos. Con los datos de prueba el escritorio completo ocupó aproximadamente 338 kB en línea y 342 kB con los módulos guardados para uso sin conexión. Suma 274 kB si conservas el instalador sin conexión en el mismo disco, además de tus archivos y respaldos. El instalador comprueba el espacio disponible.

## 1. Actualizar desde dev.1 en la misma computadora

En la terminal de DOS, ejecuta estas órdenes una por una. `sudo` pide la contraseña de tu usuario administrador.

~~~sh
df
sudo craftos
~~~

Cuando aparezca el indicador de **CraftOS**, ejecuta estas líneas. Usa un nombre local nuevo si ya existe `dos-next.lua`. En ese caso sustituye también `dos-next` en la última línea.

~~~sh
cd /
wget https://raw.githubusercontent.com/spencezero12/DOS/b4450933a93c0f5a19c522b6a6ae85cd1790a12e/install.lua dos-next.lua
dos-next update
~~~

Comprueba que aparece `DOS 1.0.0-dev.3` y confirma con `y`. Este instalador prepara una copia, verifica los archivos y sustituye el sistema. Conserva cuentas, contraseñas, directorios personales, configuración y la base de paquetes. El sistema previo queda en `/dos-backup-<marca de tiempo>` de CraftOS. No desinstales la versión anterior. El instalador que ya tenías de dev.1 vuelve a instalar aquella versión.

Tras el reinicio inicia sesión con tu usuario habitual y ve al paso 3. A partir de dev.2 puedes usar el actualizador del paso 4.

## 2. Instalación desde cero

En la raíz de CraftOS usa el mismo instalador, esta vez sin el argumento `update`.

~~~sh
cd /
wget https://raw.githubusercontent.com/spencezero12/DOS/b4450933a93c0f5a19c522b6a6ae85cd1790a12e/install.lua dos-next.lua
dos-next
~~~

Elige un nombre de equipo, `es` y un nombre de usuario en minúsculas. Introduce dos veces la contraseña de root y dos veces la de tu usuario. Usa claves distintas de 8 a 128 caracteres, exclusivas del juego. Confirma con `y` y espera el reinicio. Inicia sesión con el usuario creado. El programa conserva el `startup.lua` anterior si existía. La traducción del sistema es parcial y los menús del escritorio están en inglés.

## 3. Instalar el escritorio y las aplicaciones

En **DSH**, la terminal de DOS, ejecuta una línea a la vez. El catálogo predeterminado `stable builtin` incluye 22 entradas en esta compilación. El nombre del canal no indica que esta versión de DOS sea estable.

~~~sh
sudo apt update
sudo apt install dos-desktop-full
startx
~~~

También puedes entrar con `startdde`. Abre el menú con **F1** o haz clic en **DOS** arriba a la izquierda. **F12** regresa a DSH. El botón superior derecho ofrece la misma salida. Usa `dde --autostart on` en DSH para entrar al escritorio después de cada inicio de sesión y `dde --autostart off` para desactivarlo.

Para ahorrar espacio, conserva solo DSH o elige paquetes individuales tras `sudo apt update`. Cada línea de esta tabla es una opción independiente. Si ya instalaste `dos-desktop-full` puedes saltarlas todas.

| Quiero usar | Orden |
| --- | --- |
| Escritorio, terminal, archivos, editor y ajustes | `sudo apt install dde` |
| Dibujo DPX desde una aplicación | `sudo apt install dpx` |
| Sonido desde DSH | `sudo apt install das` |
| Fotos y fondos locales | `sudo apt install dos-image-viewer` |
| Navegador | `sudo apt install dos-browser` |
| Discord autorizado | `sudo apt install dos-discord` |
| Música, mezclador y visualizador | `sudo apt install dos-media-player` |
| Centro de software y monitor del sistema | `sudo apt install dos-software-center dos-task-manager` |

APT resuelve dependencias. `apt search dos-` busca paquetes, `dpkg -l` enumera los instalados y `dpkg -s dde-core` permite comprobar la instalación. Un componente que falte en el menú puede requerir su paquete. `dos-discord` instala el visor y el escritorio básico. Añade el navegador para abrir enlaces y el reproductor para adjuntos de audio.

## 4. Actualizaciones posteriores desde DOS

Guarda tus documentos y sal del escritorio con F12. Primero comprueba la versión disponible. Luego inicia la actualización si la necesitas.

~~~sh
dos-update check
sudo dos-update
~~~

El actualizador consulta la rama **develop** del repositorio oficial. Indica versión y revisión. Si aparece `Already current` ya estás al día. Si hay cambios, pide permiso para descargar, verifica SHA-256 y pide confirmación antes de sustituir el sistema. Una descarga rechazada deja intacta la instalación activa. Tras reiniciar, actualiza el índice y los paquetes.

~~~sh
sudo apt update
sudo apt upgrade
startx
~~~

Si se abre DDE automáticamente después de reiniciar, vuelve a DSH con F12 para ejecutar estos comandos. Si el escritorio no estaba instalado, sigue el paso 3 antes de ejecutar `startx`. Comprueba `df` antes de actualizar. Con el instalador anterior, escritorio y respaldo, la prueba de 1 MB dejó solo 18 304 bytes libres.

También puedes consultar la versión en **Settings → System updates**. `apt upgrade` actúa sobre los paquetes. `dos-update` actualiza el sistema base y los módulos nativos ya instalados. La fuente de confianza es la rama de desarrollo, que puede recibir cambios sin certificación dentro del juego. Para repetir exactamente dev.3 usa la revisión fija del paso 1.

## 5. Instalación sin Internet

1. Descomprime la distribución en tu PC. Copia **solo** `dos-offline.lua` a la raíz de la computadora. Si recibiste el archivo independiente, su nombre es `dos-offline-dev3.lua`. Puedes transferir el archivo a CraftOS o copiarlo con el mundo detenido en `<mundo>/computercraft/computer/<ID>/`. Comprueba el ID con `id` en CraftOS antes de cerrar el mundo. Evita sobrescribir otros archivos.
2. En una instalación previa ejecuta `sudo craftos`. En CraftOS usa `dos-offline update` para actualizar o `dos-offline` en una computadora vacía. Para el archivo independiente usa `dos-offline-dev3 update` o `dos-offline-dev3` respectivamente.
3. Sigue el paso 3. El instalador guarda los módulos una sola vez en el disco para que APT funcione sin red. Elimina o mueve archivos antiguos solo después de comprobar tu respaldo. Una instalación en línea descarga los módulos cuando los pides y requiere acceso al repositorio para añadir otros.
4. Si usas el código fuente, `python3 tools/build.py` genera el instalador en `dist/dos-offline.lua`. Con Linux puedes comprobar los archivos de la distribución mediante `sha256sum --check SHA256SUMS` desde la carpeta extraída.

## 6. Pantalla, ventanas y teclado

Para la pantalla integrada usa **F1 → Settings → Profile → Performance**. Los ajustes de dev.2 se conservan como Custom. Prueba `dpx calibrate` en DSH y pulsa Q para salir. Consulta [perfiles y mediciones](performance.md).

| Acción | Control |
| --- | --- |
| Menú, Terminal, Files y Editor | F1, F2, F3 y F4 |
| Cambiar ventana o escritorio | F5 o F6 |
| Mosaico, minimizar y maximizar | F7, F8 y F9 |
| Cerrar ventana, pantalla completa y volver a DSH | F10, F11 y F12 |
| Mover o redimensionar | Arrastra el título o la esquina inferior derecha |
| Opciones de ventana | Clic derecho en el título |
| Abrir archivo y ver acciones | Doble clic o Enter, barra espaciadora para el menú |
| Copiar y pegar en el escritorio | Ctrl+C y Ctrl+V con una selección |
| Guardar, buscar, deshacer y rehacer en Editor | Ctrl+S, Ctrl+F, Ctrl+Z y Ctrl+Y |

Algunas teclas pueden quedar en manos del juego, el sistema anfitrión o un mod. Puedes cambiar las teclas de menú y terminal en **Settings**. Los programas interactivos de pantalla completa y el actualizador se usan desde DSH tras pulsar F12.

Para una pantalla mayor coloca un **Advanced Monitor** a la derecha de la computadora, o cambia `right` por su nombre real. Desde DSH ejecuta lo siguiente.

~~~sh
peripherals
dpx
dpx right
dde --monitor right
~~~

DDE solicita escala 0.5 y admite toques. Usa el teclado de la computadora para escribir. El mínimo es 22 × 10 celdas. Si la pantalla es pequeña, amplía el conjunto de bloques del monitor. Una terminal de 51 × 19 caracteres ofrece 102 × 57 posiciones semigráficas, con dos colores por celda y hasta 16 simultáneos. **800 × 600 es un lienzo lógico**. El resultado se reduce al dispositivo real.

Empieza con **Settings → DPX virtual → native**, filtro `area` para reducir fotografías, `nearest` para pixel art y límite de 15 FPS. Compara `ordered` y `floyd` al mostrar degradados. Un modo virtual mayor puede costar más tiempo sin aportar detalle. En **Performance** observa los tiempos, celdas modificadas y FPS que tu equipo realmente consigue.

## 7. Internet, imágenes y fondos

~~~sh
netctl status
sudo netctl on
ping https://example.com
browser https://example.com
~~~

`ping` realiza una petición HTTP. El módem de Rednet es independiente. En el escritorio abre **Browser → Go**, escribe la dirección y confirma. **Tab** abre el menú. Usa **Links** para acceder a enlaces o imágenes, **Save** para guardar una página o recurso, y **Menu** para pestañas, historial, marcadores, búsqueda y zoom de texto. En Browser 2 pulsa un número de imagen para cargar la miniatura en la página. Pulsa de nuevo para abrir Photos. Re Pág y Av Pág desplazan el texto. Esc descarta la respuesta sin escribir el archivo. Si HTTP ya envió la petición, habrá que esperar a que responda o expire. Admite páginas estáticas. Aplicaciones que necesitan JavaScript, sesiones de navegador o formularios complejos pueden quedar vacías.

Para descargar una imagen desde DSH, sustituye la URL de ejemplo por una dirección directa válida. Conserva las comillas si contiene parámetros y elige un archivo nuevo.

~~~sh
wget 'https://tu-servidor.example/fondo.png' fondo.png
image fondo.png quality
~~~

Puedes usar `image fondo.png fast`. Alterna con F, amplía con + o la rueda, desplázate con las flechas y sal con Q. En Photos, Q alterna calidad y rapidez.

En DDE usa **Settings → Wallpaper → Download image** o **Photos → Open** para previsualizar, **Fit** para ajustar y **Wall** para aplicar al escritorio actual. En **Photos**, **Save** guarda el original sin cambiar su resolución. Amplía con la rueda o las teclas + y -, desplázate con las flechas y pulsa Home para volver al encuadre inicial. Los tres fondos incluidos son `dusk`, `tide` y `plum`. El cambio automático es opcional. El visor admite PNG no entrelazado compatible, BMP sin compresión de 24 o 32 bits, PPM P6 simple y NFP. Límite de descarga de 512 KiB y hasta 1 048 576 píxeles de origen. Para JPEG, WebP o el primer fotograma de un GIF, convierte el archivo en tu PC con Pillow.

~~~sh
python3 -m venv .venv
.venv/bin/python -m pip install Pillow
.venv/bin/python tools/convert.py foto.webp fondo.png --cols 51 --lines 19
~~~

En Windows usa `py -m venv .venv` y sustituye `.venv/bin/python` por `.venv\Scripts\python.exe`. Usa las dimensiones en caracteres de tu monitor al convertir. Copia los medios preconvertidos a `<mundo>/computercraft/computer/<ID>/dos/home/<usuario>/` con el mundo detenido, o descárgalos con `wget` desde un servidor permitido. Los archivos copiados fuera de DOS pueden requerir ajustar la propiedad con `sudo chown usuario archivo`.

## 8. Audio

Coloca un **Speaker** junto a la computadora. Comprueba que aparece con `audio devices`. Si hay varios, por ejemplo, usa `audio device left`. Prueba una nota y luego reproduce un archivo real desde tu carpeta personal.

~~~sh
audio devices
audio test
audio volume 50
audio play cancion.dfpwm
audio status
audio pause
audio resume
audio stop
~~~

El menú **Music → Menu** abre archivos o direcciones, explora carpetas y permite seleccionar el Speaker. **Mixer** controla el volumen. Coloca una portada `cover.png` en la misma carpeta y usa **Show cover**. Se admiten DFPWM, PCM crudo mono con signo de 8 bits a 48 kHz y WAV PCM de 8 o 16 bits mono o estéreo entre 8 y 96 kHz. La pausa espera al bloque aceptado por el dispositivo. Las direcciones HTTP se descargan en memoria hasta 512 KiB. Para pistas más largas usa archivos locales y comprueba la capacidad.

Con FFmpeg en el PATH y Python 3, ejecuta esta orden en tu PC. Los 30 segundos de muestra ocupan unos 180 kB en DFPWM.

~~~sh
python3 tools/audio.py cancion.mp3 cancion.dfpwm --seconds 30
~~~

En Windows usa `py tools/audio.py cancion.mp3 cancion.dfpwm --seconds 30`. El mismo resultado se puede obtener directamente con `ffmpeg -n -i cancion.mp3 -vn -t 30 -ac 1 -ar 48000 -c:a dfpwm -f dfpwm cancion.dfpwm`.

## 9. Discord

### Publicar sin configurar un bot

En un canal privado donde tengas permiso, crea un [webhook de entrada](https://docs.discord.com/developers/resources/webhook) desde Integraciones y copia su URL. Usa **Discord → Webhook** o `discord send` en DSH. Introduce la URL en el campo oculto, escribe el mensaje y confirma. Se publica como webhook. La URL permite enviar mensajes al canal. Úsala solo en un mundo de confianza y elimina el webhook al terminar. No hay acceso a la cuenta personal. Lee las [condiciones de DOS Connect](extensions.md).

### Consultar canales con un bot autorizado

Usa un mundo y un servidor de Discord privados de prueba. Cualquier persona con acceso a la computadora del juego podría actuar como ese bot mientras la sesión esté abierta. Los operadores del servidor de Minecraft pueden observar datos. Usa permisos mínimos y revoca el token después de la prueba.

1. Crea una aplicación propia en el [portal de Discord](https://discord.com/developers/applications). Configura su bot y una instalación en servidor con el alcance `bot`. Haz que un administrador autorizado la instale en tu servidor de prueba.
2. Limita el rol a un canal de texto. Para leer hacen falta **View Channel** y **Read Message History**. Concede **Send Messages** solo si vas a escribir, **Add Reactions** para reacciones nuevas y **Read Message History** para reaccionar. Evita Administrator.
3. En la sección **Bot** comprueba **Message Content Intent**. Solicita la autorización de Discord cuando corresponda. Sin ella pueden aparecer mensajes sin contenido ni archivos. Consulta la [documentación de mensajes](https://docs.discord.com/developers/resources/message).
4. En DDE abre **Discord → Menu → Connect bot**. Introduce únicamente el token temporal de ese bot en el campo oculto, sin el prefijo `Bot`. Nunca uses la contraseña de Discord, un token personal ni la línea de comandos para un secreto. El programa no guarda el token en la configuración.
5. Elige el servidor y luego **#** o **Menu → Channels**. **Old** carga anteriores, **Sync** actualiza y **Find** busca en los mensajes locales. Selecciona un mensaje para responder, reaccionar, abrir un enlace, ver el avatar o descargar un adjunto compatible. Seleccionar una reacción ejecuta esa acción con la identidad del bot.
6. **Send** o Enter abre la confirmación. Por defecto queda seleccionado **Cancel**. Usa **Confirm** únicamente para una publicación autorizada. Los mensajes se envían como bot. **Menu → Disconnect** cierra la sesión. Revoca el token en el portal.

El cliente consulta la API REST con espera adaptativa. La lectura es periódica. Los permisos del bot determinan el acceso. No hay cuenta personal, llamadas, mensajes directos ni ejecución de Discord Web. En DSH también se conservan `discord read ID_DEL_CANAL` y `discord send`, este último mediante webhook confirmado.

## 10. Recuperación y problemas frecuentes

| Problema | Qué hacer |
| --- | --- |
| `startx` o `dos-update` desconocido | Verifica que instalaste al menos dev.2 y estás en DSH. En dev.1 empieza por el paso 1. |
| `Unavailable` o faltan paquetes | Comprueba `cat /etc/apt/channel` y `cat /etc/apt/sources.list`. Selecciona `stable` con `stable builtin`. Repite `sudo apt update`. Respeta repositorios externos que hayas configurado. |
| HTTP deshabilitado o bloqueado | Revisa `netctl status` y la política del servidor. Para los paquetes locales usa el instalador sin conexión. |
| El escritorio no inicia | Prueba `dde --safe-mode`. Para restablecer preferencias usa `dde --reset-config` y confirma. |
| Error de espacio | Conserva una copia externa de tus respaldos y medios. Mueve fuera del disco los archivos que ya tengas respaldados. Verifica `df` y reintenta. |
| Error después de confirmar la actualización | Si regresaste a CraftOS ejecuta `startup`. Si quedó un diario, vuelve a ejecutar el instalador comprobado con `update` para recuperar la operación. |
| Error 401, 403 o 429 en Discord | Revisa el token, luego los permisos y finalmente el tiempo de espera. Evita reintentos repetidos. |

En CraftOS, `startup single` arranca sin escritorio y pide la clave de root. `startup verbose` muestra la secuencia de carga. `dos-next repair` restaura los componentes de esa revisión y puede restablecer el perfil y las fuentes APT. Protege primero los archivos modificados. Si hay un estado ambiguo, conserva todo y restaura juntos `/dos`, `/startup.lua` y `/dos-uninstall.lua` del mismo respaldo externo. La carpeta `/dos-backup-…` contiene el árbol anterior. Consulta [administración](admin.md) y [pruebas pendientes dentro de Minecraft](validation.md).

Para desinstalar, `sudo dos-uninstall` pide elegir el respaldo y escribir `UNINSTALL`. No hace falta desinstalar para actualizar.
