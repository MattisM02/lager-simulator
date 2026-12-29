shader_type sky;
// Derselbe Himmel für alle Standorte: umgefärbt je Tageszeit, nachts mit Sternen.

uniform sampler2D panorama : source_color, filter_linear, repeat_enable;
uniform vec3 tint = vec3(0.9);
// 1 = die warmen Farben der Aufnahme bleiben, 0 = nur ihre Helligkeit zählt.
uniform float warmth = 1.0;
uniform float stars = 0.0;
global uniform float rain;
global uniform float clouds;
// Tageszeit, siehe daylight.gd: Faktor auf die Farbe, im letzten Wert auf die Wärme.
global uniform vec4 day_sky;
// Farbe des Dunstes (linear), siehe Site.set_haze.
global uniform vec4 haze;
// Höhe über dem Horizont, ab der die Aufnahme ganz zu sehen ist, und Tiefe, ab der nur noch Dunst liegt.
uniform float haze_top = 0.06;
uniform float haze_bottom = -0.03;

float hash(vec3 p) {
	p = fract(p * 0.3183 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void sky() {
	vec3 color = textureLod(panorama, SKY_COORDS, 0.0).rgb;
	// Die Sonne der Aufnahme ist hundertfach heller als der Himmel; ohne Wärme wäre sie ein weißes Loch.
	vec3 plain = vec3(min(dot(color, vec3(0.3, 0.5, 0.2)), 1.2));
	vec3 hue = tint * day_sky.rgb;
	float cover = max(rain, clouds);
	color = mix(plain, color, warmth * day_sky.a) * hue;
	if (stars > 0.0 && EYEDIR.y > 0.02 && !AT_CUBEMAP_PASS) {
		vec3 cell = EYEDIR * 160.0;
		float chance = hash(floor(cell));
		float point = smoothstep(0.35, 0.05, length(fract(cell) - 0.5));
		color += vec3(0.8, 0.88, 1.0) * point * step(0.994, chance) * stars * smoothstep(0.02, 0.3, EYEDIR.y) * (0.3 + 0.7 * fract(chance * 931.0));
	}
	// Die Wolkendecke schluckt die hellen Stellen und ist zum Horizont hin etwas lichter.
	vec3 cloud = vec3(0.86, 0.94, 1.03) * mix(0.42, 0.27, smoothstep(0.0, 0.5, EYEDIR.y));
	cloud *= (0.75 + 0.25 * min(plain.r, 1.0)) * clamp(dot(hue, vec3(0.4)), 0.0, 1.0) * mix(1.75, 1.0, rain);
	// Von der Sonne bleibt nur ein heller Schimmer.
	color = mix(color, min(color, vec3(1.3)), smoothstep(0.0, 0.6, cover));
	COLOR = mix(color, cloud, cover * 0.88);
	// Unter dem Horizont liegt in der Aufnahme fremder Boden. Vom Luftbild aus schaut man dorthin,
	// darum geht er in denselben Dunst über wie die Wiese an ihrem Rand.
	if (!AT_CUBEMAP_PASS) {
		COLOR = mix(COLOR, haze.rgb, 1.0 - smoothstep(haze_bottom, haze_top, EYEDIR.y));
	}
}
