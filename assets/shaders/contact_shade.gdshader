shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
// Kontaktschatten unter einem rechteckigen Ding am Boden. Er liegt eng an der Kante, dort wo kein
// Deckenlicht mehr hinkommt, und läuft nach außen weich aus.

/** Halbe Grundfläche in Metern. */
uniform vec2 half_size = vec2(0.4, 0.6);
uniform float dark = 0.72;
/** So weit reicht der Schatten über die Kante. */
uniform float reach = 0.4;
varying vec2 at;

void vertex() {
	at = VERTEX.xz;
}

void fragment() {
	vec2 away = abs(at) - half_size;
	float outside = length(max(away, 0.0));
	float inside = -min(max(away.x, away.y), 0.0);
	float fall = max(1.0 - outside / reach, 0.0);
	// Direkt an der Kante am dunkelsten: erst steil, dann lang und weich.
	float shade = 0.45 * fall * fall + 0.55 * exp(-outside * 26.0);
	ALBEDO = vec3(0.018, 0.018, 0.02);
	ALPHA = dark * shade * mix(0.8, 1.0, smoothstep(0.0, 0.12, inside));
}
