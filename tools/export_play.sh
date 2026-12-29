#!/usr/bin/env bash
# Exporta la demo de Google Play (perfil «Play demo»: niveles 1-50).
#
# Trabaja en una copia del proyecto (build/play/src) sin el complemento Godot AI
# y con el de los pagos de Google Play, así que no toca ni el proyecto ni la configuración del editor.
#
#   tools/export_play.sh           AAB firmado con la clave de subida, para Play
#                                  (pide la contraseña). Exige tener todo en un commit.
#   tools/export_play.sh --movil   APK de prueba con otro identificador (.demo), para
#                                  tenerlo en el móvil a la vez que el juego completo.
#   tools/export_play.sh --prueba  AAB firmado con la clave de depuración, para
#                                  comprobar que se genera bien. No sirve para Play.
#
# El número de versión (version/code) es el número de commits: siempre crece.
# La clave se crea una vez con tools/create_upload_key.sh y vive fuera del repositorio.
set -euo pipefail
cd "$(dirname "$0")/.."

MODE="${1:-}"
[[ "$MODE" =~ ^(|--movil|--prueba)$ ]] || { echo "Opción desconocida: $MODE" >&2; exit 2; }
KEYSTORE="${MAZECUBE_KEYSTORE:-$HOME/.local/share/mazecube/upload.keystore}"
DEBUG_KEYSTORE="$HOME/.android/debug.keystore"
JAVA="${JAVA_HOME:-/usr/lib/jvm/java-21-openjdk-amd64}"
SDK="${ANDROID_HOME:-$HOME/Android/Sdk}"
OUT="$PWD/build/play"
SRC="$OUT/src"
CODE="$(git rev-list --count HEAD)"

if [[ -z "$MODE" ]]; then
	[[ -z "$(git status --porcelain)" ]] || { echo "Hay cambios sin commit." >&2; exit 1; }
	[[ -f "$KEYSTORE" ]] || { echo "Falta la clave: créala con tools/create_upload_key.sh" >&2; exit 1; }
	read -rsp "Contraseña de la clave de subida: " PASSWORD; echo
	export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$KEYSTORE" GODOT_ANDROID_KEYSTORE_RELEASE_USER=upload
	export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$PASSWORD"
else
	export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$DEBUG_KEYSTORE" GODOT_ANDROID_KEYSTORE_RELEASE_USER=androiddebugkey
	export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=android
fi

# Copia del proyecto, con lo ya importado para no repetirlo. Se conserva
# android/ (Gradle) entre exportaciones.
mkdir -p "$SRC" "$OUT/config/godot"
# El editor no tiene que mirar dentro de build/.
touch build/.gdignore
git -c core.quotepath=off ls-files -co --exclude-standard | grep -vE '^(addons/godot_ai|docs|stats|tools)/' \
	| while IFS= read -r f; do [[ -f "$f" ]] && printf '%s\n' "$f"; done > "$OUT/files.txt"
rsync -a --delete --exclude=/android --exclude=/.godot --files-from="$OUT/files.txt" ./ "$SRC/"
(cd "$SRC" && find . -path ./android -prune -o -path ./.godot -prune -o -type f -printf '%P\n') \
	| LC_ALL=C sort | LC_ALL=C comm -23 - <(LC_ALL=C sort "$OUT/files.txt") | while IFS= read -r f; do rm -- "$SRC/$f"; done
rsync -a .godot "$SRC/"
sed -i -e '/^_mcp_game_helper=/d' -e 's#^enabled=PackedStringArray(.*#enabled=PackedStringArray("res://addons/GodotGooglePlayBilling/plugin.cfg")#' "$SRC/project.godot"
sed -i "s/^version\/code=.*/version\/code=$CODE/" "$SRC/export_presets.cfg"
sed -i "s/^config\/version=.*/&\nconfig\/build=$CODE/" "$SRC/project.godot"
# Lo que no va a Play cuenta aparte en las estadísticas (ver Stats).
[[ -z "$MODE" ]] || sed -i 's/^custom_features="demo"/custom_features="demo,prueba"/' "$SRC/export_presets.cfg"
TARGET="$OUT/mazecube-demo-$CODE.aab"
if [[ "$MODE" == --prueba ]]; then
	TARGET="$OUT/mazecube-demo-prueba.aab"
elif [[ "$MODE" == --movil ]]; then
	TARGET="$OUT/mazecube-demo-movil.apk"
	sed -i -e 's/^gradle_build\/export_format=1/gradle_build\/export_format=0/' \
		-e 's/^package\/unique_name=.*/package\/unique_name="com.tonyjdev.mazecube.demo"/' \
		-e "s/^package\/name=.*/package\/name=\"World's End Demo\"/" "$SRC/export_presets.cfg"
fi

# Mientras no se venda (FullGame.selling), la app no lleva los pagos de Google Play.
if ! grep -q '^static var selling := true' scripts/full_game.gd; then
	sed -i 's/^enabled=PackedStringArray(.*/enabled=PackedStringArray()/' "$SRC/project.godot"
fi

# Configuración del editor solo para esta exportación.
cat > "$OUT/config/godot/editor_settings-4.8.tres" <<EOF
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "$JAVA"
export/android/android_sdk_path = "$SDK"
export/android/debug_keystore = "$DEBUG_KEYSTORE"
EOF
export XDG_CONFIG_HOME="$OUT/config" JAVA_HOME="$JAVA"

rm -f "$TARGET"
INSTALL=()
[[ -d "$SRC/android/build" ]] || INSTALL=(--install-android-build-template)
godot --headless --path "$SRC" --import > "$OUT/export.log" 2>&1 || true
godot --headless --path "$SRC" "${INSTALL[@]}" --export-release "Play demo" "$TARGET" >> "$OUT/export.log" 2>&1 || true
if [[ ! -s "$TARGET" ]]; then
	echo "No se ha generado. Final de $OUT/export.log:" >&2
	tail -n 40 "$OUT/export.log" >&2
	exit 1
fi
echo "Versión $CODE: $TARGET"
