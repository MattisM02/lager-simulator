shader_type spatial;
render_mode blend_mix, depth_draw_opaque;
// Bodenmarkierung, an der schon viele Räder gerieben haben.

uniform sampler2D stains : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 color : source_color = vec3(1.0, 0.72, 0.02);

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float fine = texture(stains, world.xz * 0.9).r;
	float coarse = texture(stains, world.xz * 0.11 + 0.2).r;
	ALBEDO = color * mix(0.72, 1.0, fine);
	ROUGHNESS = mix(0.2, 0.5, fine);
	ALPHA = mix(0.5, 0.97, smoothstep(0.22, 0.5, fine * 0.6 + coarse * 0.4));
}
