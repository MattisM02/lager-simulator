shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
// Grasbüschel rund um die Kamera. Ein Feld aus festen Plätzen wiederholt sich über den ganzen Rasen, gezeichnet wird
// nur der Ausschnitt um die Kamera: Beim Gehen bleibt jedes Büschel stehen, am Rand wachsen neue nach.

uniform sampler2D patches : filter_linear_mipmap, repeat_enable;
/** Kantenlänge des Felds in Metern. */
uniform float field = 28.0;
/** Flächen ohne Gras: x, z, x-Ende, z-Ende. */
uniform vec4 bare[32];
uniform int bare_count = 0;
/** Bewachsene Äcker mit ihrer Farbe: Stoppeln oder junges Korn, in Reihen wie auf dem Boden darunter. */
uniform vec4 crops[2];
uniform vec3 crop_colors[2] : source_color;

varying float high;
varying vec3 tone;

float random(vec2 id) {
	return fract(sin(dot(id, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	vec2 home = MODEL_MATRIX[3].xz;
	vec2 eye = CAMERA_POSITION_WORLD.xz;
	vec2 root = eye + mod(home - eye + field * 0.5, field) - field * 0.5;
	high = UV.y;
	int crop = -1;
	for (int i = 0; i < 2; i++) {
		vec2 inside = min(root - crops[i].xy, crops[i].zw - root);
		if (min(inside.x, inside.y) > 0.6) {
			crop = i;
			// Am Vorgewende laufen die Reihen quer.
			if (inside.x < 7.0) {
				root.x = floor(root.x / 0.75 + 0.5) * 0.75 + (random(home + 3.0) - 0.5) * 0.12;
			} else {
				root.y = floor(root.y / 0.75 + 0.5) * 0.75 + (random(home + 3.0) - 0.5) * 0.12;
			}
		}
	}
	float away = distance(root, eye) / (field * 0.5);
	// Auf dem Gelände wird gemäht, draußen steht Wiese.
	float meadow = smoothstep(37.0, 42.0, abs(root.x));
	float size = mix(0.6, 1.5 + 1.0 * smoothstep(0.45, 0.7, textureLod(patches, root * 0.045, 0.0).r), meadow) * (0.55 + 0.8 * random(home)) * (1.0 - smoothstep(0.55, 0.98, away));
	size *= crop >= 0 ? 1.15 : 1.0;
	for (int i = 0; i < bare_count; i++) {
		if (root.x > bare[i].x && root.x < bare[i].z && root.y > bare[i].y && root.y < bare[i].w) {
			size = 0.0;
		}
	}
	vec3 blade = VERTEX - vec3(home.x, 0.0, home.y);
	float wind = sin(TIME * 1.6 + root.x * 0.5 + root.y * 0.3) + 0.5 * sin(TIME * 3.7 + root.x * 2.0);
	blade.x += wind * 0.012 * high * high;
	VERTEX = vec3(root.x, 0.0, root.y) + blade * size;
	// Beleuchtet wie der Boden darunter, sonst flimmert es.
	NORMAL = normalize(vec3(blade.x * 1.5, 1.0, blade.z * 1.5));

	float dry = textureLod(patches, root * 0.0047 + 0.37, 0.0).r;
	float uneven = textureLod(patches, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * root * 0.031, 0.0).r;
	tone = mix(vec3(0.056, 0.098, 0.027), vec3(0.100, 0.122, 0.042), smoothstep(0.35, 0.75, dry));
	tone *= mix(0.75, 1.25, uneven) * (0.6 + 0.9 * random(home + 5.0));
	if (crop >= 0) {
		tone = crop_colors[crop] * (0.7 + 0.6 * random(home + 5.0));
	}
	tone = mix(tone, vec3(0.15, 0.145, 0.055), step(0.86, random(home + 9.0)) * 0.6);
}

void fragment() {
	ALBEDO = tone * mix(0.4, 2.0, high);
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
	BACKLIGHT = tone * 0.8 * high;
}
