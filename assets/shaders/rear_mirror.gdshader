shader_type spatial;
render_mode unshaded;

// Spiegel im eigenen Wagen: ein Ausschnitt aus dem gemeinsamen Blick nach hinten, seitenverkehrt.
uniform sampler2D view : source_color, filter_linear, repeat_disable;
/** Ausschnitt: linke obere Ecke und Größe, 0 bis 1. */
instance uniform vec4 part = vec4(0.0, 0.0, 1.0, 1.0);

void fragment() {
	vec2 at = part.xy + vec2(1.0 - UV.x, UV.y) * part.zw;
	vec2 rim = min(UV, 1.0 - UV);
	ALBEDO = texture(view, at).rgb * 0.82 * smoothstep(0.0, 0.03, min(rim.x, rim.y));
}
