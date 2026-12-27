shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;
// Stretchfolie: fast durchsichtig, Falten fangen das Licht.

uniform sampler2D wrinkles : repeat_enable, filter_linear_mipmap_anisotropic;

varying vec3 local;
varying vec3 side;

void vertex() {
	local = VERTEX;
	side = abs(NORMAL);
}

void fragment() {
	vec2 uv = side.y > 0.5 ? local.xz : (side.x > 0.5 ? local.zy : local.xy);
	float a = texture(wrinkles, uv * vec2(0.35, 1.7) + 0.1).r;
	float b = texture(wrinkles, uv * vec2(1.1, 3.1) + uv.yx * 0.4).r;
	float fold = smoothstep(0.52, 0.8, a * 0.55 + b * 0.45);
	ALBEDO = vec3(0.86, 0.9, 0.93);
	ROUGHNESS = 0.16;
	SPECULAR = 0.7;
	NORMAL = normalize(NORMAL + vec3(dFdx(a + b), dFdy(a + b), 0.0) * 2.5);
	ALPHA = 0.025 + fold * 0.2;
}
