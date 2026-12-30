shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Dunkle Karte hinter einem Schild in der Planung, im selben Stil wie die Anzeigen am Bildrand. Dreht sich zur Kamera.

uniform vec2 size = vec2(3.0, 1.4);
/** Abstand der Kartenmitte unter der Mitte des Schilds in Metern. */
uniform float drop = 0.0;
/** Wie weit die Karte zur Seite gerückt ist. */
uniform float side = 0.0;
/** Fortschritt als Balken am unteren Rand, unter 0 gibt es keinen. */
uniform float share = -1.0;
uniform vec4 done : source_color = vec4(0.45, 0.9, 0.5, 1.0);
uniform float radius = 0.2;
uniform vec4 tint : source_color = vec4(1.0, 0.8, 0.25, 1.0);
uniform float amount = 1.0;
/** Deckkraft der Fläche. */
uniform float dense = 0.84;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX = vec3(VERTEX.xy * size + vec2(side, -drop), 0.0);
}

void fragment() {
	vec2 at = abs((UV - 0.5) * size) - size * 0.5 + radius;
	float gap = length(max(at, 0.0)) + min(max(at.x, at.y), 0.0) - radius;
	float soft = max(fwidth(gap), 0.0001);
	float inside = 1.0 - smoothstep(-soft, 0.0, gap);
	// Haarlinie in der Farbe des Schilds, nie dünner als ein Bildpunkt
	float line = smoothstep(-0.03 - soft * 1.5, -0.03 - soft * 0.5, gap);
	ALBEDO = mix(vec3(0.006, 0.01, 0.016), tint.rgb, line * 0.7);
	ALPHA = inside * mix(dense, max(dense, 0.9), line) * amount;
	if (share >= 0.0) {
		float row = smoothstep(0.86 - fwidth(UV.y), 0.86, UV.y) * inside;
		ALBEDO = mix(ALBEDO, mix(vec3(0.08, 0.09, 0.1), done.rgb, step(UV.x, share)), row);
		ALPHA = max(ALPHA, row * amount);
	}
}
