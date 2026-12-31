shader_type spatial;
// Balken über dem Kopf: füllt sich mit dem Auftrag und dreht sich immer zur Kamera.
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never, fog_disabled;

instance uniform float share : hint_range(0.0, 1.0) = 0.0;
instance uniform float strength : hint_range(0.0, 1.0) = 1.0;
instance uniform vec4 tint : source_color = vec4(0.45, 0.9, 0.5, 1.0);
/** Kleiner, wenn die Kamera nah dran ist. */
instance uniform float zoom = 1.0;
const vec2 SIZE = vec2(0.6, 0.06);

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= zoom;
}

void fragment() {
	vec2 at = (UV - 0.5) * SIZE;
	float radius = SIZE.y * 0.5;
	float gap = length(vec2(max(abs(at.x) - SIZE.x * 0.5 + radius, 0.0), at.y)) - radius;
	float soft = max(fwidth(gap), 0.0001);
	float inside = 1.0 - smoothstep(-soft, 0.0, gap);
	float inner = 1.0 - smoothstep(-soft, 0.0, gap + 0.011);
	float full = inner * step(UV.x, share);
	ALBEDO = mix(vec3(0.01, 0.015, 0.02), tint.rgb * tint.rgb, full);
	ALPHA = inside * mix(0.93, 1.0, full) * strength;
}
