shader_type spatial;
render_mode cull_disabled, shadows_disabled, depth_draw_always;
// Bruchstück einer Flasche: durchscheinend gefärbt, Bruchkanten hell, mit Etikettenrest.
// COLOR.r = Bruchkante, COLOR.g = Etikett

uniform vec3 glass : source_color = vec3(0.1, 0.2, 0.1);

void fragment() {
	float edge = COLOR.r;
	// Abgerissenes Papier: nur ein Teil des Etiketts klebt noch.
	float torn = 0.05 * sin(UV.x * 23.0) + 0.03 * sin(UV.x * 61.0 + 1.0);
	float paper = step(0.5, COLOR.g) * float(FRONT_FACING) * step(0.24 + torn, UV.y) * step(UV.y, 0.76 - torn * 0.6)
			* step(0.16 + 0.05 * sin(UV.y * 31.0), UV.x);
	float high = max(glass.r, max(glass.g, glass.b));
	vec3 hue = pow(glass / max(high, 0.01), vec3(0.7));
	// Schräg gesehen ist der Weg durchs Glas länger, die Farbe satter.
	float slant = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	vec3 body = hue * mix(0.1 + high * 0.9, 0.06 + high * 0.5, slant);
	vec3 bright = mix(hue, vec3(0.8, 0.92, 0.87), 0.4) * 0.55;
	// Druck: farbiges Feld mit Balken, darunter ein paar Zeilen
	float row = fract(UV.y * 22.0);
	float line = step(0.55, row) * step(0.26, UV.x) * step(UV.x, 0.55 + 0.35 * fract(floor(UV.y * 22.0) * 0.618)) * step(UV.y, 0.46);
	vec3 print = mix(vec3(0.7, 0.67, 0.58), vec3(0.2, 0.17, 0.15), line);
	print = mix(print, vec3(0.3, 0.05, 0.07), step(0.52, UV.y));
	print = mix(print, vec3(0.7, 0.67, 0.58), step(0.58, UV.y) * step(UV.y, 0.62) * step(0.3, UV.x) * step(UV.x, 0.8));
	ALBEDO = mix(mix(body, bright, edge), print, paper);
	ALPHA = mix(mix(mix(0.52, 0.9, slant), 0.92, edge), 1.0, paper);
	ROUGHNESS = mix(0.06, 0.75, paper);
	SPECULAR = mix(0.75, 0.3, paper);
	EMISSION = bright * edge * 0.12 * (1.0 - paper);
}
