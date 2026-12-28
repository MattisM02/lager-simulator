shader_type spatial;
// Lack am Regalstahl: Unten schrammen Gabeln daran, an den Holmen Paletten. Dort liegt Grundierung oder Stahl frei.

uniform sampler2D chips : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 color : source_color = vec3(0.05, 0.1, 0.45);
/** Wie stark die Holme leiden, 0 für Teile, die nur unten etwas abbekommen. */
uniform float beams = 1.0;
uniform float worn = 1.0;

varying vec3 spot;
varying vec3 side;
varying float salt;

void vertex() {
	spot = VERTEX;
	side = abs(NORMAL);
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
	float need = 0.682 - worn * max(0.165 * low, 0.16 * beam);
	float bare = smoothstep(need, need + 0.02, scar);
	// Rund um jede Schramme ist der Lack schon stumpf.
	float dull = smoothstep(need - 0.09, need, scar);
	vec3 steel = mix(vec3(0.24, 0.225, 0.21), vec3(0.5, 0.5, 0.5), fine);
	vec3 paint = color * mix(0.7, 0.98, rough) * (1.0 - 0.18 * dull);
	// Staub und Gummiabrieb am Fuß
	paint = mix(paint, vec3(0.16, 0.155, 0.15), 0.35 * (1.0 - smoothstep(0.0, 0.35, spot.y)) * rough);
	ALBEDO = mix(paint, steel, bare);
	METALLIC = bare * 0.7;
	ROUGHNESS = mix(mix(0.34, 0.55, dull), 0.45, bare);
}
