shader_type spatial;
// Seifenblase (SoapBubbles): in der Mitte fast unsichtbar, am Rand ein schillernder Film, dazu zwei kleine Glanzlichter.
// Je Blase in INSTANCE_CUSTOM: x eigene Phase von 0 bis 1, y wie weit sie geplatzt ist von 0 bis 1.
render_mode blend_mix, cull_back, depth_draw_never, unshaded, shadows_disabled;

varying float phase;
varying float burst;

void vertex() {
	phase = INSTANCE_CUSTOM.x;
	burst = INSTANCE_CUSTOM.y;
	// Sie wabert: mal breiter, mal höher.
	float beat = TIME * 4.0 + phase * 40.0;
	VERTEX *= 1.0 + 0.05 * vec3(sin(beat), -sin(beat), sin(beat * 1.3 + 1.0));
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	// Breiter Rand: Auch aus fünf Metern bleibt ein farbiger Ring.
	float edge = pow(1.0 - facing, 1.25);
	// Dünner Film: zwei, drei Farbbänder über den Rand, sie wandern mit dem Blickwinkel und mit der Zeit.
	vec3 film = 0.5 + 0.5 * cos(6.2832 * (edge * 2.1 + phase + TIME * 0.08 + vec3(0.0, 0.33, 0.67)));
	// Kräftiger als in echt, sonst verschwindet sie vor den hellen Hallenwänden.
	film = clamp(mix(vec3(dot(film, vec3(0.333))), film, 2.6), 0.0, 1.0);
	// Glanzlichter wie von den Hallenlampen, eines oben, ein schwaches gegenüber.
	float shine = pow(max(dot(NORMAL, normalize(vec3(-0.45, 0.62, 0.64))), 0.0), 48.0)
			+ 0.5 * pow(max(dot(NORMAL, normalize(vec3(0.5, -0.55, 0.67))), 0.0), 80.0);
	// Ganz außen eine dunklere Linie in der Farbe des Films: Die zeichnet die Blase auch vor Weiß.
	float line = smoothstep(0.45, 1.0, edge);
	ALBEDO = mix(mix(vec3(0.94, 0.98, 1.0), film, 0.92), film * 0.6, line * 0.55) + shine;
	// Dicht vor der Kamera löst sie sich auf, statt im Bild zu hängen.
	float near = smoothstep(0.45, 1.3, length(VERTEX));
	ALPHA = clamp(edge * 1.7 + shine + 0.16, 0.0, 1.0) * (1.0 - burst) * near;
}
