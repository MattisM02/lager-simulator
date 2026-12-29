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
	// Schaum: weiche Inseln aus Blasen, dicht in der Mitte, zum Rand hin nur noch einzelne
	float foam = 0.0;
	vec2 near = vec2(1.0);
	if (here.g > 0.02) {
		near = bubble(spot * 170.0);
		vec2 tiny = bubble(spot * 380.0 + 9.0);
		float isles = soft_noise(at * 9.0) * 0.6 + soft_noise(at * 26.0 + 13.0) * 0.4;
		float reach = isles + 0.42 * here.g - 0.6;
		foam = smoothstep(-0.03, 0.1, reach - 0.3 * near.x * near.x - 0.12 * tiny.x);
		// Von nahem hat jede Blase einen dunkleren Rand, von weitem ist es eine helle Haut.
		float fine = 1.0 - smoothstep(0.002, 0.008, fwidth(spot.x) + fwidth(spot.y));
		color = mix(color, mix(vec3(0.5, 0.43, 0.29), tone.rgb, here.a) * mix(0.9, 1.08 - 0.36 * near.x * near.x - 0.16 * tiny.x, fine), foam);
		solid = mix(solid, mix(0.7, 0.95, smoothstep(0.0, 0.3, reach)), foam);
	}
	ALBEDO = color * solid;
	// Dünner Film liegt auf rauem Beton und spiegelt matter als die tiefe Mitte.
	float shallow = 1.0 - smoothstep(EDGE, 2.2, here.r);
	ROUGHNESS = mix(here.b + 0.14 + 0.2 * shallow, 0.55, foam);
	SPECULAR = mirror * mix(1.0, 0.5, max(foam, 0.6 * shallow));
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
