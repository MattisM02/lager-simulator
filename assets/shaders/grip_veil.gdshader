shader_type spatial;
render_mode unshaded, depth_draw_always, shadows_disabled;
// Schreibt nur Tiefe: Vom durchscheinenden Griff in der Hand bleibt so allein die vorderste Fläche zu sehen.

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
