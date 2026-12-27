shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;
// Stretchfolie: fast durchsichtig, Spannfalten fangen das Licht. Ohne echte Beleuchtung, denn die
// würde für jede Folie alle Hallenlampen ein zweites Mal rechnen. Der Glanz der Decke ist gemalt.

uniform sampler2D wrinkles : repeat_enable, filter_linear_mipmap_anisotropic;

varying vec3 local;
varying vec3 flat_normal;

void vertex() {
	local = VERTEX;
	flat_normal = NORMAL;
}

// Grobe Stufe der Textur, zwischen den Bildpunkten weich statt geradlinig überblendet.
float soft(vec2 at) {
	const float SIZE = 32.0;
	at = at * SIZE + 0.5;
	vec2 part = fract(at);
	return textureLod(wrinkles, (floor(at) + part * part * (3.0 - 2.0 * part) - 0.5) / SIZE, 5.0).r;
}

// Höhe der Falten: zwei Scharen langer, schmaler Züge, die sich flach kreuzen.
float folds(vec2 at) {
	float rising = soft(vec2(at.x * 0.08 + at.y * 0.05, at.y * 1.1 - at.x * 0.26));
	float falling = soft(vec2(at.x * 0.1 - at.y * 0.04 + 0.4, at.y * 1.4 + at.x * 0.42));
	return 0.45 * sin(rising * 22.0) + 0.3 * sin(falling * 18.0);
}

void fragment() {
	vec3 side = abs(flat_normal);
	bool top = side.y > 0.5;
	vec3 along = side.x > 0.5 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	vec3 up = top ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
	vec2 uv = vec2(dot(local, along), dot(local, up));
	// Jede Palette ist etwas anders gewickelt.
	vec2 at = uv + fract(NODE_POSITION_WORLD.xz * vec2(0.37, 0.61) + side.xz * 0.5) * 3.0;

	// Falten, die schmaler als ein Bildpunkt sind, würden beim Fahren flimmern: Die Steigung wird
	// über mindestens zwei Bildpunkte gemessen, und weiter weg verschwinden die Falten ganz.
	float pixel = length(fwidth(uv));
	float span = max(0.004, pixel * 2.0);
	float detail = 1.0 - smoothstep(0.005, 0.02, pixel);
	vec2 slope = vec2(0.0);
	if (detail > 0.0) {
		float height = folds(at);
		slope = vec2(folds(at + vec2(span, 0.0)) - height, folds(at + vec2(0.0, span)) - height) / span * detail;
	}
	// Um die Kanten herum ist die Folie am straffsten und wirft die meisten Falten.
	float half_width = side.x > 0.5 ? 0.607 : 0.407;
	float corner = smoothstep(half_width - 0.16, half_width, abs(uv.x));
	slope *= 0.022 * (1.0 + corner);

	vec3 bent = normalize(flat_normal - along * slope.x - up * slope.y);
	vec3 eye = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 normal = normalize((MODEL_MATRIX * vec4(bent, 0.0)).xyz);
	vec3 mirrored = reflect(-eye, normal);
	// Spiegelt die Folie zur Decke, leuchten dort die Lampenreihen auf, knapp darunter die Fensterbänder.
	float ceiling = smoothstep(0.12, 0.45, mirrored.y);
	float lamps = pow(0.5 + 0.5 * cos(mirrored.x / max(mirrored.y, 0.2) * 5.0), 4.0) * ceiling;
	float windows = smoothstep(-0.05, 0.3, mirrored.y) * (1.0 - smoothstep(0.3, 0.8, mirrored.y));
	float edge = pow(1.0 - clamp(dot(eye, normal), 0.0, 1.0), 4.0);
	// Schräg gewickelte Bahnen: Wo sie überlappen, liegt die Folie doppelt.
	float lap = fract(local.y * 2.4 + uv.x * 0.22);
	float double_layer = top ? 0.0 : smoothstep(0.7, 0.72, lap) * 0.02 + smoothstep(0.98, 0.992, lap) * 0.09;
	// Liegt die ganze Fläche im Glanz (Paletten über Augenhöhe), soll sie matt schimmern statt
	// hell zu leuchten, sonst schneiden die Falten schwarze Streifen hinein.
	float flat_glance = smoothstep(0.1, 0.5, reflect(-eye, normalize((MODEL_MATRIX * vec4(flat_normal, 0.0)).xyz)).y);
	float shine = clamp(lamps * 0.5 + windows * 0.35, 0.0, 1.0) * mix(1.0, 0.45, flat_glance);
	ALBEDO = mix(vec3(0.42, 0.44, 0.46), vec3(0.95, 0.97, 1.0), clamp(shine * 1.5, 0.0, 1.0));
	ALPHA = clamp(0.03 + (1.0 - detail) * 0.04 + double_layer + corner * 0.03 + shine * 0.36 + edge * 0.15, 0.0, 0.55);
}
