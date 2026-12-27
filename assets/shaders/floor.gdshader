shader_type spatial;
// Geschliffener Hallenbeton: Kratzer nah, Flecken und Reifenspuren weit, Fugen alle 6 m.
// Jede Platte ist an einem anderen Tag gegossen, hat also ihren eigenen Ton und Glanz.

uniform sampler2D detail_diff : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D detail_nor : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D detail_arm : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stains : repeat_enable, filter_linear_mipmap_anisotropic;
/** 0 = stumpfer Beton, 1 = frisch versiegelt: dunkler, glatter, ohne Staub in den Kratzern. */
uniform float polish = 0.0;
uniform vec3 tint : source_color = vec3(0.5, 0.49, 0.47);

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

float joint(float at) {
	float away = abs(fract(at / 6.0 + 0.5) - 0.5) * 6.0;
	float soft = max(fwidth(at), 0.004);
	return (1.0 - smoothstep(0.006, 0.006 + soft, away)) * clamp(0.012 / soft, 0.0, 1.0);
}

float plate(vec2 cell) {
	return fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
}

/** Schmutz, der sich zu beiden Seiten einer Fuge sammelt. */
float seam(float at) {
	return 1.0 - smoothstep(0.0, 0.3, abs(fract(at / 6.0 + 0.5) - 0.5) * 6.0);
}

void fragment() {
	vec2 uv = world.xz * 0.3;
	float scratches = dot(texture(detail_diff, uv).rgb, vec3(0.333)) / 0.095;
	float spots = texture(stains, world.xz * 0.07).r;
	float clouds = texture(stains, world.zx * 0.017 + 0.37).r;
	float tracks = texture(stains, vec2(world.x * 0.55, world.z * 0.025)).r;
	float lane = 1.0 - smoothstep(1.6, 3.2, abs(world.x));
	float rubber = smoothstep(0.42, 0.62, tracks) * lane * 0.22;
	float gap = max(joint(world.x + 3.0), joint(world.z));
	vec3 color = tint * mix(1.0, scratches, 0.55);
	color *= mix(0.72, 1.18, spots) * mix(0.7, 1.22, clouds);
	color *= 1.0 - rubber;
	float cast = plate(floor(vec2(world.x + 3.0, world.z) / 6.0));
	color *= mix(0.84, 1.1, cast);
	color *= 1.0 - 0.2 * max(seam(world.x + 3.0), seam(world.z)) * spots * 1.6;
	// Wo ständig Räder rollen, ist der Beton blank.
	float shine = (1.0 - smoothstep(0.35, 0.9, abs(abs(world.x) - 1.1))) * 0.03 + cast * 0.04;
	ALBEDO = color * (1.0 - 0.65 * gap);
	float grain = texture(detail_arm, uv).g;
	ROUGHNESS = clamp(0.155 + grain * 0.17 + (spots - 0.45) * 0.34 + rubber * 0.4 + gap * 0.4 - shine, 0.09, 0.8);
	ROUGHNESS = mix(ROUGHNESS, 0.13 + grain * 0.1 + (spots - 0.45) * 0.08 + rubber * 0.3 + gap * 0.4, polish);
	ALBEDO *= mix(1.0, 0.8, polish);
	SPECULAR = mix(0.42, 0.6, polish);
	NORMAL_MAP = texture(detail_nor, uv).rgb;
	NORMAL_MAP_DEPTH = 0.26;
}
