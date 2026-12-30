shader_type spatial;
// Alle Handelsverpackungen (siehe PackModels): je Ware ein Bild mit ihren Aufdrucken, mal Punktfarbe. Unter 0 liegt kein Bild.
// Der Stoff steht in der Deckkraft der Punktfarbe: Pappe, Papier, Folie, Glas oder Blech.

#include "res://assets/shaders/wear.gdshaderinc"

uniform sampler2D prints : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D stains : repeat_enable, filter_linear_mipmap_anisotropic;
/** Wie stark Pappe beult und Folie knittert; 0 = glatt wie aus dem Katalog. */
uniform float buckle = 0.03;
// Was in einem Riss zum Vorschein kommt; Deckkraft 0: der dunkle Karton.
uniform vec4 inside : source_color = vec4(0.0);

varying vec3 spot;
varying vec3 shape;

void vertex() {
	spot = VERTEX;
	shape = NORMAL;
}

void fragment() {
	// Nur am Karton selbst festgemacht, sonst wandern die Spuren beim Tragen.
	float worn = wear_at(spot.xz + spot.y, 0.3);
	float wear_level = mix(wear_stages.x, wear_stages.y, worn);
	float dirt_level = mix(dirt_stages.x, dirt_stages.y, worn);
	vec3 side = abs(shape);
	vec2 uv = side.y > max(side.x, side.z) ? spot.xz : vec2(side.x > side.z ? spot.z : spot.x, spot.y);
	float board = step(0.9, COLOR.a);
	float film = step(0.5, COLOR.a) * step(COLOR.a, 0.7);
	float glass = step(0.3, COLOR.a) * step(COLOR.a, 0.5);
	float metal = step(COLOR.a, 0.3);

	float cloud = texture(stains, uv * 0.9).r;
	float fine = texture(stains, uv * vec2(3.1, 2.3)).r;
	vec3 base = mix(texture(prints, UV).rgb, vec3(1.0), step(UV.x, -0.5)) * COLOR.rgb;
	base *= mix(1.0, mix(0.86, 1.08, fine), board);

	// Kanten sind abgestoßen, dort scheint die helle Pappe durch. Aus der Ferne verschwimmt das.
	float pixel = max(length(fwidth(spot)), 0.00001);
	float edge = smoothstep(20.0, 90.0, length(fwidth(normalize(shape))) / pixel) * (1.0 - smoothstep(0.002, 0.01, pixel));
	float scar = cloud * 0.4 + fine * 0.6;
	float open = smoothstep(0.64, 0.68, scar + edge * 0.34 * wear_level) * wear_level * (board + 0.4 * film);
	base = mix(base, mix(vec3(0.42, 0.3, 0.19), base + 0.12, 0.4), open * 0.8);
	float grime = smoothstep(0.44, 0.66, cloud) * dirt_level * 0.3 * (1.0 - glass);
	base = mix(base, base * vec3(0.55, 0.5, 0.44), grime);
	float dust = smoothstep(0.7, 0.95, shape.y) * dirt_level * smoothstep(0.35, 0.6, cloud) * 0.18;
	base = mix(base, vec3(0.3, 0.28, 0.25), dust);

	// Pappe ist nie eben: flache Beulen und einzelne Knicke, Folie wirft engere Falten.
	vec2 way = uv * mix(0.6, 2.2, film) + 0.17;
	float here = textureLod(stains, way, 5.0).r;
	vec2 slope = vec2(textureLod(stains, way + vec2(0.03, 0.0), 5.0).r, textureLod(stains, way + vec2(0.0, 0.03), 5.0).r) - here;
	float strength = buckle * (board + 1.6 * film) * (0.6 + wear_level) * (1.0 - smoothstep(0.003, 0.02, pixel));
	vec3 lean = side.y > max(side.x, side.z) ? vec3(slope.x, 0.0, slope.y) : (side.x > side.z ? vec3(0.0, slope.y, slope.x) : vec3(slope.x, slope.y, 0.0));
	NORMAL = normalize(NORMAL - (VIEW_MATRIX * MODEL_MATRIX * vec4(lean, 0.0)).xyz * strength * 12.0);
	float crease = smoothstep(0.012, 0.0, abs(here - 0.47)) * smoothstep(0.52, 0.6, cloud) * board * wear_level;
	base *= 1.0 - 0.22 * crease;

	// Aufgerissen: UV2.x steigt zum Riss hin auf 1, UV2.y sagt, ob dunkles Inneres oder heller Inhalt herausschaut.
	float gash = UV2.x + (cloud - 0.5) * 0.35 + (fine - 0.5) * 0.3;
	float hole = smoothstep(0.66, 0.69, gash) * step(0.01, UV2.x);
	float frayed = smoothstep(0.5, 0.6, gash) * (1.0 - hole) * step(0.01, UV2.x);
	base = mix(base, mix(vec3(0.46, 0.35, 0.23) * (0.75 + 0.5 * fine), vec3(0.75), film), frayed * 0.85);
	vec3 bulk = mix(vec3(0.028, 0.02, 0.014), vec3(0.5, 0.43, 0.32) * (0.5 + fine), UV2.y);
	// Pappe und Holz bleiben auch im Riss Pappe und Holz.
	bulk = mix(bulk, mix(inside.rgb, vec3(0.42, 0.27, 0.14), board) * (0.75 + 0.5 * fine), inside.a);
	base = mix(base, bulk, hole);
	board *= 1.0 - hole;
	film *= 1.0 - hole;

	ALBEDO = base;
	METALLIC = metal * 0.85;
	ROUGHNESS = clamp(0.88 * board + mix(0.22, 0.4, fine) * film + 0.08 * glass + 0.34 * metal
			+ 0.6 * (1.0 - board - film - glass - metal) + grime * 0.4 + dust, 0.05, 1.0);
	// Folie knittert und spiegelt in Streifen.
	CLEARCOAT = film * smoothstep(0.4, 0.6, texture(stains, uv * vec2(6.0, 1.2)).r);
	CLEARCOAT_ROUGHNESS = 0.12;
}
