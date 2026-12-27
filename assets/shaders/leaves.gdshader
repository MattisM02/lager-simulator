shader_type spatial;
render_mode cull_disabled;
// Laub aus Kärtchen: Die Normalen zeigen aus der Krone heraus, so wirkt sie rund. Leichter Wind.

uniform sampler2D leaves : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

varying vec3 outward;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float wind = sin(TIME * 1.1 + root.x * 0.3 + root.z * 0.2) + 0.5 * sin(TIME * 2.7 + VERTEX.x * 2.0 + VERTEX.y);
	VERTEX.xz += wind * 0.006 * VERTEX.y;
	outward = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec4 leaf = texture(leaves, UV);
	ALBEDO = leaf.rgb * COLOR.rgb;
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	NORMAL = normalize(outward);
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
	BACKLIGHT = vec3(0.12, 0.16, 0.04) * COLOR.rgb;
}
