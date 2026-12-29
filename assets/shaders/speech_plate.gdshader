shader_type spatial;
// Dunkle Platte mit Spitze hinter einem gesprochenen Satz, dreht sich immer zur Kamera.
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled;

instance uniform float strength : hint_range(0.0, 1.0) = 0.0;
/** Halbe Breite und Höhe der Platte in Metern. */
instance uniform vec2 extent = vec2(0.3, 0.07);
varying vec2 at;

void vertex() {
	at = VERTEX.xy;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	float radius = 0.04;
	vec2 off = abs(at) - extent + radius;
	float gap = length(max(off, 0.0)) + min(max(off.x, off.y), 0.0) - radius;
	// Die Spitze zeigt auf den Kopf darunter.
	float tip = max(abs(at.x) * 0.8 + (-extent.y - at.y) * 0.6 - 0.024, at.y + extent.y - 0.01);
	gap = min(gap, tip);
	float soft = max(fwidth(gap), 0.0001);
	ALBEDO = vec3(0.004, 0.006, 0.009);
	ALPHA = (1.0 - smoothstep(-soft, soft, gap)) * strength * 0.9;
}
