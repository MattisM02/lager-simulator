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
	if (!IN_SHADOW_PASS) {
		// Kärtchen dicht vor der Kamera und solche, die man von der Kante sieht, lösen sich auf.
		float close = smoothstep(0.7, 1.8, -VERTEX.z);
		float face = abs(dot(normalize(cross(dFdx(VERTEX), dFdy(VERTEX))), normalize(VERTEX)));
		float grain = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		ALPHA *= step(grain + 0.001, close * smoothstep(0.08, 0.32, face));
	}
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	NORMAL = normalize(outward);
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
	BACKLIGHT = vec3(0.12, 0.16, 0.04) * COLOR.rgb;
}
