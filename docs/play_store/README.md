# Google Play

App **gratuita** con una compra única dentro, «Juego completo».

## Decisiones

| Duda | Decisión |
|---|---|
| Qué es gratis | Zonas I y II (niveles 1-50). Los demás se ven en el mapa con un candado |
| Cómo se cobra | Compra única dentro de la app (`full_game`). Sin servidor que la compruebe |
| Primera prueba | **Sin vender**: con cuenta personal, vender hace pública la dirección. La ventana dice «Próximamente» |
| Cuenta | Personal; más adelante quizá de organización |
| Identificador | `com.tonyjdev.mazecube` (definitivo desde la primera subida) |
| Dónde se prueba | Prueba interna, después prueba cerrada y producción |
| Enciclopedia | Con lo no descubierto bloqueado, igual que en el juego completo |
| Móvil de desarrollo | Conserva el juego completo; la demo se instala aparte, como `com.tonyjdev.mazecube.demo` |

**Alternativas descartadas:** una app de demo separada (los jugadores perderían el progreso al pasar a la
completa) y una app de pago (habría que pagar para probarla).

## Cómo funciona

- La demo es el perfil de exportación «Play demo», con la característica `demo`. El código la mira en
  `Levels.demo`; el límite está en `Levels.DEMO_LEVELS`. Las demás versiones tienen todos los niveles.
- La compra está en `scripts/full_game.gd` (conexión con Google Play) y `scripts/full_game_panel.gd` (la ventana).
  Usa el complemento oficial `addons/GodotGooglePlayBilling` (3.3.0), que solo se activa en `tools/export_play.sh`.
- Para abrir la venta: `FullGame.selling = true` en `scripts/full_game.gd`. Mientras sea `false`, la app no lleva los
  pagos de Google Play ni su permiso.
- La compra de verdad solo se puede probar con la app instalada **desde Play**. Con `--movil` la ventana sale, pero
  avisa de que no puede conectar.
- `tools/create_upload_key.sh` crea la clave de subida (una sola vez).
- `tools/export_play.sh` genera el AAB para Play; con `--movil`, un APK de la demo que convive con el juego
  completo. Las opciones están explicadas en el propio archivo.
- El número de versión es el número de commits. El nombre de versión se cambia a mano en
  `project.godot` (`config/version`). Los dos se ven en el menú, abajo a la derecha: «v0.1.0 (147)».

**La clave y su contraseña no están en el repositorio** (es público). Hay que guardar copia de las dos.

**Aviso:** el juego instalado por USB y el de Play tienen el mismo identificador y distinta firma. En el móvil de
desarrollo no se puede instalar el de Play sin desinstalar antes el otro, y con él su progreso.

## Pendiente

- [x] Crear la clave de subida
- [x] Ficha: textos, icono, imagen de cabecera y capturas (español e inglés): [`ficha.md`](ficha.md)
- [x] Correo de contacto: info@tonyj.dev
- [x] Política de privacidad publicada: <https://tonyj.dev/legal/roll-to-the-end-of-the-world.html> (texto en [`privacidad.md`](privacidad.md))
- [x] Generar el AAB firmado: `mazecube-demo-149.aab`
- [ ] Verificación de la cuenta por parte de Google (hasta entonces no deja crear la aplicación)
- [ ] Crear la aplicación en Play Console
- [ ] Rellenar los formularios: [`formularios.md`](formularios.md)
- [ ] Subir el AAB a prueba interna
- [ ] Invitar a los probadores
- [ ] Antes de publicar la versión con estadísticas (ver [`estadisticas.md`](../estadisticas.md)):
  - [x] Borrador de la política, respuestas del formulario y ficha
  - [x] Responsable de los datos y edad mínima: 16 años
  - [ ] Poner 16 años o más en «Público objetivo» de Play Console
  - [x] *Requests* desactivado en Dokploy
  - [x] Publicar la política nueva en `tonyj.dev`
  - [ ] Cambiar «Seguridad de los datos» y la descripción de la ficha en Play Console
- [ ] Prueba cerrada: al menos 12 probadores apuntados durante 14 días seguidos (cuenta personal nueva)
- [ ] Pedir el acceso a producción
- [ ] Declaración de comerciante (antes del 1 de febrero de 2027)

Para vender, más adelante:

- [ ] Cuenta de organización o domicilio que se pueda enseñar, y perfil de pagos
- [ ] Producto único con el id `full_game` y su precio (activarlo)
- [ ] Añadir a los probadores como probadores de licencias, para que no se les cobre
