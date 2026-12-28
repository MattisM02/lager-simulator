shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Regenfäden in einem Kasten vor der Kamera. Jeder Faden hat einen festen Platz in der Welt und
// taucht am anderen Ende wieder auf, wenn die Kamera weitergeht. VERTEX ist der Zufall des Fadens,
// UV die Ecke, UV2.x entscheidet, ab welcher Stärke er fällt.

global uniform float rain;
const vec3 SIZE = vec3(44.0, 15.0, 44.0);
const vec3 FALL = vec3(0.09, -1.0, 0.04);
// Dächer als (West, Nord, Ost, Süd): Darunter bleibt es trocken.
uniform vec4 roofs[10];
uniform int roof_count = 0;
uniform vec3 tint : source_color = vec3(0.78, 0.84, 0.92);
// Halbe Breite und Länge eines Fadens in Metern: kürzeste bis längste.
uniform float thread_width = 0.0034;
uniform vec2 thread_length = vec2(0.3, 0.85);
varying float fade;
varying vec2 corner;

void vertex() {
	vec3 ahead = -INV_VIEW_MATRIX[2].xyz;
	vec3 middle = CAMERA_POSITION_WORLD + ahead * 15.0;
	float speed = 10.0 + 4.0 * UV2.x;
	vec3 at = fract(VERTEX - middle / SIZE + FALL * TIME * speed / SIZE) - 0.5;
	fade = smoothstep(0.5, 0.36, max(abs(at.x), abs(at.z)));
	at = middle + at * SIZE;
	bool dry = UV2.x > rain;
	for (int i = 0; i < roof_count; i++) {
		dry = dry || (at.x > roofs[i].x && at.x < roofs[i].z && at.z > roofs[i].y && at.z < roofs[i].w);
	}
	vec3 to_eye = CAMERA_POSITION_WORLD - at;
	float away = length(to_eye);
	fade *= smoothstep(1.0, 5.0, away);
	vec3 side = normalize(cross(FALL, to_eye) + vec3(0.0001));
	// Weit weg wird ein Faden nicht dünner als ein Bildpunkt, sondern blasser.
	float width = max(thread_width, away * 0.0009);
	fade *= thread_width / width * 0.65 + 0.35;
	// Schnelle Tropfen ziehen lange, blasse Fäden, langsame kurze, deutliche.
	float quick = fract(UV2.x * 17.0);
	fade *= mix(1.0, 0.55, quick);
	corner = UV;
	VERTEX = at + side * width * UV.x - normalize(FALL) * mix(thread_length.x, thread_length.y, quick) * UV.y;
	if (dry) {
		VERTEX = vec3(0.0, -500.0, 0.0);
	}
}

void fragment() {
	ALBEDO = tint;
	// Zu den Rändern und nach oben läuft der Faden aus; unten sitzt der Tropfen.
	float across = max(1.0 - corner.x * corner.x, 0.0);
	float along = smoothstep(0.0, 0.08, corner.y) * pow(max(1.0 - corner.y, 0.0), 1.4);
	ALPHA = fade * across * along * 1.5;
}
