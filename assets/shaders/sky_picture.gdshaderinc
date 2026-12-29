// Himmel und Landschaft aus einer Aufnahme, getrennt mit tools/split_sky.py: Sonne und Wolken wandern mit der
// Tageszeit, Kran, Bäume und Häuser stehen fest.

uniform sampler2D panorama : source_color, filter_linear, repeat_enable;
uniform sampler2D land : source_color, filter_linear, repeat_enable;
/** Schräge der Strahlen und Drehung des Himmels zur Tageszeit, siehe daylight.gd */
global uniform vec2 day_lean;

// Streifen der Landschaft in der Aufnahme, TOP und BOTTOM in split_sky.py.
const vec2 LAND = vec2(0.375, 0.5);
const float LAND_ROWS = 128.0;

vec3 sky_picture(vec2 spot) {
	if (spot.y > LAND.y) {
		return textureLod(panorama, spot, 0.0).rgb;
	}
	vec3 color = textureLod(panorama, vec2(fract(spot.x + day_lean.y / TAU), spot.y), 0.0).rgb;
	if (spot.y > LAND.x) {
		float row = clamp((spot.y - LAND.x) / (LAND.y - LAND.x), 0.5 / LAND_ROWS, 1.0 - 0.5 / LAND_ROWS);
		vec4 ground = textureLod(land, vec2(spot.x, row), 0.0);
		color = mix(color, ground.rgb, ground.a);
	}
	return color;
}
