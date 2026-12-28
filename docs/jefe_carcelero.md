# El Carcelero — jefe de las mazmorras (zona IV)

> **Estado** (2026-12-20): combate hecho en su arena de pruebas (**F1**, o `carcelero` en `user://boss_arena.txt`; también se
> llega al completar `mazmorra5`). Aprobado por el usuario. Hechos su nivel (el 100), sus sonidos, la música (`boss_jailer`) y
> su página de la enciclopedia, con las de la antorcha y el hachero.

## Idea

Un caballero de hierro con una bola encadenada y seis llaves en el cinturón, en una sala a oscuras con siete hacheros: seis en las
paredes y uno suelto en el centro, que alumbra hacia los cuatro lados.
**A oscuras no se le puede dañar.** Si falla su lanzamiento junto a un hachero encendido, la luz lo deslumbra y se le puede
golpear chocando de frente. Se gana solo girando.

## Combate

1. Coger una antorcha y encender un hachero. Eso lo atrae: va a apagarlo.
2. Por el camino, cuando ha descansado y tiene el cubo a tiro, lanza la bola. La casilla se marca en rojo. Si no le da
   tiempo a lanzar, apaga el hachero y hay que encender otro.
3. Esquivarla. Si ha lanzado desde la luz, el jefe se queda deslumbrado: penacho claro y destellos sobre la cabeza.
4. Chocar con él de frente. Pierde una llave, apaga todos los hacheros y se retira.

Si se recupera sin recibir el golpe, primero apaga ese hachero. Solo cuenta la luz de los hacheros, a 3 pasos o menos;
no la de la antorcha del cubo ni la de las que están para coger.

| Golpes recibidos | Bolas por tanda | Aviso | Deslumbrado | Perseguidores por oleada |
|---|---|---|---|---|
| 0-1 | 1 | 1,15 s | 5,0 s | 0 |
| 2-3 | 2 | 1,00 s | 4,5 s | hasta 1 |
| 4-5 | 3 | 0,95 s | 4,2 s | hasta 2 |

Solo lanza si al cubo le da tiempo a apartarse girando una vez. El penacho y los ojos se ven siempre, también a oscuras:
naranja, no se le puede dañar; claro, está en la luz. No parpadean.

**Espada** (pedida por el usuario): si el cubo va a pasar por una de las cuatro casillas pegadas a la suya, la marca en rojo y
da un tajo entre 0,7 y 1,1 s después. Solo si da tiempo a apartarse. No rompe el suelo ni lo deja deslumbrado, y descansa 1,4 s.

**Suelo roto** (pedido por el usuario): donde cae la bola, la casilla se hunde y vuelve a los 6 s. A oscuras
los hoyos no se ven: hay que recordarlos o llevar luz. Nunca lanza si el hoyo dejaría un rincón aislado de menos de 14 casillas.

**Mazazo**: tras dos golpes, una de cada tres tandas (una de cada dos tras cuatro) es un golpe que hunde 3×3 casillas. Avisa
1,9 s, con las nueve marcadas y la bola más grande. Solo lo da si no quedan hoyos y a 3 casillas o más.

**Oscuridad**: la sala es la más negra de la zona (`ambient` 0). Solo se ven sin luz el jefe y la marca
roja de su golpe; ni los hoyos, ni los perseguidores, ni los hacheros apagados.

## Sonidos

Hierro, cadenas y una voz hueca dentro del yelmo, todo grave (`make_jailer` en `tools/make_sfx.py`): despierta, pasos (se oyen
a 9 casillas o menos), voltea la bola, la suelta, rompe la baldosa, prepara el mazazo, lo da, queda deslumbrado, recibe un
golpe, va a apagar un hachero, alza la espada, da el tajo y se desarma al caer. Sus hoyos no usan el ruido común de baldosa rota ni su golpe el pisotón
de los demás jefes: sumados, saturaban.

## Pruebas

`tools/boss_sim/run.sh jailer [reacción] [segundos] [semilla] [despistes]`, un jugador automático que solo gira. 900 s cada una:

| Reacción | Despistes | Victorias | Segundos por victoria | Muertes |
|---|---|---|---|---|
| 0,35 s | 0 % | 4 | 154-209 | 8 (1 por la bola) |
| 0,35 s | 10 % | 4 | 151-222 | 25 (21 por la bola y el mazazo) |
| 0,35 s, pasando pegado a él | 0 % | 5 | 136-202 | 8 (1 por la bola) |
| 0,45 s, pasando pegado a él | 5 % | 4 | 141-212 | 15 (10 por la bola) |

Da entre 10 y 13 tajos en 900 s si el jugador guarda distancia y 23-26 si pasa a su lado (`NEAR=0.95`).

El jugador automático sabe dónde está todo aunque no haya luz: no mide lo que cuesta no ver los hoyos ni a los perseguidores.
