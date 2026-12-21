# El Devorador — Diseño del jefe de la zona II (nivel 50)

> **Estado** (2026-12-21): diseño aprobado. Arena de pruebas (**F2**, o `devorador` en `user://boss_arena.txt`) con acecho,
> mordisco, pisotón, zanjas, árboles, frutas, golpes y victoria (`DevourerBoss`). Cambios pedidos al probarlo: grande y
> ocupando 2×2 casillas, también para chocar, morder, pisar y recibir golpes; al comer abre las placas (bisagra delante) y
> enseña el naranja de debajo; la fruta cae al pisar junto a uno de los dos árboles de las esquinas de arriba (el cubo con
> su habilidad o el Devorador con su pisotón, su segundo ataque), en cualquier parte del claro; árboles grandes de malla con
> muchas ramas que se desvanecen lejos del tronco, y la sombra de sus ramas cubre todo el claro
> (`tools/make_branch_shade.py` → `textures/devourer_shade.png`); el escenario se queda al vencerlo; el pisotón es un salto
> como el del cubo y llega a 6×6 casillas; su primer movimiento enseña a tirar la fruta. Sonidos propios
> (`python3 tools/make_sfx.py devorador`), página de la enciclopedia y nivel 50 hechos.
>
> **Rendimiento** (Redmi Note 11S, `pair 50`, desde la casilla de inicio de la sala): 59,3-60,0 fps. Árboles y sombra
> juntos costaban ~2 fps; ahora cada árbol tiene ~4000 triángulos (no se genera lo que queda más allá de FADE_TO, las
> ramitas son de 4 lados), lo cercano al tronco es opaco, la corteza va con luz por vértice y la parte que se desvanece
> en una sola pasada, y la textura de la sombra va comprimida y con mipmaps.

## Idea

Un escarabajo enorme de cubos verdes y marrones vive en un claro del bosque y **se come el suelo**. Persigue al cubo
despacio y, cuando lo tiene a tiro, embiste mordiendo una fila entera de casillas, que quedan convertidas en una zanja.
Su caparazón no se puede dañar mientras vigila. **Su punto débil es la glotonería**: de los árboles del claro caen frutas
(cubos rojos) y, cuando cae una, el Devorador lo deja todo para ir a comérsela. Mientras come, con la cabeza agachada,
**chocar de frente con él le arranca una placa del caparazón**. Las placas son su barra de vida. Se gana solo girando.

Se distingue de los demás en que no se le golpea después de un fallo suyo (El Embestidor, El Gusano), sino en un momento
que el jugador ve venir: la fruta cae con aviso y hay que estar cerca de donde va a comer.

## Combate (`DevourerBoss`)

```text
Dormido → Acecho ─┬─ cubo en su fila o columna → Aviso → Mordisco (zanja) → Acecho
                  └─ cae una fruta → Va a por ella → Come ─┬─ no le dan → Acecho
                                                           └─ golpe → Aturdido (pajaritos) → Acecho
   muere el cubo: vuelve a su casilla, las zanjas se cierran y conserva las placas
```

- **Acecho:** anda casilla a casilla hacia el cubo, más despacio que él (0,6 s por casilla en la fase 1: 0,3 andando y
  0,3 parado, vigilando). Tocarle mata, como a cualquier enemigo despierto.
- **Mordisco:** parado, mira sus cuatro direcciones; si el cubo, sin girar, va a pasar por una casilla de la fila que
  mordería (también si solo la cruza), abre las mandíbulas y la fila se pone roja con hierba saltando (aviso, de 1,2 a
  1,0 s). Después avanza mordiendo de 3 a 5 casillas según la fase, a 8 casillas por segundo: mata en su camino y deja
  detrás una **zanja**, un hoyo que se cubre de musgo y vuelve a ser suelo a los 6 s. Nunca muerde junto a las entradas ni
  deja la sala sin camino (como `_can_dodge` del Gusano).
- **Tamaño:** ocupa 2×2 casillas para todo. El mordisco barre una franja de dos de ancho y deja una zanja igual.
- **Primer movimiento** (solo la primera vez que entra el cubo, no tras morir): va al árbol más cercano y pisa a su lado;
  cae la fruta y va a comérsela, para que el jugador vea qué tiene que hacer.
- **Pisotón:** si el cubo va a pasar cerca, se agacha y tiembla con las 6×6 casillas de su alrededor (dos más por cada
  lado de su cuerpo) en rojo, salta como el cubo y cae al acabar los 0,9 s de aviso: mata en ellas. Solo si se puede esquivar girando una vez, y nunca junto a las entradas.
- **Árboles:** dos troncos en las esquinas de arriba, grandes y con muchas ramas que se desvanecen lejos del tronco; la
  sombra de las ramas cubre todo el claro y se mece. Un pisotón al lado de un tronco (del cubo o del Devorador) lo sacude,
  caen hojas y cae una fruta en cualquier parte del claro (a 2 casillas o más del cubo), con su sombra 0,9 s antes. Solo hay una a la vez. Chocar con un tronco también lo
  sacude: así cae fruta aunque el cubo no tenga aún el pisotón (se compra en la tienda).
- **Fruta:** él va hacia ella por el camino más corto, sin atacar.
- **Come:** de 3,0 s (fase 1) a 2,0 s (fase 3), con las placas abiertas por detrás, meciéndose, y el naranja de debajo a
  la vista. En ese tiempo es un obstáculo inofensivo. Vale el choque de frente, el dash y
  el pisotón. Un golpe por fruta. Si el cubo pasa por encima de la fruta antes de que llegue, la aplasta y no hay comida.
- **Aturdido:** 1,5 s con pajaritos, luego vuelve al acecho. Sin parpadeos.

| Placas arrancadas | 0 | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|---|
| Fase | 1 | 1 | 2 | 2 | 3 | 3 |
| Paso en el acecho | 0,6 s | 0,6 s | 0,5 s | 0,5 s | 0,45 s | 0,45 s |
| Casillas por mordisco | 3 | 3 | 4 | 4 | 5 | 5 |
| Comiendo | 3,0 s | 3,0 s | 2,5 s | 2,5 s | 2,0 s | 2,0 s |
| Larvas por oleada, como mucho | 0 | 1 | 1 | 2 | 2 | 2 |

**6 placas**, entre las 5 vidas de El Embestidor (25) y las 7 de El Gusano (75). Las **larvas** son los perseguidores de
este jefe (cubitos verdes que salen de dos madrigueras de las esquinas), desde el primer golpe y con descansos.

## Arena

Un claro de 13×9 con suelo de hierba y dos troncos en las esquinas de arriba (casillas de muro de tronco, en `trees`),
de los que caen las frutas. Dos entradas: la del cubo, a la izquierda, y la de la meta, a la derecha, con barrotes que se
abren al vencerlo. Cuatro madrigueras de larvas en los bordes.

## Aspecto y sonido

- Cuerpo de 2×2 casillas, para verlo y para chocar: cubos verde oscuro con placas marrones encima, seis patas de
  cubitos y dos mandíbulas que se abren y se cierran. Cada placa arrancada sale volando y deja ver un cubo verde claro.
- Fruta: cubo rojo con una hojita verde. Zanja: hoyo con bordes de tierra; el musgo crece desde los bordes.
- Sonidos graves, propios (`make_devourer` en `tools/make_sfx.py`): `devourer_wake`, `devourer_warn`, `devourer_bite`,
  `devourer_crouch`, `devourer_jump`, `devourer_slam`, `devourer_eat` y `devourer_hurt`, más `tree_shake` y `fruit_drop`.

## Nivel 50, «El claro del Devorador»

Hecho a mano, como el 75: un tramo corto de bosque con la tienda y el cofre, el cubito dorado y la casilla de inicio a la
puerta de la sala. Tienda sí (solo el 100 y el 200 no la tienen).

## Orden de trabajo

1. Acordar este diseño.
2. Arena de pruebas con el acecho y el mordisco.
3. Frutas, comer, golpes y victoria. Probar en el móvil.
4. Simulador, fases y larvas.
5. Aspecto, sonidos, enciclopedia y nivel 50.
