class_name Credits
extends RefCounted
## Contenido de los créditos, para la pantalla del menú (Menu) y para los del
## final del juego (EndCredits).

const AUTHOR := "Antonio José Balmón\n@tonyjdev"
## (clave del encabezado, texto o clave). Los textos que no son claves (nombres
## propios) se muestran tal cual.
const ENTRIES := [
	["CREDITS_GAME", AUTHOR],
	["CREDITS_DEV", AUTHOR],
	["CREDITS_AI", "Claude Code (Anthropic)"],
	["CREDITS_ASSETS", "CREDITS_ASSETS_TEXT"],
	["CREDITS_AUDIO", "CREDITS_AUDIO_TEXT"],
	["CREDITS_RECORDINGS", "CREDITS_RECORDINGS_TEXT"],
	["CREDITS_FONT", "CREDITS_FONT_TEXT"],
	["CREDITS_TOOLS", "Godot Engine 4.8 · Godot AI (MCP)\nPython · Android SDK"],
	["CREDITS_ENGINE", "CREDITS_ENGINE_LICENSE"],
]


## Los apartados en BBCode, sin centrar; `gap`: líneas en blanco entre ellos.
static func entries_text(gap := 1) -> String:
	var text := ""
	for entry: Array in ENTRIES:
		text += "[font_size=22][color=#d9b98a]%s[/color][/font_size]\n" % TranslationServer.translate(entry[0])
		text += "[font_size=30]%s[/font_size]\n" % TranslationServer.translate(entry[1])
		text += "\n".repeat(gap)
	return text
