shader_type spatial;
// Geschliffener Hallenbeton: Kratzer nah, Flecken und Reifenspuren weit, Fugen alle 6 m.
// Jede Platte ist an einem anderen Tag gegossen, hat also ihren eigenen Ton und Glanz.

#include "res://assets/shaders/wear.gdshaderinc"

/** Bodenabschnitte in Metern */
const float PATCH = 4.0;

uniform sampler2D detail_diff : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D detail_nor : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D detail_arm : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stains : repeat_enable, filter_linear_mipmap_anisotropic;
/** 0 = stumpfer Beton, 1 = frisch versiegelt: dunkler, glatter, ohne Staub in den Kratzern. */
uniform float polish = 0.0;
// Unebenheiten im Glanz: Bögen vom Glätten, Ränder der Kehrmaschine, Wellen der Platte.
uniform float gloss_swirl = 0.03;
uniform float gloss_rims = 0.09;
uniform float waviness = 0.6;
/** Beschichtete Flächen (Mitte x, Mitte z, halbe Breite, halbe Länge), Breite 0 = keine. */
uniform vec4 inbound = vec4(0.0);
uniform vec4 outbound[3];
/** Südwand; Stützen stehen beiderseits alle column.y Meter ab column.z im Abstand column.x von der Mitte. */
// Halle: Westen, Norden, Osten, Süden
uniform vec4 hall = vec4(-40.0, -42.0, 24.0, 52.0);
// Fahrwege: Mitte und halbe Größe, erst quer, dann längs
uniform vec4 ways[2];
// Stützen: Versatz und Abstand in x, dasselbe in z
uniform vec4 columns = vec4(8.0, 24.0, -27.0, 18.0);
// Halbe Breite des Sockels
uniform float column_foot = 0.35;
uniform vec3 inbound_color : source_color = vec3(0.17, 0.33, 0.52);
uniform vec3 outbound_color : source_color = vec3(0.56, 0.27, 0.16);
uniform vec3 lane_color : source_color = vec3(0.24, 0.26, 0.29);
uniform vec3 tint : source_color = vec3(0.5, 0.49, 0.47);
/** Wie weit die Beschichtung abgefahren ist: 0 = neu, 1 = in den Fahrspuren bis auf den Beton. */
uniform float coat_wear : hint_range(0.0, 1.0) = 0.6;
/** Anteil der Felder mit Reifenspur und wie dunkel die kräftigste ist. */
uniform float skid_share : hint_range(0.0, 1.0) = 0.85;
uniform float skid_strength : hint_range(0.0, 1.0) = 0.75;

/** Gewischte Bahnen aus FloorCare: r sauber, g noch feucht. Das Feld beginnt bei (-24, -18). */
/** Kühlbereich: Mitte und halbe Größe, alles 0 = keiner da. */
uniform vec4 cool = vec4(0.0);
/** Wie feucht der Boden dort beschlägt. */
uniform float cool_damp = 0.75;
uniform sampler2D care : filter_linear, repeat_disable, hint_default_black;

/** Grafikstufe: 2 hoch, 1 mittel, 0 niedrig, siehe Game.set_quality(). */
global uniform float detail;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

float joint(float at) {
	float away = abs(fract(at / 6.0 + 0.5) - 0.5) * 6.0;
	float soft = max(fwidth(at), 0.004);
	return (1.0 - smoothstep(0.006, 0.006 + soft, away)) * clamp(0.012 / soft, 0.0, 1.0);
}

float plate(vec2 cell) {
	return fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
}

/** Schmutz, der sich zu beiden Seiten einer Fuge sammelt. */
float seam(float at) {
	return 1.0 - smoothstep(0.0, 0.3, abs(fract(at / 6.0 + 0.5) - 0.5) * 6.0);
}

/** Schwarze Bögen, wo Stapler eindrehen: je Feld höchstens einer, zwei Räder breit, mal kräftig, mal fast weg. */
float skids(vec2 spot, float side, float share) {
	vec2 cell = floor(spot / side);
	float dice = plate(cell + 1.0);
	vec2 middle = (cell + 0.5) * side - 2.1;
	float wear_level = mix(wear_stages.x, wear_stages.y, wear_at(middle, PATCH));
	if (plate(cell + 4.0) > share * (0.4 + wear_level)) {
		return 0.0;
	}
	vec2 inside = (fract(spot / side) - 0.5) * side;
	float bend = mix(2.2, 6.5, plate(cell + 8.0));
	vec2 out_way = vec2(cos(dice * 6.2832), sin(dice * 6.2832));
	vec2 from = inside - out_way * (bend - 0.4);
	float away = length(from);
	float soft = max(fwidth(inside.x) + fwidth(inside.y), 0.03);
	float near = abs(abs(away - bend) - 0.42);
	float wheel = (1.0 - smoothstep(0.04, 0.06 + soft, near)) * min(1.0, 0.1 / soft);
	// Das kurveninnere Rad radiert schwächer.
	wheel *= away > bend ? 1.0 : 0.45;
	wheel *= smoothstep(side * 0.5, side * 0.12, length(inside));
	return wheel * mix(0.35, 1.0, fract(dice * 7.0));
}

/** Tropfen und Pfützenränder: je Feld höchstens ein Fleck mit ausgefranstem Rand. */
float spill(vec2 spot, float side, float ragged) {
	vec2 cell = floor(spot / side);
	if (plate(cell + 21.0) > 0.45 * mix(dirt_stages.x, dirt_stages.y, wear_at((cell + 0.5) * side, PATCH))) {
		return 0.0;
	}
	vec2 at = (fract(spot / side) - 0.5) * side + (vec2(plate(cell + 31.0), plate(cell + 47.0)) - 0.5) * side * 0.5;
	float size = mix(0.05, 0.22, pow(plate(cell + 53.0), 2.0)) * side;
	return 1.0 - smoothstep(0.55, 1.0, length(at * vec2(1.0, mix(0.7, 1.5, plate(cell + 61.0)))) / size + (ragged - 0.43) * 3.0);
}

/** Paarige helle Schleifspuren abgesetzter Paletten. */
float drags(vec2 spot, float side) {
	vec2 cell = floor(spot / side);
	float dice = plate(cell + 71.0);
	if (dice > 0.6 * mix(wear_stages.x, wear_stages.y, wear_at((cell + 0.5) * side, PATCH))) {
		return 0.0;
	}
	float turn = plate(cell + 83.0) * 6.2832;
	vec2 at = (fract(spot / side) - 0.5) * side;
	vec2 way = vec2(cos(turn), sin(turn));
	float off = abs(abs(dot(at, vec2(-way.y, way.x))) - 0.33);
	float soft = max(fwidth(spot.x) + fwidth(spot.y), 0.01);
	return (1.0 - smoothstep(0.012, 0.012 + soft, off)) * min(1.0, 0.03 / soft) * (1.0 - smoothstep(side * 0.12, side * 0.42, abs(dot(at, way))));
}

/** 1 innerhalb der Fläche, am Rand so weich wie ein Bildpunkt. */
float field(vec4 area) {
	vec2 away = abs(world.xz - area.xy) - area.zw;
	float edge = max(away.x, away.y);
	float soft = max(fwidth(edge), 0.01);
	return (1.0 - smoothstep(-soft, soft, edge)) * step(0.001, area.z);
}

/** Abstand zu einer Fläche in Metern, darin 0. */
float reach(vec4 area) {
	return length(max(abs(world.xz - area.xy) - area.zw, 0.0));
}

void fragment() {
	float worn = wear_at(world.xz, PATCH);
	float wear_level = mix(wear_stages.x, wear_stages.y, worn);
	vec2 wiped = texture(care, (world.xz - hall.xy) / (hall.zw - hall.xy)).rg;
	float clean = smoothstep(0.2, 0.7, wiped.r) * wiped.r;
	float damp = smoothstep(0.0, 0.5, wiped.g);
	float dirt_level = mix(dirt_stages.x, dirt_stages.y, worn) * (1.0 - 0.85 * clean);
	vec2 uv = world.xz * 0.3;
	float scratches = dot(texture(detail_diff, uv).rgb, vec3(0.333)) / 0.095;
	float spots = texture(stains, world.xz * 0.07).r;
	float clouds = texture(stains, world.zx * 0.017 + 0.37).r;
	float tracks = texture(stains, vec2(world.x * 0.55, world.z * 0.025)).r;
	vec2 cross_way = abs(world.xz - ways[0].xy);
	vec2 long_way = abs(world.xz - ways[1].xy);
	float lane = max(step(cross_way.x, ways[0].z) * (1.0 - smoothstep(1.6, 3.2, cross_way.y)),
			step(long_way.y, ways[1].w) * (1.0 - smoothstep(1.6, 3.2, long_way.x)));
	float rubber = smoothstep(0.42, 0.62, tracks) * lane * 0.22;
	float gap = max(joint(world.x + 3.0), joint(world.z));
	// Die Beschichtung ist dort ab, wo viele Räder rollen und wo der Beton ohnehin fleckig ist.
	// Weicher Übergang: Lack reibt sich dünn, er blättert nicht in Flocken ab.
	float wear = coat_wear * smoothstep(0.38, 0.95, spots * 0.5 + clouds * 0.4 + min(scratches, 2.0) * 0.12);
	float ruts = 1.0 - smoothstep(0.12, 0.55, abs(abs(world.x) - 1.25));
	float to_lane = max(field(ways[0]), field(ways[1])) * (1.0 - wear * mix(0.55, 1.0, ruts)) * (1.0 - 0.3 * coat_wear * ruts);
	float to_in = field(inbound) * (1.0 - 0.8 * wear);
	float to_out = max(field(outbound[0]), max(field(outbound[1]), field(outbound[2]))) * (1.0 - 0.8 * wear);
	float coat = max(to_lane, max(to_in, to_out));
	vec3 base = mix(mix(mix(tint, lane_color, to_lane * 0.85), inbound_color, to_in * 0.85), outbound_color, to_out * 0.85);
	vec3 color = base * mix(1.0, scratches, mix(0.55, 0.3, coat));
	color *= mix(0.72, 1.18, spots) * mix(0.7, 1.22, clouds);
	// Wolkiger Beton: große, weiche Unterschiede im Ton, mal eine Spur wärmer, mal kühler. Lack hat das kaum.
	float broad = smoothstep(0.38, 0.52, textureLod(stains, world.xz * 0.011 + 0.61, 4.0).r);
	color *= mix(vec3(1.0), mix(vec3(0.86, 0.84, 0.81), vec3(1.05, 1.06, 1.08), broad), 1.0 - 0.7 * coat);
	// Vor den Toren kommen kürzere, kräftigere Bögen und die Spur aus dem Tor heraus dazu.
	float dock = 1.0 - smoothstep(13.0, 19.0, world.x - hall.x + 3.0 * (spots - 0.45));
	// Nur wo wirklich gefahren wird: vor den Toren, auf den Fahrwegen und wo man von ihnen abbiegt.
	float driven = max(dock, 1.0 - smoothstep(1.5, 6.0, min(reach(ways[0]), reach(ways[1]))));
	float skid = skids(world.xz + 2.1, 7.3, skid_share) * mix(0.1, 1.0, driven);
	// Teures nur dort rechnen, wo man es sieht, und auf niedriger Stufe gar nicht.
	bool close = detail > 0.5 && -VERTEX.z < 10.0 + 12.0 * detail;
	if (detail > 0.5 && driven > 0.5) {
		skid = max(skid, skids(world.zx + 3.7, 5.3, skid_share) * driven);
	}
	if (detail > 0.5 && dock > 0.0) {
		skid = max(skid, max(skids(world.zx + 1.3, 3.9, 0.5), skids(world.xz + 4.0, 5.1, 0.5)) * dock);
	}
	float away = min(min(abs(world.z - outbound[0].y), abs(world.z - outbound[1].y)), min(abs(world.z - inbound.y - 3.0), abs(world.z - inbound.y + 3.0)));
	skid = max(skid, (1.0 - smoothstep(0.06, 0.3, abs(away - 0.42 - 0.2 * (clouds - 0.4)))) * dock * smoothstep(0.36, 0.55, tracks) * 0.75);
	skid *= mix(0.45, 1.0, smoothstep(0.2, 0.5, spots)) * mix(1.0, 0.25, polish);
	// Auf dem Fahrweg dreht niemand auf der Stelle.
	skid *= 1.0 - 0.6 * max(field(ways[0]), field(ways[1]));
	rubber = max(rubber, skid * min(skid_strength * (0.4 + 1.5 * wear_level), 0.9));
	// Gummiabrieb geht unter den Bürsten nur zum Teil ab.
	rubber *= 1.0 - 0.6 * clean;
	color *= (1.0 - rubber) * mix(1.0, 1.1, clean);
	// An den Wänden kommt keine Kehrmaschine hin.
	float wall = min(min(world.x - hall.x, hall.z - world.x), min(world.z - hall.y, hall.w - world.z));
	color *= 1.0 - (0.35 - 0.2 * polish) * (1.0 - smoothstep(0.0, 0.25 + 0.7 * spots, wall));
	// Dort liegt der Staub hell und dick, ebenso rund um die Stützen.
	vec2 post = abs(fract((world.xz - columns.xz) / columns.yw + 0.5) - 0.5) * columns.yw;
	float foot = length(max(post - column_foot, 0.0));
	float corner = min(wall, foot * 2.2);
	float ragged = texture(stains, world.xz * 0.6).r;
	float dust = dirt_level * (1.0 - smoothstep(0.0, 0.35 + 1.5 * spots, corner)) * smoothstep(0.3, 0.52, ragged + 0.12 * (1.0 - smoothstep(0.0, 0.2, corner)));
	color *= 1.0 - dirt_level * 0.55 * (1.0 - smoothstep(0.0, 0.3 + 1.6 * spots, corner)) * (1.0 - 0.6 * polish);
	color = mix(color, vec3(0.26, 0.235, 0.2), dust * 0.85 * (1.0 - polish));
	float oil = spill(world.xz, 3.7, ragged) * (1.0 - 0.8 * clean);
	color *= 1.0 - oil * 0.5;
	if (close) {
		color = mix(color, color * 1.45, drags(world.xz + 0.9, 4.3) * smoothstep(0.38, 0.5, ragged) * 0.8 * (1.0 - polish));
	}
	// Trittschmutz: verwischte dunklere Schleier
	float trodden = smoothstep(0.4, 0.56, spots * 0.6 + clouds * 0.4);
	color *= 1.0 - dirt_level * trodden * (0.28 + 0.5 * smoothstep(0.42, 0.56, ragged));
	float cast = plate(floor(vec2(world.x + 3.0, world.z) / 6.0));
	color *= mix(0.84, 1.1, cast);
	color *= 1.0 - 0.2 * max(seam(world.x + 3.0), seam(world.z)) * spots * 1.6;
	// Wo ständig Räder rollen, ist der Beton blank.
	float shine = (1.0 - smoothstep(0.35, 0.9, abs(abs(world.x) - 1.1))) * 0.03 + cast * 0.04;
	ALBEDO = color * (1.0 - 0.65 * gap);
	float grain = texture(detail_arm, uv).g;
	ROUGHNESS = clamp(0.155 + grain * 0.17 + (spots - 0.45) * 0.34 + rubber * 0.4 + gap * 0.4 - shine, 0.09, 0.8);
	ROUGHNESS = mix(ROUGHNESS, 0.05 + grain * 0.07 + (spots - 0.45) * 0.08 + rubber * 0.3 + gap * 0.4, polish);
	ROUGHNESS = mix(mix(ROUGHNESS, 0.85, dust), 0.14, oil * 0.5);
	ALBEDO *= mix(1.0, 0.68, polish);
	// Glanz ist nie gleichmäßig: Bögen vom Flügelglätter, getrocknete Ränder der Kehrmaschine.
	if (close) {
		vec2 pan = floor(world.xz / 2.4);
		float ring = length(world.xz - (pan + 0.5 + 0.4 * (vec2(plate(pan + 5.0), plate(pan + 9.0)) - 0.5)) * 2.4);
		float swirl = sin(ring * 44.0 + ragged * 6.0) * clamp(1.0 - fwidth(ring) * 14.0, 0.0, 1.0) * smoothstep(1.25, 0.6, ring);
		float run = abs(fract((world.x + 0.1 * sin(world.z * 0.35) + 0.12 * spots) / 0.85) - 0.5);
		float rim = smoothstep(0.455, 0.495, run) * smoothstep(0.36, 0.5, ragged);
		ROUGHNESS = clamp(ROUGHNESS + (swirl * gloss_swirl + rim * gloss_rims) * (1.0 - 0.6 * polish), 0.05, 0.9);
	}
	if (cool.z > 0.0) {
		// In der Kühle beschlägt der Beton hauchdünn: Er glänzt gleichmäßiger, und sein Ton wird kalt.
		vec2 inside = cool.zw - abs(world.xz - cool.xy);
		float chill = smoothstep(0.0, 1.2, min(inside.x, inside.y));
		ROUGHNESS = mix(ROUGHNESS, ROUGHNESS * 0.55 + 0.03, chill * cool_damp);
		ALBEDO *= mix(vec3(1.0), vec3(0.86, 0.94, 1.0), chill);
	}
	// Feuchter Film: dunkler und spiegelnd, er trocknet fleckig weg.
	float film = smoothstep(0.0, 0.35, damp - 0.8 * spots * (1.0 - damp));
	ALBEDO *= 1.0 - 0.3 * film;
	ROUGHNESS = mix(ROUGHNESS, 0.06, film * 0.9);
	SPECULAR = mix(0.42, 0.8, polish);
	// Die Platte ist nicht eben: Spiegelungen der Leuchten verziehen sich über weite, flache Wellen.
	vec3 bumps = texture(detail_nor, uv).rgb;
	bumps.xy += (texture(detail_nor, world.zx * 0.021).rg - 0.5) * waviness;
	NORMAL_MAP = bumps;
	NORMAL_MAP_DEPTH = mix(0.26, 0.1, polish);
}
