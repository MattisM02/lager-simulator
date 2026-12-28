shader_type spatial;
// Fensterband der Halle von außen: Der Blickstrahl trifft gerechnete Decke, Träger und Lampenreihen.
// So sieht man hinein, ohne dass die Halle dahinter gezeichnet werden müsste. Maße wie in hall.gd.

uniform float north = -18.0;
uniform float south = 18.0;
uniform float side = 24.0;
uniform float top = 7.0;
uniform float night = 0.0;

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// 1 innerhalb der halben Breite, mit weicher Kante in Pixelbreite.
float band(float away, float half_width, float pixel) {
	return (1.0 - smoothstep(half_width - pixel * 0.5, half_width + pixel * 0.5, away));
}

void fragment() {
	vec3 ray = normalize(at - CAMERA_POSITION_WORLD);
	ray += vec3(lessThan(abs(ray), vec3(1e-4))) * 1e-4;
	float across = ((ray.x > 0.0 ? side : -side) - at.x) / ray.x;
	float along = ((ray.z > 0.0 ? south : north) - at.z) / ray.z;
	float up = ((ray.y > 0.0 ? top : 0.0) - at.y) / ray.y;
	float reach = min(up, min(across, along));
	vec3 p = at + ray * reach;
	vec3 color;
	if (reach == up && ray.y > 0.0) {
		// Trapezblech, Längsträger alle 7 m, Querträger alle 9 m
		float pixel = max(fwidth(p.x) + fwidth(p.z), 0.01);
		float ribs = mix(0.5 + 0.5 * sin(p.x * 12.566), 0.5, clamp(pixel * 3.0, 0.0, 1.0));
		color = vec3(0.17, 0.18, 0.19) * (0.7 + 0.3 * ribs);
		float girder = abs(fract((p.x + side - 3.0) / 7.0 + 0.5) - 0.5) * 7.0;
		float beam = abs(fract((p.z - north) / 9.0 + 0.5) - 0.5) * 9.0;
		color = mix(color, vec3(0.62), max(band(girder, 0.11, pixel), band(beam, 0.24, pixel)));
	} else if (reach == up) {
		color = vec3(0.16);
	} else {
		// Wand gegenüber mit ihrem eigenen Fensterband
		color = vec3(0.4) * mix(0.55, 1.0, p.y / top);
		if (reach == across) {
			color = mix(color, vec3(1.1, 1.2, 1.3) * (1.0 - night), band(abs(p.y - 5.0), 0.52, max(fwidth(p.y), 0.01)));
		}
	}
	// Ferne Teile liegen im Dunst der Halle
	color = mix(color, vec3(0.2, 0.21, 0.21), 1.0 - exp(-reach * 0.012));

	float hang = (top - 1.3 - at.y) / ray.y;
	if (hang > 0.0 && hang < reach) {
		vec3 q = at + ray * hang;
		vec2 pixel = max(fwidth(q.xz), vec2(0.005));
		vec2 cell = vec2(abs(fract((q.x + 20.0) / 8.0 + 0.5) - 0.5) * 8.0, abs(fract((q.z - north - 2.5) / 4.0 + 0.5) - 0.5) * 4.0);
		// Ein schmales Leuchtband verteilt sein Licht auf den ganzen Bildpunkt
		float lit = band(cell.x, max(0.06, pixel.x * 0.5), pixel.x) * min(1.0, 0.12 / pixel.x) * band(cell.y, 1.1, pixel.y);
		color += vec3(9.0, 8.4, 7.4) * lit;
	}
	ALBEDO = vec3(0.0);
	// Leicht getöntes Glas; nachts leuchtet die Halle warm nach draußen.
	EMISSION = color * mix(vec3(0.3, 0.335, 0.345), vec3(1.5, 1.2, 0.8), night);
	ROUGHNESS = 0.05;
	SPECULAR = 0.75;
}
