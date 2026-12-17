# El Gusano de arena — Diseño del jefe de la zona III (nivel 75)

> **Estado** (2026-12-17): **hecho y aprobado por el usuario**, en el nivel 75, «El mar de arena», y en su arena de pruebas
> (`gusano`, F8). Se decidió no hacer ataque final. Se eligió después de aparcar El Guardián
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
| Perseguidores por oleada, como mucho | 1 | 1 | 2 | 2 | 3 | 2 | 2 |
| Aviso | 1,40 s | 1,35 s | 1,30 s | 1,25 s | 1,20 s | 1,15 s | 1,15 s |
| Descanso bajo tierra | 1,4 s | 1,3 s | 1,2 s | 1,1 s | 1,0 s | 0,9 s | 0,8 s |

7 vidas. Los perseguidores salen **desde que despierta**, con solo 1,5-3 s de descanso entre oleadas (`WAVE_REST`; los demás
jefes, 5-8): cada golpe corta la oleada y se le golpea cada 8-10 s, así que con el descanso normal casi no salían (el usuario
vio uno en toda la partida). Ahora salen unos 12-15 por combate y hay alguno persiguiendo casi la mitad del tiempo. Si el Gusano cae encima de uno, lo
aplasta, y nunca deja un hoyo delante de una madriguera.

Con 2 s hay que ir hacia la cola **desde el aviso**: quien lo hace la golpea en 1,8 s como mucho en las últimas fases
(`PLAN=1`). Quien espera a verla fuera falla más o menos la mitad de las veces y tiene que aguantar otra tanda.

## Comprobaciones

- `tools/boss_sim/run.sh worm_dodge [DAMAGE] [REACT]`: desde las 468 combinaciones de casilla y rumbo, el salto tiene que dar
  si no se gira y poder esquivarse con un solo giro.
- `tools/boss_sim/run.sh worm [REACT] [SECS] [SEED] [ERR]`: jugador automático. `malos` debe ser 0.

- Con `LEVEL=1` delante, `worm` juega el nivel 75 entero (guarda progreso: copiar antes `progress.cfg`).

## Nivel 75, «El mar de arena» (30×11)

- Sustituye a «El corazón de cristal», que hacía `tools/build_zones.py`. Hecho a mano: 5 giros sin contar el combate.
- **Entrada:** la última sala de las cuevas de cristal, con la tienda. Un portal lleva al desierto: el cubito dorado, el
  cofre y la casilla de inicio a la puerta de la sala.
- **Sala:** la misma de la arena de pruebas, de 13×9. La derrota abre los barrotes de la meta.
- `star_turns` 150. El jugador automático gasta de 40 a 55 giros.

## Sonidos

`worm_roar` (despierta), `worm_rumble` (aviso), `worm_leap` (sale), `worm_land` (cae) y `worm_hurt` (golpe en la cola, y más
agudo y flojo cuando un pisotón le corta el aviso). Todos graves o medios.
