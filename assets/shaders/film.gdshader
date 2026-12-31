shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;
// Stretchfolie: fast durchsichtig, Spannfalten fangen das Licht. Ohne echte Beleuchtung, denn die
// würde für jede Folie alle Hallenlampen ein zweites Mal rechnen. Der Glanz der Decke ist gemalt.

varying vec3 local;
varying vec3 flat_normal;

void vertex() {
	local = VERTEX;
	flat_normal = NORMAL;
}

float dice(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

// Weiches Rauschen entlang einer Linie. Hoch genommen bleiben nur einzelne schmale Grate stehen.
float grain(float at) {
	float part = fract(at);
	return mix(dice(floor(at)), dice(floor(at) + 1.0), part * part * (3.0 - 2.0 * part));
}

float ridges(float at) {
	return pow(grain(at), 4.0);
}

void fragment() {
	vec3 side = abs(flat_normal);
	bool top = side.y > 0.5;
	vec3 along = side.x > 0.5 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	vec3 up = top ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
	vec2 uv = vec2(dot(local, along), dot(local, up));

	// Falten, die schmaler als ein Bildpunkt sind, würden beim Fahren flimmern: Weiter weg verschwinden sie.
	float pixel = length(fwidth(uv));
	float detail = 1.0 - smoothstep(0.005, 0.02, pixel);
	float half_width = side.x > 0.5 ? 0.607 : 0.407;
	float inward = max(half_width - abs(uv.x), 0.0);
	float corner = 1.0 - smoothstep(0.0, 0.16, inward);
	// Jede Palette ist etwas anders gewickelt.
	// Lange, straffe Falten laufen schräg mit der Bahn. Um die Kanten ist die Folie am straffsten:
	// Dort spannen sich kurze Falten wie ein Fächer von einzelnen Punkten der Kante nach innen.
	float seed = floor(dot(NODE_POSITION_WORLD.xz, vec2(3.1, 7.7)) + dot(sign(flat_normal), vec3(5.0, 11.0, 17.0)));
	float fold = 0.0;
	if (detail > 0.0) {
		float slant = uv.y + uv.x * 0.22;
		float broken = 0.25 + 0.75 * grain(uv.x * 3.0 + seed * 1.7 + grain(slant * 6.0 + seed) * 4.0);
		fold = ridges(slant * 26.0 + seed) * broken * 0.8;
		if (!top) {
			float step_at = uv.y / 0.36 + dice(seed + sign(uv.x)) * 3.0;
			float across = fract(step_at) - 0.5;
			float fan = across * 0.36 / (inward + 0.09);
			float window = (1.0 - 4.0 * across * across) * exp(-inward * 5.0);
			fold += ridges(fan * 7.0 + floor(step_at) * 9.0 + seed) * window;
		}
		fold = min(fold, 1.0) * detail;
	}
	vec3 eye = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 normal = normalize((MODEL_MATRIX * vec4(flat_normal, 0.0)).xyz);
	vec3 mirrored = reflect(-eye, normal);
	// Spiegelt die Folie zur Decke, leuchten dort die Lampenreihen auf, knapp darunter die Fensterbänder.
	float ceiling = smoothstep(0.12, 0.45, mirrored.y);
	float lamps = pow(0.5 + 0.5 * cos(mirrored.x / max(mirrored.y, 0.2) * 5.0), 4.0) * ceiling;
	float windows = smoothstep(-0.05, 0.3, mirrored.y) * (1.0 - smoothstep(0.3, 0.8, mirrored.y));
	float edge = pow(1.0 - clamp(dot(eye, normal), 0.0, 1.0), 4.0);
	// Schräg gewickelte Bahnen: Wo sie überlappen, liegt die Folie doppelt.
	float lap = fract(local.y * 2.4 + uv.x * 0.22);
	float double_layer = top ? 0.0 : smoothstep(0.7, 0.72, lap) * 0.02 + smoothstep(0.98, 0.992, lap) * 0.09;
	// Glatte Flächen schimmern nur matt, die Grate der Falten fangen das Licht der Decke.
	float shine = clamp(lamps * 0.5 + windows * 0.35, 0.0, 1.0) * 0.4;
	float glint = fold * mix(0.35, 1.0, smoothstep(-0.35, 0.35, mirrored.y));
	shine = clamp(shine + glint, 0.0, 1.0);
	ALBEDO = mix(vec3(0.42, 0.44, 0.46), vec3(0.95, 0.97, 1.0), clamp(shine * 1.5, 0.0, 1.0));
	ALPHA = clamp(0.03 + (1.0 - detail) * 0.04 + double_layer + corner * 0.03 + shine * 0.24 + edge * 0.15, 0.0, 0.55);
}
