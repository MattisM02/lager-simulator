shader_type spatial;
render_mode unshaded, shadows_disabled;
// Erleuchtetes Fenster bei Nacht: Dahinter liegt ein gerechneter Raum mit Decke, Leuchtbändern,
// Trägern, Rückwand und Regalen. Der Blick wandert beim Vorbeigehen mit.

uniform float ceiling = 7.9;
uniform float ground = 0.0;
uniform float depth = 12.0;
uniform float power = 1.0;
// 0 = kahler Gang ohne Regale
uniform float stock = 1.0;

varying vec3 place;
varying vec3 facing;

float hash(vec2 at) {
	return fract(sin(dot(at, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 way = normalize(place - CAMERA_POSITION_WORLD);
	vec3 along = normalize(cross(vec3(0.0, 1.0, 0.0), facing) + vec3(0.0001, 0.0, 0.0));
	// Raumkoordinaten: x an der Wand entlang, y Höhe, z in den Raum hinein
	vec3 from = vec3(dot(place, along), place.y, 0.0);
	vec3 ray = vec3(dot(way, along), way.y, max(-dot(way, facing), 0.02));
	float back = depth / ray.z;
	float up = ray.y > 0.0 ? (ceiling - from.y) / ray.y : (ground - from.y) / min(ray.y, -0.0001);
	float far = min(back, up);
	vec3 hit = from + ray * far;
	vec3 color;
	if (up < back && ray.y > 0.0) {
		// Decke mit Trägern quer und Leuchtbändern längs
		color = vec3(0.34, 0.28, 0.2);
		float beam = abs(fract(hit.x / 5.2) - 0.5) * 5.2;
		color *= mix(0.55, 1.0, smoothstep(0.16, 0.22, beam));
		float lane = abs(fract(hit.z / 4.0) - 0.5) * 4.0;
		float gap = step(0.18, fract(hit.x / 2.6));
		color += vec3(1.5, 1.28, 0.92) * gap * (1.0 - smoothstep(0.1, 0.16, lane));
		color += vec3(0.32, 0.25, 0.15) * exp(-lane * 1.6);
	} else if (up < back) {
		color = vec3(0.3, 0.26, 0.2);
	} else {
		color = mix(vec3(0.42, 0.33, 0.21), vec3(0.72, 0.58, 0.38), clamp(hit.y / ceiling, 0.0, 1.0));
	}
	// Regale stehen als Scheibe 4 m hinter dem Glas
	float shelf = 4.0 / ray.z;
	vec3 at = from + ray * shelf;
	if (stock > 0.0 && shelf < far && at.y < 6.6) {
		float level = fract(at.y / 1.65);
		float post = abs(fract(at.x / 2.7) - 0.5) * 2.7;
		vec2 cell = vec2(floor(at.x / 0.9), floor(at.y / 1.65));
		float width = abs(fract(at.x / 0.9) - 0.5);
		if (post > 1.28 && at.y < 6.6) {
			color = vec3(0.05, 0.08, 0.2);
		} else if (level < 0.09) {
			color = vec3(0.3, 0.13, 0.03);
		} else if (width < 0.44 && level < 0.5 + 0.35 * hash(cell + 7.0) && hash(cell) < 0.72) {
			vec3 crate = mix(vec3(0.14, 0.12, 0.1), vec3(0.34, 0.25, 0.14), hash(cell + 3.0));
			color = crate * (0.75 + 0.5 * step(0.12, fract(at.y / 0.24)));
		}
	}
	// Schräg gesehen spiegelt das Glas den dunklen Himmel
	float glance = pow(1.0 - clamp(-dot(way, facing), 0.0, 1.0), 4.0);
	ALBEDO = mix(color, vec3(0.03, 0.05, 0.11), glance * 0.7) * power;
}
