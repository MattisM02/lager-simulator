shader_type spatial;
render_mode unshaded, shadows_disabled, blend_add, cull_disabled, depth_draw_never;
// Wegweiser auf dem Boden: ruhiger Ring, von dem Wellen nach innen laufen.

uniform vec3 tint : source_color = vec3(1.0, 0.7, 0.1);
uniform float strength = 1.0;

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float blur = fwidth(r) + 0.004;
	float ring = smoothstep(0.045 + blur, 0.045, abs(r - 0.92));
	float wave = fract(r * 1.4 + TIME * 0.55);
	float waves = smoothstep(0.7, 1.0, wave) * smoothstep(0.92, 0.75, r) * smoothstep(0.15, 0.7, r) * 0.4;
	ALBEDO = tint * (ring * 0.9 + waves) * strength;
	ALPHA = clamp(ring + waves, 0.0, 1.0) * strength;
}
