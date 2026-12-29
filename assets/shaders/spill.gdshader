shader_type spatial;
render_mode blend_premul_alpha, depth_draw_never, shadows_disabled;
// Was man auf einer Lache sieht, nicht durch sie hindurch: weicher Spiegel, trübe Flüssigkeit, Schaum.
// Das Einfärben des Bodens macht spill_tint.

#include "spill_shape.gdshaderinc"
/** Heller als das wird kein Glanzlicht einer Leuchte, sonst überstrahlt die nasse Kante. */
uniform float glare = 0.2;
/** Wie stark sich die Halle spiegelt. */
uniform float mirror = 0.22;
/** So viel vom Spiegelbild der Halle bleibt auf klarer Flüssigkeit übrig. */
uniform float haze = 0.35;
varying vec2 spot;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

/** x: Abstand zur Mitte der nächsten Blase, y: Zufall dieser Blase */
vec2 bubble(vec2 at) {
	vec2 cell = floor(at);
	vec2 best = vec2(2.0, 0.0);
	for (int i = 0; i < 9; i++) {
		vec2 side = cell + vec2(float(i % 3), float(i / 3)) - 1.0;
		float away = length(side + 0.15 + 0.7 * vec2(dice(side), dice(side + 57.0)) - at);
		best = away < best.x ? vec2(away, dice(side + 91.0)) : best;
	}
	return best;
}

void fragment() {
	vec2 at = fray(spot);
	vec4 here = shape(at);
	vec2 cover = covered(spot, here.r);
	float all = max(cover.x, cover.y);
	if (all < 0.004) {
		discard;
	}
	// Die Oberflächenspannung zieht die Kante rund, dahinter liegt der Spiegel flach.
	vec2 rise = vec2(shape(at + vec2(0.012, 0.0)).r - here.r, shape(at + vec2(0.0, 0.012)).r - here.r);
	float brink = 1.0 - smoothstep(EDGE, EDGE + 1.3, here.r);
	vec3 up = normalize(vec3(-rise.x * 0.28 * brink, 1.0, -rise.y * 0.28 * brink));
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	vec4 tone = texture(color_map, (at - origin) / map_size);
	// Trübes streut schon in dünner Schicht, Klares gar nicht.
	float solid = here.a * (1.0 - exp(-here.r * 1.5 * here.a * tone.a));
	solid = max(solid, here.a * 0.75 * cover.y);
	vec3 color = tone.rgb;
	// Trübes hat Tiefe: am Rand dünner und kühler, in der Mitte satt.
	float full = smoothstep(EDGE, 3.4, here.r);
	color *= mix(vec3(1.0), mix(vec3(0.76, 0.8, 0.86), vec3(1.0, 0.995, 0.98), full), here.a * cover.x);
	// Schaum: feine Blasen, durch die man die Flüssigkeit sieht. Er hängt am Rand und in dünnen Schlieren,
	// frisch auch um die Bruchstelle, und löst sich von selbst auf (Spills._settle_foam).
	float foam = 0.0;
	if (here.g > 0.015) {
		float veins = 1.0 - abs(soft_noise(at * 8.0) + 0.5 * soft_noise(at * 21.0 + 13.0) - 0.75) * 4.0;
		float lace = smoothstep(EDGE - 0.1, EDGE + 0.15, here.r) * (1.0 - smoothstep(EDGE + 0.2, EDGE + 1.1, here.r));
		float reach = here.g * here.g * 1.1 + here.g * (0.5 * veins + 1.0 * lace) - 0.36;
		float dense = smoothstep(0.0, 0.7, reach);
		vec2 big = bubble(spot * 260.0);
		float fine = 1.0 - smoothstep(0.0008, 0.0035, max(fwidth(spot.x), fwidth(spot.y)));
		// Jede Blase ist ein heller Ring um ein klares Loch, von weitem bleibt nur ein Schleier.
		float ring = smoothstep(0.12, 0.5, big.x) * (0.55 + 0.45 * big.y);
		foam = dense * mix(0.62, ring, 0.75 * fine) * cover.x * mix(1.0, 0.25, here.a);
		color = mix(color, mix(mix(tone.rgb, vec3(0.72, 0.62, 0.44), 0.75), tone.rgb, here.a), foam);
		solid = max(solid, foam * 0.72);
	}
	ALBEDO = color * solid;
	// Dünner Film liegt auf rauem Beton und spiegelt matter als die tiefe Mitte.
	float shallow = 1.0 - smoothstep(EDGE, 2.2, here.r);
	ROUGHNESS = mix(here.b + 0.14 + 0.2 * shallow, 0.55, foam);
	// Auf heller Flüssigkeit sieht man den Spiegel erst, wenn er kräftiger ist.
	SPECULAR = mirror * mix(1.0, 2.0, here.a) * mix(1.0, 0.5, max(foam, 0.6 * shallow));
	ALPHA = all * solid;
	// Helle Tore und Fenster spiegeln sich sonst so stark, dass dunkler Wein milchig wirkt.
	AO = mix(haze, 1.0, solid);
	// Der Spiegelglanz bleibt auch auf klarem Wasser voll erhalten.
	PREMUL_ALPHA_FACTOR = all;
}

void light() {
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
	float facing = clamp(dot(NORMAL, normalize(VIEW + LIGHT)), 0.0, 1.0);
	float narrow = 2.0 / max(pow(ROUGHNESS, 4.0), 0.0005) - 2.0;
	// Der hellste Glanz zählt, nicht die Summe aller Lampen, und er läuft weich gegen seine Grenze.
	float shine = pow(facing, max(narrow, 1.0)) * 0.6;
	SPECULAR_LIGHT = max(SPECULAR_LIGHT, shine / (1.0 + shine) * glare * ATTENUATION * min(LIGHT_COLOR, vec3(PI)) / PI);
}
