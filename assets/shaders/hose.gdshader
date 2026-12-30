shader_type spatial;
// Klarer Schlauch der Spaßhelme: Man sieht hindurch, die Kanten glänzen. Er schwingt leicht nach (HelmetMotion).
render_mode blend_mix, cull_back;

uniform vec4 tint : source_color = vec4(0.92, 0.96, 1.0, 0.27);
// Auslenkung in Metern in den Achsen des Netzes. In UV2.x steht, wie frei die Stelle hängt: 0 fest, 1 das lose Ende.
instance uniform vec3 sway = vec3(0.0);

void vertex() {
	VERTEX += sway * UV2.x;
}

void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = tint.rgb;
	ALPHA = mix(tint.a, 0.72, edge);
	ROUGHNESS = 0.06;
	RIM = 0.7;
	RIM_TINT = 0.2;
}
