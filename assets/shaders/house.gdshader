shader_type spatial;

// Haus oder Gewerbehalle in einem Zeichenaufruf: Putz, Ziegel, Fenster mit Licht dahinter, Tür und Tor.
// UV in Metern auf der Fläche, UV2 = Größe der Fläche. COLOR.r × 8: 0 Wand, 1 Dach, 2 Schornstein, 3 Holz und Traufe, 4 Halle.
// COLOR.g: 1 = Vorderseite mit Tür, 0.5 = Giebel, 0 = sonst.

uniform sampler2D stains : repeat_enable, filter_linear_mipmap_anisotropic;

instance uniform vec4 wall : source_color = vec4(0.85, 0.8, 0.7, 1.0);
instance uniform vec4 roof : source_color = vec4(0.4, 0.17, 0.11, 1.0);
/** Anteil der Fenster mit Licht. */
instance uniform float lit = 0.4;
instance uniform float seed = 0.0;
/** Klappläden an den Fenstern. */
instance uniform float shutters = 0.0;

float luck(vec2 p) {
	return fract(sin(dot(p + seed, vec2(12.9898, 78.233))) * 43758.5453);
}

float frame(vec2 p, vec2 size) {
	vec2 d = size - abs(p);
	return min(d.x, d.y);
}

float inside(float away) {
	float soft = max(fwidth(away), 0.002);
	return smoothstep(-soft * 0.5, soft * 0.5, away);
}

/** Zeichnet eine Scheibe: Rahmen, Sprosse, Gardine, Licht. */
void window(vec2 p, vec2 size, float id, float share, inout vec3 color, inout float rough, inout float shine, inout vec3 glow) {
	float pane = frame(p, size);
	float hole = inside(pane + 0.07);
	if (hole <= 0.0) {
		return;
	}
	float glass = inside(pane) * inside(abs(p.x) - 0.022);
	bool on = luck(vec2(id, 3.0)) < share;
	vec3 warm = mix(vec3(1.0, 0.62, 0.28), vec3(1.0, 0.82, 0.58), luck(vec2(id, 7.0)));
	// Ein Fernseher flackert blau.
	if (luck(vec2(id, 11.0)) > 0.9) {
		warm = vec3(0.4, 0.55, 1.0) * (0.75 + 0.25 * sin(TIME * 5.0 + id) * sin(TIME * 2.3));
	}
	float curtain = smoothstep(0.35, 0.9, abs(p.x) / size.x) * (0.75 + 0.25 * sin(p.x * 60.0));
	float room = (0.55 + 0.45 * smoothstep(-size.y, size.y, p.y)) * mix(1.0, 0.45, curtain);
	color = mix(color, vec3(0.75, 0.74, 0.7), hole);
	color = mix(color, vec3(0.02, 0.025, 0.03) + vec3(0.09) * curtain, glass);
	// Schatten der Laibung oben
	color *= 1.0 - 0.45 * smoothstep(0.1, 0.0, size.y - p.y) * hole;
	rough = mix(rough, 0.08, glass);
	shine = mix(shine, 0.7, glass);
	if (on) {
		glow += warm * room * glass * 1.5;
	}
}

void fragment() {
	// Gerundet: Interpoliert schwankt die Größe um ein Haar, und bei glatten Teilern flimmert die Zahl der Fenster.
	vec2 area = floor(UV2 * 100.0 + 0.5) * 0.01 + 0.001;
	int stuff = int(COLOR.r * 8.0 + 0.5);
	// Gerundet: Interpoliert schwankt der Wert, und mit ihm der Würfel für jedes Fenster.
	float side = floor(COLOR.b * 100.0 + 0.5);
	float blot = texture(stains, UV * 0.11 + seed).r;
	float fine = texture(stains, UV * 0.9).r;
	vec3 color = wall.rgb;
	float rough = 0.95;
	float shine = 0.3;
	vec3 glow = vec3(0.0);
	if (stuff == 0) {
		color *= 0.86 + 0.18 * blot + 0.08 * fine;
		// Sockel, Spritzwasser, Regenfahnen
		color = mix(color, vec3(0.2, 0.19, 0.18), inside(0.4 - UV.y));
		color *= 1.0 - 0.3 * smoothstep(1.2, 0.3, UV.y + blot * 0.6);
		float floors = max(floor((area.y + 0.2) / 2.7), 1.0);
		float level = floor((UV.y - 0.35) / 2.7);
		bool gable = COLOR.g > 0.3 && COLOR.g < 0.7;
		bool front = COLOR.g > 0.7;
		float count = max(floor(area.x / (gable ? 3.6 : 2.6)), 1.0);
		if (gable && level >= floors) {
			// Ein Fenster unterm Dach
			count = 1.0;
		}
		float step_x = area.x / count;
		float column = floor(UV.x / step_x);
		vec2 p = vec2(UV.x - (column + 0.5) * step_x, UV.y - 0.35 - level * 2.7 - 1.5);
		float id = column + level * 17.0 + side * 113.0;
		bool door = front && level < 0.5 && column == floor(count * 0.5);
		if (door) {
			vec2 d = vec2(p.x, UV.y - 1.35);
			float leaf = frame(d, vec2(0.52, 1.05));
			color = mix(color, vec3(0.7, 0.69, 0.66), inside(leaf + 0.09));
			vec3 wood = mix(vec3(0.16, 0.07, 0.035), vec3(0.05, 0.12, 0.1), step(0.5, luck(vec2(5.0))));
			color = mix(color, wood * (0.8 + 0.3 * fine), inside(leaf));
			float light_pane = frame(d - vec2(0.0, 0.5), vec2(0.28, 0.3));
			color = mix(color, vec3(0.05), inside(light_pane));
			glow += vec3(1.0, 0.7, 0.4) * inside(light_pane) * step(0.01, lit) * 1.2;
			color = mix(color, vec3(0.6), inside(0.03 - length(d - vec2(0.4, -0.05))));
			// Lampe über der Tür
			glow += vec3(1.0, 0.72, 0.42) * wall.rgb * step(0.01, lit) * exp(-length((UV - vec2((column + 0.5) * step_x, 2.6)) * vec2(1.0, 0.8)) * 2.4) * 0.9;
		} else if (level >= 0.0 && (level < floors || (gable && UV.y < area.y + 2.3)) && level < floors + 1.0) {
			vec2 size = vec2(0.52, 0.62);
			float away = abs(p.x) - size.x;
			if (shutters > 0.5 && !gable) {
				float leaf = frame(vec2(away - 0.32, p.y), vec2(0.22, size.y + 0.04));
				color = mix(color, roof.rgb * 0.8 * (0.75 + 0.25 * step(0.3, fract(p.y * 14.0))), inside(leaf));
			}
			color *= 1.0 - 0.3 * inside(frame(p + vec2(0.0, 0.76), vec2(0.62, 0.04)));
			window(p, size, id, lit, color, rough, shine, glow);
		}
	} else if (stuff == 1) {
		// Dachpfannen in versetzten Reihen
		float row = UV.y / 0.32;
		float tile = UV.x / 0.24 + 0.5 * mod(floor(row), 2.0);
		float far = clamp(1.0 - fwidth(row) * 1.6, 0.0, 1.0);
		float bump = mix(0.8, (0.55 + 0.45 * smoothstep(0.0, 0.25, fract(row))) * (0.8 + 0.3 * sin(fract(tile) * PI)), far);
		color = roof.rgb * bump * (0.75 + 0.35 * luck(floor(vec2(tile, row))) * far + 0.25 * blot);
		// Moos
		color = mix(color, vec3(0.08, 0.1, 0.035), smoothstep(0.55, 0.85, blot + 0.15 * fine) * 0.6);
		rough = 0.8;
	} else if (stuff == 2) {
		vec2 brick = vec2(UV.x / 0.25 + 0.5 * mod(floor(UV.y / 0.08), 2.0), UV.y / 0.08);
		float gap = step(0.08, fract(brick.x)) * step(0.14, fract(brick.y));
		color = mix(vec3(0.35, 0.33, 0.3), vec3(0.3, 0.11, 0.07) * (0.7 + 0.6 * luck(floor(brick))), gap);
	} else if (stuff == 3) {
		color = vec3(0.55, 0.53, 0.49) * (0.75 + 0.3 * blot);
		rough = 0.7;
	} else {
		// Gewerbehalle: Trapezblech, Farbband, Fensterband, Tor
		float rib = fract(UV.x * 3.3);
		color *= 0.9 + 0.12 * smoothstep(0.0, 0.15, rib) * smoothstep(0.62, 0.45, rib) * clamp(1.0 - fwidth(UV.x) * 5.0, 0.0, 1.0);
		color *= 1.0 - 0.22 * smoothstep(1.6, 0.2, UV.y + blot) - 0.1 * blot;
		color = mix(color, roof.rgb, inside(0.4 - abs(UV.y - area.y + 0.75)));
		rough = 0.6;
		if (COLOR.g > 0.3) {
			float count = max(floor(area.x / 5.0), 1.0);
			float step_x = area.x / count;
			float column = floor(UV.x / step_x);
			vec2 p = vec2(UV.x - (column + 0.5) * step_x, UV.y);
			if (COLOR.g > 0.7 && luck(vec2(column, 2.0)) < 0.45) {
				float gate = frame(p - vec2(0.0, 1.9), vec2(1.7, 1.9));
				color = mix(color, vec3(0.05), inside(gate + 0.12));
				color = mix(color, vec3(0.42, 0.44, 0.45) * (0.85 + 0.15 * step(0.08, fract(UV.y * 1.9))), inside(gate));
			} else {
				window(p - vec2(0.0, 3.0), vec2(1.7, 0.45), column + side * 57.0, lit, color, rough, shine, glow);
			}
		}
	}
	ALBEDO = color;
	ROUGHNESS = rough;
	SPECULAR = shine;
	EMISSION = glow;
}
