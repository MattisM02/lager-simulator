shader_type spatial;
render_mode blend_premul_alpha, depth_draw_never, shadows_disabled, specular_schlick_ggx;
// Lachen auf dem Hallenboden. Die Form kommt aus dem Höhenfeld von Spills; hier entstehen der
// ausgefranste Rand, die Wölbung der Kante, Spiegelung und Schaum.

uniform sampler2D color_map : source_color, filter_linear, repeat_disable;
/** Wurzel der Höhe (1 = 12 mm), Schaum, Rauheit */
uniform sampler2D shape_map : filter_linear, repeat_disable;
uniform sampler2D stains : repeat_enable, filter_linear_mipmap;
uniform vec2 origin = vec2(-24.0, -18.0);
uniform vec2 map_size = vec2(48.0, 70.0);
/** Wie weit der Rand ausfranst, in Metern. */
uniform float ragged = 0.055;
varying vec2 spot;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

/** Höhe in mm, über die Felder hinweg geglättet. */
vec3 shape(vec2 at) {
	const float STEP = 0.05;
	vec2 uv = (at - origin) / map_size;
	vec2 off = vec2(STEP) / map_size;
	vec3 sum = texture(shape_map, uv + off).rgb + texture(shape_map, uv - off).rgb
			+ texture(shape_map, uv + vec2(off.x, -off.y)).rgb + texture(shape_map, uv + vec2(-off.x, off.y)).rgb;
	sum *= 0.25;
	return vec3(sum.r * sum.r * 12.0, sum.gb);
}

/** Zufall je Feld in ganzen Zahlen: Mit sin() reißt das Rauschen an den Feldgrenzen auf. */
float dice(vec2 cell) {
	uvec2 at = uvec2(ivec2(cell) + 4096);
	uint mixed = at.x * 1597334677u ^ at.y * 3812015801u;
	mixed = (mixed ^ (mixed >> 15u)) * 2246822519u;
	return float((mixed ^ (mixed >> 13u)) & 65535u) / 65535.0;
}

/** Weiches Rauschen, 0 bis 1: Flüssigkeit hat keine körnige Kante. */
float soft_noise(vec2 at) {
	vec2 cell = floor(at);
	vec2 in_cell = fract(at);
	in_cell = in_cell * in_cell * (3.0 - 2.0 * in_cell);
	return mix(mix(dice(cell), dice(cell + vec2(1.0, 0.0)), in_cell.x), mix(dice(cell + vec2(0.0, 1.0)), dice(cell + 1.0), in_cell.x), in_cell.y);
}

/** Einzelne Tropfen, wo nur ein paar Milliliter liegen: rund, verschieden groß. */
float drops(vec2 at, float high) {
	vec2 cell = floor(at / 0.034);
	vec2 off = (fract(at / 0.034) - 0.5 - 0.3 * (vec2(dice(cell + 3.0), dice(cell + 7.0)) - 0.5)) * 0.034;
	float size = 0.013 * dice(cell + 11.0) * step(dice(cell + 17.0), high * 1.1);
	float away = length(off);
	return (1.0 - smoothstep(size - max(fwidth(at.x), 0.0006), size, away)) * step(0.003, size);
}

void fragment() {
	vec2 wobble = vec2(soft_noise(spot * 7.0), soft_noise(spot.yx * 7.0 + 31.0)) - 0.5;
	wobble += (vec2(soft_noise(spot * 19.0 + 5.0), soft_noise(spot.yx * 19.0 + 47.0)) - 0.5) * 0.35;
	vec2 at = spot + wobble * ragged * 2.0;
	vec3 here = shape(at);
	float edge = 0.42;
	float soft = max(fwidth(here.r), 0.04);
	float cover = smoothstep(edge - soft, edge + soft, here.r);
	float drop = drops(spot, here.r) * (1.0 - cover);
	cover = max(cover, drop);
	if (cover < 0.004) {
		discard;
	}
	// Die Oberflächenspannung zieht die Kante rund, dahinter liegt der Spiegel flach.
	vec2 rise = vec2(shape(at + vec2(0.012, 0.0)).r - here.r, shape(at + vec2(0.0, 0.012)).r - here.r);
	float brink = 1.0 - smoothstep(edge, edge + 1.3, here.r);
	vec3 up = normalize(vec3(-rise.x * 0.9 * brink, 1.0, -rise.y * 0.9 * brink));
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	vec4 tone = texture(color_map, (at - origin) / map_size);
	// Je dicker, desto satter; ganz am Rand hängt ein feiner, dunklerer Saum.
	float solid = 1.0 - pow(1.0 - min(tone.a, 0.985), here.r / 2.0);
	solid = mix(solid, max(solid, tone.a * 0.8), brink * 0.35);
	solid = max(solid, tone.a * 0.75 * drop);
	vec3 color = tone.rgb;
	// Blasen: dicht in der Mitte, einzelne Ringe am Rand
	float bubbles = texture(stains, spot * 5.0).r * 0.6 + texture(stains, spot.yx * 13.0).r * 0.4;
	float froth = smoothstep(0.62, 0.42, bubbles + 0.42 * (1.0 - here.g)) * step(0.02, here.g);
	color = mix(color, vec3(0.86, 0.82, 0.7), froth * 0.9);
	solid = mix(solid, 0.94, froth);
	ALBEDO = color * solid;
	ROUGHNESS = mix(here.b, 0.65, froth);
	SPECULAR = mix(0.55, 0.3, froth);
	ALPHA = cover * solid;
	// Der Spiegelglanz bleibt auch auf klarem Wasser voll erhalten.
	PREMUL_ALPHA_FACTOR = cover;
}
