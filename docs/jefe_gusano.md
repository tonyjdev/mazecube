# El Gusano de arena — Diseño del jefe de la zona III (nivel 75)

> **Estado** (2026-12-17): en la arena de pruebas (`gusano`, F8). El usuario **aprobó el combate básico** («está muy bien y me
> encaja bien con el juego»). Añadidos después, a petición suya: menos tiempo con la cola fuera en cada golpe, saltos
> encadenados y hoyos, también aprobados («todo perfecto»). Por último pidió más vida (de 5 a 7 golpes) y la cola fuera entre
> 4 y 2 s. Se eligió después de aparcar El Guardián
> ([`jefe_guardian.md`](jefe_guardian.md)) y los espejos ([`espejos.md`](espejos.md)). Reglas comunes y orden de trabajo:
> [`jefe_embestidor_continuar.md`](jefe_embestidor_continuar.md).

## Idea

Un gusano enorme nada bajo la arena; solo se ve un bulto que da vueltas alrededor del cubo, como un tiburón. Salta sobre él
y, si falla, se clava de cabeza con la cola fuera. **Chocar de frente con la cola le quita un anillo**: el cuerpo se va
quedando corto, y esa es su barra de vida. Se gana solo girando.

## Combate (`WormBoss`)

```text
Dormido → Bulto → Aviso → Salto → Cae → Cola fuera ─┬─ no le dan → Se entierra → Bulto
   ▲                                                └─ golpe → Cola floja (pajaritos) → Se entierra
   └── muere el cubo: se entierra, vuelve a su casilla y conserva las vidas
```

- **Blanco:** la casilla donde estará el cubo si no gira, contando rebotes (`Boss._landing_spot`, la misma puntería que El
  Yeti). Desde el aviso ya no cambia. Nunca junto a las entradas.
- **Aviso:** el bulto tiembla y la casilla se pone roja con granos de arena saltando. Incluye los 0,6 s de vuelo.
- **Solo mata al caer** (0,45 s), en su casilla. El bulto y el resto del cuerpo no hacen daño.
- **Cola:** obstáculo inofensivo. Vale el choque de frente, el dash y el pisotón. Un golpe por salto.
- Un pisotón cerca del bulto le corta el aviso.

- **Tanda de saltos:** en todos menos el último entra entero en la arena y vuelve a salir enseguida. Solo se clava en el
  último.
- **Hoyos:** al irse de donde cayó, el suelo se agrieta y a los 1,2 s se hunde durante 6. Nunca se tocan entre sí, ni en
  diagonal. El Gusano no salta si, por los hoyos, no se pudiera esquivar girando una vez (`_can_dodge`).

| Golpes recibidos | 0 | 1 | 2 | 3 | 4 | 5 | 6 |
|---|---|---|---|---|---|---|---|
| Cola fuera | 4,0 s | 3,7 s | 3,3 s | 3,0 s | 2,7 s | 2,3 s | 2,0 s |
| Saltos por tanda | 1 | 1 | 2 | 2 | 2 | 3 | 3 |
| Hoyos a la vez, como mucho | 0 | 2 | 3 | 3 | 4 | 4 | 4 |
| Aviso | 1,40 s | 1,35 s | 1,30 s | 1,25 s | 1,20 s | 1,15 s | 1,15 s |
| Descanso bajo tierra | 1,4 s | 1,3 s | 1,2 s | 1,1 s | 1,0 s | 0,9 s | 0,8 s |

7 vidas. Todavía sin perseguidores ni sonidos propios.

Con 2 s hay que ir hacia la cola **desde el aviso**: quien lo hace la golpea en 1,8 s como mucho en las últimas fases
(`PLAN=1`). Quien espera a verla fuera falla más o menos la mitad de las veces y tiene que aguantar otra tanda.

## Comprobaciones

- `tools/boss_sim/run.sh worm_dodge [DAMAGE] [REACT]`: desde las 468 combinaciones de casilla y rumbo, el salto tiene que dar
  si no se gira y poder esquivarse con un solo giro.
- `tools/boss_sim/run.sh worm [REACT] [SECS] [SEED] [ERR]`: jugador automático. `malos` debe ser 0.

## Lo siguiente

1. Cruzar la sala con el cuerpo fuera, como un muro móvil, o el nudo (que choque contra sí mismo) en la última fase.
2. Perseguidores por oleadas desde el primer golpe, como en los otros jefes.
3. Sonidos propios (graves o medios), enciclopedia y nivel 75, que pasaría de cueva de cristal a arena: hay que decidir el
   nombre, ahora «El corazón de cristal».
