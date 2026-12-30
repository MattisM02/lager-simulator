shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Leerer Greifplatz: pulsierender Rahmen mit Schraffur am Boden, in der Farbe des Mangels.

uniform vec4 tint : source_color = vec4(1.0, 0.62, 0.05, 1.0);

void fragment() {
	vec2 edge = min(UV, 1.0 - UV) * vec2(0.84, 1.04);
	float frame = 1.0 - smoothstep(0.075, 0.09, min(edge.x, edge.y));
	float stripes = step(0.5, fract((UV.x * 0.84 + UV.y * 1.04) * 5.0));
	float beat = 0.6 + 0.4 * sin(TIME * 4.0);
	ALBEDO = tint.rgb * (1.0 + 0.6 * beat);
	ALPHA = tint.a * max(frame * (0.6 + 0.4 * beat), (0.1 + stripes * 0.3) * beat);
}
