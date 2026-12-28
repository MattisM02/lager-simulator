shader_type spatial;
// Borke: Rissige Erde, in die Länge gezogen, ergibt senkrechte Furchen. Am Fuß wächst Moos.

uniform sampler2D cracks : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D bumps : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;

varying float high;

void vertex() {
	high = VERTEX.y;
	TANGENT = normalize(cross(vec3(0.0, 1.0, 0.0), NORMAL) + vec3(0.001, 0.0, 0.0));
	BINORMAL = cross(NORMAL, TANGENT);
}

void fragment() {
	vec2 uv = UV * vec2(1.0, 0.22);
	float deep = dot(texture(cracks, uv).rgb, vec3(0.333)) / max(dot(textureLod(cracks, uv, 7.0).rgb, vec3(0.333)), 0.01);
	float large = texture(cracks, UV * vec2(0.33, 0.07) + 0.3).g;
	vec3 color = mix(vec3(0.075, 0.058, 0.042), vec3(0.2, 0.165, 0.125), smoothstep(0.55, 1.4, deep));
	color *= mix(0.75, 1.3, smoothstep(0.1, 0.5, large));
	float moss = (1.0 - smoothstep(0.05, 1.3, high)) * smoothstep(0.7, 1.15, deep + (large - 0.3));
	ALBEDO = mix(color, vec3(0.07, 0.1, 0.025), moss * 0.75);
	NORMAL_MAP = texture(bumps, uv).rgb;
	NORMAL_MAP_DEPTH = 1.8;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
}
