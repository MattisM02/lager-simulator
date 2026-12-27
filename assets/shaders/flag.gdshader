shader_type spatial;
render_mode cull_disabled;
// Hochformat-Fahne am Mast: links fest, nach rechts immer mehr Wellen. Mit Firmenzeichen.

uniform vec3 cloth : source_color = vec3(0.03, 0.16, 0.42);
uniform vec3 mark : source_color = vec3(0.95, 0.95, 0.93);
uniform vec3 stripe : source_color = vec3(1.0, 0.72, 0.03);
uniform float offset = 0.0;

float wave(vec2 uv, float time) {
	float gust = 0.75 + 0.25 * sin(time * 0.6 + offset);
	return uv.x * gust * (0.16 * sin(uv.x * 5.0 - time * 4.2 + uv.y * 2.0) + 0.05 * sin(uv.x * 11.0 - time * 7.3 + uv.y * 5.0));
}

void vertex() {
	float time = TIME + offset * 3.0;
	float here = wave(UV, time);
	float slope_x = (wave(UV + vec2(0.02, 0.0), time) - here) / (0.02 * 1.3);
	float slope_y = (wave(UV + vec2(0.0, 0.02), time) - here) / (0.02 * 3.4);
	VERTEX.z += here;
	VERTEX.x -= 0.06 * UV.x;
	NORMAL = normalize(vec3(-slope_x, slope_y, 1.0));
}

float bar(vec2 at, vec2 middle, vec2 half_size) {
	vec2 away = abs(at - middle) - half_size;
	return max(away.x, away.y);
}

void fragment() {
	// Von beiden Seiten lesbar
	vec2 at = vec2((FRONT_FACING ? UV.x : 1.0 - UV.x) * 1.3, UV.y * 3.4);
	vec2 letter = at - vec2(0.65, 1.05);
	float n = min(bar(letter, vec2(-0.3, 0.0), vec2(0.08, 0.42)), bar(letter, vec2(0.3, 0.0), vec2(0.08, 0.42)));
	float slant = abs(letter.x * 0.84 - letter.y * 0.6) - 0.075;
	n = min(n, max(slant, bar(letter, vec2(0.0), vec2(0.38, 0.42))));
	float soft = max(fwidth(at.y), 0.004);
	vec3 color = mix(cloth, mark, 1.0 - smoothstep(-soft, soft, n));
	float band = bar(at, vec2(0.65, 2.75), vec2(2.0, 0.13));
	color = mix(color, stripe, 1.0 - smoothstep(-soft, soft, band));
	ALBEDO = color;
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
	BACKLIGHT = color * 0.5;
}
