shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, shadows_disabled;
// Glassplitter am Boden: winzige Flächen, die je nach Blickwinkel aufblitzen.

instance uniform vec3 glass : source_color = vec3(1.0);
/** Was noch liegt, 0 bis 1 */
instance uniform float left = 1.0;
varying vec2 spot;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float dice(vec2 cell, uint salt) {
	uvec2 at = uvec2(ivec2(cell) + 65536);
	uint mixed = at.x * 1597334677u ^ at.y * 3812015801u ^ salt * 2654435761u;
	mixed = (mixed ^ (mixed >> 15u)) * 2246822519u;
	return float((mixed ^ (mixed >> 13u)) & 65535u) / 65535.0;
}

void fragment() {
	const float CELL = 0.011;
	vec2 cell = floor(spot / CELL);
	vec2 off = fract(spot / CELL) - vec2(0.25 + 0.5 * dice(cell, 1u), 0.25 + 0.5 * dice(cell, 2u));
	float away = length(UV - 0.5) * 2.0;
	float there = step(dice(cell, 3u), 0.24 * left * pow(max(1.0 - away, 0.0), 1.3));
	// Schmaler, gedrehter Splitter
	float turn = dice(cell, 4u) * 6.283;
	off = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * off;
	float soft = clamp(fwidth(spot.x) / CELL, 0.05, 1.0);
	float size = 0.06 + 0.16 * dice(cell, 5u);
	float fleck = (1.0 - smoothstep(size, size + soft, abs(off.x) + abs(off.y) * 2.2)) / (1.0 + 2.0 * soft);
	vec3 view = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	vec3 tilt = normalize(vec3(dice(cell, 6u) - 0.5, 0.45, dice(cell, 7u) - 0.5));
	float flash = pow(max(dot(tilt, normalize(view + vec3(0.1, 1.0, 0.1))), 0.0), 60.0);
	ALBEDO = mix(vec3(0.8, 0.9, 0.88), glass / max(max(glass.r, max(glass.g, glass.b)), 0.05), 0.3) * there * fleck * (0.16 + 1.6 * flash);
}
