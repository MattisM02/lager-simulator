shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, shadows_disabled;

// Lichtkreis einer Laterne auf dem Boden, viel billiger als eine echte Lampe.
instance uniform vec4 tint : source_color = vec4(1.0, 0.72, 0.4, 1.0);
instance uniform float power = 0.16;

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = tint.rgb * power * pow(max(1.0 - r, 0.0), 1.7);
}
