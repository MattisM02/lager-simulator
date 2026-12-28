shader_type sky;
// Derselbe Himmel für alle Standorte: umgefärbt je Tageszeit, nachts mit Sternen.

uniform sampler2D panorama : source_color, filter_linear, repeat_enable;
uniform vec3 tint = vec3(0.9);
// 1 = die warmen Farben der Aufnahme bleiben, 0 = nur ihre Helligkeit zählt.
uniform float warmth = 1.0;
uniform float stars = 0.0;
global uniform float rain;

float hash(vec3 p) {
	p = fract(p * 0.3183 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void sky() {
	vec3 color = textureLod(panorama, SKY_COORDS, 0.0).rgb;
	// Die Sonne der Aufnahme ist hundertfach heller als der Himmel; ohne Wärme wäre sie ein weißes Loch.
	vec3 plain = vec3(min(dot(color, vec3(0.3, 0.5, 0.2)), 1.2));
	color = mix(plain, color, warmth) * tint;
	if (stars > 0.0 && EYEDIR.y > 0.02 && !AT_CUBEMAP_PASS) {
		vec3 cell = EYEDIR * 160.0;
		float chance = hash(floor(cell));
		float point = smoothstep(0.35, 0.05, length(fract(cell) - 0.5));
		color += vec3(0.8, 0.88, 1.0) * point * step(0.994, chance) * stars * smoothstep(0.02, 0.3, EYEDIR.y) * (0.3 + 0.7 * fract(chance * 931.0));
	}
	// Die Wolkendecke schluckt die hellen Stellen und ist zum Horizont hin etwas lichter.
	vec3 cloud = vec3(0.86, 0.94, 1.03) * mix(0.42, 0.27, smoothstep(0.0, 0.5, EYEDIR.y));
	cloud *= (0.75 + 0.25 * min(plain.r, 1.0)) * clamp(dot(tint, vec3(0.4)), 0.0, 1.0);
	// Von der Sonne bleibt nur ein heller Schimmer.
	color = mix(color, min(color, vec3(1.3)), smoothstep(0.0, 0.6, rain));
	COLOR = mix(color, cloud, rain * 0.88);
}
