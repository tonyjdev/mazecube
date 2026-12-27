#!/usr/bin/env bash
# Crea, una sola vez, la clave con la que se firma lo que se sube a Google Play.
# Pide la contraseña (no queda escrita en ningún sitio). La clave se guarda fuera
# del repositorio, que es público: hay que hacer copia de ella y de la contraseña.
set -euo pipefail
KEYSTORE="${MAZECUBE_KEYSTORE:-$HOME/.local/share/mazecube/upload.keystore}"
[[ ! -e "$KEYSTORE" ]] || { echo "Ya existe: $KEYSTORE" >&2; exit 1; }
mkdir -p "$(dirname "$KEYSTORE")"
chmod 700 "$(dirname "$KEYSTORE")"
keytool -genkeypair -keystore "$KEYSTORE" -storetype PKCS12 -alias upload \
	-keyalg RSA -keysize 4096 -validity 10000 -dname "CN=tonyjdev"
chmod 600 "$KEYSTORE"
echo "Clave creada: $KEYSTORE"
