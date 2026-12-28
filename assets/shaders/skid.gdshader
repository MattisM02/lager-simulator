shader_type spatial;
render_mode unshaded, blend_mul, shadows_disabled, depth_draw_never, cull_disabled;
// Gummiabrieb und Wasser auf dem Boden: dunkelt ab, was darunter liegt, und verblasst mit der Zeit.
// INSTANCE_CUSTOM.z: 0 Gummi, 1 nasser Reifen, 2 nasse Sohle, 3 frisch gewischt. Wasser trocknet
// schneller. COLOR ist die Flüssigkeit, die am Rad klebt; ihre Deckkraft 0 = klares Wasser.

/** Spielzeit in Sekunden, wie in INSTANCE_CUSTOM.x beim Entstehen. */
uniform float now = 0.0;
uniform float life = 45.0;
varying flat vec3 mark;
varying vec3 spot;
varying flat vec4 tint;

void vertex() {
	float lasts = INSTANCE_CUSTOM.z > 0.5 ? life * 0.6 : life;
	mark = vec3(1.0 - smoothstep(lasts * 0.4, lasts, now - INSTANCE_CUSTOM.x), INSTANCE_CUSTOM.yz);
	tint = COLOR;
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
	float dark = 0.62 * tread * rough;
	if (mark.z > 2.5) {
		// Feuchter Film mit feinen Schlieren der Sauglippe, von den Rändern her trocknend
		float lines = 0.8 + 0.2 * sin(UV.x * 210.0 + 3.0 * sin(UV.x * 37.0));
		float dry = 1.0 - mark.x;
		dark = 0.3 * smoothstep(1.0, 0.94, side) * lines * smoothstep(dry * 1.2, dry * 1.2 - 0.25, side * 0.8 + 0.2 * grain(spot.xz * 9.0));
	} else if (mark.z > 1.5) {
		// Ballen und Absatz, dazwischen eine Lücke
		vec2 at = UV - vec2(0.5);
		float ball = length(vec2(at.x * 2.0, (at.y + 0.17) * 3.1));
		float heel = length(vec2(at.x * 2.5, (at.y - 0.34) * 6.4));
		dark = 0.42 * (1.0 - smoothstep(0.8, 1.0, min(ball, heel)));
	} else if (mark.z > 0.5) {
		dark = 0.38 * smoothstep(1.0, 0.7, side) * (0.85 + 0.15 * grain(spot.xz * 30.0));
	}
	ALBEDO = mix(vec3(1.0), mix(vec3(0.0), tint.rgb, tint.a), clamp(dark * (1.0 + tint.a * 0.7) * mark.x * mark.y, 0.0, 1.0));
}
