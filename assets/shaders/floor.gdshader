shader_type spatial;
// Geschliffener Hallenbeton: Kratzer nah, Flecken und Reifenspuren weit, Fugen alle 6 m.
// Jede Platte ist an einem anderen Tag gegossen, hat also ihren eigenen Ton und Glanz.

uniform sampler2D detail_diff : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D detail_nor : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D detail_arm : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stains : repeat_enable, filter_linear_mipmap_anisotropic;
/** 0 = stumpfer Beton, 1 = frisch versiegelt: dunkler, glatter, ohne Staub in den Kratzern. */
uniform float polish = 0.0;
/** Beschichtete Flächen (Mitte x, Mitte z, halbe Breite, halbe Länge), Breite 0 = keine. */
uniform vec4 inbound = vec4(0.0);
uniform vec4 outbound[3];
uniform float lane_half = 2.5;
uniform vec3 inbound_color : source_color = vec3(0.17, 0.33, 0.52);
uniform vec3 outbound_color : source_color = vec3(0.56, 0.27, 0.16);
uniform vec3 lane_color : source_color = vec3(0.24, 0.26, 0.29);
uniform vec3 tint : source_color = vec3(0.5, 0.49, 0.47);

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

/** Schwarze Bögen, wo Stapler auf der Stelle eindrehen: je Feld ein Stück Kreis, zwei Räder breit. */
float skids(vec2 spot, float side, float salt) {
	vec2 cell = floor(spot / side);
	vec2 inside = (fract(spot / side) - 0.5) * side;
	float dice = plate(cell + salt);
	float turn = dice * 6.2832;
	float bend = mix(1.4, 3.4, plate(cell + salt + 7.0));
	float away = length(inside - vec2(cos(turn), sin(turn)) * bend * 0.8);
	float soft = max(fwidth(away), 0.02);
	float near = abs(abs(away - bend) - 0.42);
	float wheel = (1.0 - smoothstep(0.05, 0.05 + soft, near)) * min(1.0, 0.1 / soft);
	// Nur ein Viertelkreis: So weit dreht ein Stapler beim Einbiegen, dann fährt er geradeaus weiter.
	vec2 from = inside - vec2(cos(turn), sin(turn)) * bend * 0.8;
	float along = dot(normalize(from + vec2(0.0001)), vec2(-cos(turn), -sin(turn)));
	wheel *= smoothstep(0.62, 0.95, along);
	return wheel * smoothstep(side * 0.48, side * 0.2, length(inside)) * step(plate(cell + salt + 3.0), 0.5);
}

/** 1 innerhalb der Fläche, am Rand so weich wie ein Bildpunkt. */
float field(vec4 area) {
	vec2 away = abs(world.xz - area.xy) - area.zw;
	float edge = max(away.x, away.y);
	float soft = max(fwidth(edge), 0.01);
	return (1.0 - smoothstep(-soft, soft, edge)) * step(0.001, area.z);
}

void fragment() {
	vec2 uv = world.xz * 0.3;
	float scratches = dot(texture(detail_diff, uv).rgb, vec3(0.333)) / 0.095;
	float spots = texture(stains, world.xz * 0.07).r;
	float clouds = texture(stains, world.zx * 0.017 + 0.37).r;
	float tracks = texture(stains, vec2(world.x * 0.55, world.z * 0.025)).r;
	float lane = 1.0 - smoothstep(1.6, 3.2, abs(world.x));
	float rubber = smoothstep(0.42, 0.62, tracks) * lane * 0.22;
	float gap = max(joint(world.x + 3.0), joint(world.z));
	// Die Beschichtung ist dort ab, wo viele Räder rollen und wo der Beton ohnehin fleckig ist.
	float wear = smoothstep(0.5, 0.8, spots * 0.65 + clouds * 0.2 + min(scratches, 2.0) * 0.12);
	float ruts = 1.0 - smoothstep(0.12, 0.5, abs(abs(world.x) - 1.25));
	float to_lane = field(vec4(0.0, 0.0, lane_half, 500.0)) * (1.0 - 0.75 * wear) * (1.0 - 0.3 * ruts);
	float to_in = field(inbound) * (1.0 - 0.8 * wear);
	float to_out = max(field(outbound[0]), max(field(outbound[1]), field(outbound[2]))) * (1.0 - 0.8 * wear);
	float coat = max(to_lane, max(to_in, to_out));
	vec3 base = mix(mix(mix(tint, lane_color, to_lane * 0.85), inbound_color, to_in * 0.85), outbound_color, to_out * 0.85);
	vec3 color = base * mix(1.0, scratches, mix(0.55, 0.3, coat));
	color *= mix(0.72, 1.18, spots) * mix(0.7, 1.22, clouds);
	float skid = max(skids(world.xz, 5.3, 1.0), skids(world.xz + 2.1, 7.1, 20.0)) * mix(0.45, 1.0, smoothstep(0.2, 0.5, spots)) * mix(1.0, 0.25, polish);
	// Auf dem Fahrweg dreht niemand auf der Stelle.
	skid *= 1.0 - 0.85 * field(vec4(0.0, 0.0, lane_half, 500.0));
	rubber = max(rubber, skid * 0.45);
	color *= 1.0 - rubber;
	// An den Wänden kommt keine Kehrmaschine hin.
	float wall = min(24.0 - abs(world.x), world.z + 18.0);
	color *= 1.0 - (0.35 - 0.2 * polish) * (1.0 - smoothstep(0.0, 0.25 + 0.7 * spots, wall));
	float cast = plate(floor(vec2(world.x + 3.0, world.z) / 6.0));
	color *= mix(0.84, 1.1, cast);
	color *= 1.0 - 0.2 * max(seam(world.x + 3.0), seam(world.z)) * spots * 1.6;
	// Wo ständig Räder rollen, ist der Beton blank.
	float shine = (1.0 - smoothstep(0.35, 0.9, abs(abs(world.x) - 1.1))) * 0.03 + cast * 0.04;
	ALBEDO = color * (1.0 - 0.65 * gap);
	float grain = texture(detail_arm, uv).g;
	ROUGHNESS = clamp(0.155 + grain * 0.17 + (spots - 0.45) * 0.34 + rubber * 0.4 + gap * 0.4 - shine, 0.09, 0.8);
	ROUGHNESS = mix(ROUGHNESS, 0.05 + grain * 0.07 + (spots - 0.45) * 0.08 + rubber * 0.3 + gap * 0.4, polish);
	ALBEDO *= mix(1.0, 0.68, polish);
	SPECULAR = mix(0.42, 0.8, polish);
	NORMAL_MAP = texture(detail_nor, uv).rgb;
	NORMAL_MAP_DEPTH = mix(0.26, 0.1, polish);
}
