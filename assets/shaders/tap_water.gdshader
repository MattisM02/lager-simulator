shader_type spatial;
render_mode shadows_disabled, blend_mix, cull_disabled, depth_draw_never;
// Wasser im Becken: als Strahl oder Film abwärts, rund als Wellen um die Mitte. swirl dreht sie zum Strudel.

uniform bool circle = false;
uniform float swirl = 0.0;
instance uniform float strength = 0.0;

void fragment() {
	vec2 at = (UV - 0.5) * 2.0;
	float shine;
	float shape;
	if (circle) {
		float r = length(at);
		shine = 0.5 + 0.5 * sin(r * 22.0 - TIME * 16.0 + atan(at.y, at.x) * swirl);
		shape = smoothstep(1.0, 0.75, r) * (0.3 + 0.5 * shine);
	} else {
		shine = 0.5 + 0.5 * sin(UV.y * 34.0 - TIME * 32.0 + sin(UV.x * 19.0) * 2.0);
		shape = smoothstep(1.0, 0.7, abs(at.x)) * smoothstep(1.0, 0.85, abs(at.y)) * (0.35 + 0.3 * shine);
	}
	ALBEDO = mix(vec3(0.55, 0.68, 0.72), vec3(0.95), shine);
	ROUGHNESS = 0.08;
	ALPHA = shape * strength;
}
