shader_type spatial;
// Obst in der Kiste: Jede Frucht hat ihre eigene Reife, unten in der Kiste wird es dunkel.

uniform vec3 color : source_color;
uniform vec3 ripe : source_color;
uniform vec2 cell = vec2(0.086);
uniform vec2 origin = vec2(0.172, 0.258);
uniform float shine = 0.35;
// Wie weit die Frucht um den Stiel herum grüngelb bleibt.
uniform float crown = 0.0;
// Äpfel: Streifen vom Stiel abwärts und helle Punkte.
uniform float streaks = 0.0;
// Melonen: so viele dunkle, gezackte Streifen rundum.
uniform float stripes = 0.0;
// Kohl: so viele Blätter rundum, jedes mit heller Mittelrippe und Seitenadern.
uniform float veins = 0.0;
// Nektarinen: rote Backe auf der Sonnenseite.
uniform float blush = 0.0;
// Zitronen: feine Poren.
uniform float pores = 0.0;
// Noppen und helle Längsstreifen der Gurken.
uniform float bumps = 0.0;
// 1 für das gemeinsame Netz der obersten vier Kisten (Goods.far_load_mesh): Muster je Kiste.
uniform float stacked = 0.0;
uniform sampler2D spots : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 at;
varying flat vec3 along_x;
varying flat vec3 along_z;

float random(vec2 id) {
	return fract(sin(dot(id, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	at = VERTEX - stacked * vec3(sign(VERTEX.x) * 0.2, floor(VERTEX.y / 0.24) * 0.24, sign(VERTEX.z) * 0.3);
	along_x = normalize((MODELVIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
	along_z = normalize((MODELVIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
}

void fragment() {
	vec2 id = floor((at.xz + origin) / cell);
	float own = random(id);
	float spot = texture(spots, at.xz * 5.0 + vec2(own * 7.0, at.y * 5.0)).r;
	vec3 skin = mix(color, ripe, smoothstep(0.45, 1.05, own * 0.7 + spot * 0.55));
	// UV.x läuft um die Frucht, UV.y vom Stiel zur Blüte.
	float streak = texture(spots, vec2(UV.x * 3.0 + own * 5.0, UV.y * 0.35 + own)).r;
	skin = mix(skin, ripe * 1.15, streaks * 0.75 * smoothstep(0.45, 0.8, streak));
	skin = mix(skin, ripe * (0.55 + 0.6 * streak), blush * 0.92 * smoothstep(-0.75, 0.35, cos((UV.x - own) * 6.2832) + (streak - 0.5) * 1.6));
	skin = mix(skin, vec3(0.5, 0.45, 0.07), crown * (1.0 - smoothstep(0.08, 0.2 + 0.16 * own, UV.y + (streak - 0.5) * 0.12)));
	float zigzag = texture(spots, vec2(UV.x * 2.0 + own, UV.y * 1.6)).r - 0.5;
	skin = mix(skin, ripe, step(0.5, stripes) * smoothstep(-0.25, 0.25, sin(UV.x * 6.2832 * stripes + zigzag * 5.0)));
	if (veins > 0.5) {
		vec2 leaf = vec2(fract(UV.x * veins + UV.y * 0.6 + own) - 0.5, UV.y);
		float middle = 1.0 - smoothstep(0.015, 0.05 + 0.03 * leaf.y, abs(leaf.x));
		float branch = abs(fract(leaf.y * 6.0 + abs(leaf.x) * 3.2 + 0.25 * streak) - 0.5);
		float side = (1.0 - smoothstep(0.02, 0.09, branch)) * (1.0 - smoothstep(0.2, 0.48, abs(leaf.x)));
		// Wo ein Blatt unter dem nächsten verschwindet, ist es dunkel.
		skin *= 1.0 - 0.45 * smoothstep(0.42, 0.5, abs(leaf.x));
		skin = mix(skin, vec3(0.72, 0.42, 0.62), max(middle * 0.75, side * 0.45));
	}
	float speck = 0.0;
	if (streaks + pores > 0.0) {
		vec2 grid = vec2(UV.x * 40.0, UV.y * 26.0);
		vec2 dot_id = floor(grid);
		vec2 off = fract(grid) - 0.5 - 0.5 * (vec2(random(dot_id), random(dot_id + 7.0)) - 0.5);
		float near = 1.0 - smoothstep(0.2, 0.6, max(fwidth(UV.x) * 40.0, fwidth(UV.y) * 26.0));
		speck = near * (1.0 - smoothstep(0.08, 0.2, length(off))) * step(0.35, random(dot_id + 3.0));
	}
	skin = mix(skin, vec3(0.8, 0.6, 0.3), speck * 0.4 * streaks);
	skin *= 1.0 - 0.22 * speck * pores;
	// In der Mulde am Stiel liegt Schatten.
	skin *= mix(1.0, smoothstep(-0.05, 0.1, UV.y), max(streaks, blush));
	skin *= 0.82 + 0.3 * random(id + 3.0);
	if (bumps > 0.0) {
		vec2 grid = at.xz / vec2(0.009, 0.014);
		vec2 knob = floor(grid);
		vec2 off = fract(grid) - 0.5 - 0.4 * (vec2(random(knob), random(knob + 9.0)) - 0.5);
		// In der Ferne wären die Noppen kleiner als ein Bildpunkt.
		float near = bumps * (1.0 - smoothstep(0.25, 0.7, max(fwidth(grid.x), fwidth(grid.y))));
		float hill = 1.0 - smoothstep(0.05, 0.28, length(off));
		NORMAL = normalize(NORMAL + (along_x * off.x + along_z * off.y) * hill * 5.0 * near);
		float ends = smoothstep(0.1, 0.23, abs(at.z));
		skin = mix(skin, vec3(0.42, 0.5, 0.16), hill * 0.25 * near + ends * 0.3);
		skin *= 0.85 + 0.3 * smoothstep(0.3, 0.7, 0.5 + 0.5 * sin(at.x * 900.0 + own * 6.0)) * near;
	}
	ALBEDO = skin * mix(0.18, 1.0, smoothstep(0.12, 0.195, at.y));
	ROUGHNESS = shine + spot * 0.18;
	SPECULAR = 0.45;
}
