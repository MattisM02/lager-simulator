shader_type spatial;
// Gemähter Rasen. Die Aufnahme zeigt Wiese mit Herbstlaub: Von ihr kommt nur die feine Struktur,
// geteilt durch ihre eigene Unschärfe. So bleiben weder Laubfarbe noch Kacheln sichtbar.

uniform sampler2D grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D patches : filter_linear_mipmap, repeat_enable;

const vec3 WEIGHTS = vec3(0.3, 0.6, 0.1);
// Breite einer Mähbahn in Metern.
const float LANE = 1.9;

varying vec2 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

void fragment() {
	vec2 turned = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * at;
	float dry = texture(patches, at * 0.0047 + 0.37).r;
	float uneven = texture(patches, turned * 0.031).r;
	vec3 one = texture(grass, at * 0.42).rgb;
	vec3 two = texture(grass, turned * 0.29 + 0.5).rgb;
	float fine = dot(one, WEIGHTS) / dot(textureLod(grass, at * 0.42, 6.0).rgb, WEIGHTS);
	fine *= dot(two, WEIGHTS) / dot(textureLod(grass, turned * 0.29 + 0.5, 6.0).rgb, WEIGHTS);

	// Hin und zurück gemäht: Die Halme liegen abwechselnd zur einen und zur anderen Seite.
	float lane = at.x / LANE + (uneven - 0.5) * 0.12;
	float soft = clamp(fwidth(lane) * 1.5, 0.06, 0.5);
	float side = smoothstep(0.5 - soft, 0.5 + soft, abs(fract(lane * 0.5) * 2.0 - 1.0));

	vec3 color = mix(vec3(0.056, 0.098, 0.027), vec3(0.100, 0.122, 0.042), smoothstep(0.35, 0.75, dry));
	// Nur auf dem Firmengelände, draußen zwischen den Bäumen wächst Wiese.
	side = mix(0.5, side, 1.0 - smoothstep(24.0, 34.0, abs(at.x)));
	color *= mix(0.88, 1.12, side) * mix(0.75, 1.25, uneven);
	ALBEDO = color * mix(1.0, fine, 0.8);
	NORMAL_MAP = texture(bumps, at * 0.42).rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.2;
}
