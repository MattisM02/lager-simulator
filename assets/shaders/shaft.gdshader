shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Tageslicht, das durch ein Dachfenster fällt. UV.y läuft vom Fenster (0) zum Boden (1),
// UV2.x ist 1 für den hellen Fleck auf dem Boden.

uniform vec3 tint : source_color = vec3(1.0, 0.94, 0.82);
uniform float strength = 1.0;
global uniform float rain;
global uniform float clouds;
/** Farbe und Stärke zur Tageszeit, siehe daylight.gd */
global uniform vec4 day_shaft;
/** x: So weit wandert der Fleck am Boden zur Seite, in Metern. */
global uniform vec2 day_lean;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;

void vertex() {
	VERTEX.x += day_lean.x * (UV2.x > 0.5 ? 1.0 : UV.y);
}

void fragment() {
	float light;
	if (UV2.x > 0.5) {
		vec2 edge = smoothstep(vec2(0.0), vec2(0.2), UV) * smoothstep(vec2(0.0), vec2(0.2), 1.0 - UV);
		light = edge.x * edge.y * 0.3;
	} else {
		float side = smoothstep(0.0, 0.3, UV.x) * smoothstep(0.0, 0.3, 1.0 - UV.x);
		float streaks = 0.8 + 0.2 * sin(UV.x * 23.0 + UV2.y * 5.0 + TIME * 0.11) * sin(UV.x * 9.0 - TIME * 0.07);
		// Schräg angeschaut verschwindet die Fläche, sonst sähe man die Kanten des Kastens.
		float facing = smoothstep(0.05, 0.7, abs(dot(normalize(NORMAL), VIEW)));
		float depth = texture(depth_texture, SCREEN_UV).r;
		vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
		float gap = VERTEX.z - behind.z / behind.w;
		light = side * streaks * facing * mix(1.0, 0.3, UV.y) * 0.14;
		light *= smoothstep(0.0, 1.2, gap) * smoothstep(0.4, 2.5, -VERTEX.z);
	}
	ALBEDO = tint * day_shaft.rgb;
	ALPHA = light * strength * day_shaft.a * (1.0 - 0.8 * max(rain, clouds));
}
