shader_type spatial;
// Gesperrte Fläche beim Bauen: schräge Streifen mit klarem Rand.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec2 size = vec2(1.0);
uniform vec3 tint : source_color = vec3(0.95, 0.16, 0.1);
uniform float strength = 0.0;

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float line = abs(fract((at.x + at.z) * 0.8) - 0.5) * 2.0;
	float soft = fwidth((at.x + at.z) * 1.6);
	float stripe = smoothstep(0.5 - soft, 0.5 + soft, line);
	vec2 rim = min(UV, 1.0 - UV) * size;
	float edge = 1.0 - smoothstep(0.05, 0.09, min(rim.x, rim.y));
	ALBEDO = tint;
	ALPHA = strength * max(0.10 + 0.17 * stripe, 0.75 * edge);
}
