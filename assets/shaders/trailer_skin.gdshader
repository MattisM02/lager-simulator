shader_type spatial;
// Seitenwand eines Aufliegers: Spritzwasser von unten, Regenläufer von oben.
// folds 0 = glatter Kühlkoffer mit Stoßfugen, 1 = Plane mit Zugfalten.

uniform vec3 color : source_color = vec3(0.84, 0.85, 0.85);
uniform sampler2D stains : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float folds = 0.0;
/** Unterkante des Aufbaus über dem Boden. */
uniform float bottom = 1.15;

varying vec3 at;
varying vec3 side;

void vertex() {
	at = VERTEX;
	side = NORMAL;
}

void fragment() {
	// Entlang der Wand, egal ob Längsseite oder Stirn
	float along = abs(side.x) > 0.5 ? at.z : at.x;
	float up = at.y - bottom;
	vec2 spot = vec2(along + side.x * 3.7, up);
	float cloud = texture(stains, spot * vec2(0.21, 0.4)).r;
	float fine = texture(stains, spot * vec2(1.3, 1.9) + 0.3).r;
	float streaks = texture(stains, vec2(spot.x * 1.9, up * 0.06)).r;
	float wall = 1.0 - smoothstep(0.3, 0.7, abs(side.y));
	float spray = 1.0 - smoothstep(0.0, 0.9, up + (cloud - 0.5) * 0.9);
	float dirt = spray * (0.25 + 0.4 * fine) + smoothstep(0.45, 0.8, streaks) * 0.16 * smoothstep(0.1, 2.6, up);
	dirt = clamp(mix(cloud * 0.35, dirt, wall), 0.0, 0.65);
	vec3 skin = color;
	// Plane: weiche Falten zwischen den Spriegeln. Koffer: dunkle Stoßfugen.
	float wave = sin(along * 15.1) * 0.6 + sin(along * 6.3 + cloud * 5.0) * 0.4;
	skin *= 1.0 + wave * 0.05 * folds * wall;
	float pixel = max(fwidth(along), 0.003);
	float gap = abs(fract(along / 1.2) - 0.5) * 1.2;
	float seam = (1.0 - smoothstep(0.006, 0.006 + pixel, 0.6 - gap)) * min(1.0, 0.014 / pixel) * wall * step(0.5, abs(side.x));
	skin *= 1.0 - 0.45 * seam * (1.0 - folds);
	ALBEDO = mix(skin, vec3(0.13, 0.115, 0.095), dirt);
	ROUGHNESS = mix(mix(0.34, 0.5, folds), 0.95, clamp(dirt * 1.5, 0.0, 1.0));
}
