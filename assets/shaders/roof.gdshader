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

	vec3 color = vec3(0.4, 0.405, 0.4) * (0.94 + 0.1 * hash(lane));
	color *= 1.0 - 0.7 * (cloud - 0.35) - 0.3 * (fine - 0.4);
	color = mix(color, vec3(0.22, 0.205, 0.175), puddle * 0.5);
	// Längsnaht alle 1,5 m, Querstoß je Bahn alle 10 m versetzt
	float seam = line(abs(across) - LANE * 0.5, 0.05, pixel.x);
	float butt = line((fract(p.y / 10.0 + hash(lane)) - 0.5) * 10.0, 0.05, pixel.y);
	color *= 1.0 - 0.32 * max(seam, butt);
	// An der Attika sammelt sich Schmutz.
	vec2 rim = min(p - area.xy, area.zw - p);
	float corner = 1.0 - smoothstep(0.2, 1.4 + cloud, min(rim.x, rim.y));
	color = mix(color, vec3(0.27, 0.26, 0.23), corner * 0.5);
	// Weicher Schatten um die Lüftungsgeräte, vom Licht weggezogen
	float row = clamp(round((p.y - units.y) / units.z), 0.0, floor((area.w - 2.5 - units.y) / units.z));
	vec2 off = abs(vec2(abs(p.x - 0.25) - units.x, p.y - units.y - row * units.z - 0.35)) - vec2(1.5, 0.85);
	float near = length(max(off, 0.0));
	color *= 1.0 - 0.55 * (1.0 - smoothstep(0.0, 0.7, near));

	ALBEDO = color;
	ROUGHNESS = mix(0.85, 0.45, puddle);
	SPECULAR = 0.35;
}
