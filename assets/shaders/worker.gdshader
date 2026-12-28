shader_type spatial;
render_mode cull_disabled;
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
// Kopf: Poren, Röte, fettiger Glanz auf Stirn und Nase, feuchte Augen.
uniform bool face = false;
/** Wie stark Poren und feine Fältchen die Haut aufrauen. */
uniform float pores = 0.55;
/** Durchblutung an Wangen, Nase und Ohren, 0 bis 1 */
uniform float flush = 0.22;
// Körper statt Kopf oder Helm: Falten, Schmutz und Handschuhe gelten nur hier.
uniform bool fabric = false;
// Arbeitsschmutz an Knien, Bauch und Ärmeln, 0 bis 1.
uniform float soil = 0.0;
uniform sampler2D stains : filter_linear_mipmap;
// Arbeitshandschuhe, Alpha 0 = bloße Hände.
uniform vec4 gloves : source_color = vec4(0.0);
// Lage des Handgelenks entlang des Arms in der Ruhepose, siehe arm().
uniform float wrist = -0.362;
// Bauchumfang: so viele Meter weiter außen liegt der Stoff am Bauch.
uniform float girth = 0.0;
// Bartstoppeln, 0 bis 1.
uniform float beard = 0.0;
varying vec3 rest;

/** Weg entlang des schräg ausgestreckten Arms, zur Hand hin größer. */
float arm(vec3 at) {
	return dot(vec2(abs(at.x), at.z), vec2(0.683, -0.730));
}

void vertex() {
	rest = CUSTOM0.xyz + vec3(0.0, 0.0, raise);
	if (girth != 0.0 && abs(rest.x) < 0.3) {
		float belly = exp(-pow((rest.z - 1.06) / 0.17, 2.0));
		VERTEX += NORMAL * girth * belly * mix(1.0, 0.45, smoothstep(-0.05, 0.08, rest.y));
	}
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
	// Nur im offenen Ärmel ist die Rückseite zu sehen, sonst klafft dort ein Loch.
	if (!FRONT_FACING) {
		if (!hollow) {
			discard;
		}
		NORMAL = VIEW;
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
	NORMAL_MAP = texture(bumps, UV).rgb;
	if (fabric) {
		// In den Falten sammelt sich Schatten, auf den Kanten ist der Stoff heller gescheuert.
		vec2 slope = texture(bumps, UV).rg * 2.0 - 1.0;
		float fold = smoothstep(0.02, 0.55, length(slope));
		float cloth_only = 1.0 - warm;
		color *= mix(1.0, mix(1.06, 0.7, fold), cloth_only);
		NORMAL_MAP_DEPTH = 1.35;
		float along = arm(rest);
		float hand = smoothstep(-0.045, -0.035, along - wrist) * step(0.42, abs(rest.x));
		if (gloves.a > 0.0) {
			// Strickhandschuh: Handfläche und Finger beschichtet, Bund farbig abgesetzt
			float knit = 0.5 + 0.5 * sin(along * 1900.0) * sin(rest.y * 1500.0);
			knit = mix(knit, 0.5, clamp(fwidth(along) * 700.0, 0.0, 1.0));
			float coated = smoothstep(0.018, 0.03, along - wrist);
			float grip = texture(stains, rest.xy * 9.0).r;
			vec3 glove = mix(gloves.rgb * mix(0.7, 1.1, knit), vec3(0.035, 0.037, 0.04) * mix(0.7, 1.7, grip), coated);
			glove = mix(glove, gloves.rgb * 0.45, 1.0 - smoothstep(-0.026, -0.022, along - wrist));
			color = mix(color, glove, hand);
			ROUGHNESS = mix(ROUGHNESS, mix(0.95, 0.62, coated), hand);
		}
		float patches = texture(stains, rest.xz * vec2(1.7, 1.3) + rest.y).r;
		float knees = exp(-pow((rest.z - 0.5) / 0.1, 2.0)) * smoothstep(0.03, -0.03, rest.y);
		float cuffs = smoothstep(-0.2, -0.05, along - wrist) * step(0.36, abs(rest.x));
		float belly = exp(-pow((rest.z - 1.0) / 0.14, 2.0)) * smoothstep(0.02, -0.05, rest.y) * step(abs(rest.x), 0.24);
		float hem = 1.0 - smoothstep(0.1, 0.3, rest.z);
		float grime = soil * smoothstep(0.24, 0.74, patches + 0.24 * (knees + cuffs + hem) + 0.14 * belly - 0.05);
		color = mix(color, vec3(0.075, 0.065, 0.052), grime * 0.62 * (1.0 - hand * 0.5));
	}
	if (face) {
		// Höhen in der Ruhepose: Mund 1.61, Augen 1.686, Stirn ab 1.70; y ist vorn negativ.
		vec2 mid = vec2(abs(rest.x), rest.z);
		float front = smoothstep(0.0, -0.06, rest.y);
		float skin_only = smoothstep(0.1, 0.22, strong) * step(color.b, color.r);
		float eyes = 1.0 - smoothstep(0.7, 1.0, length((mid - vec2(0.0325, 1.6855)) / vec2(0.0165, 0.0075)));
		eyes *= front;
		float lips = (1.0 - smoothstep(0.7, 1.0, length((mid - vec2(0.0, 1.612)) / vec2(0.03, 0.013)))) * front;
		float cheek = (1.0 - smoothstep(0.0, 0.036, length(mid - vec2(0.045, 1.648)))) * front;
		float nose = (1.0 - smoothstep(0.0, 0.02, length(mid - vec2(0.0, 1.65)))) * front;
		float ears = smoothstep(0.066, 0.078, mid.x) * smoothstep(1.625, 1.64, rest.z) * smoothstep(1.71, 1.695, rest.z);
		float brow = smoothstep(1.7, 1.715, rest.z) * smoothstep(0.05, 0.02, mid.x) * front;
		float blotch = texture(stains, rest.xz * 5.0 + rest.y * 3.0).r;
		vec3 blood = mix(vec3(1.0), vec3(1.1, 0.86, 0.82), flush * clamp(0.75 * cheek + 0.8 * nose + 0.8 * ears + 0.25 * (blotch - 0.4), 0.0, 1.0));
		color *= mix(vec3(1.0), blood * mix(0.94, 1.05, blotch), skin_only * (1.0 - eyes));
		// Poren: Neigung aus zwei benachbarten Proben, verschwindet mit der Entfernung.
		vec2 grain = vec2(atan(rest.x, -rest.y) * 0.09, rest.z) * 13.0;
		float close = (1.0 - smoothstep(0.0004, 0.0016, fwidth(rest.z))) * pores * (1.0 - eyes) * mix(1.0, 0.35, lips);
		float tip = texture(stains, grain).r;
		vec2 dent = vec2(texture(stains, grain + vec2(0.004, 0.0)).r, texture(stains, grain + vec2(0.0, 0.004)).r) - tip;
		NORMAL_MAP.xy += dent * close * 0.9;
		color *= mix(1.0, mix(0.9, 1.06, tip), close * skin_only);
		float oily = clamp(0.8 * nose + 0.7 * brow + 0.3 * cheek, 0.0, 1.0);
		ROUGHNESS = mix(mix(0.62, 0.42, oily), 0.85, 1.0 - skin_only) + 0.12 * (0.5 - tip) * close;
		ROUGHNESS = mix(ROUGHNESS, 0.38, lips);
		ROUGHNESS = mix(ROUGHNESS, 0.07, eyes);
		SPECULAR = mix(0.42, 0.6, eyes);
		// Licht dringt in die Haut: Schattenkanten werden warm statt grau.
		BACKLIGHT = color * vec3(0.12, 0.05, 0.035) * skin_only * (1.0 - eyes);
	}
	if (beard > 0.0) {
		float jaw = smoothstep(1.632, 1.605, rest.z) * smoothstep(1.52, 1.545, rest.z) * smoothstep(0.0, -0.03, rest.y);
		float lips = (1.0 - smoothstep(0.018, 0.028, abs(rest.x))) * (1.0 - smoothstep(0.006, 0.011, abs(rest.z - 1.607)));
		float hairs = texture(stains, rest.xz * 11.0).r;
		color *= mix(vec3(1.0), vec3(0.42, 0.38, 0.36), beard * jaw * (1.0 - lips) * mix(0.6, 1.0, hairs));
	}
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
}
