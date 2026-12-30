shader_type spatial;

// Fahrbahn mit allem, was darauf gemalt ist, in einem Zeichenaufruf. UV in Metern: x quer (0 = Straßenmitte), y längs.

uniform sampler2D stains : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
/** Halbe Fahrbahnbreite. */
uniform float half_width = 3.4;
/** Mittellinie: Strichlänge und Lücke, 0 = keine. */
uniform vec2 dash = vec2(4.0, 8.0);
/** Randlinien an? */
uniform float edges = 1.0;
/** 0 trocken, 1 nass; kommt vom Wetter des Spiels. */
global uniform float wet;
/** Haltelinien und Zebrastreifen: Stelle längs, Art (1 Haltelinie rechts, 2 links, 3 Zebra). */
uniform vec2 marks[8];
uniform int mark_count = 0;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float band(float away, float wide) {
	float soft = max(fwidth(away), 0.004);
	return (1.0 - smoothstep(wide - soft * 0.5, wide + soft * 0.5, abs(away))) * min(1.0, wide * 2.0 / soft);
}

void fragment() {
	vec3 stone = texture(grain, world.xz * 0.35).rgb;
	float blot = texture(stains, world.xz * 0.045).r;
	float fine = texture(stains, world.zx * 0.31).r;
	vec3 color = stone * vec3(0.5, 0.505, 0.52) * (0.8 + 0.4 * blot);
	// Fahrspuren sind glatt und heller gefahren, dazwischen tropft Öl.
	float lane = abs(abs(UV.x) - half_width * 0.5);
	float tracks = smoothstep(0.42, 0.1, abs(lane - 0.75));
	color *= 1.0 + 0.14 * tracks - 0.16 * smoothstep(0.35, 0.0, lane) * blot;
	// Flicken und vergossene Risse
	vec2 cell = floor(vec2(UV.x * 0.55, UV.y * 0.11));
	float luck = fract(sin(dot(cell, vec2(12.98, 78.23))) * 43758.5);
	vec2 spot = fract(vec2(UV.x * 0.55, UV.y * 0.11));
	float patch_on = step(0.88, luck) * step(0.08, spot.x) * step(spot.x, 0.9) * step(0.12, spot.y) * step(spot.y, 0.3 + luck * 0.5);
	color *= 1.0 - 0.28 * patch_on;
	float crack = smoothstep(0.016, 0.004, abs(sin(UV.y * 0.31 + fine * 1.6) * 0.8 + UV.x - 0.6 * sin(UV.y * 0.05))) * step(0.52, blot);
	color *= 1.0 - 0.32 * crack;
	float rough = 0.93 - 0.12 * tracks;

	float paint = 0.0;
	if (dash.x > 0.0) {
		float along = mod(UV.y, dash.x + dash.y);
		paint = band(UV.x, 0.06) * smoothstep(0.0, 0.05, along) * smoothstep(dash.x, dash.x - 0.05, along);
	}
	paint = max(paint, edges * band(abs(UV.x) - half_width + 0.18, 0.06));
	for (int i = 0; i < mark_count; i++) {
		float away = UV.y - marks[i].x;
		float kind = marks[i].y;
		if (kind > 2.5) {
			paint = max(paint, band(away, 1.5) * step(0.5, fract(UV.x)) * step(abs(UV.x), half_width - 0.1));
		} else {
			paint = max(paint, band(away, 0.25) * step(0.1, kind < 1.5 ? UV.x : -UV.x) * step(abs(UV.x), half_width - 0.25));
		}
	}
	paint *= 1.0 - 0.75 * smoothstep(0.5, 0.75, fine) - 0.2 * tracks;
	color = mix(color, vec3(0.62, 0.62, 0.59), clamp(paint, 0.0, 1.0));
	// Schmutzrand
	color = mix(color, vec3(0.09, 0.08, 0.06), smoothstep(half_width - 0.35, half_width, abs(UV.x) + (blot - 0.5) * 0.3) * 0.55);

	float puddle = wet * smoothstep(0.42, 0.62, blot + 0.12 * tracks);
	color *= 1.0 - 0.45 * wet;
	rough = mix(rough, 0.42, wet);
	rough = mix(rough, 0.04, puddle);
	ALBEDO = color;
	ROUGHNESS = rough;
	SPECULAR = 0.4;
}
