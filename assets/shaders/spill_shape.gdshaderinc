// Form der Lachen aus dem Höhenfeld von Spills, gemeinsam für spill_tint (was die Flüssigkeit an
// Licht schluckt) und spill (was sie spiegelt und streut).

uniform sampler2D color_map : source_color, filter_linear, repeat_disable;
/** Wurzel der Höhe (1 = 12 mm), Schaum, Rauheit, Trübung */
uniform sampler2D shape_map : filter_linear, repeat_disable;
uniform vec2 origin = vec2(-24.0, -18.0);
uniform vec2 map_size = vec2(48.0, 70.0);
/** Wie weit der Rand ausfranst, in Metern. */
uniform float ragged = 0.055;
/** Höhe in mm, Schaum, Rauheit, Trübung, über die Felder hinweg geglättet. */
vec4 shape(vec2 at) {
	const float STEP = 0.05;
	vec2 uv = (at - origin) / map_size;
	vec2 off = vec2(STEP) / map_size;
	vec4 sum = texture(shape_map, uv + off) + texture(shape_map, uv - off)
			+ texture(shape_map, uv + vec2(off.x, -off.y)) + texture(shape_map, uv + vec2(-off.x, off.y));
	sum *= 0.25;
	return vec4(sum.r * sum.r * 12.0, sum.gba);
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

/** Ab dieser Höhe in mm liegt eine geschlossene Lache. */
const float EDGE = 0.42;

/** Der ausgefranste Ort im Höhenfeld */
vec2 fray(vec2 spot) {
	vec2 wobble = vec2(soft_noise(spot * 7.0), soft_noise(spot.yx * 7.0 + 31.0)) - 0.5;
	wobble += (vec2(soft_noise(spot * 19.0 + 5.0), soft_noise(spot.yx * 19.0 + 47.0)) - 0.5) * 0.35;
	return spot + wobble * ragged * 2.0;
}

/** x: Lache, y: einzelne Tropfen */
vec2 covered(vec2 spot, float high) {
	float soft = max(fwidth(high), 0.04);
	float cover = smoothstep(EDGE - soft, EDGE + soft, high);
	return vec2(cover, drops(spot, high) * (1.0 - cover));
}
