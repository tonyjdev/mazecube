# El Gusano de arena — Diseño del jefe de la zona III (nivel 75)

> **Estado** (2026-12-17): combate básico en la arena de pruebas (`gusano`, F8), **aprobado por el usuario**. Siguiente: menos
> tiempo con la cola fuera según pierde vida, saltos encadenados y hoyos.
> Elegido por el usuario después de aparcar El Guardián ([`jefe_guardian.md`](jefe_guardian.md)) y los espejos
> ([`espejos.md`](espejos.md)). Le gustó el gusano, pero no la idea de que se tragara bombas: se le vence **golpeándole la
> cola**. Reglas comunes y orden de trabajo: [`jefe_embestidor_continuar.md`](jefe_embestidor_continuar.md).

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

| | 0 y 1 golpes | 2 y 3 golpes | 4 golpes |
|---|---|---|---|
| Aviso | 1,40 s | 1,25 s | 1,15 s |
| Cola fuera | 4,5 s | 4,2 s | 4,0 s |
| Descanso bajo tierra | 1,4 s | 1,1 s | 0,8 s |

5 vidas. Todavía sin perseguidores, hoyos ni ataques nuevos.

## Comprobaciones

- `tools/boss_sim/run.sh worm_dodge [DAMAGE] [REACT]`: desde las 468 combinaciones de casilla y rumbo, el salto tiene que dar
  si no se gira y poder esquivarse con un solo giro.
- `tools/boss_sim/run.sh worm [REACT] [SECS] [SEED] [ERR]`: jugador automático. `malos` debe ser 0.

## Ideas para después, si el básico le gusta

1. Saltos encadenados: dos o tres seguidos y solo se queda clavado en el último.
2. Hoyos que tardan un rato en cerrarse donde cae.
3. Cruzar la sala con el cuerpo fuera, como un muro móvil, o el nudo (que choque contra sí mismo) en la última fase.
4. Perseguidores por oleadas desde el primer golpe, como en los otros jefes.
5. Sonidos propios (graves o medios), enciclopedia y nivel 75, que pasaría de cueva de cristal a arena: hay que decidir el
   nombre, ahora «El corazón de cristal».
