shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never, shadows_disabled, fog_disabled;
// Tageslicht, das durch ein Dachfenster fällt. UV.y läuft vom Fenster (0) zum Boden (1). Den Fleck am Boden malt shaft_spot.
// Nur die zugewandten Seiten des Kastens zählen (seine Ecken laufen andersherum, darum cull_front): Sonst addieren sich viele Strahlen hintereinander zu Milch.

uniform vec3 tint : source_color = vec3(1.0, 0.94, 0.82);
uniform float strength = 1.0;
/** So hell ist ein einzelner Strahl höchstens, und was davon in der Ferne bleibt. */
uniform float glow = 0.13;
uniform float far_share = 0.25;
global uniform float rain;
global uniform float clouds;
/** Farbe und Stärke zur Tageszeit, siehe daylight.gd */
global uniform vec4 day_shaft;
/** x: So weit wandert der Fleck am Boden zur Seite, in Metern. */
global uniform vec2 day_lean;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;

void vertex() {
	VERTEX.x += day_lean.x * UV.y;
}

void fragment() {
	float side = smoothstep(0.0, 0.45, UV.x) * smoothstep(0.0, 0.45, 1.0 - UV.x);
	float streaks = 0.7 + 0.3 * sin(UV.x * 23.0 + UV2.y * 5.0 + TIME * 0.11) * sin(UV.x * 9.0 - TIME * 0.07);
	// Schräg angeschaut verschwindet die Fläche, sonst sähe man die Kanten des Kastens.
	float facing = smoothstep(0.05, 0.7, abs(dot(normalize(NORMAL), VIEW)));
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float gap = VERTEX.z - behind.z / behind.w;
	// Oben am Fenster hell, in Kopfhöhe fast weg: Dort stehen Leute, Regale und Wände, die ihren Kontrast behalten.
	float light = side * streaks * facing * mix(1.0, 0.08, smoothstep(0.0, 0.85, UV.y)) * glow;
	light *= smoothstep(0.0, 1.2, gap) * smoothstep(0.4, 2.5, -VERTEX.z) * mix(1.0, far_share, smoothstep(12.0, 50.0, -VERTEX.z));
	ALBEDO = tint * day_shaft.rgb;
	ALPHA = light * strength * day_shaft.a * (1.0 - 0.8 * max(rain, clouds));
}
