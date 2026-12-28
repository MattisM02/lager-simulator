shader_type spatial;
// Arbeiter: dieselben Texturen, aber jede Person mit eigener Weste, Hose, Helm- und Hautfarbe.
// Welche Stelle was ist, verrät ihre Farbe: Weste und Helm sind kräftig orange, Stoff ist blau.

uniform sampler2D colors : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic;
uniform float rough = 0.8;
// Alpha 0 = Farbe der Textur behalten.
uniform vec4 vest : source_color = vec4(0.0);
uniform vec4 cloth : source_color = vec4(0.0);
uniform vec3 skin = vec3(1.0);
// Der Helm ist ganz aus einem Stück, auch verblichene Stellen gehören dazu.
uniform bool shell = false;
// Kopf unter dem Helm: Die Haare liegen an, sonst stechen sie durch die Schale.
uniform bool pressed = false;
// Ausrüstung der Spielfigur, aufgemalt nach der Ruhepose in CUSTOM0 (x quer, y nach hinten, z hoch).
uniform vec4 shoes : source_color = vec4(0.0);
uniform vec3 sole : source_color = vec3(0.9);
uniform float sole_glow = 0.0;
/** 0 = nichts, 1 = Gürtel, 2 = dazu Schultergurte, 3 = dazu goldene Schnallen. */
uniform int harness = 0;
// Rang des Personals: 1 bis 3 Winkel auf Rücken und Brust und ebenso viele Ringe am Helm, 4 = golden.
uniform int rank = 0;
// So viel kleiner sind die Frauen; damit gelten für alle dieselben Höhen.
uniform float raise = 0.0;
// Aus den eigenen Augen über dem Lenker: Rumpf und Hals fehlen, Arme und Beine bleiben.
uniform bool hollow = false;
// Der Helm hängt noch im Spind.
uniform bool stowed = false;
// Eigene Jacke statt Weste: ohne Reflexstreifen.
uniform bool plain = false;
varying vec3 rest;

void vertex() {
	rest = CUSTOM0.xyz + vec3(0.0, 0.0, raise);
	if (pressed) {
		VERTEX -= NORMAL * 0.02 * smoothstep(1.70, 1.74, rest.z);
	}
}

/** 1 innerhalb von half_width um 0, mit weicher Kante. */
float band(float away, float half_width) {
	float soft = max(fwidth(away), 0.001);
	return 1.0 - smoothstep(half_width - soft, half_width + soft, abs(away));
}

void fragment() {
	if (stowed) {
		discard;
	}
	// Der Schatten bleibt ganz.
	if (hollow && !IN_SHADOW_PASS && rest.z > 0.92 && abs(rest.x) < 0.19) {
		discard;
	}
	vec3 color = texture(colors, UV).rgb;
	float high = max(color.r, max(color.g, color.b));
	float low = min(color.r, min(color.g, color.b));
	float strong = (high - low) / max(high, 0.001);
	float orange = smoothstep(0.82, 0.92, strong) * step(color.g, color.r) * step(color.b, color.g) * smoothstep(0.1, 0.25, color.r);
	if (shell) {
		orange = smoothstep(0.2, 0.4, strong);
	}
	float blue = smoothstep(0.3, 0.55, strong) * step(color.r, color.b) * step(color.g, color.b);
	float warm = smoothstep(0.12, 0.25, strong) * step(color.g, color.r) * (1.0 - orange);
	color *= mix(vec3(1.0), skin, warm);
	color = mix(color, vest.rgb * color.r * 1.15, orange * vest.a);
	color = mix(color, cloth.rgb * color.b * 2.6, blue * cloth.a);
	if (plain && rest.z > 0.86 && rest.z < 1.42 && abs(rest.x) < 0.22) {
		color = mix(color, vest.rgb * 0.62, (1.0 - blue) * (1.0 - orange) * smoothstep(0.1, 0.25, high));
	}
	ROUGHNESS = rough;
	if (shoes.a > 0.0) {
		float shoe = 1.0 - smoothstep(0.1, 0.108, rest.z);
		float base = 1.0 - smoothstep(0.024, 0.029, rest.z);
		// Zwei helle Streifen an der Seite, wie bei einem Laufschuh
		float stripe = max(band(rest.y + 0.01 - rest.z * 0.5, 0.007), band(rest.y - 0.016 - rest.z * 0.5, 0.007)) * step(rest.z, 0.085);
		vec3 upper = mix(shoes.rgb * (0.75 + 1.2 * high), vec3(0.92), stripe);
		color = mix(color, mix(upper, sole, base), shoe);
		EMISSION = sole * sole_glow * base * shoe;
		ROUGHNESS = mix(rough, 0.45, shoe);
	}
	if (harness > 0) {
		float torso = step(abs(rest.x), 0.21);
		float belt = band(rest.z - 1.03, 0.026) * torso;
		float edge = band(rest.z - 1.03, 0.019) * torso;
		float over = band(abs(rest.x) - 0.1, 0.023) * step(1.03, rest.z) * float(harness >= 2);
		float over_edge = band(abs(rest.x) - 0.1, 0.016) * step(1.03, rest.z) * float(harness >= 2);
		float strap = max(belt, over);
		float inner = max(edge, over_edge);
		color = mix(color, mix(vec3(0.75, 0.2, 0.01), vec3(0.018, 0.02, 0.025), inner), strap);
		// Schnalle vorn in der Mitte und auf jedem Gurt
		float buckle = band(rest.x, 0.036) * band(rest.z - 1.03, 0.032);
		buckle = max(buckle, band(abs(rest.x) - 0.1, 0.029) * band(rest.z - 1.27, 0.018) * float(harness >= 2));
		buckle *= step(rest.y, 0.0);
		vec3 metal = harness >= 3 ? vec3(1.0, 0.62, 0.12) : vec3(0.5, 0.52, 0.55);
		color = mix(color, metal, buckle);
		METALLIC = buckle * 0.7;
		ROUGHNESS = mix(ROUGHNESS, 0.3, buckle);
	}
	if (rank > 0) {
		float mark = 0.0;
		// Dunkler Rand, damit sich Silber und Gold von jeder Weste abheben.
		float edge = 0.0;
		for (int i = 0; i < min(rank, 3); i++) {
			float step_up = float(i);
			if (shell) {
				float ring = rest.z - 1.742 - step_up * 0.02;
				mark = max(mark, band(ring, 0.006));
				edge = max(edge, band(ring, 0.01));
			} else {
				float back = rest.z - 1.2 - step_up * 0.05 + abs(rest.x) * 0.55;
				float behind = step(0.0, rest.y);
				float aside = abs(abs(rest.x) - 0.105);
				float chest = rest.z - 1.27 - step_up * 0.026 + aside * 0.55;
				mark = max(mark, mix(band(chest, 0.007) * step(aside, 0.034), band(back, 0.013) * step(abs(rest.x), 0.085), behind));
				edge = max(edge, mix(band(chest, 0.012) * step(aside, 0.038), band(back, 0.02) * step(abs(rest.x), 0.091), behind));
			}
		}
		vec3 thread = rank >= 4 ? vec3(1.0, 0.55, 0.03) : vec3(0.93, 0.94, 0.95);
		color = mix(mix(color, vec3(0.015, 0.02, 0.035), edge), thread, mark);
		EMISSION += thread * mark * 0.12;
		ROUGHNESS = mix(ROUGHNESS, 0.35, mark);
	}
	ALBEDO = min(color, vec3(1.0));
	NORMAL_MAP = texture(bumps, UV).rgb;
}
