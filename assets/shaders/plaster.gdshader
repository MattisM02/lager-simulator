shader_type spatial;
render_mode depth_draw_always;
// Gestrichener Putz im Flur und in den Räumen am Eingang: Sockelleiste, abwaschbarer Anstrich bis Schulterhöhe,
// darüber heller Putz. Wo man vorbeistreift, ist er speckig, wo Wagen anstoßen, geschrammt und abgeplatzt.

#include "res://assets/shaders/wear.gdshaderinc"

uniform sampler2D stains : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(0.88, 0.86, 0.79);
uniform vec3 dado : source_color = vec3(0.4, 0.51, 0.54);
uniform vec3 under : source_color = vec3(0.72, 0.69, 0.62);
/** Fußboden, und wie hoch der farbige Anstrich darüber reicht; 0 = keiner. */
uniform float ground = 1.0;
uniform float painted = 1.15;
uniform float top = 3.6;
// 1 = benutzt wie im Flur, 0 = frisch gestrichen
uniform float used : hint_range(0.0, 1.0) = 1.0;

varying vec3 at;
varying vec3 out_normal;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float dice(vec2 cell) {
	return fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(dice(cell), dice(cell + vec2(1.0, 0.0)), f.x), mix(dice(cell + vec2(0.0, 1.0)), dice(cell + 1.0), f.x), f.y);
}

/** Körnung vom Aufrollen der Farbe */
float grain(vec2 p) {
	return noise(p * 170.0) * 0.6 + noise(p * 61.0) * 0.4;
}

/** Je Feld höchstens ein Strich, fast waagerecht. */
float stroke(vec2 uv, vec2 size, float share, float wide, float pixel) {
	vec2 cell = floor(uv / size);
	float a = dice(cell);
	if (a > share) {
		return 0.0;
	}
	vec2 p = (uv / size - cell - 0.5) * size;
	float turn = (dice(cell + 9.1) - 0.5) * 0.24;
	float off = abs(p.y - (dice(cell + 4.7) - 0.5) * size.y * 0.7 - p.x * turn);
	float reach = size.x * mix(0.12, 0.46, dice(cell + 2.3));
	return (1.0 - smoothstep(wide, wide + pixel, off)) * min(1.0, wide * 2.0 / pixel) * (1.0 - smoothstep(reach * 0.7, reach, abs(p.x)));
}

void fragment() {
	float worn = wear_at(at.xz, 2.4);
	float wear_level = mix(wear_stages.x, wear_stages.y, worn) * used;
	float dirt_level = mix(dirt_stages.x, dirt_stages.y, worn) * used;
	vec2 uv = abs(out_normal.y) > 0.5 ? at.xz : vec2(abs(out_normal.x) > 0.5 ? at.z : at.x, at.y);
	float high = at.y - ground;
	float pixel = max(length(fwidth(uv)), 0.00001);
	float cloud = texture(stains, uv * 0.13 + 0.2).r;
	float fine = texture(stains, uv * 0.8 + 0.6).r;
	float runs = texture(stains, uv * vec2(1.4, 0.09) + 0.7).r;

	// Der Streifen ist mit Klebeband gezogen und trotzdem nicht ganz gerade.
	float edge = painted + (noise(uv * vec2(1.7, 0.0) + 3.0) - 0.5) * 0.008;
	float is_dado = (1.0 - smoothstep(edge - pixel * 0.5, edge + pixel * 0.5, high)) * step(0.001, painted);
	vec3 color = mix(tint, dado, is_dado);
	color *= 0.95 + 0.1 * cloud * 2.0 * 0.5 + (noise(uv * 1.1) - 0.5) * 0.035;

	// Rempler von Wagen und Kisten: dunkler Gummi und helle Kratzer zwischen Knie und Hüfte.
	float knock = smoothstep(0.1, 0.22, high) * (1.0 - smoothstep(0.75, 1.15, high));
	float rubber = max(stroke(uv, vec2(0.9, 0.17), 0.9 * wear_level * knock, 0.0045, pixel), stroke(uv + 5.7, vec2(0.45, 0.11), 0.8 * wear_level * knock, 0.0022, pixel));
	float cut = stroke(uv + 11.3, vec2(0.6, 0.13), 0.8 * wear_level * knock, 0.0014, pixel);
	// Abgeplatzt bis auf den Putz, kleine Stellen mit hartem Rand
	float chip_need = 0.875 + 0.08 * (1.0 - used) - 0.13 * wear_level * (0.35 + knock);
	float chip = smoothstep(chip_need, chip_need + 0.02, noise(uv * 6.3) * 0.62 + noise(uv * 23.0) * 0.38);
	color = mix(color, under, max(chip, cut * 0.7));
	color = mix(color, vec3(0.035), rubber * 0.62 * (0.4 + fine));

	// Unten Wischwasser und Schuhspitzen, auf Handhöhe speckig, oben Staub in den Ecken, Läufer dazwischen.
	float dirt = (1.0 - smoothstep(0.05, 0.42, high + (cloud - 0.45) * 0.4)) * 0.75;
	dirt += smoothstep(0.35, 0.0, abs(high - 1.2)) * smoothstep(0.4, 0.62, texture(stains, uv * 0.31 + 0.9).r) * 0.75;
	dirt += smoothstep(0.45, 0.63, runs) * smoothstep(0.7, 2.2, high) * 0.35;
	dirt += smoothstep(top - ground - 0.5, top - ground, high + cloud * 0.3) * 0.3;
	dirt = clamp(dirt * (0.35 + dirt_level), 0.0, 0.8);
	color = mix(color, color * vec3(0.5, 0.46, 0.39), dirt);

	// Sockelleiste aus Gummi
	float skirting = (1.0 - smoothstep(0.075, 0.075 + pixel, high)) * step(-0.002, high);
	color = mix(color, vec3(0.055, 0.058, 0.062) * (0.8 + fine), skirting);

	float near = 1.0 - smoothstep(0.0012, 0.006, pixel);
	if (near > 0.0) {
		const float STEP = 0.0016;
		vec2 slope = vec2(grain(uv + vec2(STEP, 0.0)), grain(uv + vec2(0.0, STEP))) - grain(uv);
		slope *= near * (1.0 - skirting) * mix(0.55, 0.32, is_dado);
		vec3 along = abs(out_normal.y) > 0.5 ? vec3(1.0, 0.0, 0.0) : abs(out_normal.x) > 0.5 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
		vec3 up = abs(out_normal.y) > 0.5 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
		NORMAL = normalize((VIEW_MATRIX * vec4(out_normal - along * slope.x - up * slope.y, 0.0)).xyz);
	}
	ALBEDO = color;
	ROUGHNESS = mix(mix(0.92, 0.5 + 0.2 * fine, is_dado), 0.9, max(chip, dirt * 0.6));
	SPECULAR = 0.35;
}
