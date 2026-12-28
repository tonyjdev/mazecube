#!/bin/bash
# Simulaciones de los jefes sin ventana (ver docs/jefe_embestidor_continuar.md y docs/jefe_yeti.md).
#   run.sh fight [REACT] [SECS] [SEED] [BAIT]   combate (por defecto 0.35 1200 5 1)
#                                               (DAMAGE=4 run.sh fight ...: empieza con 4 golpes)
#   run.sh lanes [DAMAGE]                       atascos, con DAMAGE golpes ya dados
#   run.sh lunge [DAMAGE] [REACT]              cornadas: si se pueden esquivar (por defecto, 0,35 s)
#   run.sh yeti [REACT] [SECS] [SEED] [ERR]     combate con el Yeti (por defecto 0.35 1200 5 0.1;
#                                               también con DAMAGE=4)
#   run.sh yeti_passive [DAMAGE]                Yeti: tramos rectos sin girar, con DAMAGE golpes
#   run.sh guardian [REACT] [SECS] [SEED] [ERR] combate con el Guardián, solo girando (también con DAMAGE=4)
#   run.sh guardian_dodge [DAMAGE] [REACT]      Guardián: si el rayo da sin girar y si se puede esquivar
#   run.sh mirrors [SECS] [SEED] [MOVES]        sala de espejos, al azar o con los giros dados (ver mirrors.gd)
#   run.sh worm [REACT] [SECS] [SEED] [ERR]     combate con el Gusano, solo girando (también con DAMAGE=4;
#                                               PLAN=1: se anticipa a la cola)
#   run.sh worm_dodge [DAMAGE] [REACT]          Gusano: si el salto da sin girar y si se puede esquivar
#   run.sh plants [REACT] [SECS] [SEED] [ERR]   plantas carnívoras (BLIND=1: sin esquivar; HUNT=1: a por las cabezas)
#   run.sh level N [REACT] [SECS] [SEED]        plantas del nivel N, SECS segundos junto a cada una (BLIND=1);
#                                               guarda progreso: copiar antes progress.cfg
#   run.sh hydra [REACT] [SECS] [SEED] [ERR]    La Hidra (también con DAMAGE=4; BLIND=1: sin esquivar)
#   run.sh jailer [REACT] [SECS] [SEED] [ERR]   El Carcelero, solo girando (también con DAMAGE=4;
#                                               NEAR=0.95: pasa pegado a él; BLIND=1: no esquiva la espada)
#   run.sh origin [REACT] [SECS] [SEED] [ERR]   El Origen (también con DAMAGE=3; STOMP=0: solo gira)
#   run.sh first [REACT] [SECS] [SEED] [ERR]    El Primer Cubo, solo girando (SMALL=1: con los cuatro pequeños;
#                                               NOHIT=1: no corta los rayos entre ellos)
#   run.sh interior [REACT] [SECS] [SEED] [ERR] Interior de El Origen, solo girando (HURT=1: el jefe cae solo;
#                                               WAY=1: solo el camino; STOMP=1: con pisotón en él)
# Con LEVEL=1 delante, fight, yeti, worm, hydra y origin juegan en su nivel (25, 150, 75, 175 y 200, entero): guarda progreso.
cd "$(dirname "$0")/../.." || exit 1
case "$1" in
fight) vars=(--env=REACT="${2:-0.35}" --env=SECS="${3:-1200}" --env=SEED="${4:-5}" --env=BAIT="${5-1}" --env=DAMAGE="${DAMAGE:-0}") ;;
lunge) vars=(--env=DAMAGE="${2:-0}" --env=REACT="${3:-0.35}") ;;
lanes) vars=(--env=DAMAGE="${2:-0}") ;;
yeti) vars=(--env=REACT="${2:-0.35}" --env=SECS="${3:-1200}" --env=SEED="${4:-5}" --env=ERR="${5:-0.1}" --env=DAMAGE="${DAMAGE:-0}") ;;
yeti_passive) vars=(--env=MODE=passive --env=DAMAGE="${2:-0}"); set -- yeti ;;
guardian) vars=(--env=REACT="${2:-0.35}" --env=SECS="${3:-1200}" --env=SEED="${4:-5}" --env=ERR="${5:-0.1}" --env=DAMAGE="${DAMAGE:-0}") ;;
guardian_dodge) vars=(--env=MODE=dodge --env=DAMAGE="${2:-0}" --env=REACT="${3:-0.35}"); set -- guardian ;;
mirrors) vars=(--env=SECS="${2:-60}" --env=SEED="${3:-1}" --env=MOVES="$4") ;;
worm) vars=(--env=PLAN="$PLAN" --env=REACT="${2:-0.35}" --env=SECS="${3:-1200}" --env=SEED="${4:-5}" --env=ERR="${5:-0.1}" --env=DAMAGE="${DAMAGE:-0}") ;;
worm_dodge) vars=(--env=MODE=dodge --env=DAMAGE="${2:-0}" --env=REACT="${3:-0.35}"); set -- worm ;;
plants) vars=(--env=ARENA=plantas --env=BLIND="$BLIND" --env=HUNT="$HUNT" --env=REACT="${2:-0.45}" --env=SECS="${3:-300}" --env=SEED="${4:-1}" --env=ERR="${5:-0}" --env=DAMAGE="${DAMAGE:-0}"); set -- biters ;;
hydra) vars=(--env=ARENA=hidra --env=BLIND="$BLIND" --env=HUNT=1 --env=REACT="${2:-0.45}" --env=SECS="${3:-300}" --env=SEED="${4:-1}" --env=ERR="${5:-0}" --env=DAMAGE="${DAMAGE:-0}"); set -- biters ;;
origin) vars=(--env=STOMP="${STOMP:-1}" --env=REACT="${2:-0.4}" --env=SECS="${3:-600}" --env=SEED="${4:-1}" --env=ERR="${5:-0}" --env=DAMAGE="${DAMAGE:-0}") ;;
jailer) vars=(--env=BLIND="$BLIND" --env=NEAR="${NEAR:-1.3}" --env=REACT="${2:-0.35}" --env=SECS="${3:-600}" --env=SEED="${4:-1}" --env=ERR="${5:-0}" --env=DAMAGE="${DAMAGE:-0}") ;;
first) vars=(--env=REACT="${2:-0.4}" --env=SECS="${3:-600}" --env=SEED="${4:-1}" --env=ERR="${5:-0}") ;;
interior) vars=(--env=HURT="$HURT" --env=REACT="${2:-0.4}" --env=SECS="${3:-600}" --env=SEED="${4:-1}" --env=ERR="${5:-0}") ;;
level) LEVEL="$2"; vars=(--env=ARENA=nivel --env=BLIND="$BLIND" --env=REACT="${3:-0.45}" --env=SECS="${4:-40}" --env=SEED="${5:-1}" --env=ERR=0 --env=DAMAGE=0); set -- biters ;;
*) sed -n '2,25p' "$0"; exit 1 ;;
esac
timeout 600 env "${vars[@]#--env=}" TR="$TR" LEVEL="$LEVEL" godot --headless --fixed-fps 60 \
	--path . "res://tools/boss_sim/$1.tscn" 2>&1 | grep -E 'RES|^ETAPA|^INT|^MALO|^TR|SCRIPT ERROR|Parse Error|   at: .*\.gd'
