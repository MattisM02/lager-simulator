shader_type spatial;
// Acker und Bauplatz aus der Luft: Saatreihen oder Furchen, Fahrgassen, Vorgewende und feuchte Stellen.

uniform sampler2D stains : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 ground : source_color = vec3(0.36, 0.29, 0.21);
/** Bewuchs auf dem Boden, 0 = frisch gepflügt oder bloße Erde. */
uniform float growth = 0.0;
/** 0 = keine Reihen, etwa auf dem Bauplatz. */
uniform float rows = 1.0;
/** Fläche in x/z: Ecke und Größe. */
uniform vec4 area = vec4(0.0, 0.0, 100.0, 50.0);

const float TRAM = 14.0;
const float HEAD = 7.0;
varying vec2 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

/** Zwei Reifenspuren links und rechts der Mitte. */
float wheels(float away, float pixel) {
	float soft = max(pixel, 0.08);
	return (1.0 - smoothstep(0.24 - soft * 0.5, 0.24 + soft, abs(abs(away) - 0.9))) * min(1.0, 0.5 / soft);
}

void fragment() {
	vec2 inside = min(at - area.xy, area.xy + area.zw - at);
	float edge = min(inside.x, inside.y);
	float big = texture(stains, at * 0.0061 + 0.2).r;
	float mid = texture(stains, at * 0.027).r;
	float fine = texture(stains, at * 0.21 + 0.4).r;
	vec2 pixel = fwidth(at);

	// Am Vorgewende wird quer gearbeitet.
	bool turned = inside.x < HEAD;
	float along = turned ? at.x : at.y;
	float step_size = turned ? pixel.x : pixel.y;
	float wobble = (mid - 0.5) * 0.5;
	float near = 0.5 + 0.5 * cos((along + wobble * 0.3) * 6.2832 / 0.75);
	near = mix(near, 0.5, smoothstep(0.25, 0.6, step_size / 0.75));
	// Arbeitsbreiten bleiben auch aus der Höhe sichtbar.
	float pass = fract(sin(floor(along / 3.5) * 57.3) * 913.7);

	float tone = mix(0.72, 1.28, big) * mix(0.82, 1.18, mid) * mix(0.9, 1.1, fine);
	tone *= mix(1.0, mix(0.78, 1.16, near) * mix(0.93, 1.07, pass), rows);
	vec3 soil = ground * tone;
	// Senken bleiben feucht und dunkel, Kuppen trocknen aus.
	soil = mix(soil, soil * vec3(0.55, 0.52, 0.5), smoothstep(0.52, 0.72, mid) * (1.0 - 0.6 * growth));
	soil = mix(soil, soil * vec3(1.35, 1.25, 1.05), smoothstep(0.5, 0.75, big) * mix(0.5, 0.9, growth));

	float count = max(1.0, floor(area.w / TRAM));
	float gap = area.w / count;
	float lane = (fract((at.y - area.y) / gap) - 0.5) * gap;
	float track = wheels(lane, pixel.y) * step(HEAD - 1.4, inside.x);
	track = max(track, wheels(inside.x - HEAD + 0.5, pixel.x) * step(3.0, inside.y));
	vec3 rut = mix(ground * 0.62, vec3(0.13, 0.105, 0.075), growth);
	soil = mix(soil, rut, track * rows * 0.8);

	// Der Rand franst zur Wiese hin aus.
	float rough = edge - 0.9 * mid - 0.5 * fine;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALPHA = step(0.12, rough);
	ALBEDO = soil;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
