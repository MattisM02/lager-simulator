shader_type spatial;
// Asphalt ohne sichtbare Wiederholung: Die Textur wird fleckenweise anders versetzt.
// Dazu verblasste Bereiche, geflickte Stellen und einzelne Pfützen.

uniform sampler2D diff : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nor : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D arm : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stains : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(0.75, 0.75, 0.77);
uniform float scale = 0.22;

// Nässe 0 bis 1 und Regen 0 bis 1, siehe Weather.
global uniform float wet;
global uniform float rain;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

vec2 hash(vec2 cell) {
	return fract(sin(vec2(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)))) * 43758.5453);
}

// Ringe von Tropfen: je Feld einer, der sich ausbreitet und an einer neuen Stelle wiederkommt.
vec2 ripple(vec2 at, float shift) {
	vec2 grid = at * 2.6 + shift;
	vec2 cell = floor(grid);
	float beat = TIME * 1.3 + hash(cell).x;
	vec2 off = fract(grid) - 0.25 - 0.5 * hash(cell + floor(beat) * 3.7);
	float away = length(off);
	float age = fract(beat);
	float ring = sin((away - age * 0.45) * 42.0) * smoothstep(0.09, 0.0, abs(away - age * 0.45)) * (1.0 - age);
	return off / max(away, 0.01) * ring;
}

void fragment() {
	vec2 at = world.xz;
	vec2 uv = at * scale;
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	float clouds = texture(stains, at * 0.013).r;
	float spots = texture(stains, at.yx * 0.045 + 0.3).r;

	// Zwei Versätze, zwischen denen ein grobes Rauschen wechselt
	float zone = texture(stains, at * 0.021 + 0.61).r * 14.0;
	vec2 first = sin(vec2(3.0, 7.0) * floor(zone)) * 5.0;
	vec2 second = sin(vec2(3.0, 7.0) * (floor(zone) + 1.0)) * 5.0;
	vec3 one = textureGrad(diff, uv + first, dx, dy).rgb;
	vec3 two = textureGrad(diff, uv + second, dx, dy).rgb;
	float mixing = smoothstep(0.35, 0.65, fract(zone) - 0.15 * dot(one - two, vec3(1.0)));
	vec3 color = mix(one, two, mixing) * tint;
	vec3 bump = mix(textureGrad(nor, uv + first, dx, dy).rgb, textureGrad(nor, uv + second, dx, dy).rgb, mixing);
	float rough = mix(textureGrad(arm, uv + first, dx, dy).g, textureGrad(arm, uv + second, dx, dy).g, mixing);
	color *= mix(0.78, 1.2, clouds) * mix(0.85, 1.12, spots);

	// Geflickte Stellen mit Teernaht
	vec2 cell = floor(at / 11.0);
	vec2 dice = hash(cell);
	vec2 size = mix(vec2(0.8), vec2(2.6, 1.7), hash(cell + 17.0));
	vec2 away = abs(at - (cell + 0.3 + 0.4 * hash(cell + 5.0)) * 11.0) - size;
	float edge = max(away.x, away.y) + (spots - 0.5) * 0.12;
	float soft = max(fwidth(at.x) + fwidth(at.y), 0.01);
	float has = step(dice.x, 0.3);
	float patched = has * (1.0 - smoothstep(-soft, soft, edge));
	float seam = has * (1.0 - smoothstep(0.03, 0.03 + soft, abs(edge))) * clamp(0.06 / soft, 0.0, 1.0);
	color = mix(color, vec3(dot(color, vec3(0.33))) * 0.62, patched);
	color *= 1.0 - 0.6 * seam;
	rough = mix(rough, 0.55, seam);

	// Pfützen in den Senken: dunkel, glatt, mit feuchtem Rand
	float low = textureLod(stains, at * 0.031 + 0.17, 5.0).r + (spots - 0.5) * 0.03;
	low += wet * 0.011;
	float damp = max(smoothstep(0.490, 0.518, low), wet * 0.8);
	float water = smoothstep(0.514, 0.522, low);
	color *= mix(1.0, 0.55, damp);
	rough = mix(mix(rough, 0.5 - 0.22 * wet, damp), 0.04, water);

	ALBEDO = color;
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	float close = rain * smoothstep(0.09, 0.02, fwidth(at.x) + fwidth(at.y));
	if (close > 0.0) {
		vec2 rings = (ripple(at, 0.0) + ripple(at, 0.37)) * close * mix(0.25, 1.0, water);
		bump = mix(bump, vec3(0.5, 0.5, 1.0), water) + vec3(rings * 0.22, 0.0);
		NORMAL_MAP_DEPTH = 1.0;
	} else {
		NORMAL_MAP_DEPTH = 1.0 - water;
	}
	NORMAL_MAP = bump;
}
