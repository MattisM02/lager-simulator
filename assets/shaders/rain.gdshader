shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;
// Regen in einem Kasten, der mit der Kamera mitwandert. Jeder Tropfen hat seinen festen Platz
// in der Welt, nur der Ausschnitt wandert: Beim Gehen und Umsehen bleibt der Regen stehen.
// Über der Halle fällt keiner, auch nicht, wenn das Dach für die Planung ausgeblendet ist.

uniform vec3 box = vec3(34.0, 18.0, 34.0);
uniform vec3 eye;
// Eigene Uhr, damit der Regen in der Pause mit anhält.
uniform float clock;
uniform float amount = 0.0;
// Grundriss der Halle: x, z, Breite, Tiefe
uniform vec4 hall;
// Tore, an denen Auflieger stehen: In den offenen Laderaum regnet es nicht.
uniform float docks[5];
uniform float dock_end;
uniform vec3 tint : source_color = vec3(0.78, 0.84, 0.92);
// 0 = fallende Tropfen, 1 = Spritzer am Boden
uniform bool splash = false;

varying float strength;

vec3 hash(float n) {
	return fract(sin(vec3(n * 12.9898, n * 78.233, n * 39.425) + vec3(1.3, 4.1, 7.7)) * 43758.5453);
}

void vertex() {
	float id = float(INSTANCE_ID);
	vec3 dice = hash(id + 1.0);
	vec3 at;
	float age = 0.0;
	if (splash) {
		// Alle 0,4 Sekunden an einer neuen Stelle
		float turn = clock / 0.4 + dice.y;
		age = fract(turn);
		dice = hash(id + 1.0 + mod(floor(turn), 512.0) * 7.31);
		at = dice * box;
	} else {
		at = dice * box;
		at.y -= clock * mix(8.5, 11.0, dice.x);
		at.x += clock * 0.9;
	}
	vec3 low = eye - box * 0.5;
	at = low + mod(at - low, box);
	bool inside = at.x > hall.x && at.x < hall.x + hall.z && at.z > hall.y && at.z < hall.y + hall.w;
	for (int i = 0; i < 5; i++) {
		inside = inside || (abs(at.x - docks[i]) < 1.5 && at.z > dock_end && at.z < hall.y + 1.0);
	}
	bool falls = fract(dice.z * 7.0 + dice.x) < amount;
	float away = length((at - eye).xz) / (box.x * 0.5);
	strength = 1.0 - smoothstep(0.6, 1.0, away);
	vec3 place;
	if (splash) {
		place = vec3(at.x, 0.012, at.z) + vec3(VERTEX.x, 0.0, VERTEX.y) * mix(0.012, 0.06, age);
		strength *= 1.0 - age;
	} else {
		vec3 fall = normalize(vec3(0.09, -1.0, 0.0));
		vec3 side = normalize(cross(fall, eye - at) + vec3(0.0001));
		// In der Ferne breiter, sonst flimmern die Striche.
		float width = max(0.007, 0.0021 * distance(at, eye));
		place = at + side * VERTEX.x * width + fall * VERTEX.y * 0.42;
		strength *= smoothstep(0.4, 1.6, distance(at, eye)) * step(0.0, at.y);
	}
	if (inside || !falls) {
		place = eye + vec3(0.0, 1000.0, 0.0);
		strength = 0.0;
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	} else {
		POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(place, 1.0);
	}
	VERTEX = (VIEW_MATRIX * vec4(place, 1.0)).xyz;
}

void fragment() {
	float shape;
	if (splash) {
		float ring = length(UV - 0.5) * 2.0;
		shape = smoothstep(0.55, 0.8, ring) * (1.0 - smoothstep(0.8, 1.0, ring)) * 0.55;
	} else {
		shape = (1.0 - abs(UV.x - 0.5) * 2.0) * smoothstep(0.0, 0.5, UV.y) * 0.6;
	}
	ALBEDO = tint;
	ALPHA = shape * strength;
}
