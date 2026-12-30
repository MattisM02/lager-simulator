shader_type spatial;
// Haar aus flachen Strähnenkarten über einer dunkleren Grundform, siehe HairCards. Das Bild malt tools/hair_strands.py.
// COLOR.rgb: Richtung des Haars, COLOR.a: 1 = Karte mit Lücken, 0 = Grundform. UV2: Weg von Wurzel (0) bis Spitze (1), Zufall je Karte.
render_mode cull_disabled;

uniform sampler2D strands : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(0.1, 0.05, 0.02);
// So viele Haare sind grau.
uniform float gray : hint_range(0.0, 1.0) = 0.0;

varying vec3 along;
varying float card;

void vertex() {
	along = normalize((MODELVIEW_MATRIX * vec4(COLOR.rgb * 2.0 - 1.0, 0.0)).xyz);
	card = COLOR.a;
}

void fragment() {
	vec4 hair = texture(strands, UV);
	// Die Normale zeigt vom Kopf weg, auch auf der Rückseite einer Karte: So wird das Haar als Ganzes beleuchtet.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	float base = 1.0 - card;
	// Dunkles Haar ist nie ganz schwarz, sonst verschwinden die Strähnen.
	vec3 color = tint + vec3(0.018, 0.014, 0.012) * (1.0 - smoothstep(0.0, 0.12, dot(tint, vec3(0.33))));
	color = mix(color, vec3(0.46, 0.45, 0.43), step(hair.b, gray));
	color *= mix(0.4, 1.75, hair.r) * mix(0.84, 1.16, UV2.y);
	// Am Ansatz dunkler, zu den Spitzen heller und etwas wärmer
	color *= mix(0.62, 1.0, smoothstep(0.0, 0.3, UV2.x));
	color *= mix(vec3(1.0), vec3(1.3, 1.22, 1.12), smoothstep(0.45, 1.0, UV2.x) * card);
	ALBEDO = color * mix(1.0, 0.7, base);
	ROUGHNESS = 0.5;
	SPECULAR = 0.32 * mix(0.3, 1.0, hair.r);
	AO = mix(0.55, 1.0, hair.g * card);
	ALPHA = mix(hair.a, 1.0, base);
	ALPHA_SCISSOR_THRESHOLD = 0.42;
}

// Glanz quer zur Strähne (Kajiya und Kay): ein heller Streifen und darunter ein breiter in der Haarfarbe.
float band(vec3 strand, vec3 between, float power) {
	float across = dot(strand, between);
	return smoothstep(-1.0, 0.0, across) * pow(max(1.0 - across * across, 0.0), power * 0.5);
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	float soft = clamp((facing + 0.35) / 1.35, 0.0, 1.0);
	DIFFUSE_LIGHT += soft * soft * ATTENUATION * LIGHT_COLOR / PI;
	vec3 between = normalize(LIGHT + VIEW);
	vec3 upper = normalize(along + NORMAL * 0.08);
	vec3 lower = normalize(along - NORMAL * 0.12);
	float lit = clamp(facing * 1.6 + 0.2, 0.0, 1.0) * ATTENUATION;
	SPECULAR_LIGHT += LIGHT_COLOR / PI * lit * (band(upper, between, 90.0) * 0.045 + band(lower, between, 22.0) * (ALBEDO * 0.8 + 0.003));
}
