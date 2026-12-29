# Respuestas para los formularios de Play Console

Valen para la versión **sin compras**. Al abrir la venta hay que repasar las marcadas con 🛒. Los nombres de los
apartados pueden variar un poco en la consola. Léelas antes de enviarlas: la declaración es tuya.

| Apartado | Respuesta | Por qué |
|---|---|---|
| Acceso a la aplicación | Todo disponible sin acceso especial | No hay cuentas ni contraseñas |
| Anuncios | No contiene anuncios | |
| Seguridad de los datos 🛒 | Sí recopila datos, opcionales (ver abajo) | Estadísticas de juego, si el jugador acepta |
| ID de publicidad | No lo usa | |
| Público objetivo | 16 años o más (16-17 y 18 o más) | Con 16 años se puede dar el consentimiento propio en toda la Unión Europea. El aspecto es colorido: Google puede preguntar si atrae a niños |
| App de noticias, salud, finanzas o gobierno | No | |
| Política de privacidad | <https://tonyj.dev/legal/roll-to-the-end-of-the-world.html> | Texto en `privacidad.md` |

## Seguridad de los datos

**Para la versión con estadísticas.** Con la 149, que no envía nada, la respuesta es «no recopila ni comparte datos». Una
app que solo está en prueba interna no tiene que rellenarlo; [en prueba cerrada, sí](https://support.google.com/googleplay/android-developer/answer/10787469?hl=es).
El formulario vale para toda la app: hay que cambiarlo al subir la primera versión con estadísticas a la prueba cerrada.

| Pregunta | Respuesta |
|---|---|
| ¿Recopila o comparte datos de los tipos indicados? | Sí |
| ¿Se cifran todos en tránsito? | Sí (HTTPS) |
| ¿Se puede crear una cuenta? | No |
| ¿Hay forma de pedir que se borren los datos? | No: no se guarda de quién son, así que no se pueden localizar. Se borran solos a los 12 meses |

| Tipo de datos que hay que marcar | Qué es en el juego |
|---|---|
| Actividad en la app → **Interacciones con la app** | Niveles empezados, superados y dejados, muertes, tiempo, giros y estrellas |
| Información y rendimiento → **Registros de fallos** | Mensajes de error |
| Información y rendimiento → **Diagnóstico** | FPS, calidad gráfica, modelo del móvil y versión de Android |

En los tres: **recopilado, no compartido** · no es efímero (se guarda) · **opcional** (el usuario elige) · finalidad:
**Análisis**. No es «compartir» porque Hostinger y Cloudflare actúan como proveedores del servicio.

**No marcar** «Identificadores del dispositivo o de otro tipo» ni «Ubicación»: no se envía ningún identificador, y de la IP
no se saca ni se guarda nada. Google no dice en qué tipo va el modelo del móvil; «Diagnóstico» es lo más cercano.

## Clasificación por edad (cuestionario IARC, categoría «Juego»)

| Pregunta | Respuesta |
|---|---|
| Violencia | Sí, leve y de fantasía: cubos y criaturas geométricas que se rompen en trozos. Sin sangre ni personas |
| Miedo | Jefes y zonas oscuras, sin escenas de terror |
| Sexo, desnudez, lenguaje soez, drogas, alcohol o tabaco | No |
| Apuestas, reales o simuladas | No. Los cofres dan unas pocas monedas del juego, que no se pueden comprar |
| Los usuarios se comunican o comparten contenido | No |
| Comparte la ubicación | No |
| Compras digitales 🛒 | No |

## Declaración de comerciante

Obligatoria antes del 1 de febrero de 2027. Con la app gratuita, sin anuncios y sin ventas puede corresponder
«no comerciante», pero es una declaración legal: consúltalo si tienes intención de vender pronto.
