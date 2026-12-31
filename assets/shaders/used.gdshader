shader_type spatial;
render_mode depth_draw_always;
// Gebrauchte Oberfläche für Lack, Kunststoff, Beton und Holz (siehe Wear): Kanten sind blank, unten sitzen
// Schrammen und Gummiabrieb, oben liegt Staub. Ein Blick von vorn je Seite statt drei wie bei Geo.textured.

#include "res://assets/shaders/wear.gdshaderinc"

uniform sampler2D skin : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stains : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 color : source_color = vec3(1.0);
/** Wiederholungen der Textur je Meter. */
uniform float grain = 0.9;
uniform float rough = 0.6;
uniform float metal = 0.0;
/** Klarlack */
uniform float coat = 0.0;
/** Wie stark man Schrammen und Beulen im Glanz sieht, 0 = völlig eben. */
uniform float relief = 1.0;
uniform float glow = 0.0;
/** Was unter dem Lack zum Vorschein kommt. */
uniform vec3 bare : source_color = vec3(0.6, 0.6, 0.6);
uniform float bare_metal = 0.7;
/** Bis zu dieser Höhe stößt etwas an. */
uniform float reach = 1.6;
/** Wie leicht die Fläche abplatzt und wie viel Schmutz sie annimmt. */
uniform float tender = 1.0;
uniform float soil = 1.0;
/** Gummiabrieb */
uniform float rubber = 1.0;
/** Strecke auf der z-Achse, über die der Lack zur Spitze hin ganz verschwindet, etwa bei Gabeln. */
uniform vec2 rubbed = vec2(0.0);
/** Grafikstufe: 2 hoch, 1 mittel, 0 niedrig. */
global uniform float detail;
/** Damit gleiche Teile verschieden aussehen. */
uniform float salt = 0.0;

/** Abnutzung: 0 leicht, 1 mittel, -1 je nach Ort in der Halle, -2 von Stelle zu Stelle am Ding selbst. */
uniform float level = -1.0;

varying vec3 spot;
varying vec2 place;
varying vec3 shape;

void vertex() {
	spot = VERTEX;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	shape = NORMAL;
}

float dice(vec2 cell) {
	return fract(sin(dot(cell + salt, vec2(12.9898, 78.233))) * 43758.5453);
}

/** Einzelne Kratzer: je Feld höchstens einer, dünn und fast waagerecht. */
float scratch(vec2 uv, float size, float share, float pixel) {
	vec2 cell = floor(uv / size);
	float a = dice(cell);
	if (a > share) {
		return 0.0;
	}
	float b = dice(cell + 17.3);
	vec2 at = (uv / size - cell - 0.5) * size;
	float turn = (b - 0.5) * 1.2;
	vec2 way = vec2(cos(turn), sin(turn));
	float along = dot(at, way);
	float off = abs(dot(at, vec2(-way.y, way.x)) - (dice(cell + 41.7) - 0.5) * size * 0.4 + sin(along * 11.0 + b * 6.0) * 0.02 * size);
	float wide = mix(0.0008, 0.0032, pow(fract(b * 37.0), 2.0));
	return (1.0 - smoothstep(wide, wide + pixel, off)) * min(1.0, wide * 2.0 / pixel) * (1.0 - smoothstep(size * 0.15, size * 0.45, abs(along)));
}

void fragment() {
	float worn = level >= 0.0 ? level : level > -1.5 ? wear_at(place, 2.2) : wear_at(spot.xz, 0.35);
	float wear_level = mix(wear_stages.x, wear_stages.y, worn);
	float dirt_level = mix(dirt_stages.x, dirt_stages.y, worn);
	vec3 side = abs(shape);
	vec2 uv = side.y > max(side.x, side.z) ? spot.xz : vec2(side.x > side.z ? spot.z : spot.x, spot.y);
	float pixel = max(length(fwidth(spot)), 0.00001);
	// Je enger die Rundung, desto eher ist der Lack dort durch. Aus der Ferne verschwimmt das.
	float edge = smoothstep(5.0, 34.0, length(fwidth(normalize(shape))) / pixel) * (1.0 - smoothstep(0.006, 0.03, pixel));
	float hit = 1.0 - COLOR.r;
	float low = 1.0 - smoothstep(reach * 0.35, reach + 0.001, spot.y);

	vec3 base = color * texture(skin, uv * grain + salt).rgb;
	float cloud = texture(stains, uv * 0.55 + salt * 7.0).r;
	float fine = texture(stains, uv * vec2(2.7, 1.7) + salt * 3.0).r;
	float smear = texture(stains, uv * vec2(0.3, 3.6) + salt).r;
	float runs = texture(stains, uv * vec2(1.9, 0.14) + 0.3).r;

	float scar = cloud * 0.35 + fine * 0.65;
	float need = 0.72 - wear_level * tender * (0.19 * low + 0.33 * edge + 0.36 * hit);
	need = mix(need, 0.2, rubbed.y == rubbed.x ? 0.0 : wear_level * smoothstep(rubbed.x, rubbed.y, spot.z));
	float open = smoothstep(need, need + 0.025, scar);
	open *= smoothstep(0.0, 0.15, wear_level);
	float dull = smoothstep(need - 0.1, need, scar);
	float lines = max(scratch(uv, 0.15, 0.9 * wear_level * mix(0.25, 1.0, low), pixel),
			scratch(uv + 3.3, 0.42, 1.2 * wear_level * mix(0.2, 1.0, low), pixel)) * min(tender, 1.0);
	open = max(open, lines * mix(0.35, 0.95, fine * 1.4));

	// Gummi und Schmutz unten, Läufer an Wänden, Staub auf allem, was nach oben zeigt.
	float black = low * smoothstep(0.46, 0.56, smear) * smoothstep(0.36, 0.5, cloud) * 1.1 * wear_level * rubber;
	float upward = smoothstep(0.55, 0.9, shape.y);
	float grime = low * smoothstep(0.32, 0.56, cloud) * 0.8 + (1.0 - side.y) * smoothstep(0.42, 0.6, runs) * 0.6 + (1.0 - upward) * max(cloud - 0.36, 0.0) * 1.6;
	grime = clamp(grime * dirt_level * soil, 0.0, 0.85);
	float dust = upward * dirt_level * soil * mix(0.2, 1.0, smoothstep(0.34, 0.56, cloud));

	vec3 metal_color = bare * mix(0.55, 1.05, fine);
	vec3 result = mix(base * (1.0 - 0.14 * dull * wear_level), metal_color, open);
	result = mix(result, vec3(0.018, 0.017, 0.016), black * (1.0 - 0.5 * open));
	result = mix(result, result * vec3(0.4, 0.37, 0.32), grime);
	result = mix(result, vec3(0.3, 0.28, 0.25), dust * 0.55);
	ALBEDO = result;
	METALLIC = mix(metal, bare_metal, open) * (1.0 - dust);
	ROUGHNESS = clamp(mix(mix(rough, 0.42, open), 0.92, max(max(dust, grime), dull * 0.3 * wear_level)), 0.05, 1.0);
	CLEARCOAT = coat * (1.0 - max(open, max(dust, grime)));
	CLEARCOAT_ROUGHNESS = 0.25 + 0.3 * wear_level * cloud;
	EMISSION = color * glow * (1.0 - 0.75 * grime);

	// Wo Lack fehlt, ist eine Kante, und keine Fläche ist ganz eben. Das sieht man im Glanz.
	float near = relief * (1.0 - smoothstep(0.0015, 0.006, pixel));
	if (detail > 0.5 && near > 0.0) {
		float height = (cloud * 0.004 + fine * 0.0012 + dot(base, vec3(0.33)) * 0.0008 - open * 0.0007) * near;
		NORMAL = dented(NORMAL, VERTEX, height);
	}
}
