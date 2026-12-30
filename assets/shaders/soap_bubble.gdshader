shader_type spatial;
// Seifenblase (SoapBubbles): in der Mitte fast unsichtbar, am Rand ein schillernder Film, dazu zwei kleine Glanzlichter.
// Die Blase ist eine Scheibe, die sich zur Kamera dreht; die Wölbung der Kugel rechnet fragment() aus der Lage auf ihr.
// Je Blase in INSTANCE_CUSTOM: x eigene Phase von 0 bis 1, y wie weit sie geplatzt ist von 0 bis 1.
render_mode blend_mix, cull_disabled, depth_draw_never, unshaded, shadows_disabled;

varying float phase;
varying float burst;

void vertex() {
	phase = INSTANCE_CUSTOM.x;
	burst = INSTANCE_CUSTOM.y;
	// Sie wabert: mal breiter, mal höher.
	float beat = TIME * 4.0 + phase * 40.0;
	float size = length(MODEL_MATRIX[0].xyz);
	VERTEX = vec3(VERTEX.xy * size * (1.0 + 0.05 * vec2(sin(beat), -sin(beat))), 0.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	// Lage auf der Scheibe von der Mitte (0) bis zum Rand (1), daraus die Wölbung zur Kamera hin.
	vec2 at = UV * 2.0 - 1.0;
	float reach = length(at);
	float facing = sqrt(max(1.0 - reach * reach, 0.0));
	vec3 bulge = vec3(at.x, -at.y, facing);
	// Breiter Rand: Auch aus fünf Metern bleibt ein farbiger Ring.
	float edge = pow(1.0 - facing, 1.25);
	// Dünner Film: zwei, drei Farbbänder über den Rand, sie wandern mit der Zeit.
	vec3 film = 0.5 + 0.5 * cos(6.2832 * (edge * 2.1 + phase + TIME * 0.08 + vec3(0.0, 0.33, 0.67)));
	// Kräftiger als in echt, sonst verschwindet sie vor den hellen Hallenwänden.
	film = clamp(mix(vec3(dot(film, vec3(0.333))), film, 2.6), 0.0, 1.0);
	// Glanzlichter wie von den Hallenlampen, eines oben, ein schwaches gegenüber.
	float shine = pow(max(dot(bulge, normalize(vec3(-0.45, 0.62, 0.64))), 0.0), 48.0)
			+ 0.5 * pow(max(dot(bulge, normalize(vec3(0.5, -0.55, 0.67))), 0.0), 80.0);
	// Außen eine dunklere Linie in der Farbe des Films: Die zeichnet die Blase auch vor Weiß.
	// Breit genug, dass sie auch als kleiner Ring im Bild noch Farbe hat.
	float line = smoothstep(0.18, 0.85, edge);
	ALBEDO = mix(mix(vec3(0.94, 0.98, 1.0), film, 0.92), film * 0.5, line * 0.75) + shine;
	// Dicht vor der Kamera löst sie sich auf, statt im Bild zu hängen. Der Rand der Scheibe läuft weich aus.
	float near = smoothstep(0.45, 1.3, length(VERTEX));
	float soft = 1.0 - smoothstep(1.0 - 2.0 * fwidth(reach), 1.0, reach);
	ALPHA = clamp(edge * 2.4 + shine + 0.18, 0.0, 1.0) * (1.0 - burst) * near * soft;
}
