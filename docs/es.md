# DOS en español

Versión de desarrollo 1.0.0-dev.1. Usa una **Advanced Computer de prueba** en Minecraft 1.20.1 con Fabric y CC:Tweaked 1.116.1. El instalador y el arranque se probaron con Cobalt y dispositivos simulados. Falta probarlos dentro del juego.

## Instalación

Desde la raíz de CraftOS, con HTTP habilitado, ejecuta estas líneas por separado.

~~~sh
wget https://raw.githubusercontent.com/spencezero12/DOS/98569a2be451c84745a0af46c265148a874e1b54/install.lua dos-install.lua
dos-install
~~~

Para instalar sin internet, copia dos-offline.lua a la computadora y ejecuta dos-offline. También puedes generarlo en Void Linux con python3 tools/build.py desde la raíz del proyecto. El archivo aparece en dist.

Elige nombre de equipo, idioma es y un usuario en minúsculas. Define contraseñas distintas para root y tu cuenta. Usa claves exclusivas del juego. Confirma con y para activar el arranque y reiniciar. DOS guarda una copia del startup.lua anterior. La traducción cubre parte de los mensajes de sesión. La ayuda técnica está en inglés.

~~~sh
sysinfo
echo "Hola $USER" > saludo
cat saludo | grep Hola
sudo apt update
sudo apt install hello
hello
browser https://example.com
~~~

En el navegador usa las flechas, Enter para abrir un enlace numerado, F2 para guardar y Q para volver. Lee HTML estático. Las páginas que requieren JavaScript o autenticación pueden aparecer vacías.

## Imágenes

Usa wget URL foto.png con una URL directa entre comillas simples. Luego ejecuta image foto.png o image foto.png right para el monitor derecho. También funciona image URL sin guardarla. Q cierra el visor. Para probarlo sin internet copia [pixels.lua](../examples/pixels.lua) a tu carpeta personal, ejecuta lua pixels.lua y después image pixels.ppm.

Una terminal de 51 × 19 celdas ofrece 102 × 57 posiciones de color. Cada celda admite dos colores de una paleta común de 16. La imagen conserva sus proporciones. Para más detalle conecta un Advanced Monitor grande. Se admiten PNG no entrelazados de hasta 8 bits por canal, BMP sin compresión de 24/32 bits, PPM P6 simple y NFP. Límite de 512 KiB y 1 048 576 píxeles de origen. Para JPEG o WebP usa el [conversor opcional](../tools/convert.py) en tu PC.

## Discord

En un servidor de confianza, discord read ID_DEL_CANAL muestra hasta diez mensajes con un bot autorizado. discord send solicita un webhook, el texto y confirmación. Introduce los secretos solo dentro del juego en los campos ocultos. No uses tu cuenta personal ni compartas tokens. El cliente evita guardar credenciales. Un administrador del servidor podría observarlas. Usa permisos mínimos, un canal privado de prueba y revoca las credenciales después.

## Administración y recuperación

Usa sudo para una orden administrativa, man NOMBRE para consultar la ayuda, nano ARCHIVO para editar, F2 para guardar y F3 para salir. Con jobs y fg puedes consultar y recuperar tareas. netctl status informa si HTTP está disponible. El servidor decide a qué sitios se puede conectar. Rednet empieza desactivado.

Con sudo craftos vuelves a CraftOS. Desde allí usa startup verbose para ver el arranque, startup single para entrar como root con contraseña o dos-install repair para reparar. Conserva el respaldo antes de borrar nada. sudo dos-uninstall permite elegir el respaldo completo y exige escribir UNINSTALL. Los archivos personales quedan en una carpeta dos-uninstalled con marca de tiempo.

Para informar fallos sigue el [protocolo](validation.md). Basta indicar el equipo, versión, paso, resultado y mensaje de error sin datos privados.
