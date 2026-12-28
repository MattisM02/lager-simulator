shader_type spatial;
// Stellplatz im Wareneingang, auf den gleich eine Lieferung kommt: füllt sich in der Farbe der Ware.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec2 size = vec2(1.0);
uniform vec3 tint : source_color = vec3(1.0);
uniform float progress = 0.0;
uniform float strength = 1.0;

void fragment() {
	vec2 rim = min(UV, 1.0 - UV) * size;
	float edge = 1.0 - smoothstep(0.05, 0.08, min(rim.x, rim.y));
	// Die Lieferung kommt vom Tor: Die Fläche füllt sich von dort her.
	float full = 1.0 - smoothstep(progress - 0.01, progress + 0.01, UV.y);
	float front = 1.0 - smoothstep(0.0, 0.035, abs(UV.y - progress));
	ALBEDO = tint * (1.0 + 0.6 * front);
	ALPHA = strength * max(max(edge * 0.9, 0.12 + 0.38 * full), front * 0.8);
}
