shader_type canvas_item;
// Hoja de la enciclopedia girando sobre el lomo, con perspectiva. Lo llevan
// la página que gira y (con use_parent_material) todo lo que tiene dentro.
render_mode world_vertex_coords;

// Lomo (x) y media altura del libro (y), y ancho de la página, en el lienzo.
uniform vec2 spine;
uniform float width = 500.0;
// 0 = plana, PI / 2 = de canto.
uniform float angle = 0.0;
uniform float depth = 0.14;
uniform float shade = 0.2;
// Solo para el dibujo: corrige la textura, que si no se quiebra en diagonal.
uniform bool is_image = false;

// Solo para el texto: franja visible (y), que sustituye al recorte de la zona
// de desplazamiento, que no gira con la hoja.
uniform vec2 visible_y = vec2(-100000.0, 100000.0);

varying vec3 projected;
varying vec2 flat_y;

void vertex() {
	vec2 from_spine = VERTEX - spine;
	float zoom = 1.0 / (1.0 - depth * sin(angle) * abs(from_spine.x) / width);
	// Antes de mover el vértice: su altura en la página plana.
	flat_y = vec2(VERTEX.y, 1.0) * zoom;
	VERTEX = spine + from_spine * vec2(cos(angle), 1.0) * zoom;
	projected = vec3(UV, 1.0) * zoom;
	COLOR.rgb *= 1.0 - shade * sin(angle);
}

void fragment() {
	float y = flat_y.x / flat_y.y;
	if (y < visible_y.x || y > visible_y.y) {
		discard;
	}
	if (is_image) {
		COLOR = texture(TEXTURE, projected.xy / projected.z);
		COLOR.rgb *= 1.0 - shade * sin(angle);
	}
}
