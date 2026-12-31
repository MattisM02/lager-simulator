shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled, shadows_disabled;
// Dünne Drähte und Seile von der Decke, siehe FloorBlock. Schmaler als ein Bildpunkt zerfielen sie in lauter Striche.
// Darum sind sie hier nie schmaler als ein Bildpunkt und dafür umso durchsichtiger. Weiter weg verschwinden sie.
// UV.x: Seite, -1 oder 1. NORMAL: Richtung des Drahts.

uniform vec3 color : source_color = vec3(0.5, 0.51, 0.53);
/** Halbe Dicke in Metern. */
uniform float radius = 0.003;
/** Ab hier blassen sie aus, dort sind sie weg. */
uniform vec2 fade = vec2(7.0, 20.0);

varying float cover;

void vertex() {
	vec3 at = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 along = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float pixel = 2.0 * -at.z / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float wide = max(radius, pixel * 0.75);
	cover = radius / wide * (1.0 - smoothstep(fade.x, fade.y, length(at)));
	vec3 side = cross(along, normalize(at));
	at += side / max(length(side), 0.001) * UV.x * wide;
	VERTEX = (inverse(MODELVIEW_MATRIX) * vec4(at, 1.0)).xyz;
	NORMAL = normalize((inverse(MODELVIEW_MATRIX) * vec4(-at, 0.0)).xyz);
}

void fragment() {
	ALBEDO = color;
	ROUGHNESS = 0.6;
	ALPHA = cover;
	if (cover < 0.01) {
		discard;
	}
}
