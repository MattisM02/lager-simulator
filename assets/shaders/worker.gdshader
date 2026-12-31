shader_type spatial;
render_mode cull_disabled;
#include "gold.gdshaderinc"
#include "cloth.gdshaderinc"
// Arbeiter: dieselben Texturen, aber jede Person mit eigener Weste, Hose, Helm- und Hautfarbe.
// Welche Stelle was ist, verrät ihre Farbe: Weste und Helm sind kräftig orange, Stoff ist blau.

uniform sampler2D colors : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic;
uniform float rough = 0.8;
// Alpha 0 = Farbe der Textur behalten.
uniform vec4 vest : source_color = vec4(0.0);
// Goldfolie statt Stoff.
uniform bool vest_gold = false;
uniform bool shoes_gold = false;
uniform vec4 cloth : source_color = vec4(0.0);
uniform vec3 skin = vec3(1.0);
// Der Helm ist ganz aus einem Stück, auch verblichene Stellen gehören dazu.
uniform bool shell = false;
// Kopf unter dem Helm: Die Haare liegen an, sonst stechen sie durch die Schale.
uniform bool pressed = false;
/** Wie weit, in Metern. Flache Mützen brauchen mehr. */
uniform float press = 0.02;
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
// Aus den eigenen Augen am Steuer: Rumpf und Hals fehlen, Arme und Beine bleiben.
uniform bool hollow = false;
// Der Helm hängt noch im Spind.
uniform bool stowed = false;
// Eigene Jacke statt Weste: ohne Reflexstreifen.
uniform bool plain = false;
/** Eigene Farbe der Hose, a = 0: wie die Ärmel. */
uniform vec4 legs : source_color = vec4(0.0);
/** Nummer eines Mitspielers auf Rücken, Brust und Helm, 0 = keine. */
uniform int badge = 0;
uniform vec3 badge_tint : source_color = vec3(1.0);
/** Wie tief der Stoff an Ellbogen, Knien und Bund Falten wirft, in Metern. */
uniform float folds = 0.006;
/** Echte Stoffe statt Filz: Gewirk, Köper, Reflexband. Nur für Körper mit angelegter Weste, siehe tools/fit_vests.gd. */
uniform bool tailored = false;
/** Wie stark die Weste in Falten hängt, und wie deutlich man die Fäden sieht. */
uniform float drape = 4.0;
uniform float threads = 0.34;
/** Wie tief die Knickfalten an den Gelenken sind (m), und wie viel von den gemalten Falten dazwischen bleibt. */
uniform float creases = 0.006;
uniform float leftover = 0.2;
/** Scheinwerfer des Fahrzeugs, das man selbst fährt: Ort und Stärke, Richtung. Siehe Vehicle._shine() */
global uniform vec4 head_beam;
global uniform vec3 head_beam_way;
// Kopf: Poren, Röte, fettiger Glanz auf Stirn und Nase, feuchte Augen.
uniform bool face = false;
/** Wie stark Poren und feine Fältchen die Haut aufrauen. */
uniform float pores = 0.5;
/** Glanzkarte des Kopfes: wo die Haut fettig oder feucht ist. */
uniform sampler2D gloss : hint_default_black, filter_linear_mipmap;
/** Wie weit Licht unter die Haut dringt. */
uniform float soft_skin = 0.14;
/** Durchblutung an Wangen, Nase und Ohren, 0 bis 1 */
uniform float flush = 0.22;
// Körper statt Kopf oder Helm: Falten, Schmutz und Handschuhe gelten nur hier.
uniform bool fabric = false;
// Arbeitsschmutz an Knien, Bauch und Ärmeln, 0 bis 1.
uniform float soil = 0.0;
uniform sampler2D stains : filter_linear_mipmap;
// Arbeitshandschuhe, Alpha 0 = bloße Hände.
uniform vec4 gloves : source_color = vec4(0.0);
/** Handschuhe gerade ausgezogen, etwa zum Essen. Ihre Farbe bleibt dabei stehen. */
uniform bool bare_hands = false;
/** Haut für Körper, bei denen Handschuhe schon in der Textur sind; ohne Deckkraft zeigt die Textur selbst Haut. */
uniform vec4 bare_skin : source_color = vec4(0.0);
// 1 = nur die Finger sind beschichtet, 2 = ganz aus Metall
uniform int glove_kind = 0;
// Lage des Handgelenks entlang des Arms in der Ruhepose, siehe arm().
uniform float wrist = -0.362;
/** Ab dieser Höhe im Körperbild liegen die Hände. Dort endet der Ärmel genau am Saum. */
uniform float hand_top = 0.831;
// Bauchumfang: so viele Meter weiter außen liegt der Stoff am Bauch.
uniform float girth = 0.0;
// Bartstoppeln, 0 bis 1.
uniform float beard = 0.0;
/** Haarfarbe (linear), Alpha = Deckkraft; färbt auch Brauen und Bart. */
uniform vec4 hair_tint : source_color = vec4(0.0);
/** Haaransatz über der Stirn (Höhe in der Ruhepose), für Köpfe ohne Kopfbedeckung. 0 = wie im Kopfmodell. */
uniform float hairline = 0.0;
// Kurz geschoren, oben kahl: 0 = nein, sonst wie dicht die Stoppeln stehen.
uniform float cropped = 0.0;
// Kopf rasiert, mit Stoppeln. scalp_at: Stelle der Stirn im Bild, von dort kommt die Hautfarbe.
uniform bool shaved = false;
// Das Bild zeigt nackte Kopfhaut (tools/scalp.py), das Haar kommt ganz aus Strähnen.
uniform bool on_scalp = false;
// Höhe des Haaransatzes rund um den Kopf, siehe HairStyles.hairline.
uniform float hair_line[49];
// Unter dichten Locken: dunkler, kurz geschorener Grund mit eigenem Ansatz statt fast glatter Haut.
uniform bool under_curls = false;
uniform vec2 scalp_at = vec2(0.5);
// Helm ab: Haare glänzen dann nicht wie Lack.
uniform bool airy = false;
/** Kopf: Unterhalb dieser Höhe deckt das Hemd den Hals. */
uniform float neck = 0.0;
/** Alter: 0 glatt, 1 tiefe Falten an Stirn, Augen und Mund. */
uniform float age = 0.0;
uniform float freckles = 0.0;
/** So weit liegt der Stoff ringsum weiter außen, Schultern und Arme eingeschlossen, in Metern. */
uniform float bulk = 0.0;
/** Weste: 0 neu, 1 ausgeblichen, fleckig, Leuchtstreifen grau. */
uniform float worn = 0.0;
/** Karohemd statt einfarbig, Alpha 0 = keins. */
uniform vec4 plaid : source_color = vec4(0.0);
/** Kurzer Haarschnitt: liegt näher am Kopf, matt, mit weichem Ansatz. 0 = wie im Kopfmodell. */
uniform float trim = 0.0;
/** Schatten eines Schnurrbarts auf der Haut unter den Härchen, 0 bis 1. */
// Augenfarbe, Alpha 0 = wie im Bild.
uniform vec4 iris : source_color = vec4(0.0);
uniform float lip_hair = 0.0;
/** Trikot mit kurzen Ärmeln statt Weste und Hemd, mit dieser Nummer auf dem Rücken. 0 = keins. Farben und Wappen sind erfunden. */
uniform int jersey = 0;
/** Arbeitshemd mit kurzen Ärmeln statt Weste, Alpha 0 = keins. */
uniform vec4 shirt_color : source_color = vec4(0.0);
/** Kräftige Schultern, Brust, Rücken und Arme, 0 bis 1. */
uniform float muscle = 0.0;
const float SLEEVE = -0.7;
/** Alle Köpfe haben dasselbe Auge an derselben Stelle im Bild: Mitte und Halbmesser der Iris. */
const vec2 EYE_AT = vec2(0.2637, 0.9326);
const float EYE_WIDE = 0.0176;
varying vec3 rest;

/** Nähe zur Strecke von a nach b, 1 auf der Linie. */
float crease(vec2 at, vec2 a, vec2 b, float wide) {
	vec2 way = b - a;
	float t = clamp(dot(at - a, way) / dot(way, way), 0.0, 1.0);
	return exp(-pow(length(at - a - way * t) / wide, 2.0)) * smoothstep(0.0, 0.25, t) * smoothstep(1.0, 0.7, t);
}

/** Weg entlang des schräg ausgestreckten Arms, zur Hand hin größer. */
float arm(vec3 at) {
	return dot(vec2(abs(at.x), at.z), vec2(0.683, -0.730));
}

float bump(float at, float wide) {
	return exp(-at * at / (wide * wide));
}

/** Ziffer 1 bis 9 aus sieben Balken; at: x von -1 bis 1, y von -1.7 bis 1.7. y des Ergebnisses: dunkler Rand */
vec2 digit(vec2 at, int number) {
	const int LIT[10] = int[10](63, 6, 91, 79, 102, 109, 125, 7, 127, 111);
	const vec4 BARS[7] = vec4[7](vec4(0.0, 1.35, 0.72, 0.0), vec4(0.72, 0.68, 0.0, 0.68), vec4(0.72, -0.68, 0.0, 0.68),
			vec4(0.0, -1.35, 0.72, 0.0), vec4(-0.72, -0.68, 0.0, 0.68), vec4(-0.72, 0.68, 0.0, 0.68), vec4(0.0, 0.0, 0.72, 0.0));
	float away = 9.0;
	for (int i = 0; i < 7; i++) {
		if (((LIT[clamp(number, 0, 9)] >> i) & 1) == 1) {
			vec2 off = max(abs(at - BARS[i].xy) - BARS[i].zw, vec2(0.0));
			away = min(away, length(off));
		}
	}
	float soft = max(fwidth(at.y), 0.02);
	return vec2(1.0 - smoothstep(0.27 - soft, 0.27 + soft, away), 1.0 - smoothstep(0.45 - soft, 0.45 + soft, away));
}

/** Höhe der Stofffalten: quer zu den Gelenken und gestaucht über Bund und Schuh. */
float wrinkle(vec3 at, float along) {
	float loose = 1.7 * sin(at.x * 19.0 + at.z * 11.0) + 1.5 * sin(at.y * 27.0 - at.z * 7.0) + sin(at.x * 41.0 - at.y * 33.0);
	float elbow = exp(-pow((along - wrist + 0.27) / 0.075, 2.0)) * step(0.25, abs(at.x));
	float fore = exp(-pow((along - wrist + 0.07) / 0.05, 2.0)) * step(0.3, abs(at.x)) * 0.6;
	float leg = step(at.z, 0.86) * step(abs(at.x), 0.3);
	float knee = exp(-pow((at.z - 0.52) / 0.09, 2.0)) * leg * 0.8;
	float hem = exp(-pow((at.z - 0.15) / 0.06, 2.0)) * leg;
	float waist = exp(-pow((at.z - 0.97) / 0.07, 2.0)) * step(abs(at.x), 0.24) * 0.35;
	return (elbow + fore) * sin(along * 105.0 + loose) + (knee + hem) * sin(at.z * 92.0 + at.x * 30.0 + loose) + waist * sin(at.z * 95.0 + at.x * 22.0 + loose);
}

void vertex() {
	rest = CUSTOM0.xyz + vec3(0.0, 0.0, raise);
	if (girth != 0.0 && abs(rest.x) < 0.3) {
		float belly = exp(-pow((rest.z - 1.06) / 0.17, 2.0));
		// Alle Lagen rücken gleich weit nach außen, sonst bohrt sich das Hemd durch die Weste.
		VERTEX += normalize(vec3(rest.x, 0.0, 0.02 - rest.y)) * girth * belly * mix(1.0, 0.45, smoothstep(-0.05, 0.08, rest.y));
	}
	if (bulk != 0.0) {
		float cover = smoothstep(1.47, 1.4, rest.z) * smoothstep(0.12, 0.3, rest.z) * (1.0 - smoothstep(wrist - 0.12, wrist - 0.05, arm(rest)) * step(0.36, abs(rest.x)));
		// Am dünnen Rand der Weste zeigen die Normalen auseinander, dort klaffte sonst ein Spalt: Der Rumpf wächst von der Mitte weg.
		vec3 away = normalize(vec3(rest.x, 1.3 * max(rest.z - 1.3, 0.0), 0.02 - rest.y) + vec3(0.0, 0.0, 0.0001));
		VERTEX += (tailored ? mix(away, NORMAL, smoothstep(0.21, 0.3, abs(rest.x))) : NORMAL) * bulk * cover;
	}
	if (muscle > 0.0) {
		float side = abs(rest.x);
		float limb = smoothstep(0.17, 0.24, side);
		float front = 1.0 - smoothstep(-0.03, 0.03, rest.y);
		float along = arm(rest);
		float grow = 0.016 * bump(along + 0.87, 0.075) * limb;
		grow += 0.02 * bump(along + 0.735, 0.075) * limb;
		grow += 0.011 * bump(along + 0.54, 0.07) * limb;
		VERTEX += NORMAL * grow * muscle;
		vec3 trunk = vec3(0.0, 0.0, 0.0);
		trunk.z += 0.021 * bump(side - 0.085, 0.06) * bump(rest.z - 1.345, 0.06) * front;
		trunk.x += sign(rest.x) * 0.014 * smoothstep(0.08, 0.15, side) * bump(rest.z - 1.3, 0.1) * (1.0 - limb);
		trunk.z -= 0.01 * bump(rest.z - 1.36, 0.1) * bump(side - 0.09, 0.07) * (1.0 - front);
		trunk.y += 0.012 * bump(side - 0.095, 0.04) * bump(rest.z - 1.485, 0.045);
		// Netz: x quer, y oben, z vorn
		VERTEX += trunk * muscle;
	}
	if ((jersey > 0 || shirt_color.a > 0.0) && abs(rest.x) > 0.25) {
		// Bloßer Unterarm: dünner als der Ärmel, der ihn sonst umgibt.
		VERTEX -= NORMAL * 0.013 * smoothstep(SLEEVE, SLEEVE + 0.015, arm(rest)) * (1.0 - smoothstep(wrist - (shirt_color.a > 0.0 ? 0.012 : 0.06), wrist, arm(rest)));
	}
	if (gloves.a > 0.0 && !bare_hands && abs(rest.x) > 0.42 && UV.y > hand_top) {
		// Der Handschuh ist dicker als die Haut, am Bund und an den Fingerkuppen am meisten.
		float past = arm(rest) - wrist;
		VERTEX += NORMAL * (0.0013 + 0.0012 * smoothstep(0.125, 0.16, past) + 0.0012 * (1.0 - smoothstep(0.012, 0.02, past)));
	}
	if (trim > 0.0) {
		VERTEX -= NORMAL * 0.009 * trim * smoothstep(1.735, 1.775, rest.z);
	}
	if (pressed) {
		VERTEX -= NORMAL * press * smoothstep(1.70, 1.74, rest.z);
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
	// Der Hals bohrt sich sonst durchs Hemd.
	if (face && rest.z < neck && rest.y < 0.03) {
		discard;
	}
	// Der Schatten bleibt ganz.
	if (hollow && !IN_SHADOW_PASS && rest.z > 0.92 && abs(rest.x) < 0.245) {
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
	if (tailored) {
		// Das Bild hat ein grobes Korn wie Filz. Nähte und Kanten bleiben scharf, der Grund wird glatt.
		vec3 even = texture(colors, UV, 2.5).rgb;
		color = mix(even, color, smoothstep(0.05, 0.13, length(color - even)));
		// Hemd und Hose: Die gemalten hellen und dunklen Flecken weichen, die Falten kommen aus cloth_creases().
		vec3 calm = textureLod(colors, UV, 5.0).rgb;
		float cloth_blue = smoothstep(1.5, 2.2, calm.b / max(calm.r, 0.004)) * step(calm.g, calm.b) * (1.0 - smoothstep(0.1, 0.2, length(color - calm)));
		color = mix(color, calm, cloth_blue * 0.85);
	}
	float high = max(color.r, max(color.g, color.b));
	float low = min(color.r, min(color.g, color.b));
	float strong = (high - low) / max(high, 0.001);
	float orange = smoothstep(0.82, 0.92, strong) * step(color.g, color.r) * step(color.b, color.g) * smoothstep(0.1, 0.25, color.r);
	if (shell) {
		orange = smoothstep(0.2, 0.4, strong);
	} else if (tailored) {
		// Das rote Etikett an der Hosentasche gehört nicht zur Weste.
		orange *= step(0.8, rest.z);
	}
	float blue = smoothstep(0.3, 0.55, strong) * step(color.r, color.b) * step(color.g, color.b);
	float tape = 0.0;
	if (tailored && abs(rest.x) < 0.26 && rest.z > 0.88 && rest.z < 1.4) {
		// Bändel vorn: heller Gurt statt hautfarben
		float tie = step(abs(rest.x), 0.08) * step(1.13, rest.z) * step(rest.z, 1.21) * step(rest.y, -0.155) * smoothstep(0.62, 0.5, strong) * smoothstep(0.15, 0.2, strong) * smoothstep(0.25, 0.4, high);
		color = mix(color, vec3(0.42, 0.43, 0.42) * (0.5 + 0.6 * high), tie);
		strong *= 1.0 - tie;
		tape = (1.0 - smoothstep(0.36, 0.52, strong)) * smoothstep(0.22, 0.34, high) * (1.0 - tie) * step(rest.z, 1.2);
		// Auch der schmale Saum am Reflexband nimmt die Farbe der Weste an.
		orange = max(orange, smoothstep(0.3, 0.5, strong) * step(color.g, color.r) * step(color.b, color.g) * (1.0 - tape));
	}
	float warm = smoothstep(0.12, 0.25, strong) * step(color.g, color.r) * (1.0 - orange);
	float leather = warm;
	if ((girth > 0.05 || shirt_color.a > 0.0) && rest.z > 1.1) {
		// Ohne Bändel bleibt auch ihr gemalter Schatten weg.
		float knot = smoothstep(0.1, 0.08, abs(rest.x)) * smoothstep(1.135, 1.15, rest.z) * smoothstep(1.215, 1.2, rest.z) * smoothstep(-0.08, -0.1, rest.y);
		knot *= 1.0 - smoothstep(0.55, 0.75, color.r);
		knot *= tailored ? smoothstep(0.35, 0.5, strong) : 1.0;
		color = mix(color, vec3(0.75, 0.25, 0.04), knot);
		orange = max(orange, knot);
		warm *= 1.0 - knot;
		blue *= 1.0 - knot;
	}
	// Am Körper nur am Hals und an den Händen, sonst färbt die Haut auch Reflexstreifen und Schuhe.
	color *= mix(vec3(1.0), skin, warm * (fabric ? max(step(1.3, rest.z) * step(abs(rest.x), 0.13), step(0.42, abs(rest.x))) : 1.0));
	// Am Lenker liegt der Armausschnitt der Weste dicht vor den Augen: Dort zählt sie als Ärmel.
	float gold_here = vest_gold && !hollow ? orange : 0.0;
	color = mix(color, hollow ? vec3(0.014, 0.085, 0.34) * min(high, 0.8) : vest.rgb * color.r * 1.15, orange * (hollow ? 1.0 : vest.a));
	vec3 dyed = mix(cloth.rgb, legs.rgb, legs.a * step(rest.z, 0.98) * step(abs(rest.x), 0.24));
	// Auch schwarzer Stoff wirft etwas Licht zurück, sonst verschwinden seine Falten.
	dyed += 0.045 * (1.0 - smoothstep(0.0, 0.06, dot(dyed, vec3(0.33))));
	color = mix(color, dyed * color.b * 2.6, blue * cloth.a);
	if (plain && rest.z > 0.86 && rest.z < 1.42 && abs(rest.x) < 0.22) {
		color = mix(color, vest.rgb * 0.62, (1.0 - blue) * (1.0 - orange) * smoothstep(0.1, 0.25, high));
	}
	if (plaid.a > 0.0) {
		vec2 weave = vec2(abs(rest.x) < 0.25 ? rest.x + rest.y : arm(rest), abs(rest.x) < 0.25 ? rest.z : rest.y * 1.6) * 15.0;
		vec2 stripe = smoothstep(0.24, 0.27, abs(fract(weave) - 0.5));
		vec2 thin = 1.0 - smoothstep(0.02, 0.045, abs(fract(weave + 0.5) - 0.5));
		vec3 cross_cloth = mix(color, plaid.rgb * (0.4 + color.b * 6.0), (stripe.x + stripe.y) * 0.5);
		cross_cloth = mix(cross_cloth, vec3(0.5, 0.47, 0.4), max(thin.x, thin.y) * 0.45);
		// Die Hose bleibt einfarbig.
		color = mix(color, cross_cloth, blue * plaid.a * smoothstep(0.98, 1.0, rest.z));
	}
	float smooth_part = 0.0;
	// Der helle Saum der Weste reicht tiefer als das Trikot und gehört beim Arbeitshemd mit zum Hemd.
	bool hem = shirt_color.a > 0.0 && rest.z > 0.8 && blue < 0.5 && abs(rest.x) < 0.25;
	if ((jersey > 0 || shirt_color.a > 0.0) && fabric && (rest.z > 0.93 || hem)) {
		float outer = step(0.25, abs(rest.x));
		float along = arm(rest);
		float bare = outer * smoothstep(SLEEVE - 0.002, SLEEVE + 0.002, along);
		const vec3 BLUE = vec3(0.012, 0.085, 0.42);
		const vec3 BLACK = vec3(0.012, 0.013, 0.016);
		vec3 shirt = vec3(0.72, 0.73, 0.74);
		// Blauer Balken mit schwarzen Kanten über der Brust, blaue Ärmel mit schwarzem Bund, blauer Kragen
		if (rest.y < 0.0) {
			shirt = mix(shirt, BLACK, band(rest.z - 1.19, 0.052));
			shirt = mix(shirt, BLUE, band(rest.z - 1.19, 0.041));
			// Wappen: Ring mit zwei Wellen
			vec2 at = (rest.xz - vec2(0.095, 1.3)) / 0.028;
			float wave = band(abs(at.y + 0.12 * sin(at.x * 7.0)) - 0.25, 0.11);
			vec3 crest = mix(vec3(0.75), BLUE, wave);
			crest = mix(BLUE, crest, 1.0 - smoothstep(0.7, 0.76, length(at)));
			shirt = mix(shirt, crest, 1.0 - smoothstep(0.95, 1.02, length(at)));
		}
		shirt = mix(shirt, BLACK, smoothstep(0.158, 0.161, abs(rest.x)));
		shirt = mix(shirt, BLUE, smoothstep(0.166, 0.169, abs(rest.x)));
		shirt = mix(shirt, BLACK, outer * smoothstep(SLEEVE - 0.026, SLEEVE - 0.022, along));
		shirt = mix(shirt, BLUE, smoothstep(1.452, 1.456, rest.z));
		if (shirt_color.a > 0.0) {
			// Hemd aus festem Stoff: Knopfleiste, zwei Brusttaschen, Kragen und umgeschlagener Ärmel dunkler abgesetzt
			shirt = shirt_color.rgb * mix(0.85, 1.12, texture(stains, rest.xz * 5.0).r);
			if (rest.y < 0.0 && outer < 0.5) {
				shirt *= 1.0 - 0.45 * band(abs(rest.x) - 0.016, 0.0012);
				vec2 knob = vec2(rest.x, fract(rest.z / 0.085) * 0.085 - 0.042);
				shirt = mix(shirt, vec3(0.42, 0.38, 0.31), 1.0 - smoothstep(0.0042, 0.005, length(knob)));
				vec2 pocket = abs(vec2(abs(rest.x) - 0.092, rest.z - 1.275)) - vec2(0.046, 0.05);
				shirt *= 1.0 - 0.45 * band(max(pocket.x, pocket.y), 0.0013);
				shirt *= 1.0 - 0.35 * band(rest.z - 1.3, 0.0012) * step(pocket.x, 0.0);
			}
			shirt *= 1.0 - 0.5 * outer * band(along - SLEEVE + 0.032, 0.0018);
			shirt *= mix(1.0, 0.8, outer * smoothstep(SLEEVE - 0.033, SLEEVE - 0.031, along));
		}
		float palm = smoothstep(-0.045, -0.035, along - wrist) * outer;
		vec3 arm_skin = vec3(0.54, 0.325, 0.225) * mix(0.92, 1.06, texture(stains, rest.xy * 7.0).r);
		if (shirt_color.a > 0.0) {
			arm_skin *= vec3(1.15, 1.26, 1.33);
			// Lederband über der Kante, an der Unterarm und Hand zusammenstoßen
			float strap = band(along - wrist + 0.028, 0.02);
			arm_skin = mix(arm_skin, vec3(0.07, 0.035, 0.018) * mix(0.7, 1.3, texture(stains, rest.xz * 14.0).r), strap);
			palm *= 1.0 - strap;
		}
		float keep = warm * max(palm, step(1.44, rest.z));
		color = mix(mix(shirt, arm_skin, bare), color, keep);
		warm = max(max(warm * keep, bare), palm);
		orange = 0.0;
		smooth_part = (1.0 - palm) * (1.0 + 0.25 * max(smoothstep(0.15, 0.18, abs(rest.x)), smoothstep(1.34, 1.4, rest.z)));
		// Das Hemd behält seine Falten, das Trikot liegt glatt.
		smooth_part *= shirt_color.a > 0.0 ? 0.35 : 1.0;
	}
	vec3 weave = vec3(0.0, 0.0, 0.5);
	float near = 0.0;
	vec2 joint = vec2(0.0);
	ROUGHNESS = rough;
	NORMAL_MAP = texture(bumps, UV).rgb;
	// Ein Hemd aus einem Stück: Wo im Bild die Weste liegt, gelten Gewebe und Falten des Hemds, ohne ihre Nähte, Bänder und Knoten.
	bool under = shirt_color.a > 0.0 && fabric && blue < 0.5 && warm < 0.5 && rest.z > 0.8 && abs(rest.x) < 0.3;
	if (under) {
		blue = 1.0;
		tape = 0.0;
	}
	if (fabric) {
		// In den Falten sammelt sich Schatten, auf den Kanten ist der Stoff heller gescheuert.
		if (tailored) {
			NORMAL_MAP = texture(bumps, UV, 2.0).rgb;
			if (blue > 0.0) {
				// Nähte bleiben, die weichen Beulen nur dort, wo sich der Stoff staut.
				joint = cloth_creases(rest, arm(rest) - wrist, raise > 0.0);
				// An den Hosenbeinen sind die Beulen kleiner als am Ärmel und sähen wie Dellen aus.
				vec2 broad = textureLod(bumps, UV, mix(4.5, 3.2, smoothstep(0.8, 0.72, rest.z))).rg;
				NORMAL_MAP.rg -= (broad - 0.5) * (1.0 - mix(leftover, 0.3, joint.y)) * blue;
			}
		}
		if (under) {
			NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), textureLod(bumps, UV, 4.5).rgb, 0.6);
		}
		vec2 slope = NORMAL_MAP.rg * 2.0 - 1.0;
		float fold = smoothstep(0.02, 0.55, length(slope));
		float cloth_only = 1.0 - warm;
		color *= mix(1.0, mix(1.06, 0.7, fold), cloth_only);
		NORMAL_MAP_DEPTH = mix(1.35, 0.35, smooth_part);
		float along = arm(rest);
		// Neigung aus der Höhe der Nachbarpixel; von weitem verschwinden die Falten.
		float seen = 1.0 - smoothstep(0.006, 0.018, length(fwidth(rest)));
		if (seen > 0.0 && cloth_only > 0.0) {
			float height = tailored ? joint.x * blue : wrinkle(rest, along);
			vec3 right = dFdx(VERTEX);
			vec3 down = dFdy(VERTEX);
			vec3 a = cross(down, NORMAL);
			vec3 b = cross(NORMAL, right);
			float det = dot(right, a);
			vec3 lean = sign(det) * (dFdx(height) * a + dFdy(height) * b) * (tailored ? creases : folds) * seen * cloth_only;
			NORMAL = normalize(max(abs(det), 1e-9) * NORMAL - lean);
			color *= 1.0 + (tailored ? 0.4 * smoothstep(-0.45, -1.0, height) * -1.0 : 0.16 * height) * seen * cloth_only;
		}
		if (tailored) {
			// Die Rippen des Köpers sind feiner als die Maschen und verschwinden früher.
			near = cloth_seen(UV, orange > 0.5 ? 1.5 : 0.8) * cloth_only;
			weave = tape > 0.5 ? vec3(0.0, 0.0, 0.5) : orange > 0.5 ? cloth_knit(UV) : cloth_twill(UV);
			if (orange + tape > 0.4) {
				vec2 hang = cloth_lean(stains, UV) * drape;
				NORMAL_MAP.xy += hang * (0.5 + 0.5 * (1.0 - tape));
				color *= clamp(1.0 + 0.35 * (hang.x + hang.y), 0.8, 1.12);
			}
			NORMAL_MAP.xy += weave.xy * threads * near;
			color *= mix(1.0, orange > 0.5 ? 0.72 + 0.5 * weave.z : 0.86 + 0.26 * weave.z, near * (1.0 - tape));
			// Ungleich gefärbtes Garn, längs des Fadens gezogen: Nahe Flächen sind nie ganz einfarbig.
			float yarn = texture(stains, UV * vec2(34.0, 9.0)).r - 0.5;
			color *= 1.0 + 0.22 * yarn * blue * cloth_seen(UV, 6.0);
			// Baumwolle schluckt Licht, das Gewirk schimmert am Rand, das Band glänzt matt.
			ROUGHNESS = mix(mix(0.95, 0.66, orange), 0.42, tape);
			SPECULAR = mix(mix(0.22, 0.38, orange), 0.6, tape);
			float edge_on = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
			color = color * (1.0 + 0.35 * edge_on * cloth_only) + 0.012 * edge_on * blue;
			if (tape > 0.0) {
				// Glasperlen werfen das Licht zum Betrachter zurück: am hellsten von vorn, fein gerastert.
				vec2 cell = UV * CLOTH_MM / 1.1;
				float beads = 0.5 + 0.5 * cos(cell.x * TAU) * cos(cell.y * TAU);
				float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
				color = mix(color, vec3(0.5, 0.515, 0.52) * (0.35 + 0.75 * high) * mix(0.62, 1.2, facing * facing) * mix(1.0, 0.8 + 0.4 * beads, near), tape);
				if (head_beam.w > 0.0) {
					vec3 spot = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
					vec3 out_of = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
					EMISSION += vec3(0.9, 0.95, 1.0) * high * tape * cloth_retro(spot, out_of, CAMERA_POSITION_WORLD, head_beam, head_beam_way);
				}
			}
		}
		float hand = step(hand_top, UV.y) * step(0.42, abs(rest.x));
		if (gloves.a > 0.0 && !bare_hands) {
			// Strickhandschuh: Handfläche und Finger beschichtet, Bund farbig abgesetzt
			float knit = 0.5 + 0.5 * sin(along * 1900.0) * sin(rest.y * 1500.0);
			knit = mix(knit, 0.5, clamp(fwidth(along) * 700.0, 0.0, 1.0));
			float grip = texture(stains, rest.xy * 9.0).r;
			float past = along - wrist;
			float rim = 1.0 - smoothstep(0.004, 0.006, UV.y - hand_top);
			// Getaucht: innen ganz, außen nur bis über die Knöchel, mit unregelmäßigem Rand.
			float back = (raise > 0.0 ? 1.188 : 1.175) - 0.33 * max(past - 0.01, 0.0) - mix(0.033, 0.018, smoothstep(0.06, 0.09, past));
			float outside = smoothstep(-0.004, 0.006, dot(vec2(abs(rest.x), rest.z), vec2(0.730, 0.683)) - back);
			float dip = past - mix(0.022, 0.082, outside) + (grip - 0.5) * 0.012;
			float edge = max(fwidth(past), 0.0006);
			float coated = glove_kind == 2 ? 0.0 : glove_kind == 1 ? smoothstep(0.098, 0.108, along - wrist) : smoothstep(-edge, edge, dip);
			vec3 glove = mix(gloves.rgb * mix(0.7, 1.1, knit), (glove_kind == 1 ? gloves.rgb * 0.42 : vec3(0.035, 0.037, 0.04)) * mix(0.7, 1.7, grip), coated);
			glove = mix(glove, gloves.rgb * (glove_kind == 2 ? 0.08 : 0.45), rim);
			// Am Rand der Beschichtung liegt ein schmaler Schatten.
			glove *= glove_kind == 0 ? 1.0 - 0.35 * (1.0 - smoothstep(0.0, 0.0025, abs(dip + 0.0015))) : 1.0;
			color = mix(color, glove, hand);
			ROUGHNESS = mix(ROUGHNESS, glove_kind == 2 ? 0.28 : mix(0.95, 0.62, coated), hand);
			gold_here = glove_kind == 2 ? max(gold_here, hand * (1.0 - rim)) : gold_here;
		}
		if (bare_hands && bare_skin.a > 0.0) {
			float blush = texture(stains, rest.xy * 7.0).r;
			color = mix(color, bare_skin.rgb * skin * mix(0.88, 1.08, blush), hand);
			ROUGHNESS = mix(ROUGHNESS, 0.6, hand);
		}
		float patches = texture(stains, rest.xz * vec2(1.7, 1.3) + rest.y).r;
		float knees = exp(-pow((rest.z - 0.5) / 0.1, 2.0)) * smoothstep(0.03, -0.03, rest.y);
		float cuffs = smoothstep(-0.2, -0.05, along - wrist) * step(0.36, abs(rest.x));
		float belly = exp(-pow((rest.z - 1.0) / 0.14, 2.0)) * smoothstep(0.02, -0.05, rest.y) * step(abs(rest.x), 0.24);
		float hem = 1.0 - smoothstep(0.1, 0.3, rest.z);
		float grime = soil * smoothstep(0.24, 0.74, patches + 0.24 * (knees + cuffs + hem) + 0.14 * belly - 0.05);
		if (worn > 0.0) {
			// Sonne und Wäsche bleichen zuerst Schultern und Kanten, der Saum wird speckig.
			float torso = step(abs(rest.x), 0.24) * smoothstep(0.92, 0.96, rest.z);
			float shine = (1.0 - smoothstep(0.1, 0.3, strong)) * smoothstep(0.25, 0.45, high) * torso;
			float bleach = orange * worn * clamp(0.3 + 0.6 * smoothstep(1.2, 1.42, rest.z) + 0.7 * (patches - 0.45), 0.0, 0.85);
			color = mix(color, vec3(dot(color, vec3(0.35, 0.5, 0.15))) * vec3(0.5, 0.42, 0.3) + color * 0.62 + vec3(0.03, 0.02, 0.0), bleach);
			float rub = texture(stains, rest.xz * vec2(3.1, 5.3)).r;
			color = mix(color, vec3(0.17, 0.165, 0.15), shine * worn * smoothstep(0.32, 0.62, rub) * 0.8);
			color *= 1.0 - 0.45 * orange * worn * smoothstep(0.5, 0.72, texture(stains, rest.xz * 2.3 + 0.37).r);
		}
		// Staub hellt dunklen Stoff nur wenig auf, sonst sieht er gesprenkelt aus.
		color = mix(color, min(vec3(0.075, 0.065, 0.052), color * 1.5 + 0.012), grime * 0.62 * (1.0 - hand * 0.5));
	}
	float ball = 0.0;
	if (face) {
		// Höhen in der Ruhepose: Mund 1.61, Augen 1.686, Stirn ab 1.70; y ist vorn negativ.
		vec2 mid = vec2(abs(rest.x), rest.z);
		float front = smoothstep(0.0, -0.06, rest.y);
		float skin_only = smoothstep(0.1, 0.22, strong) * step(color.b, color.r);
		// Der Augapfel: Iris mit Fasern hinter der gewölbten Hornhaut, gezeichnet statt fotografiert, denn das Foto hat feste Spiegelungen.
		vec2 on_ball = (UV - EYE_AT) / EYE_WIDE;
		float from_middle = length(on_ball);
		ball = step(from_middle, 3.1);
		float eyes = ball;
		if (ball > 0.5) {
			vec2 slant = vec2(dot(VIEW, TANGENT), -dot(VIEW, BINORMAL)) / max(dot(VIEW, NORMAL), 0.35);
			vec2 behind = on_ball - slant * 0.16 * max(1.0 - from_middle * from_middle, 0.0);
			float ring = length(behind);
			float around = atan(behind.y, behind.x) / TAU;
			float fiber = 0.6 * textureLod(stains, vec2(around * 4.0, ring * 0.07), 0.0).r + 0.4 * textureLod(stains, vec2(around * 9.0, 0.4 + ring * 0.05), 0.0).r;
			vec3 own = textureLod(colors, EYE_AT + vec2(0.0, 0.7) * EYE_WIDE, 2.0).rgb;
			vec3 hue = iris.a > 0.0 ? mix(vec3(dot(iris.rgb, vec3(0.3, 0.55, 0.15))), iris.rgb, 0.5) * 0.6 : own;
			hue *= mix(0.45, 1.55, fiber) * mix(1.7, 1.15, smoothstep(0.45, 0.7, ring));
			hue *= 1.0 - 0.8 * smoothstep(0.74, 1.0, from_middle);
			hue = mix(vec3(0.003), hue, smoothstep(0.38, 0.45, ring));
			vec3 white = mix(vec3(dot(color, vec3(0.33))), color, 0.8) * 0.82;
			color = mix(hue, white, smoothstep(0.95, 1.08, from_middle));
			// Das obere Lid und die Wimpern werfen Schatten.
			float up = (rest.z - (raise > 0.0 ? 1.681 : 1.686)) / 0.0174;
			color *= mix(1.0, 0.4, smoothstep(0.02, 0.4, up)) * mix(1.0, 0.75, smoothstep(-0.15, -0.4, up));
			// Lichtpunkt von oben. Er steckt in der Farbe, damit er im Dunkeln nicht leuchtet.
			vec3 bent = normalize(NORMAL + (TANGENT * on_ball.x - BINORMAL * on_ball.y) * 0.28 * (1.0 - smoothstep(0.9, 1.4, from_middle)));
			vec3 lamp = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz * 0.32 + VIEW + vec3(0.26, 0.0, 0.0));
			color = mix(color, vec3(1.0), 0.6 * smoothstep(0.989, 0.997, dot(bent, normalize(lamp + VIEW))));
			NORMAL_MAP = vec3(vec2(0.5) + vec2(on_ball.x, -on_ball.y) * 0.16 * (1.0 - smoothstep(0.85, 1.25, from_middle)), 1.0);
		}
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
		color *= mix(1.0, mix(0.95, 1.04, tip), close * skin_only);
		float oily = clamp(0.8 * nose + 0.7 * brow + 0.3 * cheek, 0.0, 1.0);
		// Wo die Haut glänzt, sagt die Karte; Stirn und Nase etwas mehr.
		float shine_here = smoothstep(0.02, 0.5, texture(gloss, UV).r + 0.07 * oily);
		// Auf dunkler Haut fällt derselbe Glanz stärker auf: Ohne ihn verliert das Gesicht seine Form.
		float deep = skin_only * (1.0 - smoothstep(0.02, 0.16, dot(color, vec3(0.33))));
		ROUGHNESS = mix(mix(0.6, 0.36, shine_here) - 0.08 * deep, 0.85, 1.0 - skin_only) + 0.12 * (0.5 - tip) * close;
		ROUGHNESS = mix(ROUGHNESS, 0.4, lips);
		// Lippen sind besser durchblutet als die Haut darum.
		color *= mix(vec3(1.0), vec3(1.02, 0.84, 0.86), lips);
		ROUGHNESS = mix(ROUGHNESS, 0.05, eyes);
		SPECULAR = mix(mix(0.3, 0.5, shine_here) + 0.12 * deep, 0.55, eyes);
		SSS_STRENGTH = soft_skin * skin_only * (1.0 - eyes);
		if (freckles > 0.0) {
			float dots = smoothstep(0.62, 0.72, texture(stains, rest.xz * 34.0).r) * smoothstep(0.075, 0.03, length(mid - vec2(0.025, 1.66)));
			color *= mix(vec3(1.0), vec3(0.72, 0.52, 0.4), dots * freckles * skin_only * (1.0 - lips) * (1.0 - eyes) * front);
		}
		if (age > 0.0) {
			// Kein Gesicht ist gleichmäßig: Die Linien wandern etwas.
			vec2 line = mid + vec2(0.0, 0.0016) * sin(rest.x * 160.0 + rest.z * 40.0);
			float folds_here = crease(line, vec2(0.016, 1.646), vec2(0.036, 1.6), 0.0021);
			folds_here = max(folds_here, 0.7 * crease(line, vec2(0.014, 1.674), vec2(0.046, 1.671), 0.0016));
			for (int i = 0; i < 3; i++) {
				folds_here = max(folds_here, 0.6 * crease(line, vec2(0.05, 1.686), vec2(0.066, 1.677 + float(i) * 0.009), 0.0012));
				folds_here = max(folds_here, 0.7 * crease(line, vec2(-0.03, 1.716 + float(i) * 0.009), vec2(0.045, 1.714 + float(i) * 0.009), 0.0014));
			}
			folds_here = max(folds_here, 0.6 * crease(line, vec2(0.006, 1.692), vec2(0.0075, 1.708), 0.0013));
			// Ab 1 kommen Tränensäcke, schwere Lider und hängende Wangen dazu.
			float old = clamp(age - 1.0, 0.0, 1.0);
			folds_here = max(folds_here, old * 0.35 * crease(line, vec2(0.017, 1.671), vec2(0.052, 1.669), 0.0022));
			folds_here = max(folds_here, old * 0.5 * crease(line, vec2(0.018, 1.664), vec2(0.058, 1.662), 0.0016));
			folds_here = max(folds_here, old * 0.8 * crease(line, vec2(0.034, 1.602), vec2(0.042, 1.572), 0.0028));
			color *= mix(vec3(1.0), vec3(0.78, 0.66, 0.68), old * (1.0 - smoothstep(0.5, 1.0, length((mid - vec2(0.034, 1.6675)) / vec2(0.024, 0.0075)))) * front * (1.0 - eyes));
			color *= mix(vec3(1.0), vec3(0.56, 0.44, 0.4), min(folds_here * age, 1.0) * skin_only * front * (1.0 - eyes));
		}
		// Licht dringt in die Haut, und heller Boden wirft Deckenlicht von unten zurück: Schatten bleiben lesbar.
		BACKLIGHT = color * mix(vec3(0.2), vec3(0.21, 0.19, 0.185), skin_only) * (1.0 - eyes);
	}
	if (face) {
		// Haare: Strähnen von oben nach unten mit eigenem Glanz statt einer matten Fläche
		float hair = (1.0 - smoothstep(0.35, 0.6, strong) * step(0.16, high)) * smoothstep(-0.055, -0.02, rest.y) * (1.0 - smoothstep(0.22, 0.4, high));
		hair *= smoothstep(1.6, 1.63, rest.z) * (1.0 - ball) * (on_scalp ? 0.0 : 1.0);
		float strand = texture(stains, vec2(atan(rest.x, rest.y) * 7.0, rest.z * 1.6)).r;
		color *= mix(1.0, mix(0.55, 1.6, strand), hair);
		if (hair_tint.a > 0.0) {
			// Wo Haare wachsen: hinter dem Ohr und über der Stirn. Blond hat fast die Farbe der Haut, darum nach dem Ort.
			float ear = smoothstep(0.062, 0.07, abs(rest.x)) * smoothstep(0.022, 0.012, rest.y - (raise > 0.0 ? 0.06 : 0.0)) * smoothstep(1.712, 1.702, rest.z);
			float grows = max(smoothstep(0.012, 0.026, rest.y) * smoothstep(1.625, 1.645, rest.z), smoothstep(1.738, 1.75, rest.z));
			grows = max(grows, smoothstep(0.09, 0.105, rest.y)) * (1.0 - ear);
			vec2 off = abs(vec2(abs(rest.x) - 0.036, rest.z - 1.706)) / vec2(0.024, 0.008);
			// Haar ist, was dunkler ist als die Haut ringsum; bei dunkler Haut zählt sonst die ganze Fläche.
			float around_here = dot(textureLod(colors, UV, 6.0).rgb, vec3(0.3, 0.55, 0.15));
			float darker = 1.0 - smoothstep(0.45, 0.8, dot(texture(colors, UV).rgb, vec3(0.3, 0.55, 0.15)) / max(around_here, 0.001));
			float brows = (1.0 - smoothstep(0.6, 1.1, length(off))) * smoothstep(0.0, -0.05, rest.y) * darker;
			float gray = dot(color, vec3(0.3, 0.55, 0.15));
			color = mix(color, hair_tint.rgb * (0.35 + 2.6 * gray), hair_tint.a * max(shaved || on_scalp ? 0.0 : grows, brows * 0.7));
			if (cropped > 0.0) {
				// Buschige graue Brauen, Haar für Haar.
				vec2 bushy = abs(vec2(abs(rest.x) - 0.037, rest.z - 1.7065 + (abs(rest.x) - 0.037) * 0.05)) / vec2(0.028, 0.0085);
				float tuft = texture(stains, vec2(rest.x * 60.0 + rest.z * 34.0, rest.z * 9.0)).r;
				float thick = (1.0 - smoothstep(0.55, 1.15, max(bushy.x, bushy.y) + (tuft - 0.5) * 0.9)) * smoothstep(0.0, -0.05, rest.y);
				color = mix(color, hair_tint.rgb * mix(0.45, 1.5, tuft), thick * 0.85);
			}
		}
		if (on_scalp) {
			// Gemalte Haarwurzeln: am Ansatz einzelne feine Striche, dahinter dichter, am Scheitel scheint wieder Haut durch.
			vec3 from = vec3(rest.x, rest.z - 1.715, 0.005 - rest.y) + (raise > 0.0 ? vec3(0.0, 0.005, 0.064) : vec3(0.0));
			float turn = atan(from.x, from.z);
			float slot = (turn / PI * 0.5 + 0.5) * 48.0;
			int left = clamp(int(slot), 0, 47);
			float over = asin(clamp(from.y / length(from), -1.0, 1.0)) - mix(hair_line[left], hair_line[left + 1], slot - float(left));
			float dense = smoothstep(-0.06, 0.08, over);
			// Der Scheitel (HairStyles._bob_path): eine schmale Linie Haut
			dense *= mix(1.0, 0.92, smoothstep(0.011, 0.004, abs(from.x / length(from) + 0.16)) * smoothstep(0.1, 0.22, over) * step(0.0, from.z + 0.05));
			float ink = 0.0;
			for (int layer = 0; layer < 2; layer++) {
				// Schräg nach hinten gekämmte Striche
				vec2 cell = vec2(turn * cos(over) + over * 0.35 * sign(turn), over) * (layer == 0 ? vec2(150.0, 26.0) : vec2(210.0, 38.0));
				vec2 id = floor(cell);
				vec3 luck = fract(sin(vec3(dot(id, vec2(127.1, 311.7)), dot(id, vec2(269.5, 183.3)), dot(id, vec2(419.2, 371.9)))) * 43758.5);
				vec2 at = fract(cell) - vec2(0.3 + 0.4 * luck.y, 0.5);
				float stroke = (1.0 - smoothstep(0.12, 0.34, abs(at.x))) * (1.0 - smoothstep(0.25, 0.5, abs(at.y)));
				// Von weitem bleibt nur der Mittelwert.
				ink = max(ink, step(luck.x + 0.004, dense) * mix(stroke, 0.45, smoothstep(0.25, 0.8, fwidth(cell.x))));
			}
			if (shaved) {
				// Rasiert: nur ein Hauch Stoppeln unter der Haut, Poren und Farbe kommen aus dem Bild.
				float speck = texture(stains, rest.xz * 46.0 + rest.y * 31.0).r;
				color = mix(color, hair_tint.rgb * 0.8 + 0.01, smoothstep(-0.35, 0.45, over) * mix(0.08, 0.26, speck));
				ink = 0.0;
				dense = 0.0;
			}
			// Das Haar wirft einen weichen Schatten auf die Haut davor.
			color *= mix(vec3(1.0), vec3(0.74, 0.63, 0.58), smoothstep(-0.16, 0.03, over) * (shaved ? 0.0 : 1.0));
			// Der Grund ist dunkler als die Striche: Wo keine Strähne liegt, wirkt es tief statt flach.
			color = mix(color, (hair_tint.rgb * 0.85 + 0.016) * mix(0.75, 1.0, ink), max(ink * 0.85, dense * dense * 0.92));
			// Durch Haar scheint kein Licht wie durch Haut, sonst wird Schwarz rötlich.
			SSS_STRENGTH *= 1.0 - dense;
			BACKLIGHT *= 1.0 - dense;
			// Das Relief zeigt noch das alte gemalte Haar.
			if (shaved) {
				// Rasiert läuft die Haut ohne Kante weiter: dieselben Poren, derselbe Glanz wie auf der Stirn.
				float bare_top = smoothstep(-0.5, 0.1, over);
				vec2 pore_at = vec2(atan(rest.x, -rest.y) * 0.09, rest.z) * 13.0;
				float pore = texture(stains, pore_at).r;
				vec2 pit = vec2(texture(stains, pore_at + vec2(0.004, 0.0)).r, texture(stains, pore_at + vec2(0.0, 0.004)).r) - pore;
				float near_by = (1.0 - smoothstep(0.0004, 0.0016, fwidth(rest.z))) * pores;
				NORMAL_MAP = mix(NORMAL_MAP, vec3(vec2(0.5) + pit * near_by * 0.9, 1.0), smoothstep(-0.3, 0.05, over));
				ROUGHNESS = mix(ROUGHNESS, 0.44 + 0.12 * (0.5 - pore) * near_by, bare_top);
				SPECULAR = mix(SPECULAR, 0.46, bare_top);
			} else {
				NORMAL_MAP_DEPTH *= 1.0 - smoothstep(-0.22, -0.08, over);
				SPECULAR *= mix(1.0, 0.35, smoothstep(-0.05, 0.05, over));
			}
		}
		if (shaved && !on_scalp) {
			// Der kleine Kopf sitzt weiter hinten.
			float back = rest.y - (raise > 0.0 ? 0.064 : 0.0);
			float ear_here = smoothstep(0.066, 0.072, abs(rest.x)) * smoothstep(0.027, 0.019, back) * smoothstep(-0.026, -0.016, back) * smoothstep(1.692, 1.684, rest.z);
			float bare_here = max(smoothstep(-0.02, 0.035, back) * smoothstep(1.59, 1.65, rest.z), smoothstep(1.716, 1.732, rest.z));
			bare_here = max(bare_here, smoothstep(0.044, 0.06, abs(rest.x)) * smoothstep(1.655, 1.68, rest.z) * smoothstep(-0.075, -0.045, back));
			bare_here = max(bare_here, smoothstep(0.08, 0.1, back) * smoothstep(1.57, 1.62, rest.z));
			bare_here = max(bare_here, (1.0 - smoothstep(0.1, 0.25, high)) * max(smoothstep(1.712, 1.722, rest.z), smoothstep(0.05, 0.058, abs(rest.x)) * smoothstep(1.62, 1.64, rest.z))) * (1.0 - ear_here);
			float speck_here = texture(stains, rest.xz * 46.0 + back * 31.0).r;
			vec3 bald = textureLod(colors, scalp_at, 3.5).rgb * skin;
			// Im Nacken nur, was dunkler als die Haut ist: So verschwinden die Haare, der Hals bleibt.
			float dim = 1.0 - dot(color, vec3(0.33)) / max(dot(bald, vec3(0.33)), 0.001);
			bare_here = max(bare_here, smoothstep(0.05, 0.3, dim) * smoothstep(-0.005, 0.02, back) * smoothstep(1.5, 1.54, rest.z) * (1.0 - ear_here));
			float shadow_here = smoothstep(1.665, 1.77, rest.z + 0.07 * smoothstep(-0.07, 0.09, back)) * mix(0.15, 0.4, speck_here);
			if (under_curls) {
				float side_here = smoothstep(0.045, 0.055, abs(rest.x)) * smoothstep(1.7, 1.715, rest.z) * smoothstep(-0.065, -0.05, back);
				shadow_here = max(side_here, max(smoothstep(-0.012, 0.012, back) * smoothstep(1.61, 1.64, rest.z), smoothstep(1.738, 1.765, rest.z))) * mix(0.85, 1.0, speck_here);
				// Gemalte Strähnen am Ohr bekommen den Ton der Locken.
				color = mix(color, hair_tint.rgb * (0.35 + 2.6 * dot(color, vec3(0.33))), smoothstep(0.45, 0.65, dim) * smoothstep(0.05, 0.06, abs(rest.x)) * smoothstep(1.6, 1.62, rest.z));
			}
			color = mix(color, mix(bald, hair_tint.rgb * 0.8, shadow_here), bare_here);
			NORMAL_MAP = mix(NORMAL_MAP, vec3(0.5, 0.5, 1.0), bare_here * 0.85);
			// Rasierte Kopfhaut spannt und glänzt, mit etwas Unruhe aus Poren und Stoppeln.
			ROUGHNESS = mix(ROUGHNESS, 0.36 + 0.2 * speck_here, bare_here);
			SPECULAR = mix(SPECULAR, 0.5, bare_here);
			color *= 1.0 + 0.16 * (texture(stains, rest.xz * 13.0 + back * 9.0).r - 0.5) * bare_here;
			hair *= 1.0 - bare_here;
		}
		vec3 forehead = color;
		if (hairline > 0.0) {
			// Das Modell endet mit einer glatten Kante. Darüber wachsen Strähnen, an den Schläfen tiefer, am Rand ausgefranst.
			float side = abs(rest.x);
			float comb = texture(stains, vec2(rest.x * 26.0, rest.z * 0.9)).r;
			float fine = texture(stains, vec2(rest.x * 110.0, rest.z * 2.2)).r;
			float over = rest.z - hairline + smoothstep(0.034, 0.07, side) * 0.03 + (comb - 0.5) * 0.008 + (fine - 0.5) * 0.02;
			float speckle = texture(stains, rest.xz * 60.0 + rest.y * 41.0).r;
			if (trim > 0.0) {
				// Einzelne kurze Haare lösen den Rand auf, statt einer Kante.
				over = rest.z - hairline + smoothstep(0.012, 0.058, side) * 0.012 - smoothstep(0.034, 0.05, side) * smoothstep(0.066, 0.056, side) * 0.012 + smoothstep(0.056, 0.07, side) * 0.034 + (speckle - 0.5) * 0.045 + (fine - 0.5) * 0.012;
			}
			float grown = smoothstep(-0.009, mix(0.011, 0.02, trim), over) * (1.0 - smoothstep(0.062, 0.07, side) * smoothstep(-0.02, -0.005, rest.y) * smoothstep(1.712, 1.702, rest.z));
			vec3 lock = (hair_tint.a > 0.0 ? hair_tint.rgb : vec3(0.022, 0.015, 0.011)) * mix(0.5, 1.9, 0.5 * comb + 0.5 * fine);
			if (trim > 0.0) {
				lock = hair_tint.rgb * mix(0.35, 1.75, smoothstep(0.25, 0.75, 0.4 * fine + 0.6 * speckle));
				// Kurze Haare stehen kreuz und quer, das Licht bricht sich daran.
				vec2 tuft = vec2(texture(stains, rest.xy * 48.0).r, texture(stains, rest.yz * 52.0 + 0.3).r) - 0.5;
				NORMAL_MAP.xy += tuft * 0.7 * smoothstep(0.0, 0.02, over);
			}
			color = mix(color, lock, grown);
			hair = max(hair, grown);
			if (cropped > 0.0) {
				// Rasierte Haut mit Stoppeln, an den Seiten dichter als oben.
				float bare = max(grown, smoothstep(0.004, 0.02, rest.y) * smoothstep(1.6, 1.64, rest.z) * (1.0 - smoothstep(0.066, 0.074, side) * smoothstep(0.03, 0.018, rest.y) * smoothstep(1.715, 1.7, rest.z)));
				// Um das Ohr entscheidet die Farbe, was Haar ist und was Haut.
				bare = max(bare, (1.0 - smoothstep(0.25, 0.42, high)) * smoothstep(0.05, 0.058, side) * smoothstep(-0.055, -0.04, rest.y) * smoothstep(1.595, 1.615, rest.z));
				float speck = texture(stains, rest.xz * 46.0 + rest.y * 31.0).r;
				float crown = max(smoothstep(1.745, 1.785, rest.z + (fine - 0.5) * 0.03), smoothstep(-0.01, -0.06, rest.y + (fine - 0.5) * 0.03) * smoothstep(0.07, 0.055, side));
				vec3 scalp = vec3(0.52, 0.285, 0.2) * skin * mix(0.85, 1.12, texture(stains, rest.xy * 6.0).r);
				vec3 stubble = mix(scalp * 0.55, hair_tint.rgb, 0.75) * mix(0.55, 1.45, speck);
				color = mix(color, mix(scalp, stubble, cropped * mix(0.95, 0.06, crown)), bare);
				vec2 tuft = abs(vec2(side - 0.036, rest.z - 1.706)) / vec2(0.026, 0.009);
				color = mix(color, hair_tint.rgb * mix(0.4, 1.1, comb), (1.0 - smoothstep(0.7, 1.1, max(tuft.x, tuft.y))) * smoothstep(0.0, -0.05, rest.y) * (1.0 - smoothstep(0.2, 0.4, high)) * 0.8);
				NORMAL_MAP = mix(NORMAL_MAP, vec3(0.5, 0.5, 1.0), bare * 0.8);
				strand = mix(strand, 0.4, bare);
				// Stirn und Gesicht bleiben Haut, grau ist er nur an Schläfen und Hinterkopf.
				float open = smoothstep(0.0, -0.025, rest.y + (fine - 0.5) * 0.012) * smoothstep(0.08, 0.07, side);
				color = mix(color, forehead, open);
				hair *= 1.0 - open;
			}
		}
		// Auch der gemalte Pony vor dem Haaransatz.
		hair = airy && !shaved ? max(hair, (1.0 - smoothstep(0.08, 0.2, high)) * smoothstep(1.712, 1.725, rest.z)) : hair;
		ROUGHNESS = mix(ROUGHNESS, mix(mix(0.36, 0.6, strand), 0.88, max(trim, pressed || airy ? 0.75 : 0.0)), hair);
		SPECULAR = mix(SPECULAR, 0.2, airy ? hair : 0.0);
		SPECULAR = mix(SPECULAR, 0.2, hair * trim);
		if (lip_hair > 0.0) {
			// Zu den Enden schmaler und tiefer, ringsum ausgefranst.
			float out_there = abs(rest.x) / 0.034;
			float ragged = texture(stains, vec2(rest.x * 70.0, rest.z * 25.0)).r - 0.5;
			float up = (rest.z - 1.631 + 0.012 * out_there * out_there) / mix(0.0085, 0.0045, clamp(out_there, 0.0, 1.0));
			float under = (1.0 - smoothstep(0.45, 1.25, abs(up) + 0.7 * ragged)) * (1.0 - smoothstep(0.75, 1.08, out_there + 0.3 * ragged)) * smoothstep(0.0, -0.05, rest.y);
			color = mix(color, hair_tint.rgb * (0.7 + 0.8 * ragged), under * 0.75 * lip_hair);
		}
	}
	if (beard > 0.0) {
		float jaw = smoothstep(1.632, 1.605, rest.z) * smoothstep(1.52, 1.545, rest.z) * smoothstep(0.0, -0.03, rest.y);
		float lips = (1.0 - smoothstep(0.018, 0.028, abs(rest.x))) * (1.0 - smoothstep(0.006, 0.011, abs(rest.z - 1.607)));
		float hairs = texture(stains, rest.xz * 11.0).r;
		float dense = beard * jaw * (1.0 - lips) * mix(0.6, 1.0, hairs);
		color *= mix(vec3(1.0), vec3(0.42, 0.38, 0.36), min(dense, 1.0) * (1.0 - 0.6 * hair_tint.a));
		// Über 1 wird aus Stoppeln ein kurzer Vollbart in Haarfarbe.
		color = mix(color, mix(vec3(0.02, 0.014, 0.01), hair_tint.rgb * 0.8, hair_tint.a) * mix(0.6, 1.5, hairs), clamp(beard - 1.0, 0.0, 1.0) * jaw * (1.0 - lips) * 0.85);
		ROUGHNESS = mix(ROUGHNESS, 0.85, jaw * clamp(beard - 1.0, 0.0, 1.0));
	}
	if (shoes.a > 0.0) {
		// Zwei der drei Körper haben höhere Schuhe aus hellem Leder, der Stoff darüber ist blau.
		float shoe = max(1.0 - smoothstep(0.1, 0.108, rest.z), leather * step(rest.z, 0.2));
		float base = 1.0 - smoothstep(0.024, 0.029, rest.z);
		// Zwei helle Streifen an der Seite, wie bei einem Laufschuh
		float stripe = max(band(rest.y + 0.01 - rest.z * 0.5, 0.007), band(rest.y - 0.016 - rest.z * 0.5, 0.007)) * step(rest.z, 0.085);
		vec3 upper = mix(shoes.rgb * (0.75 + 1.2 * high), vec3(0.92), stripe);
		color = mix(color, mix(upper, sole, base), shoe);
		gold_here = shoes_gold ? max(gold_here, shoe * (1.0 - base) * (1.0 - stripe)) : gold_here;
		EMISSION += sole * sole_glow * base * shoe;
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
	if (badge > 0) {
		// Wie ein Trikot: groß auf dem Rücken, klein auf der Brust; auf dem Helm vorn, hinten und als Streifen.
		vec2 number = vec2(0.0);
		if (shell) {
			number = digit(vec2(rest.x * -sign(rest.y), rest.z - 1.765) / 0.016, badge) * step(0.06, abs(rest.y));
			number = max(number, vec2(band(rest.x, 0.012), band(rest.x, 0.017)) * step(1.812, rest.z));
		} else if (fabric) {
			number = rest.y > 0.0 ? digit(vec2(-rest.x, rest.z - 1.29) / 0.062, badge) : digit(vec2(rest.x + 0.095, rest.z - 1.3) / 0.021, badge);
			number *= step(abs(rest.x), 0.2);
		}
		color = mix(mix(color, vec3(0.012, 0.015, 0.025), number.y), badge_tint, number.x);
		ROUGHNESS = mix(ROUGHNESS, 0.5, number.y);
	}
	if (jersey > 0 && fabric && rest.y > 0.0 && abs(rest.x) < 0.2) {
		vec2 number = digit(vec2(-rest.x, rest.z - 1.24) / 0.075, jersey);
		color = mix(mix(color, vec3(0.012, 0.013, 0.016), number.y), vec3(0.012, 0.085, 0.42), number.x);
	}
	if (gold_here > 0.0) {
		METALLIC = mix(METALLIC, 0.8, gold_here);
		vec3 bent = normalize(NORMAL + (TANGENT * (NORMAL_MAP.x * 2.0 - 1.0) + BINORMAL * (NORMAL_MAP.y * 2.0 - 1.0)) * 1.3);
		if (tailored && fabric && orange > 0.5) {
			// Stoff aus Goldfäden, keine glatte Folie
			ROUGHNESS = mix(ROUGHNESS, 0.6, gold_here);
			color *= mix(1.0, 0.45, gold_here);
			EMISSION += cloth_gold(bent, VIEW, VIEW_MATRIX, weave, cloth_seen(UV, 1.5)) * gold_here;
		} else {
			// Schuhe und Handschuhe: Nähte, Knicke und Narben brechen den Glanz, in Rillen bleibt es dunkel.
			ROUGHNESS = mix(ROUGHNESS, 0.36, gold_here);
			color *= mix(1.0, 0.5, gold_here);
			EMISSION += gold_shine(bent, VIEW, VIEW_MATRIX) * 0.5 * mix(0.55, 1.1, smoothstep(0.02, 0.16, high)) * gold_here;
		}
	}
	ALBEDO = min(color, vec3(1.0));
	if (!FRONT_FACING) {
		// Das offene Ende des Ärmels bekommt das Licht seiner Oberseite: So wirkt es geschlossen statt wie ein kantiges Loch.
		NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz + VIEW * 0.35);
		NORMAL_MAP_DEPTH = 0.0;
	}
	if (!face) {
		// Rückwurf vom Boden, wie im Gesicht
		BACKLIGHT = ALBEDO * 0.2 * (1.0 - gold_here);
	}
}
