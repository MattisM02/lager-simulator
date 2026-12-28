// Farbschleier über einem Modell: an den Rändern heller, mit leichtem Licht von oben.
shader_type spatial;
render_mode unshaded, depth_prepass_alpha, shadows_disabled;

uniform vec3 tint : source_color = vec3(0.2, 0.9, 0.4);
uniform float strength = 0.5;
// Zum Ausblenden: 1 = ganz da, 0 = weg.
uniform float fade = 1.0;

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float top = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y * 0.5 + 0.5;
	ALBEDO = tint * mix(0.45, 1.1, top) + rim * 0.5;
	ALPHA = clamp(strength + rim * 0.4, 0.0, 1.0) * fade;
}
