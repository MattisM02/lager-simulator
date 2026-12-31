shader_type spatial;
// Lack am Regalstahl: Unten schrammen Gabeln daran, an den Holmen Paletten. Dort liegt Grundierung oder Stahl frei.

#include "res://assets/shaders/wear.gdshaderinc"

/** Grafikstufe: 2 hoch, 1 mittel, 0 niedrig. */
global uniform float detail;
uniform sampler2D chips : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 color : source_color = vec3(0.05, 0.1, 0.45);
/** Wie stark die Holme leiden, 0 für Teile, die nur unten etwas abbekommen. */
uniform float beams = 1.0;
/** Farbe der Fahrzeuge, die hängen bleibt. */
uniform vec3 smear : source_color = vec3(1.0, 0.64, 0.02);

varying vec3 spot;
varying vec3 side;
varying float salt;
varying float up;

void vertex() {
	spot = VERTEX;
	side = abs(NORMAL);
	up = NORMAL.y;
	salt = fract(dot(MODEL_MATRIX[3].xz, vec2(0.37, 0.71)));
}

void fragment() {
	// Auf jeder Seite des Stahls von vorn aufgelegt, je Regal an anderer Stelle.
	vec2 uv = side.y > 0.6 ? spot.xz : vec2(side.x > side.z ? spot.z : spot.x, spot.y);
	float rough = texture(chips, uv * 0.55 + salt * 7.0).r;
	float fine = texture(chips, uv * vec2(2.7, 1.6) + salt * 3.0).r;
	float scar = rough * 0.35 + fine * 0.65;
	float low = 1.0 - smoothstep(0.5, 2.6, spot.y);
	float under = 1.0 - smoothstep(0.0, 0.13, min(abs(spot.y - 1.97), abs(spot.y - 3.97)));
	// Nur Holme liegen weit genug zwischen den Ständern.
	float beam = under * beams * smoothstep(1.4, 1.34, abs(spot.x));
	float hit = 1.0 - COLOR.r;
	// Bei 0.6 wie früher, darüber mehr.
	// Punktfarbe Grün: 0 fabrikneu, halb leicht, 1 mittel.
	float used = min(COLOR.g * 2.0, 1.0);
	float medium = max(COLOR.g * 2.0 - 1.0, 0.0);
	float wear_level = mix(wear_stages.x, wear_stages.y, medium);
	float dirt_level = mix(dirt_stages.x, dirt_stages.y, medium);
	float worn = wear_level / 0.6 * used;
	float need = 0.682 - worn * max(0.165 * low, 0.16 * beam) - 0.29 * hit - 0.04 * (worn - 1.0);
	float bare = smoothstep(need, need + 0.02, scar);
	// Rund um jede Schramme ist der Lack schon stumpf.
	float dull = smoothstep(need - 0.09, need, scar);
	vec3 steel = mix(vec3(0.24, 0.225, 0.21), vec3(0.5, 0.5, 0.5), fine);
	vec3 paint = color * mix(0.7, 0.98, rough) * (1.0 - 0.18 * dull);
	// Staub und Gummiabrieb am Fuß
	paint = mix(paint, vec3(0.16, 0.155, 0.15), 0.35 * used * (1.0 - smoothstep(0.0, 0.35, spot.y)) * rough);
	// An Dellen bleiben lange Wischer von Gummi und gelbem Lack zurück.
	float wipe = texture(chips, uv * vec2(0.8, 5.0) + salt).r;
	float knee = low * step(spot.y, 1.5) * wear_level * used;
	float black = max(smoothstep(0.52, 0.6, wipe) * knee, smoothstep(0.4, 0.5, wipe) * hit) * 0.75;
	float yellow = smoothstep(0.48, 0.52, texture(chips, uv * vec2(1.1, 7.0) + 0.6 + salt).r) * min(hit * 2.5, 1.0) * 0.8;
	vec3 result = mix(paint, steel, bare);
	result = mix(result, vec3(0.02), black);
	result = mix(result, smear * 0.7, yellow);
	// Oben auf Holmen und Riegeln liegt Staub.
	float dust = smoothstep(0.7, 0.95, up) * dirt_level * used * (0.35 + rough);
	result = mix(result, vec3(0.3, 0.28, 0.25), dust * 0.6);
	ALBEDO = result;
	// Abgeplatzter Lack hat eine Kante, und pulverbeschichteter Stahl ist nie ganz glatt.
	float pixel = max(length(fwidth(spot)), 0.00001);
	float near = 1.0 - smoothstep(0.0015, 0.006, pixel);
	if (detail > 0.5 && near > 0.0) {
		NORMAL = dented(NORMAL, VERTEX, (rough * 0.003 + fine * 0.0012 - bare * 0.0007) * near);
	}
	METALLIC = bare * 0.7 * (1.0 - max(black, yellow));
	ROUGHNESS = mix(mix(mix(0.26 + 0.2 * fine, 0.55, dull), 0.45, bare), 0.85, max(black, dust));
}
