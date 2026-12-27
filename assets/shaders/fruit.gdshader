shader_type spatial;
// Obst in der Kiste: Jede Frucht hat ihre eigene Reife, unten in der Kiste wird es dunkel.

uniform vec3 color : source_color;
uniform vec3 ripe : source_color;
uniform vec2 cell = vec2(0.086);
uniform vec2 origin = vec2(0.172, 0.258);
uniform float shine = 0.35;
// Wie weit die Frucht um den Stiel herum grüngelb bleibt.
uniform float crown = 0.0;
uniform sampler2D spots : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 at;

float random(vec2 id) {
	return fract(sin(dot(id, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec2 id = floor((at.xz + origin) / cell);
	float own = random(id);
	float spot = texture(spots, at.xz * 5.0 + vec2(own * 7.0, at.y * 5.0)).r;
	vec3 skin = mix(color, ripe, smoothstep(0.45, 1.05, own * 0.7 + spot * 0.55));
	float from_stem = length(fract((at.xz + origin) / cell) - 0.5) + (spot - 0.5) * 0.25;
	skin = mix(skin, vec3(0.5, 0.45, 0.07), crown * (1.0 - smoothstep(0.06, 0.2 + 0.2 * own, from_stem)));
	skin *= 0.82 + 0.3 * random(id + 3.0);
	ALBEDO = skin * mix(0.18, 1.0, smoothstep(0.12, 0.195, at.y));
	ROUGHNESS = shine + spot * 0.18;
	SPECULAR = 0.45;
}
