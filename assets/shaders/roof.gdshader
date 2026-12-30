shader_type spatial;
// Die Sonnenblende über der Halle würde das Dach sonst verschatten.
render_mode shadows_disabled;
// Flachdach von oben: helle Dachbahnen mit überlappenden Nähten, Staub in den Senken, Schatten unter den Geräten.

uniform sampler2D stains : repeat_enable, filter_linear_mipmap_anisotropic;
/** Halle in x/z: Westkante, Nordkante, Ostkante, Südkante. */
uniform vec4 area = vec4(-24.0, -18.0, 24.0, 10.0);
/** Lüftungsgeräte: Abstand von der Mitte, erste Reihe, Reihenabstand. */
uniform vec3 units = vec3(12.0, -2.4, 15.75);

const float LANE = 1.5;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(float n) {
	return fract(sin(n * 91.7) * 4371.3);
}

/** Linie der gewünschten Breite, aus der Ferne blasser statt flimmernd. */
float line(float away, float wide, float pixel) {
	float soft = max(pixel, wide);
	return (1.0 - smoothstep(soft * 0.5, soft * 1.5, abs(away))) * min(1.0, wide / soft * 1.4);
}

void fragment() {
	vec2 p = at.xz;
	vec2 pixel = fwidth(p);
	float lane = floor(p.x / LANE);
	float across = (fract(p.x / LANE) - 0.5) * LANE;
	float cloud = texture(stains, p * 0.021).r;
	float fine = texture(stains, p * 0.13 + 0.3).r;
	float puddle = smoothstep(0.52, 0.66, texture(stains, p * 0.047 + 0.6).r);

	vec3 color = vec3(0.27, 0.28, 0.285) * (0.92 + 0.14 * hash(lane));
	color *= 1.0 - 0.7 * (cloud - 0.35) - 0.3 * (fine - 0.4);
	color = mix(color, vec3(0.13, 0.12, 0.1), puddle * 0.6);
	// Einzelne Bahnen sind geflickt: heller und sauberer als der Rest.
	float tile = hash(lane * 3.1 + floor(p.y / 10.0 + hash(lane)) * 7.7);
	color = mix(color, vec3(0.42, 0.43, 0.43) * (0.95 + 0.1 * fine), step(0.92, tile) * 0.5);
	color = mix(color, vec3(0.12, 0.125, 0.13), step(tile, 0.05) * 0.35);
	// Regenläufer zu den Rinnen an den Längsseiten, dazwischen Moos im Norden
	float run = texture(stains, vec2(p.y * 0.33, abs(p.x) * 0.018)).r;
	color *= 1.0 - 0.45 * smoothstep(0.45, 0.75, run) * smoothstep(3.0, 22.0, abs(p.x));
	float moss = smoothstep(0.5, 0.75, cloud + 0.25 * (1.0 - smoothstep(0.0, 14.0, p.y - area.y)) + 0.12 * (fine - 0.5));
	color = mix(color, vec3(0.13, 0.16, 0.07), moss * 0.4);
	// Längsnaht alle 1,5 m, Querstoß je Bahn alle 10 m versetzt
	float seam = line(abs(across) - LANE * 0.5, 0.05, pixel.x);
	float butt = line((fract(p.y / 10.0 + hash(lane)) - 0.5) * 10.0, 0.05, pixel.y);
	color *= 1.0 - 0.32 * max(seam, butt);
	// An der Attika sammelt sich Schmutz.
	vec2 rim = min(p - area.xy, area.zw - p);
	float corner = 1.0 - smoothstep(0.2, 1.4 + cloud, min(rim.x, rim.y));
	color = mix(color, vec3(0.12, 0.115, 0.1), corner * 0.6);
	// Rund um die Abläufe steht das Wasser länger.
	vec2 drain = vec2(abs(p.x - 0.5 * (area.x + area.z)) - 0.5 * (area.z - area.x) + 1.4, (fract((p.y - area.y) / 12.0) - 0.5) * 12.0);
	color *= 1.0 - 0.5 * (1.0 - smoothstep(0.2, 1.5 + cloud, length(drain * vec2(1.0, 0.7))));
	// Weicher Schatten um die Lüftungsgeräte, vom Licht weggezogen
	float row = clamp(round((p.y - units.y) / units.z), 0.0, floor((area.w - 2.5 - units.y) / units.z));
	vec2 off = abs(vec2(abs(p.x - 0.5 * (area.x + area.z) - 0.25) - units.x, p.y - units.y - row * units.z - 0.35)) - vec2(1.5, 0.85);
	float near = length(max(off, 0.0));
	color *= 1.0 - 0.55 * (1.0 - smoothstep(0.0, 0.7, near));

	ALBEDO = color;
	ROUGHNESS = mix(0.85, 0.45, puddle);
	SPECULAR = 0.35;
}
