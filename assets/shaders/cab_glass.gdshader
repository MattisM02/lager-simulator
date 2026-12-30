shader_type spatial;
// Lkw-Scheiben: Das Fahrerhaus dahinter gibt es nur im Shader. Der Blickstrahl trifft gerechnete
// Kästen für Armaturenbrett, Sitze und Kabine, das kostet kein einziges Dreieck.

// Mitte der Frontscheibe am Boden, in Koordinaten des Netzes. Front zeigt nach -Z.
uniform vec3 cab;
uniform vec3 fabric : source_color = vec3(0.1, 0.16, 0.3);

varying vec3 at;
varying flat vec3 eye;

void vertex() {
	at = VERTEX - cab;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - cab;
}

// Eintritt in den Kasten entlang des Strahls, -1 wenn er vorbeigeht.
float hit(vec3 from, vec3 ray, vec3 middle, vec3 size) {
	vec3 a = (middle - size * 0.5 - from) / ray;
	vec3 b = (middle + size * 0.5 - from) / ray;
	vec3 near = min(a, b);
	vec3 far = max(a, b);
	float into = max(near.x, max(near.y, near.z));
	return into < min(far.x, min(far.y, far.z)) && into > 0.0 ? into : -1.0;
}

void fragment() {
	vec3 ray = normalize(at - eye);
	ray += vec3(lessThan(abs(ray), vec3(1e-4))) * 1e-4;
	// Rückwand, Decke und Seiten der Kabine
	vec3 low = vec3(-1.14, 1.3, 0.02);
	vec3 high = vec3(1.14, 3.15, 2.05);
	vec3 wall = max((low - at) / ray, (high - at) / ray);
	float reach = min(wall.x, min(wall.y, wall.z));
	vec3 p = at + ray * reach;
	vec3 color = vec3(0.3, 0.29, 0.27);
	if (reach == wall.z) {
		// Vorhang vor der Schlafkabine
		color = fabric * (0.75 + 0.35 * sin(p.x * 42.0 + sin(p.x * 9.0)));
	} else if (reach == wall.y) {
		color = ray.y > 0.0 ? vec3(0.45, 0.44, 0.41) : vec3(0.03);
	}
	color *= mix(1.0, 0.45, smoothstep(0.5, 2.0, p.z));
	for (int i = 0; i < 2; i++) {
		float x = i == 0 ? -0.6 : 0.6;
		float back = hit(at, ray, vec3(x, 1.95, 1.3), vec3(0.52, 0.95, 0.16));
		float head = hit(at, ray, vec3(x, 2.54, 1.3), vec3(0.28, 0.2, 0.1));
		if (back > 0.0 && back < reach) {
			reach = back;
			vec3 q = at + ray * back;
			color = mix(fabric * 0.9, vec3(0.05), step(0.17, abs(q.x - x))) * 0.8;
		}
		if (head > 0.0 && head < reach) {
			reach = head;
			color = vec3(0.07);
		}
	}
	float dash = hit(at, ray, vec3(0.0, 1.75, 0.36), vec3(2.3, 0.62, 0.5));
	if (dash > 0.0 && dash < reach) {
		reach = dash;
		color = vec3(0.085, 0.085, 0.09);
	}
	// Lenkrad vor dem linken Sitz
	float plane = (0.72 - at.z) / ray.z;
	vec2 wheel = (at + ray * plane).xy - vec2(-0.6, 2.12);
	float rim = length(wheel);
	if (plane > 0.0 && plane < reach && (abs(rim - 0.22) < 0.022 || (rim < 0.22 && abs(wheel.y) < 0.025))) {
		color = vec3(0.02);
	}
	ALBEDO = vec3(0.0);
	// Getöntes Glas, dahinter Tageslicht.
	EMISSION = color * vec3(0.27, 0.3, 0.29);
	ROUGHNESS = 0.04;
	SPECULAR = 0.7;
}
