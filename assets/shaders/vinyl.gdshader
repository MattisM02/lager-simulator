shader_type spatial;
// Bodenbelag im Eingang: gesprenkelt, in Bahnen verlegt, von Schuhen und Rollen gezeichnet.

#include "res://assets/shaders/wear.gdshaderinc"

uniform sampler2D stains : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(0.42, 0.45, 0.44);
/** Kantenlänge der Platten in Metern; 0 = Bahnen von zwei Metern Breite. */
uniform float tile = 0.0;
uniform float gloss = 0.42;

varying vec3 at;
varying vec3 out_normal;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_normal = NORMAL;
}

float dice(vec2 cell) {
	return fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(dice(cell), dice(cell + vec2(1.0, 0.0)), f.x), mix(dice(cell + vec2(0.0, 1.0)), dice(cell + 1.0), f.x), f.y);
}

/** Strich einer Sohle: kurzer Bogen in beliebiger Richtung. */
float heel(vec2 uv, float size, float share, float pixel) {
	vec2 cell = floor(uv / size);
	if (dice(cell) > share) {
		return 0.0;
	}
	vec2 p = (uv / size - cell - 0.5) * size;
	float turn = dice(cell + 5.3) * 6.28;
	vec2 way = vec2(cos(turn), sin(turn));
	float along = dot(p, way);
	float off = abs(dot(p, vec2(-way.y, way.x)) + along * along * (dice(cell + 8.1) - 0.5) * 9.0);
	float wide = mix(0.0015, 0.007, dice(cell + 3.9));
	float reach = size * mix(0.12, 0.36, dice(cell + 6.6));
	return (1.0 - smoothstep(wide * 0.4, wide + pixel, off)) * min(1.0, wide * 2.0 / pixel) * (1.0 - smoothstep(reach * 0.4, reach, abs(along)));
}

void fragment() {
	vec2 uv = at.xz;
	float worn = wear_at(uv, 2.4);
	float wear_level = mix(wear_stages.x, wear_stages.y, worn);
	float dirt_level = mix(dirt_stages.x, dirt_stages.y, worn);
	float pixel = max(length(fwidth(uv)), 0.00001);
	float cloud = texture(stains, uv * 0.14).r;
	float fine = texture(stains, uv * 0.9 + 0.4).r;

	float near = 1.0 - smoothstep(0.002, 0.009, pixel);
	float speck = noise(uv * 210.0);
	vec3 color = tint * (0.93 + 0.14 * noise(uv * 0.8));
	color *= 1.0 + near * (smoothstep(0.74, 0.82, speck) * 0.4 - smoothstep(0.26, 0.18, speck) * 0.35);

	vec2 joint = tile > 0.0 ? (0.5 - abs(fract(uv / tile) - 0.5)) * tile : vec2((0.5 - abs(fract(uv.x / 2.0 + 0.3) - 0.5)) * 2.0, 1.0);
	if (tile > 0.0) {
		color *= 0.94 + 0.12 * dice(floor(uv / tile));
	}
	float seam = max(1.0 - smoothstep(0.0012, 0.0012 + pixel, joint.x), 1.0 - smoothstep(0.0012, 0.0012 + pixel, joint.y)) * min(1.0, 0.003 / pixel);
	color *= 1.0 - 0.6 * seam;

	float marks = max(max(heel(uv, 0.3, 0.55 * wear_level, pixel), heel(uv + 7.7, 0.52, 0.75 * wear_level, pixel)), heel(uv.yx + 3.1, 0.85, 0.7 * wear_level, pixel));
	color = mix(color, vec3(0.03), marks * 0.55 * (0.4 + fine));
	float dirt = clamp((smoothstep(0.36, 0.6, cloud) * 0.7 + smoothstep(0.42, 0.62, fine) * 0.4) * (0.25 + dirt_level), 0.0, 0.75);
	color = mix(color, color * vec3(0.55, 0.5, 0.43), dirt);
	ALBEDO = color;
	ROUGHNESS = clamp(gloss + dirt * 0.4 + 0.25 * fine * wear_level + marks * 0.2, 0.0, 1.0);
	SPECULAR = 0.4;
}
