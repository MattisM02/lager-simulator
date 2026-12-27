shader_type spatial;
render_mode unshaded, blend_mul, shadows_disabled, depth_draw_never, cull_disabled;
// Gummiabrieb auf dem Boden: dunkelt ab, was darunter liegt, und verblasst mit der Zeit.

/** Spielzeit in Sekunden, wie in INSTANCE_CUSTOM.x beim Entstehen. */
uniform float now = 0.0;
uniform float life = 45.0;
varying flat vec2 mark;
varying vec3 spot;

void vertex() {
	mark = vec2(1.0 - smoothstep(life * 0.5, life, now - INSTANCE_CUSTOM.x), INSTANCE_CUSTOM.y);
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float grain(vec2 at) {
	return fract(sin(dot(floor(at), vec2(12.99, 78.23))) * 43758.5);
}

void fragment() {
	// Zu den Rändern hin kräftiger wie bei einem echten Reifen, die Kante selbst weich.
	float side = abs(UV.x - 0.5) * 2.0;
	float tread = smoothstep(1.0, 0.82, side) * mix(0.72, 1.0, smoothstep(0.3, 0.8, side));
	float rough = 0.75 + 0.25 * grain(spot.xz * 140.0);
	ALBEDO = vec3(1.0 - 0.62 * tread * rough * mark.x * mark.y);
}
