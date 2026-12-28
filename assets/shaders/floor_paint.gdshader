shader_type spatial;
render_mode blend_mix, depth_draw_opaque;
// Bodenmarkierung, an der schon viele Räder gerieben haben.

#include "res://assets/shaders/wear.gdshaderinc"

uniform sampler2D stains : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 color : source_color = vec3(1.0, 0.72, 0.02);

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float worn = wear_at(world.xz, 4.0);
	float wear_level = mix(wear_stages.x, wear_stages.y, worn);
	float dirt_level = mix(dirt_stages.x, dirt_stages.y, worn);
	float fine = texture(stains, world.xz * 0.9).r;
	float coarse = texture(stains, world.xz * 0.11 + 0.2).r;
	float tiny = texture(stains, world.zx * 2.3).r;
	float rubber = smoothstep(0.5, 0.6, texture(stains, world.xz * vec2(0.7, 0.16) + 0.4).r) * wear_level;
	ALBEDO = color * mix(0.72, 1.0, fine) * (1.0 - 0.45 * rubber) * (1.0 - 0.3 * dirt_level * coarse);
	ROUGHNESS = mix(0.2, 0.5, fine);
	ALPHA = mix(0.5, 0.97, smoothstep(0.22, 0.5, fine * 0.6 + coarse * 0.4));
	// Abgefahren bis auf den Beton, aber nie so weit, dass die Linie unterbrochen wirkt.
	ALPHA *= 1.0 - 0.8 * wear_level * smoothstep(0.5, 0.56, tiny * 0.55 + coarse * 0.3 + fine * 0.15 + 0.02 + 0.1 * (wear_level - 0.6));
}
