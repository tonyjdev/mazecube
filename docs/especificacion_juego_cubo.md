# Juego de puzles del cubo — Especificación inicial

> Documento de referencia con las características acordadas hasta el 7 de noviembre de 2026. Nombre del juego: **Roll to the End of the World** (decidido el 25 de diciembre de 2026; nombre provisional anterior: *Maze Cube*).
>
> Estados usados en este documento:
> - **Confirmada / Decidido:** acordado explícitamente.
> - **Implementada en el prototipo:** comportamiento propuesto durante el desarrollo y presente en el prototipo, pendiente de confirmación definitiva.

## 1. Concepto

Juego de puzles para móviles Android en el que un cubo recorre automáticamente un laberinto formado por casillas. El jugador únicamente puede cambiar su rumbo hacia la izquierda o hacia la derecha para llevarlo desde un punto de inicio (A) hasta una meta (B).

El diseño busca combinar **lógica y planificación** con **controles y reglas fáciles de entender**, dirigido también a jugadores poco familiarizados con los juegos de estrategia.

## 2. Mecánica principal — Confirmada

### 2.1. Movimiento automático

- El cubo avanza de forma automática siguiendo su dirección actual.
- El jugador no necesita mantener pulsado un control para avanzar.
- El recorrido está organizado en casillas de un laberinto.

### 2.2. Rodar sobre las aristas

- Cada avance de una casilla consiste en **volcar el cubo 90° sobre la arista inferior situada en la dirección de desplazamiento**.
- El cubo apoya sucesivamente distintas caras sobre el suelo.
- Por defecto el cubo es **blanco** en todas sus caras, con las **aristas en gris claro**; la iluminación y las sombras bastan para distinguir las caras.
- **No se desliza, no salta y no rota sobre su propio eje vertical para cambiar de rumbo**. Las únicas excepciones son el **dash** (se arrastra) y el **pisotón** (salta), que pide el jugador (apartado 2.16).
- Durante el vuelco, la arista utilizada como pivote permanece en contacto con el suelo.

### 2.3. Controles: dos acciones

- **Izquierda:** el siguiente movimiento del cubo es un vuelco de 90° hacia la izquierda respecto a su rumbo actual.
- **Derecha:** el siguiente movimiento es un vuelco de 90° hacia la derecha respecto a su rumbo actual.
- Tras el giro, la dirección elegida pasa a ser el nuevo rumbo de avance automático.
- Los controles son **relativos al rumbo del cubo**, no a direcciones absolutas del tablero o de la pantalla.
- **Media vuelta:** pulsar **izquierda y derecha a la vez** (ver apartado 2.12).
- **Dash** y **pisotón:** deslizar el dedo hacia arriba o hacia abajo (ver apartado 2.16).
- **Inmunidad:** deslizar el dedo hacia un lado (ver apartado 2.22).

**Ejemplo:** si el cubo avanza hacia arriba en el tablero y el jugador pulsa izquierda, vuelca sobre la arista inferior izquierda y continúa avanzando hacia la izquierda. Si después vuelve a pulsar izquierda, su nuevo rumbo será hacia abajo.

### 2.4. Rebote contra paredes — Confirmada

- El cubo está **siempre en movimiento**: nunca se detiene al encontrar un obstáculo.
- Cuando la casilla siguiente en su rumbo es una **pared o el borde del tablero**, el cubo **rebota**: invierte su rumbo y continúa avanzando automáticamente en sentido contrario.
- El rebote es **inmediato**, sin animación de choque ni inclinación hacia la pared: el siguiente movimiento ya es un vuelco normal de 90° en la dirección opuesta.
- El nuevo sentido pasa a ser el rumbo actual, por lo que los giros posteriores a izquierda o derecha son relativos a él.

**Ejemplo:** si el cubo avanza hacia la derecha y la casilla siguiente es una pared, vuelca hacia la izquierda y sigue avanzando hacia la izquierda hasta que el jugador gire o encuentre otro obstáculo.

### 2.5. Giros hacia una pared — Confirmada

- Si el jugador pide un giro y **la casilla en esa dirección está bloqueada** (pared o borde), el giro **no se realiza** y el cubo **continúa moviéndose en su rumbo actual**.
- El giro descartado no se guarda para más adelante: se pierde.
- Si después de descartar el giro la casilla de delante también está bloqueada, se aplica el rebote del apartado 2.4.

**Ejemplo:** si el cubo avanza hacia arriba, a su derecha hay un muro y el jugador pulsa derecha, el cubo sigue avanzando hacia arriba.

### 2.6. Indicador de rumbo — Eliminado

- **No hay flecha de rumbo** sobre el cubo (se quitó, también su opción). Las indicaciones de giro de la pantalla se resaltan al pulsar.
- Si el giro no se puede realizar (apartado 2.5), suena un aviso y el móvil **vibra muy levemente** (si la vibración está activada).

- **Giros guiados — Implementada en el prototipo:** en los niveles 1 (izquierda → derecha → izquierda) y 2 (2 a la izquierda, 3 a la derecha y 2 a la izquierda, para ver los giros con el cubo en otros rumbos), para aprender a girar, al llegar a cada esquina el juego se pone en **cámara lenta** y salen dos **flechas rojas**: una sobre el cubo, que recorre una y otra vez el camino que hay que seguir, doblándose en forma de L (primero la punta y luego la cola), y otra abajo que señala el lado que hay que pulsar.
  - Solo se puede pedir **ese giro y en ese momento**; cualquier otra pulsación o deslizamiento se descarta con el aviso de siempre.
  - Si no se hace, el cubo rebota y, al volver a la esquina, las flechas salen otra vez.
  - En el **nivel 3** solo sale la **flecha del cubo**, una casilla antes de la esquina, **sin cámara lenta** y con todos los controles libres. Si se pulsa ya el lado que señala, el giro se hace al llegar a la esquina.
  - En el **nivel 4**, igual que en el 3, pero con la flecha **casi transparente** (un 75 %).
  - En el **nivel 5**, la flecha empieza al 50 % y **se aclara con cada giro correcto**; tras **10** ya no sale. Al reiniciar vuelve a empezar.
- **Fichas de las mecánicas — Implementada en el prototipo:** la primera vez que el cubo se acerca (a 3 casillas o menos, de frente) a una de estas mecánicas, la partida se detiene y unas **pizarras con dibujos** explican qué se puede hacer. Se quitan tocando la pantalla.
  - **Llaves y puertas**, **muros agrietados** (choque, dash y pisotón), **cofres** (dash y pisotón), **botones y barrotes**, **puentes colgantes**, **antorchas y hacheros**, y **enemigos** (a 5 casillas o menos y solo si se tiene el dash o el pisotón).
  - Si aún no se tiene el dash o el pisotón, su pizarra sale apagada con el aviso **«En la tienda»**; la ficha vuelve a salir una vez más cuando ya se tiene alguno.

### 2.7. Momento en que se aplica un giro — Implementada en el prototipo

- La pulsación se detecta en cualquier momento, pero el giro se aplica en el **siguiente límite entre casillas**, cuando el cubo termina el vuelco en curso y antes de empezar el siguiente.
- Para girar en una casilla hay que pulsar mientras el cubo rueda hacia ella o mientras está apoyado en ella.
- Si se pulsa varias veces antes de que se aplique, **solo cuenta la última pulsación** (dos pulsaciones a la izquierda no producen un giro de 180°).
- **No se puede girar en la casilla de salida:** el primer movimiento de cada nivel es siempre en el rumbo inicial, porque no hay tiempo de reacción. Los niveles se diseñan teniendo en cuenta esta regla.

### 2.8. Llaves y puertas — Confirmada

- **Llave:** abre una puerta. El cubo la coge al llegar a su casilla; en ese momento la llave **sube desde su sitio en el mapa hasta encima del cubo** (≈0,45 s, frenando al llegar y siguiendo al cubo aunque siga rodando), donde **sigue girando** sobre sí misma.
- Mientras está en el mapa, la llave **gira despacio sobre sí misma**.
- El cubo **solo puede llevar una llave** a la vez. Si ya lleva una y pasa por la casilla de otra, no ocurre nada: la otra llave se queda en el mapa.
- **Puerta:** un bloque más estrecho que el cubo que cierra el pasillo de muro a muro, girado 90° según la dirección de los muros que la rodean.
- Cada llave está asociada a **su propia puerta**, y ambas tienen el **mismo color**. Una llave no abre puertas de otro color. Colores disponibles: **amarillo, naranja, rojo, azul y verde**.
- Una puerta cerrada se comporta como una **pared**: el cubo rebota al chocar con ella (apartado 2.4) y los giros hacia ella se descartan (apartado 2.5), **aunque se lleve su llave**.
- Si el cubo **choca de frente** con una puerta llevando su llave, la **llave vuela desde encima del cubo hasta la puerta** girando y **encogiéndose hasta desaparecer** (0,4 s), y entonces la **puerta se hunde en el suelo** (unos 0,6 s). La casilla **ya se puede atravesar** desde el choque. El cubo **rebota igualmente** en ese movimiento; para pasar por el hueco tiene que volver.
- Como solo se abren de frente, cada puerta debe tener por al menos uno de sus lados un tramo recto por el que el cubo pueda llegar hasta ella.
- Las puertas abiertas y las llaves cogidas se restauran al reiniciar el nivel.

**Ejemplo:** el cubo avanza hacia una puerta amarilla llevando la llave amarilla; al tocarla, la llave vuela hasta la puerta y desaparece, la puerta se hunde en el suelo y el cubo rebota. En la siguiente pasada atraviesa la casilla donde estaba la puerta.

### 2.9. Muros destructibles — Confirmada

- Muros que se rompen tras **varios golpes**. Se ven como **cubos de piedra con grietas**, más altos que las paredes normales.
- Cada muro tiene un **estado del 5 al 1**, que son los golpes que le quedan: el **5** tiene **pocas grietas** y el **1** **muchas**. Al llegar a **0** el muro se destruye.
- El jugador solo ve el estado por la **cantidad de grietas** (no hay número ni texto); cada golpe muestra al momento las grietas del nuevo estado, y el bloque tiembla: **cuatro empujones rápidos** y cortos en la dirección del golpe.
- Mientras está en pie se comporta como una **pared**: el cubo rebota al chocar con él (apartado 2.4) y los giros hacia él se descartan (apartado 2.5).
- Cada **choque de frente** le quita un golpe y el cubo rebota. El golpe que lo destruye **también rebota**; para pasar hay que volver.
- Al destruirse, el bloque se parte en **pedazos que caen** al suelo y después **desaparecen** (en torno a 1,5 s). Desde el instante de la destrucción la casilla **ya se puede atravesar**, aunque los pedazos sigan cayendo. Al destruirse, el móvil **vibra** (si la vibración está activada); al golpearlo sin romperlo, no.
- Para los power ups cuenta como un rebote contra una **pared**.
- Los muros destruidos se restauran al reiniciar el nivel.

### 2.10. Power ups — Confirmada

Objetos que el cubo coge al llegar a su casilla y que modifican su comportamiento durante un tiempo. Al cogerlos desaparecen del mapa (vuelven a su sitio al reiniciar el nivel). Cada tipo de power up tiene **sus propias reglas**, que pueden combinar:

- **Duración:** limitada (segundos) o ilimitada hasta que otra regla termine el efecto.
- **Acumulación:** si coger otro igual mientras está activo suma su efecto (con un máximo) o solo lo renueva.
- **Fin al rebotar o al dar media vuelta:** si el efecto termina al rebotar contra una pared o el borde del tablero, contra una puerta, al dar media vuelta, o en ningún caso.

Los power ups no cambian qué decisiones hay que tomar para resolver un nivel (el número mínimo de giros es el mismo), pero sí el ritmo al que hay que tomarlas.

#### Velocidad

- **Efecto:** aumenta la velocidad del cubo un **25%**.
- **Acumulable sumando:** cada uno suma un 25% sobre la velocidad base (×1,25 → ×1,50 → ×1,75 → ×2,00), con un **máximo de ×2** (4 acumulaciones); a partir de ahí coger más no acelera.
- **Duración ilimitada:** el efecto **solo se pierde al dar media vuelta** (apartado 2.12) o al morir. Rebotar contra una pared, el borde del tablero, una puerta o unos barrotes **no** lo quita.
- **Aspecto en el mapa:** un cubo pequeño semitransparente (≈30% de transparencia) que gira rápido sobre sí mismo.
- **Efecto visual:** mientras está activo, el cubo deja tras de sí un rastro de polvo que se desvanece en unos 2,5 segundos; con más acumulaciones el rastro es más opaco.
- **Cámara:** al ir más rápido, la cámara se aleja un poco (ver apartado 5).

### 2.11. Botones y barrotes — Implementada en el prototipo

- **Barrotes:** cierran un pasillo de muro a muro, como una puerta. Son **cinco lanzas horizontales** de metal gris, apiladas en altura, con la **punta en sentido alterno** (la primera hacia un lado, la segunda hacia el otro, y así sucesivamente).
- Al **abrirse**, cada lanza se desliza hacia el **lado contrario a su punta** y queda escondida dentro del muro de ese lado; al **cerrarse** vuelve a salir. La animación dura unos 0,3 s y las lanzas se mueven ligeramente escalonadas.
- Cada juego de barrotes tiene un **estado inicial** propio: **abierto o cerrado**.
- Unos barrotes **cerrados** se comportan como una **pared**: el cubo rebota al chocar con ellos y los giros hacia ellos se descartan. Abiertos, la casilla se atraviesa con normalidad. El cambio de estado es **instantáneo** para la lógica, aunque la animación siga.
- Para los power ups, rebotar contra unos barrotes cerrados cuenta como rebotar contra una **puerta**.
- **Botones:** están **pegados a la cara de un muro**: una placa metálica con un pulsador rojo. Solo se accionan cuando el cubo **choca de frente** con ellos; el cubo rebota y el pulsador se hunde y vuelve a salir. Al pulsarlo, el móvil vibra suavemente (si la vibración está activada).
- Para los power ups, el botón cuenta como una **pared**.
- Cada botón tiene asignados **uno o más juegos de barrotes**. Al pulsarlo, **todos** cambian de estado: los abiertos se cierran y los cerrados se abren. Un mismo juego de barrotes puede estar asignado a varios botones. Se puede pulsar tantas veces como se quiera.
- Como solo se accionan de frente, la casilla libre delante del botón debe permitir que el cubo llegue hasta él en esa dirección. En esa casilla no puede haber barrotes (se cerrarían encima del cubo).
- Los barrotes y botones se restauran a su estado inicial al reiniciar el nivel.

**Ejemplo:** un botón tiene asignados dos juegos de barrotes, uno abierto y otro cerrado. Al pulsarlo, el abierto se cierra y el cerrado se abre; al pulsarlo otra vez, vuelven a como estaban.

### 2.12. Media vuelta — Implementada en el prototipo

- Hay que **comprarla en una tienda** (apartado 2.24); hasta entonces, tocar los dos lados a la vez son dos giros normales.
- Al pulsar **izquierda y derecha a la vez**, el cubo cambia al **sentido contrario** al que lleva, igual que si chocara contra una pared. Si va hacia arriba, pasa a ir hacia abajo.
- Cuentan como «a la vez» si al pulsar un lado el otro **sigue pulsado** o se pulsó hace **menos de 0,15 s**. La primera pulsación pide un giro, pero la media vuelta lo sustituye.
- Se aplica en el **siguiente límite entre casillas**, como los giros (apartado 2.7): el cubo termina el vuelco en curso y da la media vuelta al llegar a la casilla.
- Es un movimiento **grande y costoso**: el cubo se queda **parado unos 200 ms**; por sus **cuatro lados sale humo gris** que se expande y se desvanece (≈0,8 s); la **cámara tiembla** levemente (≈0,25 s) y el móvil **vibra** (si la vibración está activada). En el futuro podría penalizar monedas.
- Para los power ups tiene su propia regla de fin (por ejemplo, se pierde la velocidad).
- El resolvedor de niveles **no la usa**: los niveles se diseñan y miden sin media vuelta, que queda como ayuda extra para el jugador. Para la estrella de giros cuenta como **2 giros** (apartado 2.21).

### 2.13. Enemigos — Implementada en el prototipo

Hay tres tipos de enemigos. Se mueven de casilla en casilla deslizándose (no vuelcan) y en tiempo real, independientemente del ritmo del cubo.

- Todos se mueven solo por casillas libres: las **puertas cerradas, los barrotes cerrados y los muros destructibles** también los detienen. **Nunca entran en la casilla de salida ni en la meta.**
- **Muerte del cubo:** si un **perseguidor** o un **patrullero** toca al cubo, el cubo **explota**: se hincha un instante y revienta en 27 pedazos con su mismo aspecto (blancos con aristas grises), saltan, rebotan en el suelo girando y se encogen hasta desaparecer (≈1,6 s en total, con una nube de polvo, temblor de cámara y vibración). **Cuando termina la explosión**, el cubo **vuelve a su casilla de salida** con el rumbo inicial. **Conserva la llave** que llevaba, **pierde los power ups**, y el tablero (puertas abiertas, muros rotos, barrotes) y los enemigos se quedan como estaban. Al reaparecer, el cubo espera oculto en la salida a que la **cámara llegue** hasta allí (como mucho 3 s) y solo entonces hace la **animación de aparición** (2 s, ver apartado 7.3; los enemigos siguen moviéndose pero no le pueden matar) y, ya rodando, es **invulnerable** durante 1,5 s más. Mientras dura, en lugar de parpadear, el cubo se **disuelve a medias**: se vuelve algo transparente y un dibujo de ruido que se mueve abre zonas muy translúcidas (nunca desaparece del todo) con un **borde azulado que brilla**. El efecto entra y sale suavemente.

#### Perseguidor (esfera)

- Esfera roja con ojos, parecida a los fantasmas de un comecocos.
- **No sabe dónde está el cubo**: mientras no lo detecta, **deambula** al azar por los pasillos (sin dar media vuelta salvo en un callejón sin salida), algo más despacio que el cubo (0,6 s por casilla).
- Cuando el cubo entra en su **radio de acción** (4 casillas de **recorrido**, no en línea recta: las paredes tapan), suena un aviso, se enciende y **tiembla rápido durante 0,5 s sin moverse de su casilla**, para que el jugador vea que va a por él; después **lo persigue** por el camino más corto, se enciende de un rojo más intenso, mira fijamente al cubo y acelera (0,46 s por casilla, algo más lento que el cubo, que tarda 0,4 s).
- Si el cubo se aleja más de 8 casillas de recorrido, le **pierde la pista** y vuelve a deambular.
- Al matar al cubo le pierde la pista y **no vuelve a buscarlo durante 3 s**, para que no se quede esperando junto a la salida.
- Los perseguidores y los patrulleros pueden cruzarse entre sí.

#### Puntos de origen y regeneración

- Los enemigos no se colocan directamente en el mapa: lo que el mapa marca como enemigo (`x`, `z`, `i`…`n`) es un **punto de origen** de ese tipo de enemigo, **invisible**. Puede haber varios repartidos por el mapa.
- Cada punto de origen **gestiona sus enemigos activos**: de **1** (por defecto, como un enemigo de los de antes) a **varios**, según la dificultad del nivel. Cuando destruyen a uno, el punto de origen crea otro pasado un tiempo al azar de **30 a 60 s** (los **patrulleros**, de **5 a 10 s**).
- En los niveles de prueba, los más difíciles (**50 giros o más**) tienen **2 enemigos por punto de origen**; el resto, 1. Los más **grandes** (580 casillas pisables o más: niveles 30, 31, 47, 52-55 y 126-132) tienen además **1, 2 o 3 puntos de origen extra** (perseguidores u obstáculos; 3 desde 730 casillas y 2 desde 640), cada uno en la casilla más alejada (en recorrido) de la salida, la meta y los demás puntos de origen. Un obstáculo extra solo se pone si no cambia el mínimo de giros del nivel.
- Al empezar o reiniciar el nivel, en cuanto el tablero termina de aparecer, cada punto de origen crea sus enemigos pasados **1-2 s** (cada uno con su propio tiempo).
- **Dónde aparecen:** en una casilla al azar a **5-10 casillas de recorrido** del origen (solo por casillas que pisan los enemigos). El radio se calcula según el espacio disponible: el menor desde 5 cuya zona tenga al menos 24 casillas, o 10 si no se llega. La casilla tiene que estar libre de otros enemigos, tener al menos una casilla vecina a la que moverse y estar a **más de 3 casillas de recorrido del cubo**; si en ese momento no hay ninguna así, se reintenta cada 0,5 s.
- Los **patrulleros** aparecen siempre en el **principio de su ruta** (la casilla del punto de origen).
- **Aparición:** el enemigo nuevo está **2 s quieto** en su casilla con el mismo efecto de **disolverse** que el cubo al reaparecer, con el **borde del color del enemigo**; surge de la nada en 0,5 s y el efecto se va en los últimos 0,5 s. Mientras aparece **no hace daño al cubo** (un obstáculo sí es sólido), pero se le puede destruir con un dash o un pisotón.

#### Patrullero (octaedro flotante)

- Octaedro morado que flota y gira sobre sí mismo. Recorre siempre **la misma ruta** y **nunca se sale de ella** (0,55 s por casilla).
- La ruta se define con tramos rectos desde su casilla: dirección (`R` derecha, `L` izquierda, `U` arriba, `D` abajo) y número de casillas, por ejemplo `"R3 D2 L3 U2"`.
  - **Línea recta:** un solo tramo (`"R4"`), de ida y vuelta.
  - **Ida y vuelta:** varios tramos que no vuelven al principio (`"R3 D2"`); al llegar al final, la recorre al revés.
  - **Circular:** los tramos acaban en la casilla de partida (`"R3 D2 L3 U2"`); la repite siempre en el mismo sentido.
- Si la siguiente casilla de su ruta está cortada (puerta, barrotes cerrados, muro destructible u obstáculo), **espera** a que se libere.
- **Regla de las tres salidas:** la ruta de un patrullero debe tener siempre **al menos tres salidas** (casillas libres junto a la ruta que no forman parte de ella) y **al menos una lateral**, es decir, que salga de una casilla intermedia de la ruta y no de uno de sus extremos (en una ruta circular todas las casillas son intermedias). Así el cubo siempre tiene una vía de escape: nunca hay un pasillo cuya entrada y salida coincidan con los extremos de la ruta, que sería imposible de atravesar porque el patrullero, al dar la vuelta, siempre acaba de frente al cubo.

#### Planta carnívora

- **No se mueve** y su bulbo es **sólido como un muro**, sin daño. Unos brotes rosas en el suelo marcan las casillas a las que llega (3, sin atravesar muros).
- Avisa **1,4 s**: se echa hacia atrás y pone **roja** la casilla en la que estará el cubo si no gira. Después la **muerde** (mata). Solo lo hace si se puede esquivar con un giro.
- Si falla, se queda **clavada 2,6 s**: no hace daño y se la destruye **chocando de frente con la cabeza** (3 monedas). El dash y el pisotón la destruyen siempre. Vuelve a salir en su casilla, como los demás enemigos.
- Está en 12 niveles de las zonas I y II: 21 (donde se presenta), 28, 31, 37, 39, 41, 43-46, 51 y 54. Detalles en [`planta_carnivora.md`](planta_carnivora.md).

#### Obstáculo (dodecaedro)

- Dodecaedro verde azulado. **No mata**: es **sólido como un muro**. El cubo rebota al chocar con él y los giros hacia él se descartan; los demás enemigos tampoco pueden atravesarlo. Nunca entra en la casilla del cubo (ni en la que está ni en la que va a entrar).
- **Se anticipa al jugador:** calcula el camino más corto del cubo hasta la meta (como si las puertas y los muros destructibles estuvieran abiertos, pero respetando los barrotes cerrados) y va a la casilla de ese camino a la que puede **llegar antes que el cubo**, la más cercana a él. Si no puede ganar la carrera a ninguna, va a la que menos ventaja le saque el cubo.
- Si ya está sobre ese camino, **se queda quieto bloqueándolo** (se oscurece). Cuando el cubo cambia de zona y su camino deja de pasar por él, **vuelve a moverse** para cortarle el paso en el nuevo camino.
- **No vigila siempre:** tiene una paciencia al azar de **3 a 8 s**. Cuando lleva ese tiempo quieto en la misma casilla, se aburre y se va a dar una vuelta por casillas al azar cercanas (mejor si están fuera del camino del cubo) durante 2,5-5 s, sin hacer caso al cubo; después vuelve a vigilar. Así **nunca bloquea una misma casilla más de 8 s seguidos** y el jugador siempre tiene ocasión de pasar.
- Repiensa su objetivo cada 0,35 s (su tiempo de reacción) y es más lento que el cubo (0,55 s por casilla), así que se le puede ganar una carrera.
- **Mecanismos para evitarlo:** los **barrotes** lo detienen igual que al cubo; pulsando un botón en el momento justo se le puede **encerrar** o dejar fuera.
- Si el cubo queda encajonado entre el obstáculo y un muro (bloqueado delante y detrás), rebota en su casilla a ritmo de vuelco hasta que se libere el paso.

### 2.14. Caída al vacío — Implementada en el prototipo

- Hay zonas del mapa **sin paredes y sin suelo**: el **vacío**. Fuera de los límites del mapa también es vacío. Los niveles con vacío son **islas** (salas con paredes y **mesetas** abiertas sin paredes) unidas por **puentes** de una casilla sobre el abismo; bajo el suelo y las paredes se ve un bloque de roca, algo más claro en las casillas del borde, para que el tablero parezca flotar.
- El vacío **no es un obstáculo**: el cubo **no rebota** en él y los **giros hacia el vacío se aplican** (no se descartan). En un puente, cualquier giro tira al cubo; al final de un puente o en el borde de una meseta hay que girar a tiempo.
- Si el cubo entra en el vacío, **vuelca por el borde**, **cae girando** (≈0,6 s, con un silbido que baja de tono) y **explota en el aire**: los pedazos siguen cayendo sin rebotar. Cuando termina la explosión vuelve a la salida igual que al morir por un enemigo (apartado 2.13). Se cae aunque esté en su tiempo de invulnerabilidad.
- Los enemigos nunca entran en el vacío.

### 2.15. Puentes colgantes — Implementada en el prototipo

- Un **puente colgante** es una fila recta de casillas de tablones sobre el vacío, con cuerdas a los lados y postes en los extremos. Une dos zonas con suelo y **no tiene muros a los lados** (a ambos lados hay vacío). Como en cualquier puente, girar sobre él tira al cubo al vacío.
- Es **inestable**: cada casilla tiene su propia **estabilidad**, que empieza siempre en el **100 %** y baja un **25 %** cada vez que el cubo **sale** de ella, vaya en la dirección que vaya (también al volver sobre sus pasos o dar media vuelta encima). Al perder estabilidad la casilla cruje y suelta un poco de polvo.
- El jugador ve el estado de cada casilla por el **polvo** que suelta y cae al vacío:
  - **100 %:** no suelta polvo.
  - **75 %:** cada 8-10 s cae alguna partícula (1-2).
  - **50 %:** cada 4-7 s caen algunas partículas (2-4).
  - **25 %:** cada 1-2 s caen partículas (4-7). Además, cada 3-5 s la casilla **se balancea** despacio durante ≈1,8 s: se ladea hasta unos 6° hacia un lado y otro, gira un poco sobre sí misma y cabecea (unos 3°), y se hunde y se desplaza de lado unos centímetros. Cada vaivén empieza hacia un lado al azar. Es solo visual: no afecta al cubo.
  - **0 %:** el puente se cae.
- Cuando **una casilla llega al 0 %**, el puente **aguanta todavía 3 segundos**: la casilla rota suelta polvo sin parar y tiembla, y cruje más fuerte. Pasado ese tiempo se cae **el puente entero**: las casillas se desprenden **una tras otra** empezando por la que se ha roto, caen girando con una nube de polvo y desaparecen en el abismo. Esas casillas pasan a ser vacío. Si el cubo sigue sobre el puente (o volcando hacia él), **cae con él** (y vuelve a la salida como en una caída normal).
- Como el cubo sale de la primera casilla mientras aún está sobre la segunda, un puente de dos casillas o más se puede **cruzar 4 veces**: la 4.ª travesía lo rompe, pero los 3 segundos de aguante dan tiempo a terminarla si no se entretiene uno encima. Uno de una sola casilla aguanta 4 travesías.
- El estado de los puentes **se mantiene** al morir el cubo, como el resto del tablero. Si se cae un puente imprescindible, hay que **reiniciar** el nivel desde el menú de pausa.
- Los enemigos no pisan los puentes colgantes (los patrulleros no pueden tener rutas que pasen por ellos), así que un puente también sirve para escapar de un perseguidor.

### 2.16. Dash y pisotón — En pruebas en el prototipo

Dos acciones especiales que se piden **deslizando el dedo**, sin botones en pantalla (apartado 7.5).

- Hay que **comprarlos en una tienda** (apartado 2.24); el pisotón se puede mejorar para que llegue más lejos.

- **Momento en que se aplican:** como los giros (apartado 2.7), en el **siguiente límite entre casillas**. Giro, media vuelta, dash y pisotón comparten una sola petición pendiente: **cuenta la última**.
- **Fuerza:** las dos gastan la misma **fuerza**. Hacer cualquiera de ellas la **vacía del todo** y no se puede volver a pedir ninguna hasta que esté **llena**. Se recarga en **2 s** (sin contar lo que dura la acción); más adelante habrá habilidades que cambien ese tiempo.
- **Indicador de fuerza:** una barra redondeada **abajo en el centro**, entre «← Izquierda» y «Derecha →». Mientras se recarga se llena con un color apagado; llena se ve **dorada**, late suavemente y da un **destello** al llenarse.
- **Sin fuerza:** si se pide un dash o un pisotón sin la fuerza llena, se descarta con el aviso de giro descartado (sonido y vibración leve), la barra **tiembla y se tiñe de rojo** y **no se gira** (ver apartado 7.5).
- **Invulnerable:** mientras dura el dash o el pisotón, los enemigos no matan al cubo.
- **Dash (deslizar hacia arriba):** el cubo **se arrastra sin volcar** hasta la casilla de delante en ≈0,14 s, estirándose en el rumbo, y sigue con el mismo rumbo.
  - Destruye a **cualquier enemigo** (perseguidor, patrullero u obstáculo) que ocupe esa casilla.
  - Si es un **muro destructible**, lo **rompe de una vez** (le queden los golpes que le queden) y **entra en su casilla sin rebotar**.
  - Si es una pared, una puerta, unos barrotes cerrados o un botón, el dash se queda en un **choque normal**: el cubo rebota (y abre la puerta si lleva su llave, o pulsa el botón).
  - Si es **vacío**, el cubo se cae.
- **Pisotón (deslizar hacia abajo):** el cubo **salta** (≈0,9 de altura) y **cae con fuerza en la misma casilla**, se aplasta un momento y sigue con su rumbo. Dura ≈0,5 s.
  - Al caer: polvo, un **anillo de onda** que se abre hasta el borde de la zona, la cámara tiembla y el móvil vibra.
  - Afecta a la **zona de radio 2** alrededor del cubo (cuadrado de 5×5 casillas, diagonales incluidas; las paredes **no** lo frenan). El radio podrá aumentar en el futuro con otras habilidades.
  - Destruye a **todos los enemigos** que ocupen alguna casilla de la zona.
  - Quita **2 golpes** a cada muro destructible de la zona.
- **Enemigos destruidos:** revientan en pedazos que salen despedidos, caen y desaparecen en ≈1,6 s.
  - **Perseguidor** (criatura orgánica): se deshace en **muchas gotitas** de su color, y sus dos ojos salen volando. Las gotas se **aplastan como un charquito** al caer, sin rebotar. Suena un **estallido acuoso**, como una explosión en agua.
  - **Patrullero y obstáculo** (sintéticos): se rompen en **piezas con su misma forma** (octaedros o dodecaedros pequeños) que giran deprisa y **rebotan**. Suena una **rotura de cristal y metal**.
- Los enemigos destruidos **vuelven a aparecer** pasados 30-60 s (los patrulleros, 5-10 s) desde su punto de origen (apartado 2.13); al morir el cubo no cambia nada, y al reiniciar el nivel los puntos de origen empiezan de cero.
- El resolvedor de niveles **no las usa**, como la media vuelta.
- La **inmunidad** (apartado 2.22) gasta la misma fuerza.

### 2.17. Teletransporte — En pruebas en el prototipo

- Son **parejas de casillas conectadas entre sí** (en los dos sentidos). Las dos casillas de una pareja tienen el mismo color: un **remolino de luz** que gira sobre la baldosa, con un aro brillante y un haz bajo de luz con bandas que suben. Puede haber hasta cuatro parejas por nivel (cian, magenta, lima y salmón).
- Siempre están **junto a un muro o al borde del suelo** (al menos un lado, sin contar las diagonales).
- Cuando el cubo **entra en una** (rodando o con un dash), se teletransporta a la otra:
  1. Se **disuelve** (el mismo efecto que al reaparecer) durante **1 s** y al final **desaparece** del todo. Suena un zumbido que sube con destellos y el portal brilla.
  2. La **cámara se aleja un poco**, **viaja** hasta la casilla de destino y **se vuelve a acercar** hasta su distancia normal (1 s).
  3. El cubo **aparece** en la casilla de destino (suena una nota clara y el portal brilla) y se queda **quieto 1 s** con el efecto de disolverse, que después **se va** suavemente (0,35 s).
  4. Sigue moviéndose **con el mismo rumbo que tenía**. Si delante hay una pared, rebota como siempre.
- Durante todo el teletransporte el cubo **no hace ningún movimiento ni acción**: los giros, la media vuelta, el dash y el pisotón que se pidan se descartan, y lo que estuviera pendiente se olvida. Por eso, en la casilla de destino **no se puede girar** (como en la salida). Mientras dura, el cubo es **invulnerable**.
- Salir rodando de la casilla de destino no teletransporta; volver a entrar en ella, sí (de vuelta a la primera).
- La llave que lleva el cubo viaja con él (se encoge al desaparecer y crece al aparecer). Los power ups se conservan.
- Los **enemigos no se teletransportan** ni pisan las casillas de teletransporte, y los puntos de origen nunca hacen aparecer enemigos en ellas.
- **Regla de diseño:** entre por donde entre el cubo en una casilla, al salir por la otra con ese rumbo no puede quedar **encajonado** (sin poder seguir ni rebotar), porque allí no puede girar. Lo comprueba el resolvedor.

### 2.18. Pinchos — En pruebas en el prototipo

- Son **trampas de una casilla**: en el suelo hay una **placa de metal con cuatro agujeros**, lejos de las esquinas de la casilla, por donde salen cuatro **lanzas** pequeñas.
- Las lanzas esperan escondidas un tiempo **al azar entre 3 y 8 s** (cada casilla el suyo), **salen de golpe** con un sonido metálico de lanza, se quedan **fuera 1 s** y **vuelven a esconderse** (0,3 s). Después vuelven a esperar otro tiempo al azar.
- **Aviso:** durante los últimos **250 ms** de la espera la placa **tiembla**, desplazándose al azar 1 o 2 píxeles de pantalla en cada fotograma.
- **Solo matan al cubo mientras están fuera**: si el cubo está encima (o volcando hacia la casilla o desde ella, lo bastante cerca) cuando salen, o entra en la casilla con ellas fuera, explota y vuelve a la salida, como con los enemigos. Con las lanzas escondidas la casilla es normal.
- Respetan las mismas inmunidades que los enemigos: no hacen daño durante el dash, el pisotón, el teletransporte ni la invulnerabilidad de después de reaparecer.
- Mientras aparece el tablero las lanzas no se mueven.
- Solo se oyen las que están a 7 casillas del cubo o menos (más bajo cuanto más lejos), para que no suenen todas las del mapa.
- Los **enemigos no pisan** las casillas con pinchos, y los puntos de origen nunca hacen aparecer enemigos en ellas.

### 2.19. Cañones láser — En pruebas en el prototipo

- Un **cañón láser** está **incrustado en un muro**: la casilla es en sus tres cuartas partes muro y el cuarto que da a su **única casilla libre** lo ocupa el cañón, del tamaño de un botón, sobre una placa con un **aro de luces rojas**. Para el cubo y los enemigos la casilla es un muro.
- Dispara cada **2,5-4,5 s** (al azar, cada cañón el suyo). Durante los **500 ms** anteriores las luces **se apagan y se encienden 4 veces**, con un **pitido corto** cada vez que se encienden (queda un pequeño silencio entre pitidos). Al disparar hay un **destello con chispas** en la boca y las luces se quedan en rojo fijo.
- El **láser** es un trazo **blanco** con un **halo rojo** y un reflejo rojo en el suelo. Avanza en línea recta a **5 casillas por segundo** (el doble que el cubo) hasta que **choca** con un muro, un muro destructible, una puerta, unos barrotes cerrados, un enemigo o el cubo; entonces desaparece con una **ráfaga de chispas** y un chisporroteo. Pasa por encima del vacío, los puentes y las casillas especiales.
- Si alcanza al cubo, el cubo **explota** y vuelve a la salida, con las mismas inmunidades que con los enemigos (dash, invulnerabilidad de después de reaparecer…: en esos casos el láser choca con el cubo sin hacerle daño). Durante el teletransporte, la aparición y la parte alta del **pisotón** el láser pasa sin tocarlo. Los enemigos lo paran, pero no les hace daño.
- Mientras aparece el tablero los cañones no disparan. Solo se oyen los que están a 9 casillas del cubo o menos (más bajo cuanto más lejos).

### 2.20. Cañones de bombas — En pruebas en el prototipo

- Un **cañón de bombas** (mortero) está **encima de un muro**: una base redonda de hierro con una cureña que gira y un cañón corto que apunta hacia arriba. Para el cubo y los enemigos la casilla es un muro.
- Mira hacia una dirección y solo dispara si el **cubo está a su alcance**: hasta **10 casillas hacia delante** y **5 a cada lado** (el nivel puede recortarlo por cañón). Si no se indica hacia dónde mira, mira hacia donde tiene más casillas libres a su alcance.
- Entre disparo y disparo pasan **10-15 s** (al azar, cada cañón el suyo). Cuando le toca y el cubo está a su alcance, **gira e inclina el cañón** hacia el blanco (0,55 s) y dispara con un **retroceso**, un destello y una **bocanada de humo**.
- La **trayectoria se calcula antes del disparo**: la bomba cae en una **casilla libre del camino previsto del cubo** (recto y rebotando en los muros, como si no girara), más o menos donde estará cuando la bomba lleve un rato en el suelo, o un poco antes; nunca en la salida ni en la meta. Es un tiro parabólico con la inclinación más baja (de 55° a 80°) que no choca con los muros por el camino.
- La **bomba** es un **dodecaedro negro** con una **mecha blanca** corta que echa **chispas**. Se mueve con **físicas**: gravedad, choques con el suelo, los muros, las puertas y los barrotes cerrados, y con el cubo y los enemigos, que la **empujan**. Es muy pesada: **rebota poco** (se nota el bote), rueda frenándose deprisa y se asienta sobre una cara. Si cae al vacío, se pierde.
- La primera vez que **toca el suelo** se enciende la mecha: **explota a los 2-3 s** (al azar). La mecha se va consumiendo y la bomba se hincha un poco justo antes. Mientras arde la mecha, las **casillas con suelo a las que llega la explosión se tiñen de rojo** con un latido cada vez más rápido (si la bomba rueda a otra casilla, la zona roja la sigue). La explosión tiene un **destello**, una **bola de fuego**, **humo** oscuro que sube, chispas y deja una **mancha de quemado** que se borra en unos segundos; las bombas de alrededor salen despedidas.
- La explosión llega a **2 casillas alrededor** de la de la bomba en todas direcciones (un cuadrado de 5×5 casillas, diagonales incluidas, sin que la frenen los muros) y **mata al cubo** si está en alguna de ellas (con las mismas inmunidades que con los enemigos: dash, pisotón, invulnerabilidad de después de reaparecer, teletransporte). A los **enemigos no les hace nada**.
- Si explota a 4 casillas del cubo o menos, la cámara tiembla y el móvil vibra. Los disparos, botes, mechas y explosiones solo se oyen a 14 casillas del cubo o menos (más bajo cuanto más lejos). Mientras aparece el tablero los cañones no disparan.

### 2.21. Estrellas y cubito dorado — Implementada en el prototipo

- Cada partida de un nivel puede ganar hasta **tres estrellas**, una por cada reto (se pueden conseguir en cualquier combinación):
  1. **Sin morir:** se pierde con cualquier muerte (enemigos, vacío, pinchos, láser o bombas).
  2. **En X giros o menos:** cuentan los **giros aplicados**, y la **media vuelta cuenta como 2 giros**. No cuentan los giros descartados contra un muro, los rebotes, el dash ni el pisotón. Morir no reinicia la cuenta. X (`star_turns`) es el **mínimo de giros cogiendo el cubito dorado más un 30 %** (al menos +3), así que las tres estrellas siempre se pueden conseguir a la vez y queda algo de margen para alguna media vuelta.
  3. **Cubito dorado:** coger el coleccionable del nivel.
- **Cubito dorado:** uno por nivel. Es un cubo **dorado** metálico apoyado sobre un vértice, como una gema. **Flota** subiendo y bajando suavemente y **gira despacio**. Detrás tiene un resplandor de **rayos de luz dorada** que giran y cambian de intensidad, y una **luz dorada que late** ilumina el suelo y los muros de alrededor.
  - Se coge al llegar a su casilla: sube, gira deprisa, destella y se encoge con una lluvia de chispas, con sonido de campanas y una vibración breve.
  - Si el cubo muere después de cogerlo, lo **conserva** (como las llaves). Vuelve a salir al reiniciar o repetir el nivel.
- **Colocación:** la hace `tools/place_collectibles.py` en todos los niveles.
  - Va en una casilla de suelo normal **fuera del recorrido óptimo**, mejor en un **fondo de saco** apartado. Nunca está en la ruta de un patrullero ni junto a la salida o la meta.
  - Ir a por él cuesta unos pocos giros más que el mínimo (en torno a un 12 %, entre 1 y 6; en la práctica de 2 a 8, porque entrar y salir de un recoveco son dos giros).
  - En los niveles diminutos sin recovecos (1, 3, 6, 16 y 33) está en el propio camino.
- **Marcador:** durante la partida, junto al número de nivel, una placa muestra cómo van los retos:
  - un **corazón** que se apaga al morir;
  - los **giros** usados y el límite («12/20»), que se ponen **rojos** al pasarse;
  - un **cubito dorado** que se enciende (con un saltito) al cogerlo.
- **Mejor partida:** se guarda en el dispositivo la de **más estrellas** de cada nivel (no se suman estrellas de partidas distintas). Con un empate se queda la anterior.

### 2.22. Inmunidad — En pruebas en el prototipo

- El jugador la activa **deslizando el dedo hacia un lado** (a la izquierda o a la derecha, da igual), en cualquier parte de la pantalla, con las mismas reglas que el deslizamiento del dash y el pisotón (apartado 7.5). En PC, **Espacio** o **E**. Hay que **comprarla en una tienda** (apartado 2.24).
- Al principio se probó con un botón arriba en el centro, pero se descartó: era la única acción con un botón en pantalla y quedaba lejos del dedo.
- **Gasta toda la fuerza**, como el dash y el pisotón (apartado 2.16). Sin la fuerza llena se descarta con el mismo aviso (sonido, vibración leve y la barra tiembla en rojo). La fuerza **no se recarga mientras dura** la inmunidad: empieza a recargarse (2 s) al acabar.
- Se activa **al momento**, en cuanto se reconoce el deslizamiento, sin esperar al siguiente límite entre casillas, y **no toca** el giro, la media vuelta, el dash o el pisotón pendientes.
- Dura **3 s** (`immunity_time`). Es un valor configurable: podrá cambiar con otros eventos del juego (power ups, mejoras…).
- Mientras dura, el cubo **no muere** por enemigos, pinchos, láseres (chocan con el cubo y se deshacen) ni bombas. **Sí se cae al vacío.**
- **Efecto:** el cubo se ve **disuelto** (el mismo efecto que al reaparecer), que entra y sale en 0,3 s.
- **Sonido:** un **chispazo eléctrico** al activarla y un **zumbido eléctrico constante** (en bucle) mientras dura, que se apaga en 0,25 s al acabar. En la pausa se detiene, como el resto del juego.
- **Barra de fuerza:** mientras dura la inmunidad se vuelve **azul eléctrico**, parpadea y se **vacía con el tiempo que queda**; al acabar, vuelve a mostrar la fuerza (vacía) recargándose.
- Se pierde al **morir** (caída al vacío), al **reiniciar** el nivel y al **llegar a la meta**.
- No cuenta como giro para las estrellas y el resolvedor de niveles no la usa.

### 2.23. Monedas, cofres y casillas de inicio — En pruebas en el prototipo

- Las **monedas** son lo que se gasta en las tiendas (apartado 2.24); sustituyen a los puntos de la versión anterior. Se ven arriba, junto a los retos, en una placa con una moneda y las que se tienen. Se consiguen así (y nada más da monedas):
  - **Completar un nivel: 10**, más **1 por cada giro que sobra** respecto al reto de giros de la estrella (`star_turns` menos los giros usados; si se pasa, 0). Cada nivel guarda su **mejor recompensa**: repetirlo solo da la **diferencia** si se mejora (así no se pueden acumular repitiendo un nivel fácil). La pantalla de nivel completado, después de las estrellas, muestra la recompensa con su desglose y las monedas recogidas en la partida, y lo ganado («+14 monedas · tienes 230») o lo que ya se cobró.
  - **Monedas recogidas: 1 cada una.** Son un objeto del mapa: monedas doradas de canto que giran. Salen de los **enemigos destruidos** (con el dash o el pisotón): **2 el dodecaedro** (obstáculo), **3 el octaedro** (patrullero) y **5 la esfera** (perseguidor), y de los **cofres**. Salen disparadas al azar con físicas sencillas (botan, ruedan, rebotan contra muros, puertas, barrotes y cofres, y no caen al vacío), y nunca se alejan más de unas **2,5 casillas** de donde salen. El cubo las coge al **pasar por encima** (a partir de 0,35 s de salir), con un «cling» y un saltito del icono del marcador. Se suman y se guardan **al momento**: no se pierden al morir ni al salir. Las que quedan en el suelo siguen ahí tras morir y desaparecen al reiniciar el nivel; si cae un puente con monedas encima, caen con él.
  - Como los enemigos se regeneran (apartado 2.13), se pueden seguir consiguiendo monedas destruyéndolos.
- **Cofres:** baúles de madera con herrajes dorados repartidos por los mapas (desde el nivel 21, tras la segunda tienda: para entonces ya se ha podido comprar el dash y se pueden abrir todos sin tener que volver; 1 por cada 250 casillas pisables más uno, hasta 4). Son un **obstáculo como un muro** (el cubo rebota y los enemigos no pasan). **Solo se abren con un dash** contra ellos (el cubo rebota) **o con un pisotón** que los alcance. Al abrirse, la tapa salta, sale un destello dorado y sueltan **entre 4 y 7 monedas** al azar; a los **2 s** el cofre encoge y desaparece y la casilla queda libre. Un cofre abierto **no vuelve a salir nunca** en ese nivel (se guarda en el progreso), aunque se reinicie o se repita. Salen en el mapa de la pausa y en su leyenda mientras están cerrados.
  - Los coloca `tools/place_extras.py` en casillas alcanzables fuera del recorrido óptimo, mejor en **fondos de saco**, a las que el cubo puede llegar de frente (para el dash) y repartidas por el mapa; comprueba que con ellos el nivel sigue necesitando los mismos giros (también cogiendo el cubito dorado). `level_solver.py validate` los trata como muros.
- **Casillas de inicio:** en los **mapas grandes** (300 casillas pisables o más: una por cada 300, hasta 3) hay casillas de inicio además de la salida. Tienen dos estados: **activada** (la baldosa azul de la salida con su haz de luz) y **desactivada** (baldosa azul apagada, sin luz). Solo una está activada a la vez: al empezar o reiniciar el nivel es la **salida**; al **pasar el cubo** por otra, se activa (anillo de luz y un acorde que sube) y las demás se apagan. Al **morir**, el cubo reaparece en la activada, con el rumbo que llevaba al pasar por ella (salvo que lleve al vacío). Los enemigos no las pisan. En el mapa de la pausa la activada se ve resaltada y las demás apagadas.
  - Las coloca `tools/place_extras.py` en el **recorrido óptimo**, repartidas a partes iguales entre la salida y la meta, en casillas de suelo normal que no están junto a un teletransporte, un puente o unos pinchos, ni en la ruta de un patrullero, ni cerca de un punto de origen de enemigos, de la salida o de la meta; mejor con tres o más casillas libres al lado, para que no corten un pasillo a los enemigos.

### 2.24. Tiendas y habilidades — En pruebas en el prototipo

- Todas las habilidades empiezan **bloqueadas** salvo **girar** (el movimiento básico). Se consiguen y se mejoran en las **tiendas**, pagando con **monedas** (apartado 2.23).
- **Catálogo** (`scripts/abilities.gd`; precios provisionales, pensados para tener unas 140 monedas al llegar a la primera tienda solo completando niveles):

| Habilidad | Niveles y precio | Efecto |
|---|---|---|
| Media vuelta | 60 | desbloquearla |
| Dash | 100 | desbloquearlo |
| Pisotón | 140 · 300 | zona de 5×5 · 7×7 |
| Inmunidad | 180 · 300 · 450 | 3 s · 4,5 s · 6 s |
| Recarga | 150 · 300 | la fuerza se llena en 2 s (sin comprar) · 1,5 s · 1 s |
| Imán | 80 · 160 · 260 | atrae las monedas a 1 · 2 · 3 casillas |

  - La **recarga** no es una acción: mejora la fuerza que gastan el dash, el pisotón y la inmunidad, y solo se puede comprar teniendo alguna de las tres.
  - El **imán** tampoco es una acción: las monedas que están a su alcance del cubo (y ya se pueden coger) vuelan hacia él cada vez más deprisa, atravesando lo que haya por medio.
- **Habilidad bloqueada:** pedirla (deslizar el dedo o su tecla) no hace nada salvo avisar con el sonido de descarte, una vibración leve y el letrero «Aún no tienes esta habilidad: consíguela en una tienda» abajo en el centro. Sin la media vuelta, tocar los dos lados a la vez son dos giros normales. Sin dash, pisotón ni inmunidad no se ve la barra de fuerza.
- **Tutorial del gesto — Implementada en el prototipo:** la primera vez que se tiene la **media vuelta**, el **dash**, el **pisotón** o la **inmunidad** (al salir de la tienda o, si ya se tenía, al empezar un nivel), la partida **se detiene** y se oscurece, y una **mano** repite el gesto hasta que el jugador lo hace; entonces la partida sigue y el cubo lo ejecuta.
  - En los deslizamientos, un **círculo** marca dónde se apoya el dedo y una **flecha roja**, el camino. En la media vuelta son **dos círculos** y dos manos que pulsan a la vez, sin flecha.
  - Otros gestos no hacen nada. La pausa lo esconde y, al reanudar, vuelve a salir.
  - Sale **una sola vez** por habilidad, y no sale si el jugador ya la ha usado por su cuenta. Espera a un momento seguro: el dash, con la casilla de delante libre; el pisotón, lejos de los puentes colgantes; la media vuelta, sin la tienda ni el vacío detrás. No sale en los niveles 1 a 5 ni en los combates de los jefes.
- **Tiendas en el mapa:** hay una en los niveles **10, 20, 30…** (uno de cada 10; `Levels.SHOP_EVERY`). Es una **casita blanca** con **toldo de rayas rojas y blancas**, escaparate y puerta, que ocupa una casilla de **muro** (sin letrero encima).
  - La coloca `tools/place_extras.py` (campos `"shop"` y `"shop_front"` del nivel) con las **reglas reales del cubo** (los estados alcanzables del resolvedor desde la salida, sin pasar por la meta): en un muro contra el que el cubo **puede chocar de frente**, llegando a la casilla de delante con ese rumbo (antes se elegía sola en el juego mirando solo el suelo y en algunos niveles quedaba donde no se podía llegar). Mejor al **fondo de un callejón** y a 6 pasos o más de la salida. La casilla de delante es de suelo normal, sin nada. Si un nivel no trae la tienda, el juego la elige solo como antes.
  - **Zona protegida:** la casilla de delante y las que están a **2 pasos o menos** de ella: los **enemigos no la pisan** (ni aparecen en ella). La herramienta solo la pone donde esa zona no toca rutas de patrulla, puntos de origen de enemigos, teletransportes, la salida ni la meta. Tampoco puede haber en ella trampas (pinchos, géiseres, rocas), láseres que la crucen ni cañones de bombas que la alcancen (lo comprueba `level_solver.py validate`), y en el juego los láseres de las torretas se apagan antes de entrar y las bombas no caen cerca de la entrada.
  - **Para entrar**, el cubo **choca de frente con su entrada** (la cara del toldo; también con el dash): rebota como contra un muro y se abre la tienda. Por los demás lados, y para todo lo demás, es un muro.
  - Sale en el **mapa de la pausa** (una casita con el toldo hacia la entrada) y en su leyenda, cuando se ha explorado.
- **Pantalla de la tienda:** el juego se detiene y se ve encima, sobre un fondo oscuro: el título y las **monedas** que se tienen; una **ficha por habilidad** con su dibujo, el nombre, el nivel comprado, qué hace, el efecto del siguiente nivel y el botón **Comprar · precio** / **Mejorar · precio** (desactivado si no llegan las monedas, «Al máximo» o lo que le falta); debajo, de dónde salen las monedas, y el botón **Salir** (o Esc / Atrás). Si no cabe en la pantalla, se escala para que quepa. Al comprar, sonido, vibración y la ficha da un saltito y se vuelve verdosa. Al salir, el juego se reanuda con la aceleración de la pausa y las mejoras ya se aplican.
- Las partidas guardadas de antes de las monedas **conservan las habilidades compradas**, pero empiezan con 0 monedas.

## 3. Escenario y objetivo — Confirmados

- El escenario es un **laberinto**.
- El cubo debe llegar desde una **casilla inicial A** hasta una **casilla de destino B**.
- La salida (azul) y la meta (verde) tienen una **luz que sale del suelo**: varios haces transparentes de distinta altura e intensidad que laten y se desvanecen hacia arriba, un resplandor sobre la baldosa y **partículas** que suben en **zigzag**, se encogen y desaparecen. La de la **meta es más llamativa** para que se vea desde lejos: haces más altos e intensos con un haz central, una luz verde que ilumina las paredes de alrededor y **ondas** que se abren sobre el suelo y por encima de los muros. Aparecen a la vez que su casilla al empezar el nivel.
- Las decisiones del jugador consisten en elegir los momentos apropiados para girar a izquierda o derecha.
- El juego está orientado a resolver recorridos mediante lógica y anticipación, sin controles complejos.

## 4. Experiencia buscada

- Mecánica comprensible en poco tiempo.
- Profundidad lógica basada en las consecuencias de decisiones sencillas.
- Puzles accesibles a personas sin experiencia previa con juegos de estrategia.
- Prioridad a la planificación del recorrido frente a controles complicados.

> **Por decidir:** velocidad de avance, duración de cada nivel, comportamiento ante caídas, condiciones de derrota, puntuaciones (de momento hay estrellas, apartado 2.21) y ayudas. Se ha comentado como posibilidad un enfoque sin presión de tiempo, pero todavía no se ha fijado como regla definitiva. El comportamiento ante paredes está definido en los apartados 2.4 y 2.5, y la dificultad y el reinicio en el apartado 6.

## 5. Presentación visual

- **Efectos de sonido:** vuelco del cubo (golpe sordo, con el tono un poco al azar), rebote, giro descartado, llave cogida (campanitas), puerta abierta, golpe y derrumbe de muros destructibles, botón y barrotes, power up, media vuelta (soplido), explosión del cubo, caída al vacío (silbido), crujido de un puente colgante al gastarse y su derrumbe, meta (fanfarria), alarma cuando un perseguidor ve al cubo, cubito dorado (campanas y brillo), estrella conseguida y no conseguida en la pantalla final, y clic en los botones de la interfaz. Son sonidos sintetizados con `tools/make_sfx.py`, salvo los hechos con grabaciones (llave, puerta, cofre, antorchas, mortero, explosión de la bomba, casi todos los de naturaleza y del escenario y algunos del cubo y de los enemigos, y casi todos los de los jefes, ver [`sonidos.md`](sonidos.md)), y suenan por el canal «SFX».
- **Música:** un tema para el menú, **uno cada cinco niveles** (cinco por zona; el quinto nivel del último tramo de cada zona es el del jefe) y **uno propio para cada jefe**: 50 en total, todos de más de dos minutos. **Cada zona tiene su estilo**, con instrumentos, compases y acústica propios. Las partituras están escritas en `tools/make_music.py`, que genera `audio/music/*.ogg`: los instrumentos acústicos son grabados (banco FluidR3 GM, licencia MIT, citado en los créditos y en `audio/music/LICENSE-FluidR3.txt`) y los electrónicos, sintetizados. Suenan por el canal «Music», algo por debajo de los efectos. Se evitan los agudos en todos. En las zonas I a III no hay notas más seguidas que los pasos del cubo (0,4 s): una música más rápida que lo que se ve no encaja. Los temas de la I, donde se aprende a jugar, son además muy tranquilos. El tema del menú (`menu`) es tranquilo: marimba, campanitas, contrabajo y cuerdas.

  | Zona (estilo) | Niveles | Tema | Carácter |
  |---|---|---|---|
  | I. El mundo de los cubos (chiptune tranquilo) | 1-5 | `zone1a` | consola de 8 bits, lenta y sin batería |
  |  | 6-10 | `zone1b` | nana pentatónica |
  |  | 11-15 | `zone1c` | vals lento de cajita de música (3/4) |
  |  | 16-20 | `zone1d` | barcarola en 6/8 |
  |  | 21-24 | `zone1e` | aventura con calma, en menor |
  | II. El bosque salvaje (folk) | 26-30 | `zone2a` | paseo: ukelele, ocarina, acordeón, palmas |
  |  | 31-35 | `zone2b` | al borde del abismo: guitarra de acero y violín |
  |  | 36-40 | `zone2c` | 6/8: guitarra, flauta dulce, violín, dulcémele |
  |  | 41-45 | `zone2d` | danza antigua: flauta dulce, bordón, arpa, clavecín |
  |  | 46-49 | `zone2e` | balada en 3/4: arpa, oboe, violonchelo, armónica |
  | III. Las montañas olvidadas (músicas del mundo) | 51-55 | `zone3a` | huayno andino: zampoña, charango, bombo |
  |  | 56-60 | `zone3b` | estepa: violonchelo ronco, bordón, voz grave, tambor |
  |  | 61-65 | `zone3c` | Japón, 5/4: koto, shakuhachi, shamisén |
  |  | 66-70 | `zone3d` | caravana en 7/8: laúd, chirimía, sitar |
  |  | 71-74 | `zone3e` | gamelán: vibráfono, marimba y copas de cristal |
  | IV. La oscuridad de las catacumbas (suspense) | 76-80 | `zone4a` | sin batería: coro, contrabajos, campana, gotas |
  |  | 81-85 | `zone4b` | clavecín lejano, violas, portazos |
  |  | 86-90 | `zone4c` | órgano sobre un bajo que da vueltas, viola, pasos |
  |  | 91-95 | `zone4d` | a hurtadillas en 7/4: marimba grave, clarinete, huesos |
  |  | 96-99 | `zone4e` | latido, cuerdas en trémolo, piano grave |
  | V. Las cumbres del cielo (orquesta) | 101-105 | `zone5a` | trompas, arpa y cuerdas, 3/4 amplio |
  |  | 106-110 | `zone5b` | aguas termales: maderas y arpa |
  |  | 111-115 | `zone5c` | scherzo en 6/8: pizzicato y maderas |
  |  | 116-120 | `zone5d` | himno que crece desde un violonchelo solo |
  |  | 121-124 | `zone5e` | la tormenta: trémolos, timbales, metales |
  | VI. El reino del hielo (piano y celesta) | 126-130 | `zone6a` | nocturno de piano, violonchelo |
  |  | 131-135 | `zone6b` | vals de patinadores: piano, pizzicato, cristal |
  |  | 136-140 | `zone6c` | celesta y caja de música, cuerdas quietas |
  |  | 141-145 | `zone6d` | grutas: violonchelo solo y ecos de piano |
  |  | 146-149 | `zone6e` | la ventisca: piano sin descanso en 7/8, viento |
  | VII. Los territorios corrompidos (industrial) | 151-155 | `zone7a` | bajo distorsionado, chapas, vapor, piano roto |
  |  | 156-160 | `zone7b` | niebla: clarinete en una cinta mala, notas que se pudren |
  |  | 161-165 | `zone7c` | metal lento en 6/8: guitarras, taiko, yunque, coro |
  |  | 166-170 | `zone7d` | el pantano: ritmo cojo, bajo que burbujea, fagot |
  |  | 171-174 | `zone7e` | vals enfermo en una cinta estropeada |
  | VIII. El núcleo enemigo (electrónica) | 176-180 | `zone8a` | synthwave |
  |  | 181-185 | `zone8b` | techno con bajo ácido |
  |  | 186-190 | `zone8c` | electro hipnótico del reactor, coro de máquina |
  |  | 191-195 | `zone8d` | marcial a tresillos: metales y trompas |
  |  | 196-200 | `zone8e` | drum and bass |

  - **Jefes** (`Music.BOSS_TRACKS`): usan el estilo de su zona con algo exclusivo. Su tema suena desde que se entra en su nivel hasta que cae; después vuelve el del tramo. El del Cubo Invasor empieza cuando aparece: en el camino hasta su sala y en la huida suena `zone8e`.

    | Jefe | Tema | Carácter |
    |---|---|---|
    | Embestida | `boss_charger` | pasodoble: consola antigua con trompetas, guitarra y castañuelas |
    | Devorador | `boss_devourer` | polca torpe: fagot, tuba, dulcémele y tambores |
    | Gusano de arena | `boss_worm` | danza en 9/8: cuerdas que reptan, chirimía, sitar |
    | Carcelero | `boss_jailer` | marcha al patíbulo: órgano, coro, caja, campana y cadenas |
    | Cóndor | `boss_condor` | orquesta al galope en 12/8, fanfarria de trompetas |
    | Yeti | `boss_yeti` | 5/4 aplastante: piano aporreado, tuba, coro |
    | Hidra | `boss_hydra` | canon industrial en 7/8, una voz por cabeza |
    | Merodeador | `boss_origin` | electrónica a medio tiempo: bajo que ruge, coro, golpes de orquesta |
    | Cubo Invasor | `boss_first_cube` | la melodía del nivel 1, en menor, primero en chiptune y luego con todo |
  - Cada tema suena **en bucle sin cortes**. La intro suena solo al empezar y el bucle vuelve al final de ella (`audio/music/loops.json`).
  - **Cambios de tema:** con un fundido cruzado de 1,5 s. Al pasar a otro nivel del mismo tramo, el tema sigue sin cortarse; también durante la pantalla de carga, y el nuevo tema empieza mientras se prepara el nivel.
  - **Mapa de niveles:** al llegar desde un nivel (completado o abandonado) sigue sonando su tema hasta entrar en otro con música distinta; si se vuelve a la portada, entra el del menú.
  - **Amortiguado:** en la **pausa** y al **completar el nivel**, la música baja de volumen y pierde los agudos (filtro paso bajo); al continuar, reiniciar o repetir vuelve a la normalidad.

- **Icono de la aplicación:** el **cubo del juego** en isométrico (caras blancas con una franja gris en cada borde y un sombreado suave por cara), sobre el fondo marrón del menú con trozos de muro de laberinto. En Android se usa también como icono adaptativo (primer plano, fondo y versión monocromática). Se genera con `tools/make_icon.py`.
- **Estilo de la interfaz — «Bloques»:** los menús y la interfaz de juego imitan bloques de vóxel, sin recargar la pantalla:
  - **Botones y paneles** son bloques vistos de frente: esquinas poco redondeadas, un brillo en el canto de arriba y un canto inferior más oscuro (el grosor del bloque) que **se hunde al pulsar**. El botón principal de cada pantalla (Jugar, Continuar al completar un nivel y en la pantalla de carga) es **amarillo**; el resto, marrón. Los botones con icono (mapa/pausa, atrás y los del menú de pausa) son bloques cuadrados.
  - **Colores:** el marrón del menú y del icono como base y, de acento, los colores de las caras del cubo: **amarillo** (títulos, botón principal, foco), **azul** (relleno de deslizadores e interruptores activos) y **rojo**.
  - **Tipografía:** Russo One (geométrica, de esquinas cuadradas; licencia SIL Open Font), en `ui/fonts`. Los títulos van en amarillo con un canto oscuro debajo, como si fueran bloques.
  - **Controles:** el tirador de los deslizadores y el de los interruptores es un **cubito isométrico** con los colores del cubo (gris en los interruptores apagados). El número de nivel del juego va sobre una placa translúcida.
  - **Fondo de los menús** (principal, opciones y créditos): degradado marrón con una **rejilla isométrica** muy tenue y unos pocos **cubos isométricos** que suben flotando despacio: son el **cubo blanco** del juego, con sus bordes grises, medio transparentes. En el menú principal, el título «MAZE CUBE» va centrado, sin logotipo.
  - El tema (`ui/theme.tres`) y sus SVG se generan con `tools/make_ui_theme.py`.
- Juego en **3D**, con cubo y laberinto visibles desde arriba.
- **Materiales del escenario — Implementada en el prototipo:** el suelo, los muros y la roca bajo el tablero usan un **catálogo de bloques** de colores casi planos y tonos suaves (solo los rasgos grandes de cada material: juntas, unas pocas grietas, vetas que brillan) (hierba, hierba con flores, hierba seca, tierra, piedra, sillería, piedra con musgo, granito, arena, arenisca, nieve, hielo, lava, roca volcánica, fuego, tablones, tronco, ladrillo, metal, obsidiana, cristal y tierra corrompida). Cada bloque tiene una textura para la cara de arriba y otra para los lados (p. ej. césped encima que cuelga sobre la tierra, nieve sobre la piedra). Sirven para dar a cada zona del juego su estética, pero **todos están disponibles en cualquier nivel** y se pueden mezclar por zonas del mapa para hacer transiciones. Las texturas se generan con `tools/make_block_textures.py` y se revisan en `scenes/block_catalog_preview.tscn`. La salida, la meta, las puertas, los muros destructibles y los puentes mantienen su aspecto propio.
- **Cámara — Decidido:** vista **cenital ligeramente inclinada**, en perspectiva (unos 65° sobre el tablero). Se descartó la isométrica, que en vertical mostraba el tablero bastante más pequeño. La cámara es fija: no hay opción para cambiarla.
- La animación del cubo debe mostrar claramente el vuelco entre casillas; no basta con trasladar el modelo o simular un deslizamiento.
- **Orientación de pantalla — Confirmada:** el juego se muestra en **horizontal** (apaisado) en el móvil, porque así se maneja mejor con las dos manos. (Antes se jugaba en vertical; se cambió el 7 de noviembre de 2026.)
- **Interfaz de juego — Confirmada:** el **número de nivel** y el **marcador de los retos de las estrellas** (apartado 2.21) arriba a la izquierda (en los niveles de jefe, el **nombre del jefe** en lugar del número, y nada hasta que aparece), el botón de **pausa** arriba a la derecha, la **vida del jefe** en una barra roja a todo lo ancho justo encima de la de fuerza y las indicaciones «← Izquierda» y «Derecha →» en las esquinas inferiores. El tablero ocupa el resto de la pantalla. Los menús se describen en el apartado 7.
- **Distancia de la cámara — Confirmada:** la cámara no se aleja más de una **distancia máxima**, la que hace falta para ver entero un tablero de 7×9 casillas (el antiguo nivel 4) en el espacio libre de la pantalla. Así el tablero no se ve diminuto aunque el mapa sea grande.
  - Si el tablero entero cabe a esa distancia, la cámara se acerca hasta encuadrarlo justo en el espacio libre entre los elementos de la interfaz y se queda quieta.
  - Si **no cabe**, la cámara **sigue al cubo** con un **pequeño retraso** y un movimiento **suave**: acelera y frena poco a poco, no se para en seco y no rebota cuando el cubo rebota. Al acercarse al borde del tablero deja de avanzar, de modo que no se ve vacío más allá del muro exterior. En la dirección en la que el tablero sí cabe, se queda centrada.
  - Cada nivel puede fijar su propia **distancia de cámara** (campo `camera_distance`), siempre limitada al máximo. Más adelante se podrá acercar o alejar la cámara durante la partida según la situación del juego; los cambios de distancia también serán suaves.
- **Alejamiento por velocidad — Confirmada:** cuando el cubo va más rápido de lo normal (por un power up o por cualquier otra causa), la cámara se **aleja un poco** para que se vea más mapa: un 30% más de distancia por cada ×1 de velocidad extra (con ×1,25, un 7,5%; con ×2, un 30%). Este alejamiento puede superar la distancia máxima. Al recuperar la velocidad normal, la cámara **vuelve a su distancia**. Ambas transiciones son suaves. Si el tablero entero ya cabe en pantalla, no se aleja.
- **Encuadre de botones — Confirmada:** cuando el cubo se acerca a un botón (a 4 casillas de recorrido o menos de la casilla de delante del botón) y alguno de los barrotes que acciona queda **fuera de pantalla**, la cámara se **aleja y se centra** para que se vean a la vez el cubo, el botón y todos sus barrotes (como mucho, hasta ver el tablero entero). Cuando el cubo se aleja del botón, la cámara **vuelve** a su comportamiento normal; tras pulsarlo, espera **0,8 s** antes de volver para que se vea cómo cambian los barrotes. Si al acercarse ya se ven todos los barrotes, la cámara no cambia. Las transiciones son suaves.

## 6. Niveles — Implementada en el prototipo

### 6.1. Progresión

- El juego tendrá **200 niveles** de **dificultad creciente**, 25 por cada una de las **ocho zonas** del mapa de niveles (apartado 7.2 y [`plan_200_niveles.md`](plan_200_niveles.md)). Ahora hay **140**; los que faltan (48-50, 56-60, 101-125, 133-149 y 190-199) son huecos: en el mapa salen en gris, no se pueden pulsar y se pasa de largo al nivel siguiente que exista. El número de un nivel no cambia al rellenar huecos, porque las partidas guardadas van por él. Las partidas de la numeración anterior (115 niveles) se convierten solas la primera vez, y queda una copia en `progress_115.cfg`.
- Los niveles se eligen en el **selector de niveles** (apartado 7.2). Solo se puede entrar en los **completados** y en los **desbloqueados**: el nivel 1 está siempre desbloqueado, y completar un nivel con **al menos una estrella** (apartado 2.21) lo marca como completado y desbloquea el siguiente. Llegar a la meta sin ninguna estrella no lo completa.
- **Pantalla de nivel completado:** al llegar a la meta se muestra «¡Nivel completado!».
  - Las **tres estrellas** aparecen una a una. Cada una crece con un pequeño rebote; las conseguidas son amarillas, con un destello en anillo y una campanada que sube de tono, y las no conseguidas son huecas y oscuras, con un golpe apagado. Debajo de cada una está su reto: «Sin morir», «Giros: 15/14» (los usados y el límite) y «Cubito dorado».
  - Si la partida mejora la anterior, aparece «¡Nuevo récord!».
  - Botones: **Repetir** y **Continuar**, que funde a negro y abre el **selector de niveles** en el nivel terminado (apartado 7.2); el siguiente se elige allí. **Niveles** (que lleva al mismo sitio) solo sale si no se puede continuar o si es el último nivel.
  - **Continuar** solo se puede pulsar con alguna estrella en esta partida o en una anterior del nivel (aunque esté activado el truco de desbloquear los niveles). Si no, se ve atenuado con el aviso «Consigue al menos una estrella para pasar al siguiente nivel».
  - Tras el último nivel no sale este menú: siguen la explosión, el **desenlace** (la corrupción desaparece y sale el sol) y los **créditos finales**, que acaban en el menú principal (ver [`desenlace.md`](desenlace.md)).
- El jugador puede **reiniciar** el nivel en cualquier momento desde el menú de pausa.
- Los **niveles completados** y las **estrellas de la mejor partida** de cada uno **se guardan** en el dispositivo.

### 6.2. Formato de los niveles

- Cada nivel se define como un **mapa de texto**: `#` pared, `.` casilla libre, `A` inicio y `B` meta, junto con el **rumbo inicial** del cubo.
- Llaves y puertas: letra minúscula para la llave y la misma en mayúscula para su puerta — `y/Y` amarillo, `o/O` naranja, `r/R` rojo, `u/U` azul, `g/G` verde.
- Power ups: `s` velocidad.
- Muros destructibles: un dígito del `1` al `5` con los golpes que aguantan (`5` pocas grietas, `1` muchas).
- Barrotes: `c`, `d`, `e`, `f`, `h`, cada letra es un **grupo** (todas las casillas con la misma letra cambian juntas); en **minúscula empiezan abiertos** y en **mayúscula cerrados**. Un mismo grupo puede tener casillas abiertas y cerradas. Debe haber muro justo a ambos lados del pasillo.
- Botones: `p`, `q`, `t`, `v`, `w` en lugar de un muro; el botón se coloca en la cara que da a su **única casilla libre** contigua. El campo `buttons` indica qué grupos de barrotes cambia cada botón, por ejemplo `"buttons": {"p": "cd", "q": "d"}`.
- Enemigos (sobre una casilla libre): `x` perseguidor, `z` obstáculo, y `i`, `j`, `k`, `m`, `n` patrulleros. El campo `patrols` da la ruta de cada patrullero (apartado 2.13), por ejemplo `"patrols": {"i": "D6", "j": "R4 D2 L4 U2"}`. Cada uno es un **punto de origen** (apartado 2.13); el campo opcional `spawners` cambia cuántos enemigos gestiona (`count`, 1 por defecto) y el radio en el que aparecen (`radius`, automático por defecto), por tipo de enemigo o por casilla (lo de la casilla gana): `"spawners": {"x": {"count": 2}, Vector2i(10, 4): {"count": 3, "radius": 7}}`.
- Vacío: `~` (ni suelo ni pared; apartado 2.14).
- Puente colgante: `=` (apartado 2.15). Las casillas `=` seguidas forman un puente recto; debe tener vacío a ambos lados y suelo en los dos extremos.
- Teletransporte: `6`, `7`, `8`, `9` (apartado 2.17). Las dos casillas con el mismo número forman una pareja; cada número debe aparecer exactamente dos veces.
- Pinchos: `^` (apartado 2.18).
- Cañón láser: `L` (apartado 2.19). Debe tener exactamente una casilla libre al lado, hacia la que dispara.
- Cañón de bombas: `M` (apartado 2.20). Opcional: `mortars`, hacia dónde mira y el alcance de cada cañón, p. ej. `{Vector2i(19, 12): {"facing": Vector2i(0, 1), "range": Vector2i(8, 5)}}` (`range` = casillas hacia delante y a cada lado, como mucho 10 y 5).
- Opcional: `theme`, los bloques del catálogo (apartado 5) del suelo, los muros y la roca de debajo, p. ej. `"theme": {"floor": "snow", "wall": "ice"}` (la roca, si no se indica, es la que corresponde al suelo). Y `theme_regions`, zonas rectangulares del mapa con otros bloques, para transiciones: `[{"rect": Rect2i(x, z, ancho, alto), "floor": "grass"}]`. Los niveles sin `theme` toman el de su tramo de `Levels.THEMES`, que sigue las zonas del mapa: en la zona I praderas, aldeas y ruinas (hierba, tierra, sillería, tronco, ladrillo), en la zona II islas que suben desde los prados en flor (hierba con flores y piedra con musgo) por la hierba seca y el granito hasta la nieve y el hielo de las cumbres, en la zona III el desierto (arena y arenisca) y las cuevas de cristal, en la zona IV la tierra corrompida, la obsidiana y el magma, y en la zona V el metal, la obsidiana y el cristal.
- `collectible`: la casilla del cubito dorado, `Vector2i(x, z)`. `star_turns`: los giros máximos de la estrella de giros. Los calcula `tools/place_collectibles.py` (apartado 2.21), que hay que volver a ejecutar si se cambia o regenera un nivel; `level_solver.py validate` comprueba que el cubito se puede coger y que `star_turns` es correcto.
- Opcional: `camera_distance`, la distancia de la cámara para ese nivel (por defecto, la máxima; ver apartado 5).
- Los mapas pueden ser más grandes que la pantalla, apaisados o verticales: la cámara sigue al cubo (apartado 5).

### 6.3. Medida de la dificultad

- La dificultad de un nivel se mide como el **mínimo número de giros** necesario para resolverlo con las reglas del apartado 2 (incluido el rebote, el descarte de giros bloqueados, la ausencia de giro en la casilla de salida, las llaves y puertas y los muros destructibles).
- Los **enemigos** se mueven en tiempo real y el resolvedor no los simula: los perseguidores y patrulleros no cuentan y el obstáculo cuenta como un **muro fijo** en su punto de origen (aunque aparece en una casilla al azar cerca de él). El resolvedor sí comprueba que las rutas de los patrulleros solo pasan por casillas libres y no tocan la salida ni la meta y que cumplen la regla de las tres salidas (apartado 2.13).
- Caer al vacío devuelve el cubo a la salida; el resolvedor descarta esos movimientos (nunca usa una caída como atajo).
- Los **pinchos** salen en tiempo real y el resolvedor no los simula: cuentan como casillas libres. Sí comprueba que las rutas de los patrulleros no pasan por ellos.
- Los **cañones láser** disparan en tiempo real y el resolvedor no los simula: cuentan como muros. Sí comprueba que cada cañón tiene exactamente una casilla libre al lado.
- Los **cañones de bombas** tampoco se simulan: cuentan como muros. El resolvedor comprueba que cada uno tiene alguna casilla libre a su alcance.
- El resolvedor simula el **teletransporte**: al entrar en una casilla de teletransporte el cubo pasa a la otra con el mismo rumbo, y allí no puede girar. También comprueba que cada pareja está completa, que cada casilla tiene un muro o el borde al lado y que el cubo no puede quedar encajonado al salir por ninguna.
- El resolvedor sí simula el **desgaste de los puentes colgantes** (las salidas que le quedan a cada casilla forman parte del estado): nunca usa un puente más veces de las que aguanta. También comprueba su forma (recta, con vacío a los lados y suelo en los extremos).
- Ese mínimo se calcula con un **resolvedor automático** que también comprueba que todos los niveles tienen solución.
- **Los niveles actuales son de prueba de mecánicas**; los niveles definitivos los proporcionará el diseñador.
- Los niveles de prueba van de **1 a 27 giros** y crecen de forma progresiva, de **11×7 a 23×17 casillas** (en torno a un 15-20% más de casillas cada uno), alternando mapas apaisados y verticales. Los niveles pequeños caben enteros en pantalla; en los grandes la cámara sigue al cubo.
- Desde el nivel 3 incluyen parejas llave/puerta, y cada puerta es imprescindible (convertida en muro, el nivel no tendría solución). Los niveles 4 y 7 tienen un power up de velocidad y el 9 tres seguidos, para probar la acumulación. Hay muros destructibles en los niveles 5, 7 y 10 (hay que romperlos para pasar) y en el 8 (un atajo: sin romperlo harían falta 26 giros en vez de 14). Los niveles 11 a 13 introducen los botones y barrotes; cada botón es imprescindible (sin él, el nivel no tendría solución). Los niveles 14 a 16 presentan los enemigos, uno por nivel, en laberintos con bucles para poder esquivarlos; por eso sus giros mínimos no siguen la progresión. Como aún no hay habilidades, los barrotes son la ayuda: en el **15**, el pasillo central acaba arriba en un botón que abre la puerta de abajo y cierra a la vez los cuatro accesos al camino; hay que mirar desde la zona segura y pulsar cuando los dos perseguidores estén fuera de él (si se pulsa mal, se vuelve a pulsar). En el **16** hay dos mitades con dos alas cada una; el obstáculo acude al ala por la que va el cubo, su botón la cierra y se pasa por la otra.
- Los niveles **17 a 31** (menos el 25) son **mapas grandes** (de 27×19 a 64×34 casillas) que combinan todos los mecanismos y enemigos, con dificultad creciente de **27 a 64 giros**. Se alternan dos tipos de mapa: **salas y pasillos** (salas rectangulares, algunas con pilares, unidas por pasillos de una casilla, rectos o en zigzag) y **laberintos** con pocos bucles. Las puertas, los barrotes cerrados y los muros destructibles están siempre en pasillos de paso obligado (son imprescindibles), cada llave está entre su puerta y la anterior (a ser posible en un rincón apartado) y cada **botón está a 6 casillas o menos de sus barrotes**, para que se vean juntos. Los patrulleros rodean salas o recorren pasillos rectos con salida lateral, lejos de la salida y los perseguidores empiezan a 12 casillas o más de ella.
- Los niveles **32** («Al borde», 33×26, 23 giros) y **33** («El abismo», 39×27, 33 giros) presentan el **vacío**: islas y mesetas unidas por puentes, con puentes sin salida como trampa. El 32 tiene dos parejas llave/puerta y un power up de velocidad en un puente; el 33 añade un patrullero que rodea una meseta, un perseguidor en otra, un botón con barrotes que guardan una llave y un muro destructible, todos imprescindibles.
- Los niveles **34** («El puente colgante», 22×9, 8 giros), **35** («Tablones gastados», 27×9, 13 giros) y **36** («Tres puentes», 31×23, 23 giros) presentan los **puentes colgantes**. En el 34 se cruza el puente dos veces (ida a por la llave y vuelta) y queda al 50 %. En el 35 hay que cruzarlo exactamente las 3 veces que aguanta (queda al 25 %), y si el cubo no gira nada más llegar a la isla de la derecha rebota y gasta una travesía. En el 36 hay tres islas y tres puentes: la ruta corta exigiría cruzar 4 veces el puente principal, así que hay que dar al menos una vez la vuelta por la isla del sur, donde ronda un perseguidor que no puede seguir al cubo a los puentes.
- Los niveles 17 a 31 (menos el 25) los crea el **generador de niveles** `tools/build_levels.py` (determinista: con las mismas semillas sale siempre lo mismo), que los valida con el resolvedor y elige, para cada nivel, el candidato cuyo mínimo de giros se acerca más al objetivo.
- El nivel **25** («El ruedo», 30×11), el último de la zona I, es el del jefe **El Embestidor**, hecho a mano: una entrada con la tienda y la sala del combate, con su propia casilla de inicio. La cámara, los barrotes y las 25 monedas funcionan como en el 150. Detalles en [`jefe_embestidor.md`](jefe_embestidor.md).
- El nivel **150** («El techo del mundo», 33×11) es el del jefe **El Yeti**, hecho a mano: una isla con la tienda y la plaza del combate, con su propia casilla de inicio. Mientras el cubo está en la plaza, la cámara la enseña entera. Su derrota abre los barrotes de la meta y suelta 25 monedas la primera vez. Detalles en [`jefe_yeti.md`](jefe_yeti.md).
- El nivel **75** («El mar de arena», 30×11), el último de la zona III, es el del jefe **El Gusano de arena**, hecho a mano: la última sala de las cuevas de cristal, con la tienda, un portal al desierto y la sala del combate, con su propia casilla de inicio. La cámara, los barrotes y las 25 monedas funcionan como en el 150. Detalles en [`jefe_gusano.md`](jefe_gusano.md).
- El nivel **175** («El umbral», 30×11), el último de la zona VII, es el del jefe **La Hidra**, hecho a mano: una isla de obsidiana con la tienda, caminos de magma sobre el abismo y la sala del combate, con su propia casilla de inicio. La cámara, los barrotes y las 25 monedas funcionan como en el 150. Detalles en [`jefe_hidra.md`](jefe_hidra.md).
- Los niveles **37 a 47** (zona II, *El bosque salvaje*), **51 a 55** (zona III, *Las montañas olvidadas*) y **126 a 132** (zona VI, *El reino del hielo*) son **archipiélagos de islas flotantes** que combinan el vacío, los puentes colgantes y todos los mecanismos y enemigos, con dificultad creciente de **23 a 73 giros** (de 37×20 a 82×42 casillas). Hay cuatro tipos de isla: **ruinas** amuralladas (una sala con algún pilar o tabique), **pequeños laberintos** amurallados, **mesetas** sin muros (esquinas recortadas, pilares y **grietas** de vacío dentro que obligan a girar a tiempo) e **islotes** de 2×2 o 3×3, normalmente fondos de saco donde se esconde una llave. Las islas se unen con **puentes de tierra** de una casilla, rectos o en **zigzag** sobre el vacío (hay que girar en el aire en el momento justo), y algunos puentes rectos son **colgantes**. Las puertas y los barrotes están en casillas de paso obligado con muro a ambos lados (las entradas de las islas amuralladas y los pasillos de los laberintos); los power ups de velocidad, a ser posible sobre los puentes. El suelo cambia de los prados en flor (37-40) a la hierba (41-44), la hierba seca (45-48), la piedra y el granito de la montaña (49-52) y la nieve y el hielo de las cumbres (53-60); las islas amuralladas y los puentes de tierra llevan su propio suelo (`theme_regions`). Los crea `tools/build_islands.py` (determinista, como el generador anterior, cuyas funciones de colocación reutiliza).
- Los niveles **61 y 62** (zona III, *Las montañas olvidadas*, con suelo de arena y muros de arenisca) presentan el **teletransporte**, diseñados a mano. Son zonas cerradas unidas **solo por teletransportes**, y cada pareja es imprescindible. **61 «Portales»** (25×15, 27 giros): tres zonas en fila; uno de los portales lleva a un recoveco cerrado con la llave de la puerta de la meta, y hay un perseguidor en la última zona. **62 «Los cuatro portales»** (31×21, 39 giros): seis zonas en dos filas, cuatro parejas de portales, un muro destructible, un botón con sus barrotes delante de un portal, llave y puerta, dos perseguidores y un obstáculo.
- Los niveles **63 y 64** (zona III) presentan los **pinchos**. Parten de laberintos del generador del resolvedor retocados a mano. **63 «Pinchos»** (27×17, 28 giros): la llave de la puerta de la meta está en la esquina opuesta; cuatro casillas de pinchos en el camino y otras fuera de él, y un perseguidor. **64 «El corredor de lanzas»** (33×23, 30 giros): un pasillo largo con tres casillas de pinchos que hay que recorrer varias veces y otras doce repartidas; un muro destructible en un paso obligado, dos parejas llave/puerta (la naranja abre el paso hacia el botón y la amarilla la meta), un botón que abre los barrotes de la llave amarilla al que **solo se llega saliendo de un teletransporte**, un perseguidor y un patrullero.
- Los niveles **65 y 66** (zona III) presentan los **cañones láser**. Parten de laberintos del generador del resolvedor con los cañones en los bordes y en muros sueltos, colocados para que sus disparos **crucen** el camino (casi nunca a lo largo de él, porque el cubo no puede pararse). **65 «Láseres»** (27×17, 26 giros): ocho cañones, dos de ellos juntos en el borde derecho, y un perseguidor. **66 «La galería de tiro»** (31×21, 34 giros): diez cañones; la llave de la puerta de la meta está en un recoveco lejano, hay un perseguidor y el último pasillo largo es una **galería** que cruzan tres cañones (dos desde abajo y uno desde arriba).
- Los niveles **67 y 68** (zona III) presentan los **cañones de bombas**. Parten de laberintos del generador del resolvedor con salas abiertas (donde las bombas ruedan), con los cañones en los bordes y en muros gruesos del interior. **67 «Bombas»** (29×19, 27 giros): tres cañones, uno en un muro del centro y dos en los bordes. **68 «Lluvia de bombas»** (33×21, 36 giros): seis cañones (uno del centro mirando hacia abajo con el alcance recortado a 8×5), la llave de la puerta de la meta en un recoveco del centro, la meta en un fondo de saco tras la puerta y un perseguidor en una sala.
- El nivel **200** («El núcleo»), el último, es el de los jefes finales, hecho a mano en dos tableros seguidos que cuentan como una sola partida: fuera, el **Merodeador** (El Origen); dentro, el **Cubo Invasor** (El Primer Cubo) y la huida. Detalles en [`jefe_origen.md`](jefe_origen.md) y [`jefe_primer_cubo.md`](jefe_primer_cubo.md).
- Los niveles **69 a 74**, **151 a 174** y **176 a 189** los crea `tools/build_zones.py` (determinista): parte de los generadores anteriores (laberintos y salas con pasillos de `tools/build_levels.py` e islas de `tools/build_islands.py`, con sus llaves, puertas, barrotes, muros destructibles, power ups y enemigos) y encima coloca los peligros de la zona III: **portales que cortan el camino** (tapan un pasillo de paso obligado, o quitan un puente entero en las islas, y unen las dos partes con una pareja de teletransporte, así que es imprescindible), **portales de atajo** entre dos puntos lejanos, **pinchos** (la mitad en el camino, nunca en rutas de patrulla ni junto al vacío), **cañones láser** cuyo disparo cruza el camino (nunca a lo largo de él ni sobre la salida) y **cañones de bombas** con muchas casillas libres a su alcance y sin la salida en él. Los portales van en casillas sin las que el mapa no queda partido, para que no corten pasillos. El obstáculo lo coloca también este generador, donde no parte el mapa. Para cada nivel prueba muchas semillas y se queda con el candidato más cercano a los giros previstos.
  - **69-74** (final de la zona III): junta todo lo de la zona, de **36 a 48 giros**. El desierto de arena y arenisca (69-71) y, del 72 al 74, las **cuevas de cristal** (suelo de piedra y muros de cristal). Laberintos y salas.
  - **151-174** (zona VII, *Los territorios corrompidos*): sobre todo **archipiélagos** que se deshacen sobre el abismo, con algún laberinto y salas, de **45 a 75 giros**. La **corrupción** se extiende sobre la piedra (151-158, con los puentes de piedra y las islas amuralladas de sillería), después la tierra volcánica de **obsidiana y muros de magma** (159-166, puentes de magma) y al final la corrupción total sobre obsidiana (167-174).
  - **176-189** (zona VIII, *El núcleo enemigo*): la **fortaleza** de metal y obsidiana (176-183 con suelo de metal, 184-189 con suelo de obsidiana y muros de metal). Salas y pasillos, unos con salas grandes y pasillos largos y otros con salas pequeñas y muy juntas, vigilados por muchos cañones, con portales imprescindibles y más enemigos, de **62 a 114 giros**; el 115 es el más grande (108×58).
- Los niveles **76 a 100** (zona IV, *La oscuridad de las catacumbas*) son mazmorras a oscuras con antorchas, de **16 a 50 giros**; el 100 («La última celda», 21×11) es el del jefe **El Carcelero**. Detalles en [`zona_mazmorras.md`](zona_mazmorras.md) y [`jefe_carcelero.md`](jefe_carcelero.md).

| Nivel | Nombre | Tamaño | Forma | Parejas llave/puerta | Muros destructibles | Power ups | Botones y barrotes | Giros mínimos |
|---|---|---|---|---|---|---|---|---|
| 1 | Primer giro | 11×9 | apaisado | — | — | — | — | 3 |
| 2 | Vueltas y vueltas | 11×9 | apaisado | — | — | — | — | 7 |
| 3 | La llave | 11×7 | apaisado | amarilla | — | — | — | 5 |
| 4 | A toda prisa | 7×13 | vertical | naranja | — | 1 velocidad | — | 7 |
| 5 | Escombros | 13×9 | apaisado | roja | 1 (4 golpes) | — | — | 9 |
| 6 | Dos llaves | 9×15 | vertical | amarilla, azul | — | — | — | 10 |
| 7 | Salas | 15×11 | apaisado | verde, naranja | 1 (2 golpes) | 1 velocidad | — | 12 |
| 8 | El atajo | 11×17 | vertical | roja, azul | 1 (3 golpes, atajo) | — | — | 14 |
| 9 | Galerías | 17×13 | apaisado | amarilla, roja, verde | — | 3 velocidad | — | 16 |
| 10 | La gran travesía | 15×17 | casi cuadrado | naranja, azul, verde | 2 (2 y 5 golpes, seguidos) | — | — | 19 |
| 11 | El botón | 19×15 | apaisado | amarilla | — | 1 velocidad | 1 botón, 1 barrote cerrado | 21 |
| 12 | Barrotes | 15×23 | vertical | — | 1 (2 golpes) | — | 2 botones, 4 barrotes (2 cerrados y 2 abiertos); un botón abre unos y cierra otros | 22 |
| 13 | La fortaleza | 23×17 | apaisado | amarilla | 1 (3 golpes) | 1 velocidad | 2 botones, 4 barrotes (3 cerrados y 1 abierto) | 27 |
| 14 | La patrulla | 17×13 | apaisado | — | — | — | — | 12 (3 patrulleros: línea recta, ida y vuelta y circular) |
| 15 | Perseguidos | 15×19 | vertical | — | — | — | 1 botón, 5 barrotes (1 cerrado: la puerta a su zona; 4 abiertos: los que encierran a los perseguidores) | 12 (2 perseguidores) |
| 16 | El guardián | 17×23 | vertical | — | — | — | 4 botones, 10 barrotes abiertos: cada botón cierra un ala entera para encerrar al obstáculo | 11 (1 obstáculo) |
| 17 | Pasillos | 42×16 | salas y pasillos | amarilla | — | — | — | 27 (1 patrullero) |
| 18 | Laberinto de piedra | 27×19 | laberinto | amarilla, naranja | 1 (3 golpes) | — | — | 30 (1 patrullero) |
| 19 | La celda | 31×28 | salas y pasillos | amarilla | — | — | 1 botón, 1 barrote cerrado | 33 (1 perseguidor, 1 patrullero) |
| 20 | Velocidad punta | 29×21 | laberinto | amarilla, naranja | 1 (3 golpes) | 2 velocidad | — | 35 (2 patrulleros) |
| 21 | Los aposentos | 42×25 | salas y pasillos | amarilla, naranja | — | — | 1 botón, 1 barrote cerrado | 38 (3 plantas carnívoras, 1 patrullero) |
| 22 | Rejas | 33×23 | laberinto | amarilla | 1 (4 golpes) | — | 2 botones, 2 barrotes cerrados | 38 (1 perseguidor, 1 patrullero) |
| 23 | La cacería | 42×28 | salas y pasillos | amarilla, naranja | — | 1 velocidad | 1 botón, 1 barrote cerrado | 43 (2 perseguidores, 1 patrullero) |
| 24 | Las catacumbas | 31×23 | laberinto | amarilla, naranja, azul | 1 (2 golpes) | 1 velocidad | — | 45 (2 patrulleros, 1 obstáculo) |
| 25 | El ruedo | 30×11 | entrada con la tienda y sala del jefe El Embestidor | — | — | — | 1 barrote que abre su derrota | 9 sin contar el combate (jefe y sus perseguidores) |
| 26 | El vigilante | 42×34 | salas y pasillos | amarilla, naranja | — | — | 2 botones, 2 barrotes cerrados | 47 (2 patrulleros, 1 obstáculo) |
| 27 | Persecución | 35×25 | laberinto | amarilla, naranja, azul | — | 1 velocidad | 1 botón, 1 barrote cerrado | 50 (2 perseguidores, 1 patrullero) |
| 28 | La ronda | 53×28 | salas y pasillos | amarilla, naranja | 1 (4 golpes) | 1 velocidad | 1 botón, 1 barrote cerrado | 53 (3 plantas carnívoras) |
| 29 | El bastión | 37×27 | laberinto | amarilla, naranja, azul | 1 (2 golpes) | 1 velocidad | 1 botón, 1 barrote cerrado | 59 (1 perseguidor, 2 patrulleros, 1 obstáculo) |
| 30 | El palacio | 53×34 | salas y pasillos | amarilla, naranja, azul | — | 1 velocidad | 2 botones, 2 barrotes cerrados | 59 (1 perseguidor, 3 patrulleros, 1 obstáculo) |
| 31 | El gran laberinto | 64×34 | salas y pasillos | amarilla, naranja, azul | 1 (3 golpes) | 2 velocidad | 2 botones, 2 barrotes cerrados | 64 (2 perseguidores, 3 plantas carnívoras, 2 patrulleros) |
| 32 | Al borde | 33×26 | islas y vacío | amarilla, naranja | — | 1 velocidad | — | 23 |
| 33 | El abismo | 39×27 | islas y vacío | amarilla, azul | 1 (3 golpes) | — | 1 botón, 1 barrote cerrado | 33 (1 perseguidor, 1 patrullero) |
| 34 | El puente colgante | 22×9 | islas y vacío, 1 puente colgante | amarilla | — | — | — | 8 |
| 35 | Tablones gastados | 27×9 | islas y vacío, 1 puente colgante | amarilla, naranja | — | — | — | 13 |
| 36 | Tres puentes | 31×23 | islas y vacío, 3 puentes colgantes | amarilla, naranja, roja | — | — | — | 23 (1 perseguidor) |
| 37 | El salto | 34×31 | islas flotantes, 1 puente colgante | amarilla | 1 (3 golpes) | 1 velocidad | — | 27 (1 perseguidor, 2 plantas carnívoras) |
| 38 | Tierra agrietada | 50×22 | islas flotantes | amarilla, naranja | 1 (2 golpes) | 1 velocidad | — | 27 |
| 39 | El cerezo | 37×31 | islas flotantes, 1 puente colgante | amarilla, naranja | — | 1 velocidad | 1 botón, 1 barrote cerrado | 33 (1 plantador, 1 obstáculo, 2 plantas carnívoras) |
| 40 | Cascadas | 46×30 | islas flotantes, 2 puentes colgantes | amarilla, naranja | 1 (4 golpes) | 2 velocidad | — | 32 (1 perseguidor) |
| 41 | Ruinas en el aire | 50×31 | islas flotantes, 1 puente colgante | amarilla, naranja | — | 1 velocidad | 1 botón, 1 barrote cerrado | 34 (2 plantas carnívoras) |
| 42 | Puentes rotos | 49×36 | islas flotantes, 3 puentes colgantes | amarilla, naranja | 1 (4 golpes) | 1 velocidad | — | 37 (1 perseguidor, 1 patrullero) |
| 43 | El valle perdido | 58×31 | islas flotantes, 1 puente colgante | amarilla, naranja | 1 (4 golpes) | 2 velocidad | 1 botón, 1 barrote cerrado | 38 (1 perseguidor, 3 plantas carnívoras) |
| 44 | Matorrales | 50×42 | islas flotantes, 1 puente colgante | amarilla, naranja, azul | — | 1 velocidad | 1 botón, 1 barrote cerrado | 40 (2 obstáculos, 3 plantas carnívoras) |
| 45 | El templo del bosque | 63×34 | islas flotantes, 2 puentes colgantes | amarilla, naranja | — | 1 velocidad | 2 botones, 2 barrotes cerrados | 40 (2 obstáculos, 3 plantas carnívoras) |
| 46 | Hierba seca | 62×36 | islas flotantes, 2 puentes colgantes | amarilla, naranja, azul | 1 (4 golpes) | 2 velocidad | — | 44 (1 perseguidor, 3 plantas carnívoras, 2 patrulleros) |
| 47 | Las colinas | 50×46 | islas flotantes, 2 puentes colgantes | amarilla, naranja, azul | 1 (3 golpes) | 1 velocidad | 1 botón, 1 barrote cerrado | 47 (1 perseguidor, 2 patrulleros) |
| 51 | Desfiladero | 69×31 | islas flotantes, 3 puentes colgantes | amarilla, naranja, azul | — | 2 velocidad | 1 botón, 1 barrote cerrado | 48 (2 obstáculos, 3 plantas carnívoras, 2 patrulleros) |
| 52 | Al pie de la montaña | 58×42 | islas flotantes, 2 puentes colgantes | amarilla, naranja, azul | 1 (4 golpes) | 1 velocidad | 1 botón, 1 barrote cerrado | 48 (1 perseguidor, 2 patrulleros, 1 obstáculo) |
| 53 | Paso de montaña | 67×44 | islas flotantes, 3 puentes colgantes | amarilla, naranja, azul | 1 (3 golpes) | 2 velocidad | 1 botón, 1 barrote cerrado | 53 (2 perseguidores, 2 patrulleros) |
| 54 | Granito | 63×46 | islas flotantes, 2 puentes colgantes | amarilla, naranja, azul | — | 1 velocidad | 2 botones, 2 barrotes cerrados | 55 (1 perseguidor, 3 plantas carnívoras) |
| 55 | La cornisa | 70×42 | islas flotantes, 3 puentes colgantes | amarilla, naranja, azul | 1 (3 golpes) | 2 velocidad | 1 botón, 1 barrote cerrado | 56 (2 perseguidores, 2 patrulleros, 1 obstáculo) |
| 61 | Portales | 25×15 | zonas unidas por 3 parejas de teletransporte | amarilla | — | — | — | 27 (1 perseguidor) |
| 62 | Los cuatro portales | 31×21 | zonas unidas por 4 parejas de teletransporte | amarilla | 1 (3 golpes) | — | 1 botón, 1 barrote cerrado | 39 (2 perseguidores, 1 obstáculo) |
| 63 | Pinchos | 27×17 | laberinto, 8 casillas de pinchos | amarilla | — | — | — | 28 (1 perseguidor) |
| 64 | El corredor de lanzas | 33×23 | laberinto, 15 casillas de pinchos, 1 pareja de teletransporte | naranja, amarilla | 1 (2 golpes) | — | 1 botón, 1 barrote cerrado | 30 (1 perseguidor, 1 patrullero) |
| 65 | Láseres | 27×17 | laberinto, 8 cañones láser | — | — | — | — | 26 (1 perseguidor) |
| 66 | La galería de tiro | 31×21 | laberinto, 10 cañones láser | amarilla | — | — | — | 34 (1 perseguidor) |
| 67 | Bombas | 29×19 | laberinto con salas, 3 cañones de bombas | — | — | — | — | 27 |
| 68 | Lluvia de bombas | 33×21 | laberinto con salas, 6 cañones de bombas | amarilla | — | — | — | 36 (1 perseguidor) |
| 69 | El oasis | 35×25 | laberinto, 1 pareja de teletransporte, 6 pinchos, 3 cañones láser | amarilla, naranja | — | — | — | 36 (1 perseguidor) |
| 70 | Dunas | 53×28 | salas y pasillos, 5 pinchos, 3 cañones de bombas | amarilla | — | — | 1 botón, 1 barrote cerrado | 38 (1 perseguidor, 1 patrullero) |
| 71 | El templo enterrado | 37×27 | laberinto, 1 pareja de teletransporte, 6 pinchos, 3 cañones láser | amarilla, naranja | 1 (3 golpes) | 1 velocidad | — | 43 (1 perseguidor, 1 patrullero) |
| 72 | Cuevas de cristal | 53×28 | salas y pasillos, 1 pareja de teletransporte, 4 pinchos, 6 cañones láser, 2 cañones de bombas | amarilla, naranja | — | — | 1 botón, 1 barrote cerrado | 40 (1 perseguidor, 1 patrullero) |
| 73 | El eco | 39×27 | laberinto, 2 parejas de teletransporte, 8 pinchos, 3 cañones láser, 2 cañones de bombas | amarilla, naranja | 1 (3 golpes) | 1 velocidad | — | 44 (1 perseguidor, 1 patrullero, 1 obstáculo) |
| 74 | Galerías brillantes | 53×38 | salas y pasillos, 1 pareja de teletransporte, 6 pinchos, 8 cañones láser, 3 cañones de bombas | amarilla, naranja | 1 (3 golpes) | 1 velocidad | 1 botón, 1 barrote cerrado | 48 (1 perseguidor, 2 patrulleros) |
| 75 | El mar de arena | 30×11 | entrada con la tienda, 1 pareja de teletransporte y sala del jefe El Gusano de arena | — | — | — | 1 barrote que abre su derrota | 5 sin contar el combate (jefe y sus perseguidores) |
| 76 | Primeras antorchas | 23×15 | casi cuadrado, a oscuras (ver [`zona_mazmorras.md`](zona_mazmorras.md)) | | | | | 16 |
| 77 | Los calabozos | 31×16 | apaisado, a oscuras (ver [`zona_mazmorras.md`](zona_mazmorras.md)) | | | | | 20 |
| 78 | La bodega | 25×17 | apaisado, a oscuras (ver [`zona_mazmorras.md`](zona_mazmorras.md)) | | | | | 27 |
| 79 | Las criptas | 31×28 | casi cuadrado, a oscuras (ver [`zona_mazmorras.md`](zona_mazmorras.md)) | | | | | 30 |
| 80 | El cuerpo de guardia | 42×25 | apaisado, a oscuras (ver [`zona_mazmorras.md`](zona_mazmorras.md)) | | | | | 37 |
| 81 | El pozo | 27×19 | apaisado, a oscuras (ver [`zona_mazmorras.md`](zona_mazmorras.md)) | | | | | 30 |
| 82 | La armería | 42×18 | apaisado, a oscuras (ver [`zona_mazmorras.md`](zona_mazmorras.md)) | | | | | 33 |
| 83 | Los grilletes | 31×28 | casi cuadrado, a oscuras (ver [`zona_mazmorras.md`](zona_mazmorras.md)) | | | | | 35 |
| 84 | El osario | 31×21 | apaisado, a oscuras (ver [`zona_mazmorras.md`](zona_mazmorras.md)) | | | | | 36 |
| 85 | El foso | 34×31 | casi cuadrado, a oscuras (ver [`zona_mazmorras.md`](zona_mazmorras.md)) | | | | | 33 |
| 86 | El archivo | 42×25 | apaisado, a oscuras (ver [`zona_mazmorras.md`](zona_mazmorras.md)) | | | | | 38 |
| 87 | Las despensas | 33×21 | apaisado, a oscuras (ver [`zona_mazmorras.md`](zona_mazmorras.md)) | | | | | 39 |
| 88 | Los pasadizos | 42×28 | apaisado, a oscuras (ver [`zona_mazmorras.md`](zona_mazmorras.md)) | | | | | 40 |
| 89 | La guardia nocturna | 58×18 | apaisado, a oscuras (ver [`zona_mazmorras.md`](zona_mazmorras.md)) | | | | | 38 |
| 90 | La capilla | 37×31 | casi cuadrado, a oscuras (ver [`zona_mazmorras.md`](zona_mazmorras.md)) | | | | | 34 |
| 91 | El corredor de las sombras | 37×19 | apaisado, a oscuras (ver [`zona_mazmorras.md`](zona_mazmorras.md)) | | | | | 42 |
| 92 | El doble fondo | 42×28 | apaisado, a oscuras (ver [`zona_mazmorras.md`](zona_mazmorras.md)) | | | | | 43 |
| 93 | El puente de los condenados | 52×23 | apaisado, a oscuras (ver [`zona_mazmorras.md`](zona_mazmorras.md)) | | | | | 40 |
| 94 | La cámara de los cerrojos | 42×28 | apaisado, a oscuras (ver [`zona_mazmorras.md`](zona_mazmorras.md)) | | | | | 45 |
| 95 | Los olvidados | 37×25 | apaisado, a oscuras (ver [`zona_mazmorras.md`](zona_mazmorras.md)) | | | | | 46 |
| 96 | El mausoleo | 46×31 | apaisado, a oscuras (ver [`zona_mazmorras.md`](zona_mazmorras.md)) | | | | | 43 |
| 97 | El laberinto ciego | 41×25 | apaisado, a oscuras (ver [`zona_mazmorras.md`](zona_mazmorras.md)) | | | | | 48 |
| 98 | El abismo sin fondo | 46×31 | apaisado, a oscuras (ver [`zona_mazmorras.md`](zona_mazmorras.md)) | | | | | 45 |
| 99 | La puerta del carcelero | 53×28 | apaisado, a oscuras (ver [`zona_mazmorras.md`](zona_mazmorras.md)) | | | | | 50 |
| 100 | La última celda | 21×11 | sala del jefe El Carcelero, a oscuras | — | — | — | 1 barrote que abre su derrota | 4, sin contar el combate (jefe) |
| 126 | Primeras nieves | 67×49 | islas flotantes, 2 puentes colgantes | amarilla, naranja, azul | 1 (4 golpes) | 1 velocidad | 1 botón, 1 barrote cerrado | 59 (2 perseguidores, 2 patrulleros, 1 obstáculo) |
| 127 | El refugio | 76×42 | islas flotantes, 3 puentes colgantes | amarilla, naranja, azul | — | 2 velocidad | 2 botones, 2 barrotes cerrados | 60 (1 perseguidor, 3 patrulleros, 1 obstáculo) |
| 128 | Ventisca | 70×42 | islas flotantes, 3 puentes colgantes | amarilla, naranja, roja, azul | 1 (3 golpes) | 2 velocidad | 1 botón, 1 barrote cerrado | 62 (2 perseguidores, 2 patrulleros, 1 obstáculo) |
| 129 | Lago helado | 74×42 | islas flotantes, 3 puentes colgantes | amarilla, naranja, azul | — | 2 velocidad | 2 botones, 2 barrotes cerrados | 66 (2 perseguidores, 3 patrulleros, 1 obstáculo) |
| 130 | Las cumbres | 70×42 | islas flotantes, 3 puentes colgantes | amarilla, naranja, roja, azul | 1 (4 golpes) | 2 velocidad | 1 botón, 1 barrote cerrado | 67 (2 perseguidores, 3 patrulleros, 1 obstáculo) |
| 131 | Glaciar | 76×42 | islas flotantes, 3 puentes colgantes | amarilla, naranja, roja, azul | — | 2 velocidad | 2 botones, 2 barrotes cerrados | 68 (2 perseguidores, 3 patrulleros, 1 obstáculo) |
| 132 | El paso helado | 82×42 | islas flotantes, 4 puentes colgantes | amarilla, naranja, roja, azul | 1 (3 golpes) | 2 velocidad | 2 botones, 2 barrotes cerrados | 73 (2 perseguidores, 3 patrulleros, 1 obstáculo) |
| 150 | El techo del mundo | 33×11 | isla con la tienda y plaza del jefe El Yeti | — | — | — | 1 barrote que abre su derrota | 4 sin contar el combate (jefe y sus perseguidores) |
| 151 | La frontera | 58×46 | islas, 2 puentes colgantes, 1 pareja de teletransporte, 4 pinchos, 3 cañones láser, 2 cañones de bombas | amarilla, naranja | — | 1 velocidad | 1 botón, 1 barrote cerrado | 47 (1 perseguidor, 1 patrullero) |
| 152 | Tierra enferma | 63×42 | islas, 2 puentes colgantes, 2 parejas de teletransporte, 4 pinchos, 3 cañones láser, 2 cañones de bombas | amarilla, naranja | — | 1 velocidad | 1 botón, 1 barrote cerrado | 45 (1 perseguidor, 1 patrullero) |
| 153 | Raíces negras | 41×29 | laberinto, 1 pareja de teletransporte, 4 pinchos, 3 cañones láser, 2 cañones de bombas | amarilla, naranja | 1 (4 golpes) | 1 velocidad | — | 46 (1 perseguidor, 1 patrullero) |
| 154 | Las grietas | 76×42 | islas, 2 puentes colgantes, 1 pareja de teletransporte, 5 pinchos, 3 cañones láser, 2 cañones de bombas | amarilla, naranja | 1 (2 golpes) | 1 velocidad | — | 47 (1 perseguidor, 1 patrullero) |
| 155 | El páramo | 58×46 | islas, 2 puentes colgantes, 2 parejas de teletransporte, 5 pinchos, 4 cañones láser, 2 cañones de bombas | amarilla, naranja | 1 (3 golpes) | — | — | 55 (1 perseguidor, 1 patrullero) |
| 156 | Ruinas corrompidas | 53×38 | salas y pasillos, 1 pareja de teletransporte, 5 pinchos, 4 cañones láser, 2 cañones de bombas | amarilla, naranja | 1 (3 golpes) | 1 velocidad | — | 52 (1 perseguidor, 1 patrullero) |
| 157 | Niebla púrpura | 58×46 | islas, 2 puentes colgantes, 1 pareja de teletransporte, 6 pinchos, 4 cañones láser, 2 cañones de bombas | amarilla, naranja | 1 (4 golpes) | 1 velocidad | 1 botón, 1 barrote cerrado | 54 (1 perseguidor, 1 patrullero) |
| 158 | El último puesto | 76×42 | islas, 2 puentes colgantes, 2 parejas de teletransporte, 6 pinchos, 5 cañones láser, 2 cañones de bombas | amarilla, naranja | 1 (4 golpes) | 1 velocidad | 1 botón, 1 barrote cerrado | 55 (1 perseguidor, 1 patrullero) |
| 159 | Ríos de fuego | 58×45 | islas, 2 puentes colgantes, 1 pareja de teletransporte, 6 pinchos, 5 cañones láser, 3 cañones de bombas | amarilla, naranja | 1 (2 golpes) | 1 velocidad | 1 botón, 1 barrote cerrado | 53 (1 perseguidor, 1 patrullero, 1 obstáculo) |
| 160 | Obsidiana | 45×33 | laberinto, 1 pareja de teletransporte, 7 pinchos, 5 cañones láser, 3 cañones de bombas | amarilla, naranja | 2 (2, 4 golpes) | 1 velocidad | — | 57 (1 perseguidor, 1 patrullero, 1 obstáculo) |
| 161 | La forja | 64×38 | salas y pasillos, 2 parejas de teletransporte, 7 pinchos, 5 cañones láser, 3 cañones de bombas | amarilla, naranja, azul | — | 1 velocidad | 1 botón, 1 barrote cerrado | 61 (1 perseguidor, 2 patrulleros, 1 obstáculo) |
| 162 | Ceniza | 89×42 | islas, 2 puentes colgantes, 1 pareja de teletransporte, 7 pinchos, 6 cañones láser, 3 cañones de bombas | amarilla, naranja, azul | — | 1 velocidad | 1 botón, 1 barrote cerrado | 59 (1 perseguidor, 2 patrulleros, 1 obstáculo) |
| 163 | El volcán dormido | 70×46 | islas, 3 puentes colgantes, 1 pareja de teletransporte, 8 pinchos, 6 cañones láser, 3 cañones de bombas | amarilla, naranja, azul | 1 (3 golpes) | 1 velocidad | 1 botón, 1 barrote cerrado | 57 (1 perseguidor, 2 patrulleros, 1 obstáculo) |
| 164 | Islas de magma | 89×42 | islas, 3 puentes colgantes, 1 pareja de teletransporte, 8 pinchos, 6 cañones láser, 3 cañones de bombas | amarilla, naranja, azul | 1 (3 golpes) | 2 velocidad | 1 botón, 1 barrote cerrado | 63 (1 perseguidor, 2 patrulleros, 1 obstáculo) |
| 165 | Humo negro | 47×35 | laberinto, 1 pareja de teletransporte, 8 pinchos, 4 cañones láser, 3 cañones de bombas | amarilla, naranja | 3 (3, 4 golpes) | 2 velocidad | — | 61 (2 perseguidores, 2 patrulleros, 1 obstáculo) |
| 166 | La caldera | 76×42 | islas, 3 puentes colgantes, 2 parejas de teletransporte, 9 pinchos, 7 cañones láser, 3 cañones de bombas | amarilla, naranja, azul | 1 (4 golpes) | 2 velocidad | 1 botón, 1 barrote cerrado | 63 (2 perseguidores, 2 patrulleros, 1 obstáculo) |
| 167 | La plaga | 81×46 | islas, 3 puentes colgantes, 2 parejas de teletransporte, 9 pinchos, 7 cañones láser, 4 cañones de bombas | amarilla, naranja, azul | 1 (4 golpes) | 2 velocidad | 1 botón, 1 barrote cerrado | 69 (2 perseguidores, 2 patrulleros, 1 obstáculo) |
| 168 | Tierra muerta | 64×48 | salas y pasillos, 2 parejas de teletransporte, 9 pinchos, 7 cañones láser, 4 cañones de bombas | amarilla, naranja, azul | 1 (4 golpes) | 2 velocidad | 1 botón, 1 barrote cerrado | 75 (2 perseguidores, 2 patrulleros, 1 obstáculo) |
| 169 | Torres caídas | 70×58 | islas, 3 puentes colgantes, 2 parejas de teletransporte, 10 pinchos, 7 cañones láser, 4 cañones de bombas | amarilla, naranja, azul | — | 2 velocidad | 2 botones, 2 barrotes cerrados | 64 (2 perseguidores, 2 patrulleros, 1 obstáculo) |
| 170 | El pantano oscuro | 102×53 | islas, 3 puentes colgantes, 2 parejas de teletransporte, 10 pinchos, 8 cañones láser, 4 cañones de bombas | amarilla, naranja, azul | — | 2 velocidad | 2 botones, 2 barrotes cerrados | 69 (2 perseguidores, 2 patrulleros, 1 obstáculo) |
| 171 | Ecos del abismo | 64×48 | salas y pasillos, 2 parejas de teletransporte, 10 pinchos, 8 cañones láser, 4 cañones de bombas | amarilla, naranja, azul | — | 2 velocidad | 2 botones, 2 barrotes cerrados | 67 (2 perseguidores, 3 patrulleros, 1 obstáculo) |
| 172 | La herida | 89×53 | islas, 3 puentes colgantes, 2 parejas de teletransporte, 11 pinchos, 9 cañones láser, 4 cañones de bombas | amarilla, naranja, roja, azul | 1 (2 golpes) | 2 velocidad | 1 botón, 1 barrote cerrado | 72 (2 perseguidores, 3 patrulleros, 1 obstáculo) |
| 173 | Sin retorno | 82×58 | islas, 3 puentes colgantes, 3 parejas de teletransporte, 11 pinchos, 9 cañones láser, 4 cañones de bombas | amarilla, naranja, roja, azul | 1 (4 golpes) | 2 velocidad | 1 botón, 1 barrote cerrado | 74 (2 perseguidores, 3 patrulleros, 1 obstáculo) |
| 174 | Las puertas negras | 64×48 | salas y pasillos, 2 parejas de teletransporte, 11 pinchos, 9 cañones láser, 4 cañones de bombas | amarilla, naranja, roja, azul | 1 (3 golpes) | 2 velocidad | 1 botón, 1 barrote cerrado | 72 (2 perseguidores, 3 patrulleros, 1 obstáculo) |
| 175 | El umbral | 30×11 | isla con la tienda, caminos sobre el vacío y sala del jefe La Hidra | — | — | — | 1 barrote que abre su derrota | 7 sin contar el combate (jefe y sus perseguidores) |
| 176 | La muralla exterior | 64×48 | salas y pasillos, 2 parejas de teletransporte, 8 pinchos, 8 cañones láser, 3 cañones de bombas | amarilla, naranja, azul | — | 1 velocidad | 1 botón, 1 barrote cerrado | 76 (2 perseguidores, 2 patrulleros, 1 obstáculo) |
| 177 | Los barracones | 62×39 | salas y pasillos, 2 parejas de teletransporte, 8 pinchos, 8 cañones láser, 3 cañones de bombas | amarilla, naranja, azul | — | 1 velocidad | 1 botón, 1 barrote cerrado | 62 (2 perseguidores, 2 patrulleros, 1 obstáculo) |
| 178 | Pasillos de acero | 75×48 | salas y pasillos, 2 parejas de teletransporte, 9 pinchos, 9 cañones láser, 3 cañones de bombas | amarilla, naranja, azul | — | 1 velocidad | 1 botón, 1 barrote cerrado | 73 (2 perseguidores, 2 patrulleros, 1 obstáculo) |
| 179 | La sala de máquinas | 62×39 | salas y pasillos, 2 parejas de teletransporte, 9 pinchos, 9 cañones láser, 3 cañones de bombas | amarilla, naranja, azul | — | 1 velocidad | 1 botón, 1 barrote cerrado | 69 (2 perseguidores, 2 patrulleros, 1 obstáculo) |
| 180 | Centinelas | 64×48 | salas y pasillos, 2 parejas de teletransporte, 10 pinchos, 10 cañones láser, 3 cañones de bombas | amarilla, naranja, azul | 1 (2 golpes) | 1 velocidad | 1 botón, 1 barrote cerrado | 74 (2 perseguidores, 2 patrulleros, 1 obstáculo) |
| 181 | El arsenal | 62×39 | salas y pasillos, 2 parejas de teletransporte, 10 pinchos, 10 cañones láser, 4 cañones de bombas | amarilla, naranja, azul | 1 (2 golpes) | 1 velocidad | 1 botón, 1 barrote cerrado | 70 (2 perseguidores, 2 patrulleros, 1 obstáculo) |
| 182 | La fundición | 75×48 | salas y pasillos, 2 parejas de teletransporte, 11 pinchos, 11 cañones láser, 4 cañones de bombas | amarilla, naranja, azul | 1 (3 golpes) | 1 velocidad | 1 botón, 1 barrote cerrado | 78 (2 perseguidores, 2 patrulleros, 1 obstáculo) |
| 183 | Fuego cruzado | 71×39 | salas y pasillos, 2 parejas de teletransporte, 12 pinchos, 12 cañones láser, 4 cañones de bombas | amarilla, naranja, azul | 1 (4 golpes) | 1 velocidad | 1 botón, 1 barrote cerrado | 83 (2 perseguidores, 3 patrulleros, 1 obstáculo) |
| 184 | El laboratorio | 75×58 | salas y pasillos, 3 parejas de teletransporte, 12 pinchos, 12 cañones láser, 4 cañones de bombas | amarilla, naranja, azul | 1 (2 golpes) | 2 velocidad | 1 botón, 1 barrote cerrado | 88 (2 perseguidores, 3 patrulleros, 1 obstáculo) |
| 185 | La prisión | 80×47 | salas y pasillos, 3 parejas de teletransporte, 13 pinchos, 13 cañones láser, 4 cañones de bombas | amarilla, naranja, azul | 1 (3 golpes) | 2 velocidad | 1 botón, 1 barrote cerrado | 88 (2 perseguidores, 3 patrulleros, 1 obstáculo) |
| 186 | Las torres de vigía | 75×58 | salas y pasillos, 3 parejas de teletransporte, 13 pinchos, 13 cañones láser, 5 cañones de bombas | amarilla, naranja, azul | 1 (2 golpes) | 2 velocidad | 1 botón, 1 barrote cerrado | 94 (3 perseguidores, 3 patrulleros, 1 obstáculo) |
| 187 | El reactor | 71×47 | salas y pasillos, 3 parejas de teletransporte, 14 pinchos, 14 cañones láser, 5 cañones de bombas | amarilla, naranja, azul | — | 2 velocidad | 2 botones, 2 barrotes cerrados | 82 (3 perseguidores, 3 patrulleros, 1 obstáculo) |
| 188 | La cámara acorazada | 75×58 | salas y pasillos, 3 parejas de teletransporte, 14 pinchos, 14 cañones láser, 5 cañones de bombas | amarilla, naranja, azul | — | 2 velocidad | 2 botones, 2 barrotes cerrados | 90 (3 perseguidores, 3 patrulleros, 1 obstáculo) |
| 189 | El trono vacío | 89×47 | salas y pasillos, 2 parejas de teletransporte, 15 pinchos, 15 cañones láser, 5 cañones de bombas | amarilla, naranja, azul | — | 2 velocidad | 2 botones, 2 barrotes cerrados | 97 (3 perseguidores, 3 patrulleros, 1 obstáculo) |
| 200 | El núcleo | 37×45 y 102×22 | caminos sobre el vacío y plazas del jefe Merodeador; dentro, tres zonas con oleadas, puente, sala del jefe Cubo Invasor y huida | — | — | — | 2 barrotes que abren sus derrotas y la puerta que se cierra detrás | 12 hasta el Merodeador, sin contar los combates (jefes y sus enemigos) |

## 7. Menús y controles — Confirmada

### 7.1. Menú principal

- **Jugar:** abre el selector de niveles. La primera vez sale antes la **introducción** (ver [`introduccion.md`](introduccion.md)), que se puede volver a ver desde Opciones > Otros.
- **Enciclopedia:** abre la enciclopedia (apartado 7.6) encima del menú.
- **Opciones** (en tres pestañas: **Audio**, **Gráficos** y **Otros**): volumen de **efectos de sonido** y de **música** (0-100%; canales de audio «SFX» y «Music»), **antialiasing** (activado/desactivado; MSAA 4x con la calidad alta y FXAA con la baja y la media, porque MSAA con el 3D escalado pierde memoria en cada fotograma con el driver de Mali hasta que Android cierra el juego), **calidad gráfica** (baja, media o alta: el 3D se pinta al 60, 75 o 100 % de la resolución de la pantalla, la interfaz siempre a la resolución completa, y el mapa de sombras es de 1024, 2048 o 4096; por defecto media en el móvil y alta en el PC), **sombras** (activadas/desactivadas), **vibración** (activada/desactivada; al activarla vibra brevemente como prueba) e **idioma** (español o inglés). Los cambios se aplican al momento y se guardan en el dispositivo. Por defecto se usa el idioma del sistema si es español o inglés, y si no, inglés. En la pestaña Otros, debajo del idioma, está **Borrar progreso**: tras confirmarlo en una ventana («¿Borrar el progreso?», con Cancelar y Borrar) se pierden los niveles completados, las estrellas, las monedas, los cofres abiertos y las habilidades compradas, y se empieza desde cero; los ajustes se conservan.
- **Créditos:** equipo de desarrollo, gráficos, sonido, tipografía, herramientas y licencia del motor, en una lista que se puede desplazar. Al final, tras «¡Gracias por jugar!», un apartado «Sígueme» con los **iconos de Instagram, X y la web** (un globo), que abren los perfiles (instagram.com/tonyjdev y x.com/tonyjdev) y tonyj.dev en el navegador o en su aplicación, y debajo «@tonyjdev».
- **Salir:** cierra el juego (igual que pulsar Atrás en la pantalla principal).
- En todas las pantallas del menú se ve, pequeño y **abajo a la derecha**, el **número de versión** (en la de Google Play, también el de compilación).

### 7.2. Selector de niveles

- Es un **paisaje ilustrado** (`ui/level_select/map.png`, vertical) que ocupa **toda la pantalla**, sin título ni bordes (llena el ancho y se **desplaza en vertical**). Arriba a la izquierda, superpuesto al mapa, hay un botón con una **flecha hacia atrás** que vuelve al menú principal. La imagen es solo el fondo: el **camino**, los **círculos** y los **carteles** los dibuja el juego (`LevelMap`). El camino sube desde la **casilla de inicio** (un cubo azul sobre un pedestal, abajo, con el texto «INICIO»/«START») y tiene 200 círculos, uno por nivel: el primero es el nivel 1.
- El mapa se divide en **ocho zonas** de 25 niveles, de abajo arriba, cada una con su cartel (`ui/level_select/signs`) a la **izquierda** del mapa, donde no tapa el camino, su número romano y su nombre (todos con el mismo tamaño de letra): **I. El mundo de los cubos**, **II. El bosque salvaje**, **III. Las montañas olvidadas**, **IV. La oscuridad de las catacumbas**, **V. Las cumbres del cielo**, **VI. El reino del hielo**, **VII. Los territorios corrompidos** y **VIII. El núcleo enemigo** (en inglés: The World of Cubes, The Wild Forest, The Forgotten Mountains, The Darkness of the Catacombs, The Sky Peaks, The Kingdom of Ice, The Corrupted Territories y The Enemy Core).
- El **camino** es de losas, con los colores de cada zona: vivo hasta el nivel activo y apagado después.
- En cada círculo se ve el **número del nivel**. Los **completados** son **verdes** y el **activo** (el siguiente por jugar), **dorado** y late. Bajo cada nivel completado se ven sus **tres estrellas** en arco: llenas las conseguidas en su mejor partida y huecas las demás. Los **bloqueados**, y los de niveles que aún no existen, son **grises** con el número atenuado, y no se pueden pulsar.
- Se desplaza **arrastrando** con el dedo (con inercia) o con la rueda del ratón. Al entrar, se centra en vertical en el nivel activo (y se vuelve a centrar si cambia el tamaño de la pantalla mientras el jugador no lo haya movido). Tocar un círculo desbloqueado juega ese nivel. Con el teclado, arriba y abajo cambian el nivel elegido (se marca con un anillo blanco) e Intro lo juega.
- **Al terminar un nivel** se abre centrado en él. Si se acaba de completar por primera vez, el paisaje se **oscurece** (el camino y los círculos siguen iluminados) y se ve cómo su círculo pasa de dorado a **verde** con un estallido de luz, rayos y chispas; cómo salen sus estrellas una a una, con un destello en las conseguidas; cómo el **cubo del juego** aparece sobre él y va **rodando** hasta el siguiente (`LevelMapCube`), **encendiendo el camino** a su paso, y cómo este se **activa** (dorado) con una columna de luz, rayos, ondas y chispas para poder tocarlo. Los efectos están en `LevelMapFx`. Tocar el mapa durante la animación la termina de golpe.
- **Versión de Google Play:** los niveles **1-50** (zonas I y II) son gratis; del 51 al 200 salen con un **candado** hasta comprar el **juego completo** (compra única). La ventana de compra sale al tocar uno de ellos, al terminar el 50 y desde Opciones > Otros, donde también se puede restaurar. Al comprarlo se siguen desbloqueando en orden. Mientras la venta no esté abierta, la ventana dice que estarán «Próximamente» y no sale en Opciones. Las demás versiones tienen todos los niveles. Detalles en [`play_store/README.md`](play_store/README.md).
- La posición de los círculos, el camino, los carteles y el texto «INICIO» están en `ui/level_select/map.json`, que genera `tools/build_map.py`: se le dan los puntos por los que pasa el camino en cada zona y reparte los círculos a la misma distancia. Con `--check salida.png` hace una imagen de control. Para mover un nivel no hay que tocar la imagen.
- **Truco para pruebas** (solo en las versiones de depuración): tocar **5 veces seguidas** el rótulo «INICIO» del mapa desbloquea todos los niveles (sin marcarlos como completados). Se guarda en el dispositivo.

### 7.3. Pantalla de carga

- Al entrar en un nivel desde el selector aparece al momento una **pantalla de carga**: fondo **negro**, el **cubo** del juego **volcando** sobre sí mismo en el centro, el número y el nombre del nivel y el texto «Cargando…».
- Debajo se muestra un **consejo** sobre las mecánicas o los movimientos, elegido al azar de una lista (sin repetir el anterior). Los consejos están traducidos a los dos idiomas.
- El nivel se carga sin bloquear la pantalla (el cubo sigue moviéndose) y se prepara detrás, en pausa. También se pintan ahí, sin que se vean, el nivel entero y los efectos habituales (polvo, flechas, explosión, chispas), para que la primera partida no se pare al aparecer cada uno. Cuando está listo, «Cargando…» se cambia por el botón **Continuar**; al pulsarlo, la pantalla funde a negro y empieza el nivel.
- **Fundidos a negro:** antes de mostrar la pantalla de carga (desde el selector), la pantalla actual **funde a negro** (0,35 s) y la pantalla de carga aparece desde negro. Al pulsar Continuar vuelve a fundir a negro y la partida **aparece desde negro absoluto** (0,6 s) a la vez que se dibuja el tablero.
- **Reiniciar** y **Repetir** no pasan por la pantalla de carga: el juego se detiene, la pantalla **funde a negro**, se reconstruye el nivel y la partida **aparece desde negro** igual que al entrar.
- **Aparición del nivel** (al entrar en él y al reiniciarlo o repetirlo): el tablero se dibuja **casilla a casilla en diagonal**, de arriba a la izquierda a abajo a la derecha, en 1,3 s (cada casilla, con lo que tiene encima, aparece ya en su sitio y con su tamaño, pasando de **transparente a opaca**). Después llega la **aparición del cubo** (2 s): baja girando y creciendo hasta la salida, se posa con un pequeño aplastamiento, una nube de polvo y un golpe, y entonces empieza a rodar. Los enemigos no se mueven hasta ese momento. Así el jugador tiene tiempo de situarse.

### 7.4. Pausa

- El botón de **pausa** (arriba a la derecha) detiene el juego. Se oculta la interfaz de juego (número de nivel, botón de pausa e indicaciones) y, sin recuadro, se ven arriba, en el centro, el **número y el nombre del nivel** («Nivel 1 · …», como en la pantalla de carga) y cuatro **botones con iconos** en columna, pegados a la **izquierda** y centrados en vertical:
  - **Continuar** (icono de «play»): reanuda la partida.
  - **Enciclopedia** (libro abierto): muestra u oculta la enciclopedia (apartado 7.6) **en lugar del mapa**. Mientras se ve, los botones de la pausa, el título, el mapa y la indicación de abajo se esconden; al cerrarla se vuelve a la pausa.
  - **Reiniciar** (flecha circular): vuelve a empezar el nivel.
  - **Salir** (flecha que sale de una puerta): vuelve al selector de niveles.
- **Mapa 2D:** al pausar, la partida se queda **congelada en una imagen** (mientras dura la pausa no se dibuja el 3D) y encima se ve, sobre un **fondo negro medio transparente**, un mapa 2D del nivel al estilo de los metroidvania:
  - Muestra los **límites** (el suelo en gris azulado y solo el **contorno** de los muros en color crema; el relleno macizo entre salas no se dibuja), **lo que se puede coger** (llaves, cubito dorado, power ups) y los **obstáculos fijos** (puertas, muros agrietados, barrotes con el color de su grupo y los botones con el del grupo que cambian, puentes colgantes, teletransportes, pinchos y cañones), además de la **salida**, la **meta** y el **cubo**, marcado con un anillo que se agranda y se desvanece en bucle. **Nunca los enemigos** ni lo que se mueve (láseres, bombas).
  - Refleja el estado actual: no salen las llaves ni los power ups ya cogidos, ni las puertas abiertas, los muros rotos o los puentes caídos.
  - **Solo lo explorado:** el mapa enseña únicamente las casillas que han estado a **8,5 casillas o menos del cubo** (de centro a centro, en línea recta; los muros no tapan), allí donde haya estado: rodando, tras un teletransporte o al reaparecer en la salida. Lo que solo ha quedado a **más de 5 casillas** se dibuja **más transparente cuanto más lejos** (un degradado suave hasta casi desaparecer en el borde, a 8,5). Lo no explorado no se dibuja y la leyenda solo incluye lo descubierto. Lo explorado se mantiene al morir y se olvida al reiniciar el nivel. (Una mecánica futura podrá enseñar el mapa entero aunque no se haya explorado.)
  - Se abre con **toda la zona explorada** a la vista si cabe con 20 px por casilla o más (hasta 64); si no, a 20 px por casilla y **centrado en el cubo**.
  - **Arrastrando** un dedo (o el ratón) se desplaza; **pellizcando** con dos dedos (o con la rueda del ratón) se acerca o se aleja, desde ver toda la zona explorada hasta 64 px por casilla. No se puede llevar más allá de los bordes de la zona explorada.
  - A la **derecha**, en columna, cuatro botones con iconos: **acercar**, **alejar**, **centrar en el cubo** (con una transición suave) y **leyenda**, que muestra u oculta un recuadro con lo que hay ahora en el nivel (a dos columnas si son más de siete elementos); se recuerda abierta o cerrada entre pausas.
  - Al pie de la pantalla, centrado, se lee «Arrastra para mover el mapa y pellizca para acercarlo o alejarlo».
- Al **continuar**, se reanuda la partida: la velocidad del juego sube de 0 a la normal en 1 s con una curva **ease-in cúbica** (empieza muy despacio y acelera). Al **reiniciar**, vuelve al momento.
- En el móvil, el juego también se pausa al salir de la aplicación (por ejemplo, al recibir una llamada).

### 7.5. Controles

- **Tocar la mitad izquierda de la pantalla** gira a la izquierda y **tocar la mitad derecha** gira a la derecha (relativo al rumbo, como en el apartado 2.3).
- Toda la mitad de la pantalla es zona de toque, sin botones pequeños; cada toque cuenta como una pulsación. Tocar el botón de pausa no cuenta como giro.
- **Media vuelta:** tocar las dos mitades a la vez, con un dedo en cada una (en el teclado, las dos flechas a la vez). Se resaltan las dos indicaciones.
- **Dash:** deslizar el dedo **hacia arriba**; **pisotón:** deslizar **hacia abajo** (apartado 2.16); **inmunidad:** deslizar **hacia un lado**, a la izquierda o a la derecha (apartado 2.22). Vale en cualquier mitad de la pantalla. Un deslizamiento es un recorrido vertical u horizontal de al menos el **6 % del alto de la pantalla**, claramente más en esa dirección que en la otra (1,5 veces), en **0,5 s o menos** desde que se apoya el dedo.
- **Toque frente a deslizamiento:** un deslizamiento **nunca gira** el cubo.
  - El giro de un toque se pide **al levantar el dedo** o, si se deja apoyado sin moverse (menos del 2 % del alto), a los **80 ms**.
  - Si ese dedo apoyado acaba deslizando, **se anula el giro** que había pedido (salvo que el cubo ya lo haya hecho al llegar a una casilla en ese instante).
  - Un dedo que se mueve (más del 2 % del alto, en cualquier dirección) sin llegar a deslizamiento no hace nada.
  - Sin fuerza, el deslizamiento se descarta, pero tampoco gira.
  - El dedo que desliza no cuenta para la media vuelta.
- Las indicaciones de las esquinas inferiores («← Izquierda» y «Derecha →») se resaltan al tocar cada lado.
- El botón **Atrás** de Android cierra la enciclopedia si está abierta; si no, pausa y reanuda la partida; en los menús vuelve a la pantalla anterior y, desde el menú principal, cierra el juego.
- En PC se mantienen los controles de teclado (←/A, →/D, ↑/W dash, ↓/S pisotón, Espacio/E inmunidad, R reiniciar, Esc pausa/atrás, Intro/N continuar tras completar un nivel) y el clic del ratón se trata como un toque.

### 7.6. Enciclopedia

- Un **libro de consulta** con los elementos del juego. Se abre desde el menú principal y desde la pausa (encima del mapa, con el fondo oscurecido). Funciona con el juego en pausa.
- Arriba: el título «Enciclopedia», cuatro **pestañas** (la abierta, en amarillo) y un botón para **cerrar** (✕). Esc y Atrás también la cierran.
  - **Enemigos:** perseguidor, patrulla (patrullero), bloqueador (obstáculo), torreta, pisoteador (plantador), planta carnívora, los jefes y los enemigos que sueltan.
  - **Habilidades:** girar, media vuelta, dash, pisotón e inmunidad.
  - **Objetos:** cubito dorado, llave y velocidad.
  - **Obstáculos:** puerta, muro agrietado, barrotes y botones, vacío, puente colgante, teletransporte, pinchos, cañón láser y cañón de bombas.
- Cada pestaña es como un libro: **una página por elemento**, que se pasa con las **flechas** de los lados, **deslizando el dedo** a izquierda o derecha sobre el libro o con las flechas del teclado. Al pasar la página suena un roce de papel y la hoja se desliza hacia un lado. Cada pestaña recuerda su página, y al volver a abrir la enciclopedia sigue donde se dejó.
- Cada página es un libro abierto: a la **izquierda**, el **dibujo** del elemento, que parece hecho **con tiza en una pizarra** con marco de madera (no son los modelos 3D, sino bocetos con flechas y marcas que explican cómo funciona, sin textos); a la **derecha**, en papel, la pestaña, el **nombre**, la **descripción**, las **curiosidades**, si las tiene (con desplazamiento si no caben) y, al pie, en qué nivel aparece **por primera vez** (calculado a partir de los mapas) y el número de página.
- **Páginas bloqueadas:** lo que el jugador aún no conoce sale con un **interrogante** en la pizarra, «???» como nombre y un aviso de cómo descubrirlo. Las **habilidades** se desbloquean al **comprarlas** en la tienda (girar está desde el principio) y los **enemigos, objetos y obstáculos**, al **entrar por primera vez en un nivel** que los tenga; el cubito dorado está desde el principio. Se guarda con el progreso y se olvida con «Borrar progreso».
- **Ampliable:** el contenido está en `scripts/encyclopedia_data.gd` (pestañas y páginas), los textos en `scripts/encyclopedia_texts.gd` (español e inglés) y los dibujos los genera `tools/make_encyclopedia_art.py` en `ui/encyclopedia/<id>.png` (720 × 600). Para añadir un enemigo, objeto, obstáculo o habilidad basta con añadir su página, sus textos y su dibujo.

## 8. Tecnologías — Decididas y propuestas

| Área | Estado | Tecnología / decisión |
|---|---|---|
| Plataforma objetivo | **Decidido** | Android exclusivamente |
| Motor de juego | **Decidido** | Godot 4 |
| Entorno de desarrollo | **Previsto** | Ubuntu Linux |
| Lenguaje | **Propuesto** | GDScript |
| Renderizador | **Decidido** | Compatibility (OpenGL ES 3) en el móvil; Mobile (Vulkan) en el PC (ver 8.1) |
| Control de versiones | **Propuesto** | Git |
| Asistencia de IA | **Pendiente de elegir** | Se ha valorado Codex y una integración MCP con Godot |
| Backend | **No previsto para el prototipo** | Juego inicialmente local |

### 8.1. Rendimiento en el móvil

Medido en el móvil de pruebas (Redmi Note 11S, GPU Mali-G57 MC2, pantalla de 2400×1080 a 60 Hz) con el banco de pruebas de las builds de depuración (`scripts/benchmark.gd`):

- El renderizador **Mobile (Vulkan)** tenía un coste fijo de ~20 ms por fotograma en esa GPU aunque no se pintara nada, así que nunca llegaba a 60 FPS (21-32 FPS según el nivel) y los controles respondían tarde. **Compatibility** no tiene ese coste y es el que se usa en el móvil. No aplica el tonemap «filmic», así que las luces se reducen (GameState.light_scale y setup_environment, calibrado comparando capturas de los dos renderizadores) para que se vea igual.
- **Terreno:** durante la aparición del tablero, los muros, las baldosas y la roca se pintan con MultiMesh (una casilla por instancia, para el fundido en diagonal); al acabar se sustituyen por mallas fusionadas por trozos de 12×12 casillas (TerrainBuilder) con solo las caras visibles. Los trozos fuera de cámara no se pintan, y el suelo y la roca no dan sombra. En el nivel más grande se pasa de 157 000 a 12 000 triángulos por fotograma.
- Las piezas de los cañones láser y de los pinchos se fusionan por material y solo el muro del cañón da sombra (de ~400 a ~170 llamadas de dibujo en el nivel más grande).
- Resultado: 51-60 FPS en los niveles más grandes (antes 21-23) con la calidad media.

Aunque existe experiencia previa con Unreal Engine (Blueprints y C++), se ha elegido **Godot para este juego** por su adecuación a un proyecto pequeño orientado a Android. Unreal Engine sigue siendo una opción para otros proyectos futuros.

## 9. Orientación técnica del prototipo — Propuesta

Para representar fielmente el movimiento del cubo:

1. Mantener el estado lógico de **casilla actual**, **rumbo** y **orientación de las caras**.
2. Comprobar la validez del siguiente desplazamiento según el laberinto.
3. Calcular la **arista inferior de pivote** correspondiente al rumbo elegido.
4. Animar el vuelco de 90° alrededor de esa arista hasta la siguiente casilla.
5. Actualizar el estado lógico al completar el movimiento y continuar automáticamente.

Se ha propuesto usar transformaciones y animaciones calculadas (por ejemplo, con `Node3D`, `Tween` y vectores) en lugar de depender de una simulación física de cuerpos rígidos.

### Alcance del primer prototipo

- Un tablero sencillo con algunas casillas y obstáculos.
- Un cubo 3D que rueda automáticamente sobre aristas.
- Entrada izquierda/derecha, inicialmente mediante teclado para probarlo en PC.
- Cambio de dirección correcto y persistente.
- Un inicio y una meta.
- Prueba de las dos perspectivas de cámara sobre el mismo recorrido *(realizada; se eligió la cenital inclinada)*.
- Adaptación posterior a controles táctiles en Android.

## 10. Posibles ampliaciones — No aprobadas todavía

Estas ideas se mencionaron como posibilidades futuras, **no como requisitos del juego**:

- Caras del cubo con colores o símbolos.
- Casillas o puertas que reaccionen a la cara que queda apoyada sobre el suelo.
- Generación automática de laberintos resolubles *(existe una herramienta de desarrollo que la realiza; ver apartado 6.3)*.
- Validación automática de soluciones y dificultad *(cubierta por el resolvedor del apartado 6.3)*.
- ~~Niveles de complejidad creciente.~~ *Incorporado en el apartado 6.*

## 11. Decisiones pendientes

1. ~~Elegir entre vista cenital inclinada e isométrica.~~ **Decidido:** cenital inclinada (apartado 5).
2. Definir velocidad y ritmo de los vuelcos.
3. ~~Establecer cómo se gestionan pulsaciones mientras el cubo está girando.~~ **Implementado en el prototipo:** apartado 2.7, pendiente de confirmación.
4. ~~Definir qué ocurre al encontrar una pared, un obstáculo o el borde del tablero.~~ **Decidido:** el cubo rebota y sigue en sentido contrario (apartado 2.4); los giros hacia una pared se descartan (apartado 2.5).
5. ~~Diseñar los controles táctiles concretos para Android.~~ **Implementado en el prototipo:** apartado 7, pendiente de confirmación.
6. ~~Decidir formato y creación de niveles.~~ **Implementado en el prototipo:** apartado 6, pendiente de confirmación.
7. Seleccionar el asistente de IA y su integración con Godot.
8. Elegir un nombre para el juego.

---

**Estado del proyecto:** mecánica principal definida y prototipo jugable en Android con 10 niveles; quedan por confirmar las decisiones marcadas como «Implementada en el prototipo» y las del apartado 11.
