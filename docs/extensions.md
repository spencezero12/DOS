# Pantalla y servicios externos · estudios para dev.3

## Discord y DOS Connect

En esta entrega se puede enviar **como webhook** con confirmación desde DDE o DSH. El webhook pertenece a un canal. No da acceso a leerlo, a DMs ni a la identidad de un usuario. Su URL es un secreto que pasa por el servidor de Minecraft. Se pide en un campo oculto para cada envío y se suprimen las menciones. Solo úsalo en un entorno privado de confianza. Elimina el webhook en Discord para revocarlo. El cliente con bot sigue disponible. Las pruebas de ambas vías usan respuestas locales.

La vinculación de cuentas personales quedaría a cargo de **DOS Connect**, una aplicación de escritorio aún sin implementar. No hay una sesión de usuario ni un canal de comunicación activo. El SDK es para integrar juegos. Antes del prototipo hay que confirmar que Discord admite este uso en un complemento de Minecraft y obtener acceso para una aplicación propia.

| Función oficial | Alcance y límites |
|---|---|
| Vincular la cuenta mediante OAuth2 | El usuario aprueba la aplicación. Con los permisos de presencia, `openid sdk.social_layer_presence`, se pueden ofrecer presencia y amigos. |
| Comunicación | `openid sdk.social_layer` habilita funciones específicas del SDK. La autorización no abre todos los servidores de la cuenta. |
| Mensajes directos | El SDK permite enviar y consultar DMs en el contexto autorizado. La guía limita la recuperación a 200 mensajes y 72 horas. Ambos jugadores deben haber jugado al juego. Hay mensajes efímeros que no persisten. |
| Canal vinculado | Conecta una sala del juego y un canal elegido. El miembro requiere `CanLinkLobby` en la sala y permisos de administrar, ver y enviar en el canal. La gestión de salas puede requerir infraestructura del desarrollador. |
| Pruebas y distribución | Las cuotas de desarrollo son por aplicación. Para ampliarlas en producción Discord revisa, entre otros requisitos, vinculación, presencia, incorporación al juego, amistades y controles de seguridad. |
| Void Linux | Discord clasifica Linux con glibc 2.31 o posterior como experimental. Comprobar ABI y SDK en la máquina real antes de distribuir. |

### Flujo propuesto para el anfitrión

1. Empezar en un mundo local privado. El anfitrión inicia el enlace en su navegador con el SDK oficial. Para un cliente público habilitado, generar un verificador PKCE por intento con CreateAuthorizationCodeVerifier, enviar el desafío y usar el verificador al intercambiar el código. Validar la redirección y la sesión. Mantener los secretos de cliente confidencial exclusivamente en el backend.
2. Empezar con presencia. Solicitar comunicación solo al activarla. Verificar el alcance concedido y deshabilitar las operaciones no autorizadas. El anfitrión guarda las credenciales en el llavero del sistema o solo en memoria. Ningún token personal ni del SDK debe pasar por Lua, el mundo, los registros o GitHub.
3. Un complemento local del cliente podría intercambiar eventos con el proceso del anfitrión mediante un socket de usuario con permisos restringidos. Emparejar explícitamente mundo, jugador y computadora. Autenticar cada sesión con un secreto efímero, número de secuencia y caducidad. Ofrecer únicamente acciones enumeradas. Bloquear por defecto mundos remotos y no cambiar los filtros de red de CC.
4. Mostrar destino y texto en el anfitrión y pedir confirmación para cada envío. Rechazar duplicados, respetar límites y no reenviar al reconectar. Desvincular revoca el token, cierra el canal y elimina los datos locales. Probar rechazo, expiración y revocación antes de habilitar DMs.

Consulta oficial de [Social SDK](https://discord.com/developers/social-sdk), [documentación](https://docs.discord.com/developers/), [repositorio](https://github.com/discord/discord-api-docs), [webhooks](https://docs.discord.com/developers/resources/webhook), [autorización](https://docs.discord.com/developers/discord-social-sdk/development-guides/account-linking-with-discord), [DMs](https://docs.discord.com/developers/discord-social-sdk/development-guides/sending-direct-messages), [canales](https://docs.discord.com/developers/discord-social-sdk/development-guides/linked-channels), [requisitos](https://docs.discord.com/developers/discord-social-sdk/core-concepts/communication-features) y [plataformas](https://docs.discord.com/developers/discord-social-sdk/core-concepts/platform-compatibility).

## DPX Extended en Fabric 1.20.1

La propuesta requiere código Java en servidor y cliente. La pantalla integrada tendría una textura RGB propia dibujada por la GPU del cliente. La precisión final dependerá también del espacio disponible en la ventana del juego y del escalado de la interfaz. El escritorio actual sigue usando el terminal normal.

| Superficie RGB de prueba | Bytes por imagen RGB24 | MB/s a 20 imágenes/s completas |
|---|---:|---:|
| 256 × 144 | 110 592 | 2.21 |
| 320 × 180 | 172 800 | 3.46 |
| 480 × 270 | 388 800 | 7.78 |
| 640 × 360 | 691 200 | 13.82 |
| 800 × 450 | 1 080 000 | 21.60 |

Valores calculados como ancho × alto × 3 bytes. Se excluyen cabeceras, cómputo y compresión. Son presupuestos teóricos por observador.

- **Lua y Java.** Negociar versión y resolución por computadora. Evaluar una API opcional registrada por ComputerCraftAPI.registerAPIFactory. Revalidar contra el JAR 1.116.1 antes de programar, ya que la documentación de la rama 1.20.x avanza. Copiar filas RGB empaquetadas y acotar dimensiones, área, longitud y bytes por segundo. No usar una llamada por píxel.
- **Datos.** Mantener una copia autoritativa en el servidor. Comparar mosaicos de 16 × 16, combinar rectángulos y probar RLE para zonas planas y DEFLATE por bloque para fotografías. Usar datos crudos cuando comprimir cueste más. Limitar el tamaño descomprimido. Descartar estados intermedios redundantes bajo carga.
- **Red.** Aceptar únicamente espectadores autorizados con la interfaz abierta. Enviar resolución y una imagen inicial en fragmentos limitados. Numerar cambios por sesión y revisión base. Ante una pérdida, solicitar resincronización. El servidor valida el foco, la sesión y las coordenadas de entrada.
- **Cliente.** Probar NativeImageBackedTexture y NativeImage para expandir RGB a RGBA y transferir regiones en el hilo de renderizado. Mantener la proporción y usar el rectángulo visible real. Convertir el puntero con la inversa de la escala, descontar márgenes y rechazar clics externos. Conservar clic y liberación. Liberar texturas al cerrar.
- **Compatibilidad.** Si falla la negociación, conservar DPX nativo, los eventos estándar y el texto legible. Empezar en 256 × 144 y medir latencia, tráfico, GC y tiempo de subida antes de incrementar la resolución. Ningún modo nuevo está disponible en esta versión.

Referencias de [API de CC](https://tweaked.cc/mc-1.20.x/javadoc/dan200/computercraft/api/ComputerCraftAPI.html), [terminal](https://tweaked.cc/module/term.html), [ratón](https://tweaked.cc/event/mouse_click.html), [texturas 1.20.1](https://maven.fabricmc.net/docs/yarn-1.20.1%2Bbuild.10/net/minecraft/client/texture/NativeImageBackedTexture.html), [NativeImage](https://maven.fabricmc.net/docs/yarn-1.20.1%2Bbuild.10/net/minecraft/client/texture/NativeImage.html) y [red Fabric](https://wiki.fabricmc.net/tutorial:networking).

## Navegación moderna opcional

Un proceso externo podría usar [contextos separados de Playwright](https://playwright.dev/docs/browser-contexts) sin cookies del perfil personal. Convertir el árbol de accesibilidad en texto, enlaces numerados y miniaturas sería más legible en 51 × 19 que retransmitir capturas. Con una textura RGB se podrían probar capturas diferenciales. Sería necesario aislar el proceso, exigir consentimiento local, limitar destinos y redirecciones, bloquear acceso a archivos y redes privadas y no exponer un servicio público. Queda pendiente. Browser 2 funciona sin este proceso.
