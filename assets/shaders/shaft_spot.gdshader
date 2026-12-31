shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, shadows_disabled, fog_disabled;
// Heller Fleck unter einem Dachfenster. Er macht den Boden darunter heller, statt Weiß darüberzulegen: Fugen und Spuren bleiben klar.

uniform vec3 tint : source_color = vec3(1.0, 0.94, 0.82);
uniform float strength = 1.0;
/** Um so viel heller wird die Mitte. */
uniform float lift = 0.8;
global uniform float rain;
global uniform float clouds;
global uniform vec4 day_shaft;
global uniform vec2 day_lean;

void vertex() {
	VERTEX.x += day_lean.x;
}

void fragment() {
	vec2 edge = smoothstep(vec2(0.0), vec2(0.3), UV) * smoothstep(vec2(0.0), vec2(0.3), 1.0 - UV);
	ALBEDO = vec3(1.0) + tint * day_shaft.rgb * edge.x * edge.y * lift * strength * min(day_shaft.a, 1.4) * (1.0 - 0.8 * max(rain, clouds));
}
