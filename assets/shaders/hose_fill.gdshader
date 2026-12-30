shader_type spatial;
// Was im Schlauch der Spaßhelme steht, und alles Feste, das mit ihm schwingt (Mundstück). Wie hose.gdshader, aber dicht.

uniform vec4 tint : source_color = vec4(0.93, 0.56, 0.04, 1.0);
uniform float glow = 0.35;
uniform float roughness = 0.15;
instance uniform vec3 sway = vec3(0.0);

void vertex() {
	VERTEX += sway * UV2.x;
}

void fragment() {
	ALBEDO = tint.rgb;
	ROUGHNESS = roughness;
	EMISSION = tint.rgb * glow;
}
