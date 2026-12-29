shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Balken unter einem Schild: am Regal je Stellplatz ein Feld in der Farbe der Ware, am Tor je Palette im Lkw. Dreht sich zur Kamera.

const int COUNT = 15;
uniform vec4 fields[COUNT] : source_color;
/** So viele Felder sind zu sehen. */
uniform int count = 15;
uniform vec4 back : source_color = vec4(0.03, 0.06, 0.13, 0.85);
/** Abstand unter der Mitte des Schilds in Metern. */
uniform float drop = 0.5;
uniform vec2 size = vec2(1.6, 0.24);
uniform float amount = 1.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX = vec3(VERTEX.xy * size - vec2(0.0, drop), 0.0);
}

void fragment() {
	float along = UV.x * float(count);
	int index = clamp(int(along), 0, count - 1);
	vec2 cell = vec2(fract(along), UV.y);
	vec2 blur = vec2(fwidth(along), fwidth(UV.y));
	vec2 inner = smoothstep(vec2(0.07, 0.16), vec2(0.07, 0.16) + blur, cell) * smoothstep(vec2(0.07, 0.16), vec2(0.07, 0.16) + blur, 1.0 - cell);
	vec4 field = fields[index];
	float shown = inner.x * inner.y * field.a;
	ALBEDO = mix(back.rgb, field.rgb, shown);
	ALPHA = mix(back.a, 1.0, shown) * amount;
}
