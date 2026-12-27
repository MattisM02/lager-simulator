shader_type spatial;
// Rasen ohne sichtbare Kacheln: zwei verdrehte Lagen, dazu große hellere und trockenere Flecken.

uniform sampler2D grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D patches : filter_linear_mipmap, repeat_enable;

varying vec2 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 turned = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * at;
	float patch_a = texture(patches, turned * 0.013).r;
	float patch_b = texture(patches, at * 0.0047 + 0.37).r;
	float blend = smoothstep(0.35, 0.65, patch_a);
	vec3 near = mix(texture(grass, at * 0.42).rgb, texture(grass, turned * 0.27 + 0.5).rgb, blend);
	vec3 tint = mix(vec3(0.33, 0.5, 0.33), vec3(0.52, 0.58, 0.39), smoothstep(0.3, 0.75, patch_b));
	ALBEDO = near * tint * (0.8 + 0.4 * patch_a);
	NORMAL_MAP = texture(bumps, at * 0.42).rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.2;
}
