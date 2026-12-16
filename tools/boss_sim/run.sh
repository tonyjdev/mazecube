#!/bin/bash
# Simulaciones de El Embestidor sin ventana (ver docs/jefe_embestidor_continuar.md).
#   run.sh fight [REACT] [SECS] [SEED] [BAIT]   combate (por defecto 0.35 1200 5 1)
#                                               (DAMAGE=4 run.sh fight ...: empieza con 4 golpes)
#   run.sh lanes [DAMAGE]                       atascos, con DAMAGE golpes ya dados
cd "$(dirname "$0")/../.." || exit 1
case "$1" in
fight) vars=(--env=REACT="${2:-0.35}" --env=SECS="${3:-1200}" --env=SEED="${4:-5}" --env=BAIT="${5-1}" --env=DAMAGE="${DAMAGE:-0}") ;;
lanes) vars=(--env=DAMAGE="${2:-0}") ;;
*) sed -n '2,5p' "$0"; exit 1 ;;
esac
timeout 600 flatpak run "${vars[@]}" --env=TR="$TR" org.godotengine.Godot --headless --fixed-fps 60 \
	--path . "res://tools/boss_sim/$1.tscn" 2>&1 | grep -E 'RES|^TR|SCRIPT ERROR|Parse Error|   at: .*\.gd'
