shader_type spatial;
render_mode unshaded, blend_mul, cull_front, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Licht aus: ein Kasten um den Raum, der alles abdunkelt, was in ihm liegt. Himmel und Nachbarräume scheinen sonst durch die Wände herein.

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 tint : source_color = vec3(0.44, 0.48, 0.57);
uniform vec3 low;
uniform vec3 high;

void fragment() {
	vec4 at = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_texture, SCREEN_UV).r, 1.0);
	vec3 world = (INV_VIEW_MATRIX * vec4(at.xyz / at.w, 1.0)).xyz;
	vec3 inside = step(low, world) * step(world, high);
	ALBEDO = mix(vec3(1.0), tint, inside.x * inside.y * inside.z);
}
