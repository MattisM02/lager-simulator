shader_type spatial;
render_mode cull_disabled;

// Ein ganzes Auto in einem Zeichenaufruf. Die Karosserie ist eine glatte Fläche ohne Fugen; Scheiben, Türspalten,
// Leuchten und Grill zeichnet dieser Shader an ihren Platz (Maße kommen aus CarModel.KINDS).
// UV: x = Lage längs, y = Lage im Querschnitt (0–1 Flanke, 1–2 Seitenscheibe, 2–3 Dach oder Haube bis zur Mitte).
// UV2: Karosserie: Dachhöhe und Gürtellinie an dieser Stelle. Räder: Höhe und Lage der Achse.
// COLOR.r × 16: Baustoff, siehe CarModel.Stuff.

uniform sampler2D stains : repeat_enable, filter_linear_mipmap_anisotropic;
/** Seitenscheibe von/bis, dazwischen bis zu zwei Pfosten. */
uniform vec4 side_glass = vec4(-0.8, 1.3, 0.35, 9.0);
/** Frontscheibe von/bis, Heckscheibe von/bis. */
uniform vec4 end_glass = vec4(-1.1, -0.4, 0.9, 1.5);
/** Türspalten. */
uniform vec4 seams = vec4(-0.75, 0.35, 1.2, 9.0);
/** Motorhaube ab, Heckklappe ab. */
uniform vec2 lids = vec2(-1.1, 1.6);
/** Leuchten: |x| von/bis, Höhe von/bis. */
uniform vec4 front_lamp = vec4(0.45, 0.85, 0.6, 0.74);
uniform vec4 rear_lamp = vec4(0.5, 0.85, 0.7, 0.9);
/** Grill: halbe Breite, Höhe von/bis, Zahl der Lamellen. */
uniform vec4 grille = vec4(0.4, 0.5, 0.62, 3.0);
/** Unterer Lufteinlass: halbe Breite, Höhe von/bis; Höhe des Kennzeichens hinten. */
uniform vec4 intake = vec4(0.6, 0.28, 0.4, 0.55);
/** Achsen vorn und hinten, Radradius, halbe Wagenbreite. */
uniform vec4 axles = vec4(-1.35, 1.35, 0.32, 0.9);
/** Bug und Heck. */
uniform vec2 ends = vec2(-2.2, 2.2);
/** Unlackierter Kunststoff bis zu dieser Höhe. */
uniform float skirt = 0.3;

// Heller Dunst heißt Tag: Dann blendet eine Lampe nicht.
global uniform vec4 haze;
instance uniform vec4 coat : source_color = vec4(0.5, 0.5, 0.52, 1.0);
/** Tempo der Räder: gerollte Strecke in m. */
instance uniform float roll = 0.0;
instance uniform float brake = 0.0;
/** Blinker links, rechts. */
instance uniform vec2 blink = vec2(0.0);
instance uniform float lights = 0.0;
instance uniform float dirt = 0.4;
/** Eigener Wagen von innen: Scheiben und Dach entfallen. */
instance uniform bool open = false;

varying vec3 at;
varying flat int stuff;

void vertex() {
	stuff = int(COLOR.r * 16.0 + 0.5);
	if (stuff == 6 || stuff == 7) {
		// Der Trecker hat vorn kleinere Räder: Dann steht der Halbmesser in COLOR.g.
		float turn = -roll / (COLOR.g > 0.0 ? COLOR.g : axles.z);
		vec2 hub = UV2;
		mat2 spin = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)));
		VERTEX.yz = hub + spin * (VERTEX.yz - hub);
		NORMAL.yz = spin * NORMAL.yz;
	}
	if (open && stuff == 0) {
		// Aus dem Fahrersitz verschwände die abfallende Haube ganz: Vorn liegt sie dort höher.
		VERTEX.y += 0.16 * smoothstep(end_glass.x, ends.x + 0.35, VERTEX.z) * smoothstep(0.6, 0.85, VERTEX.y);
	}
	at = VERTEX;
}

/** Abstand nach innen vom runden Eck zweier Kanten. */
float corner(float a, float b, float r) {
	return a > r && b > r ? min(a, b) : r - length(max(vec2(r) - vec2(a, b), 0.0));
}

float frame(vec2 p, vec4 area, float r) {
	return corner(min(p.x - area.x, area.y - p.x), min(p.y - area.z, area.w - p.y), r);
}

float line(float away, float half_width) {
	float soft = max(fwidth(away), 0.0005);
	return (1.0 - smoothstep(half_width - soft * 0.5, half_width + soft, abs(away))) * min(1.0, half_width / soft + 0.25);
}

float inside(float away) {
	float soft = max(fwidth(away), 0.0006);
	return smoothstep(-soft * 0.5, soft * 0.5, away);
}

void fragment() {
	vec3 color = coat.rgb;
	float rough = 0.24;
	float metal = 0.0;
	float shine = 0.5;
	float gloss = 1.0;
	vec3 glow = vec3(0.0);
	vec3 grime_look = vec3(0.21, 0.18, 0.14);
	float side = sign(at.x);
	float turn = side < 0.0 ? blink.x : blink.y;
	float speck = texture(stains, at.zy * 0.42 + at.x * 0.3).r;
	float fine = texture(stains, at.zy * 2.1 + at.x).r;
	float grime = dirt * clamp(1.25 - at.y * 1.5 + (speck - 0.5) * 0.9, 0.0, 1.0);

	if (stuff == 0) {
		float across = abs(at.x);
		bool front = at.z < 0.0;
		vec2 axle = vec2(at.z - (front ? axles.x : axles.y), at.y - axles.z);
		float arch = axle.y > 0.0 ? length(axle) : abs(axle.x);
		if (across > axles.w * 0.62 && UV.y < 1.0 && arch < axles.z + 0.055) {
			discard;
		}
		if (!FRONT_FACING) {
			if (open) {
				discard;
			}
			color = vec3(0.012);
			rough = 0.95;
			gloss = 0.0;
			grime = 0.0;
		} else {
			float band_high = max(UV2.x - 0.07 - UV2.y, 0.0);
			float glass = -1.0;
			// Seitenscheiben
			if (UV.y > 0.9 && UV.y < 2.1) {
				float up = (UV.y - 1.0) * band_high - 0.022;
				float down = (2.0 - UV.y) * band_high - 0.03;
				float along = min(at.z - side_glass.x, side_glass.y - at.z);
				along = min(along, min(abs(at.z - side_glass.z), abs(at.z - side_glass.w)) - 0.04);
				glass = corner(min(up, down), along, 0.05);
			}
			// Front- und Heckscheibe
			if (UV.y > 2.0) {
				float slant = max(length(vec2(dFdx(at.y), dFdy(at.y))) / max(length(vec2(dFdx(UV.x), dFdy(UV.x))), 1e-5), 0.0);
				float reach = sqrt(1.0 + min(slant * slant, 9.0));
				float wide = (UV.y - 2.0) * axles.w * 0.9 - 0.055;
				float fore = min(UV.x - end_glass.x, end_glass.y - UV.x) * reach - 0.02;
				float aft = min(UV.x - end_glass.z, end_glass.w - UV.x) * reach - 0.02;
				glass = max(corner(wide, fore, 0.06), corner(wide, aft, 0.07));
			}
			if (open && (glass > -0.03 || (UV.y > 1.0 && at.z > end_glass.x + 0.02))) {
				discard;
			}
			float seam = 0.0;
			if (UV.y < 1.0) {
				float reach = inside(at.y - skirt - 0.02);
				for (int i = 0; i < 4; i++) {
					// Hinter dem Radkasten knickt die Türkante mit ihm.
					seam = max(seam, line(at.z - seams[i] - 0.03 * sin(at.y * 2.5), 0.0035) * reach);
				}
				seam = max(seam, line(at.y - skirt - 0.02, 0.003) * inside(at.z - seams.x) * inside(max(seams.y, seams.z < 8.0 ? seams.z : seams.y) - at.z));
				seam *= inside(arch - axles.z - 0.07);
				seam = max(seam, line(arch - axles.z - 0.075, 0.003) * 0.35 * step(axles.w * 0.6, across));
			}
			if (UV.y > 0.8 && UV.y < 3.0) {
				seam = max(seam, line(UV.y - 2.12, 0.012) * inside(lids.x - UV.x) * inside(at.z - ends.x - 0.16) * step(2.0, UV.y + 0.02));
				seam = max(seam, line(UV.x - lids.x, 0.004) * step(2.0, UV.y));
				seam = max(seam, line(UV.x - lids.y, 0.004) * step(2.0, UV.y) * step(lids.y, 8.0));
			}
			color *= 1.0 - 0.85 * seam;
			gloss *= 1.0 - seam;
			// Steinschläge vorn, feine Kratzer überall
			float chips = smoothstep(0.79, 0.86, fine) * smoothstep(-0.5, -1.0, at.z / -ends.x);
			color = mix(color, vec3(0.42, 0.41, 0.39), chips * dirt * 0.6);
			rough += 0.12 * speck * dirt;
			// Schweller, Radlauf und Stoßfängerkante aus Kunststoff
			float trim = inside(skirt - at.y);
			color = mix(color, vec3(0.022, 0.023, 0.026), trim);
			rough = mix(rough, 0.62, trim);
			gloss *= 1.0 - trim;
			float facing = front ? at.z - ends.x : ends.y - at.z;
			if (facing < 0.55) {
				vec4 lamp = front ? front_lamp : rear_lamp;
				// Um die Ecke herum läuft die Leuchte schmal aus.
				float outward = across + max(facing - 0.1, 0.0) * 0.9;
				vec4 area = lamp;
				area.y = lamp.y + 0.2;
				area.z += max(outward - lamp.y + 0.08, 0.0) * 0.12;
				float cover = frame(vec2(outward, at.y), area, 0.028);
				vec2 mid = vec2(outward, at.y);
				float high = lamp.w - lamp.z;
				if (cover > -0.012) {
					float lit = inside(cover);
					vec3 look = vec3(0.01);
					if (front) {
						// Zwei Linsen, darüber ein Lichtstreifen, außen der Blinker
						float bowl = length((mid - vec2(mix(lamp.x, lamp.y, 0.42), mix(lamp.z, lamp.w, 0.42))) / (high * 0.34));
						float second = length((mid - vec2(mix(lamp.x, lamp.y, 0.78), mix(lamp.z, lamp.w, 0.45))) / (high * 0.26));
						look = mix(vec3(0.045, 0.05, 0.055), vec3(0.5, 0.52, 0.55), smoothstep(1.15, 0.95, bowl) * (0.35 + 0.65 * smoothstep(0.55, 0.95, bowl)));
						look = mix(look, vec3(0.42, 0.44, 0.46), smoothstep(1.15, 0.95, second) * smoothstep(0.4, 1.0, second));
						float strip = line(at.y - lamp.w + 0.02, 0.008) * inside(cover - 0.006);
						look = mix(look, vec3(0.75), strip);
						glow += lights * (vec3(1.0, 0.93, 0.8) * (smoothstep(0.8, 0.1, bowl) * 9.0 + smoothstep(1.3, 0.6, bowl) * 0.8) + vec3(0.9, 0.95, 1.0) * strip * 2.0);
						// Der Blinker ist aus nur eine helle Kammer mit gelber Birne.
						float amber = inside(outward - lamp.y - 0.015);
						look = mix(look, vec3(0.34, 0.29, 0.24) * (0.8 + 0.2 * sin(at.y * 300.0) * (1.0 - smoothstep(0.003, 0.008, fwidth(at.y)))), amber * 0.8);
						glow += vec3(1.0, 0.36, 0.02) * amber * turn * 5.0;
					} else {
						// Unten Rückfahrlicht und Blinker, oben Schluss- und Bremslicht mit feinen Rippen
						float part = (at.y - lamp.z) / high;
						float ribs = 0.8 + 0.2 * sin(at.y * 420.0) * (1.0 - smoothstep(0.002, 0.006, fwidth(at.y)));
						float red = inside(at.y - mix(lamp.z, lamp.w, 0.4));
						float inner = inside(mix(lamp.x, lamp.y, 0.45) - outward);
						look = mix(mix(vec3(0.42, 0.17, 0.02), vec3(0.5, 0.5, 0.52), inner), vec3(0.34, 0.008, 0.01), red) * ribs;
						float core = smoothstep(0.0, 0.03, cover) * ribs;
						glow += vec3(1.0, 0.025, 0.012) * red * core * (lights * 0.9 + brake * 6.0);
						glow += vec3(1.0, 0.34, 0.02) * (1.0 - red) * (1.0 - inner) * core * turn * 5.0;
					}
					look *= 1.0 - 0.8 * line(cover, 0.006);
					color = mix(color, look, inside(cover + 0.01));
					rough = mix(rough, 0.06, lit);
					gloss = max(gloss, lit);
					grime *= 1.0 - 0.6 * lit;
				}
			}
			if (facing < 0.3) {
				if (front) {
					float mouth = frame(vec2(at.x, at.y), vec4(-grille.x, grille.x, grille.y, grille.z), 0.03);
					float low = frame(vec2(at.x, at.y), vec4(-intake.x, intake.x, intake.y, intake.z), 0.035);
					float gap = inside(max(mouth, low));
					float slat = abs(fract((at.y - grille.y) / (grille.z - grille.y) * grille.w) - 0.5);
					vec3 mesh = mix(vec3(0.05, 0.052, 0.056), vec3(0.004), smoothstep(0.2, 0.3, slat));
					color = mix(color, mesh, gap);
					color = mix(color, vec3(0.32, 0.33, 0.35), line(mouth, 0.007));
					rough = mix(rough, 0.45, gap);
					gloss *= 1.0 - gap;
				} else {
					// Stoßfänger und Heckklappe
					float split = max(line(at.y - intake.w - 0.1, 0.004), line(across - rear_lamp.x + 0.02, 0.0035) * step(intake.w + 0.1, at.y));
					color *= 1.0 - 0.8 * split * inside(-frame(vec2(across, at.y), rear_lamp, 0.03));
					float low = inside(intake.z - 0.06 - at.y);
					color = mix(color, vec3(0.022), low);
					rough = mix(rough, 0.6, low);
					gloss *= 1.0 - low;
				}
				// Kennzeichen: weiß, dunkle Zeichen, schwarzer Rand
				float high = front ? intake.z + 0.045 : intake.w;
				vec2 spot = vec2(at.x * (front ? 1.0 : -1.0), at.y - high);
				float plate = frame(spot, vec4(-0.25, 0.25, -0.052, 0.052), 0.012);
				if (plate > -0.008) {
					vec2 cell = vec2((spot.x + 0.215) / 0.054, (spot.y + 0.034) / 0.068);
					float id = floor(cell.x);
					vec2 mark = vec2(fract(cell.x), cell.y);
					float seedy = fract(sin(id * 12.98 + coat.r * 78.2 + coat.b * 37.7) * 43758.5);
					float ink = step(0.14, mark.x) * step(mark.x, 0.82) * step(0.0, mark.y) * step(mark.y, 1.0) * step(0.0, id) * step(id, 7.0) * step(0.5, abs(id - 2.0));
					float hole = step(0.34, mark.x) * step(mark.x, 0.62) * step(0.16 + 0.4 * step(0.5, seedy), mark.y) * step(mark.y, 0.84) + step(0.62, mark.x) * step(abs(mark.y - 0.5 - 0.3 * (seedy - 0.5)), 0.14);
					color = mix(vec3(0.02), mix(vec3(0.75, 0.76, 0.74), vec3(0.03), ink * (1.0 - min(hole, 1.0))), inside(plate));
					glow += vec3(0.5, 0.48, 0.42) * (front ? 0.0 : lights * 0.35) * inside(plate) * color;
					rough = 0.45;
					gloss = 0.3;
				}
			}
			if (glass > -0.022) {
				float pane = inside(glass);
				// Dichtung, dann Glas: innen dunkel, unten die Andeutung von Sitzen
				vec3 deep = vec3(0.009, 0.011, 0.013);
				float seats = 0.0;
				if (UV.y < 2.0) {
					float rest = min(length((vec2(at.z - side_glass.z + 0.16, at.y - UV2.y - 0.13)) / vec2(0.09, 0.12)), length((vec2(at.z - side_glass.z - 0.72, at.y - UV2.y - 0.13)) / vec2(0.09, 0.12)));
					seats = smoothstep(1.1, 0.95, rest) * step(at.z, side_glass.y - 0.1);
				}
				deep = mix(deep, vec3(0.03, 0.03, 0.032), seats);
				color = mix(vec3(0.01), deep, pane);
				rough = mix(0.5, 0.035, pane) + 0.12 * dirt * fine * pane;
				gloss = 0.0;
				shine = mix(0.3, 0.75, pane);
				grime *= 0.25;
			}
		}
	} else if (stuff == 1) {
		if (open && at.y < 0.6) {
			discard;
		}
		color = vec3(0.022, 0.023, 0.026);
		rough = 0.65;
		gloss = 0.0;
	} else if (stuff == 2) {
		color = vec3(0.62, 0.64, 0.66);
		rough = 0.22;
		metal = 0.9;
		gloss = 0.0;
	} else if (stuff == 3) {
		// Lackiertes Blech ohne Karosserie, etwa am Trecker
		color *= 0.9 + 0.2 * fine;
		rough = 0.38;
		gloss = 0.5;
		grime = dirt * clamp(1.5 - at.y * 0.75 + (speck - 0.5), 0.0, 1.0);
	} else if (stuff == 4) {
		// Heu: Halme längs, dunkle Lücken
		float straw = texture(stains, vec2(at.z * 0.9 + at.x * 3.0, at.y * 9.0 + at.x * 5.0)).r;
		color = mix(vec3(0.2, 0.13, 0.035), vec3(0.62, 0.47, 0.2), smoothstep(0.2, 0.75, straw));
		rough = 1.0;
		gloss = 0.0;
		grime = 0.0;
	} else if (stuff == 5) {
		// Bretter
		float board = fract(at.y * 5.5);
		color = vec3(0.3, 0.19, 0.1) * (0.65 + 0.6 * texture(stains, vec2(at.z * 0.25 + at.x * 0.25, floor(at.y * 5.5) * 0.37)).r) * mix(0.35, 1.0, step(0.05, board));
		rough = 0.9;
		gloss = 0.0;
	} else if (stuff == 12) {
		color = vec3(0.6, 0.62, 0.64);
		glow = vec3(1.0, 0.9, 0.7) * lights * mix(6.0, 0.22, smoothstep(0.02, 0.12, haze.g));
		rough = 0.1;
	} else if (stuff == 13) {
		vec2 check = step(0.5, fract(vec2(at.x + at.z, at.y) * 13.0));
		color = mix(vec3(0.3, 0.05, 0.035), vec3(0.42, 0.38, 0.32), (check.x + check.y) * 0.4);
		rough = 0.95;
		gloss = 0.0;
	} else if (stuff == 14) {
		color = vec3(0.5, 0.27, 0.17);
		rough = 0.6;
		gloss = 0.2;
	} else if (stuff == 6) {
		// Reifen: Flanke matt, Lauffläche mit Rillen
		float rim_away = length(at.yz - UV2);
		color = vec3(0.018) * (0.8 + 0.5 * fine);
		color *= 1.0 - 0.5 * step(axles.z * 0.96, rim_away) * step(COLOR.g, 0.0) * step(0.5, fract(at.x * 28.0));
		rough = 0.9;
		gloss = 0.0;
		grime = dirt * 0.45 * speck;
	} else if (stuff == 7) {
		color = vec3(0.46, 0.47, 0.49);
		rough = 0.32;
		metal = 0.75;
		gloss = 0.0;
		grime = dirt * (0.25 + 0.5 * speck);
	} else if (stuff == 8) {
		// Kofferaufbau: helle Platten mit Rahmen
		color = mix(vec3(0.72, 0.73, 0.72), coat.rgb, inside(0.16 - abs(at.y - 1.42)));
		color *= 1.0 - 0.35 * line(fract(at.z * 0.8) - 0.5, 0.006);
		rough = 0.5;
		gloss = 0.2;
		grime = dirt * clamp(0.9 - (at.y - 0.9) * 0.55 + (speck - 0.5), 0.0, 1.0) * 0.8;
	} else if (stuff == 9) {
		color = vec3(0.35, 0.01, 0.012);
		glow = vec3(1.0, 0.025, 0.012) * (lights * 0.9 + brake * 6.0);
		rough = 0.12;
	} else if (stuff == 10) {
		color = vec3(0.45, 0.18, 0.02);
		glow = vec3(1.0, 0.34, 0.02) * turn * 5.0;
		rough = 0.12;
	} else if (stuff == 11) {
		// Spiegelglas
		color = vec3(0.2, 0.23, 0.27) * (0.7 + 0.5 * fine);
		rough = 0.05;
		shine = 0.9;
		gloss = 0.0;
	}
	color = mix(color, grime_look * (0.7 + 0.6 * fine), clamp(grime, 0.0, 1.0) * 0.6);
	rough = mix(rough, 0.85, clamp(grime, 0.0, 1.0) * 0.8);
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = color;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = shine;
	EMISSION = glow;
	// Auch unter Staub glänzt der Lack noch ein wenig.
	CLEARCOAT = gloss * (1.0 - 0.75 * clamp(grime, 0.0, 1.0));
	CLEARCOAT_ROUGHNESS = 0.06;
}
