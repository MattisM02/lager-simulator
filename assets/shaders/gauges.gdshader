shader_type spatial;

// Rundinstrumente hinter dem Lenkrad: links Drehzahl, rechts Tempo, dazwischen Kontrollleuchten. UV über die ganze Tafel.

/** Anteil des Vollausschlags. */
instance uniform float revs = 0.12;
instance uniform float pace = 0.0;
/** Blinker links, rechts; Licht; Tank. */
instance uniform vec4 tell = vec4(0.0, 0.0, 0.0, 0.6);

const float SWEEP = 4.1;

float dial(vec2 p, float value, float steps, out vec3 ink) {
	float r = length(p);
	float angle = atan(p.x, p.y);
	float soft = fwidth(r) + 0.002;
	float place = (angle + SWEEP * 0.5) / SWEEP;
	float on = step(0.0, place) * step(place, 1.0);
	float major = abs(fract(place * steps + 0.5) - 0.5) / steps * SWEEP * r;
	float minor = abs(fract(place * steps * 4.0 + 0.5) - 0.5) / (steps * 4.0) * SWEEP * r;
	float marks = max(smoothstep(0.022, 0.012, major) * step(0.74, r), smoothstep(0.012, 0.005, minor) * step(0.84, r)) * step(r, 0.92) * step(-0.02, place) * step(place, 1.02);
	float edge = smoothstep(soft, 0.0, abs(r - 0.97) - 0.015);
	float aim = (value - 0.5) * SWEEP;
	vec2 way = vec2(sin(aim), cos(aim));
	float along = dot(p, way);
	float off = abs(p.x * way.y - p.y * way.x);
	float needle = smoothstep(0.03, 0.016, off + along * 0.012) * step(-0.12, along) * step(along, 0.8);
	ink = vec3(0.85, 0.9, 0.95) * marks * on + vec3(0.35) * edge;
	ink = mix(ink, vec3(1.0, 0.16, 0.05), needle);
	ink = mix(ink, vec3(0.02), smoothstep(0.13, 0.11, r));
	return smoothstep(1.0 + soft, 1.0, r);
}

float arrow(vec2 p) {
	return step(abs(p.y), 0.05) * step(-0.1, p.x) * step(p.x, 0.0) + step(0.0, p.x) * step(abs(p.y) + p.x, 0.11);
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(5.0, -2.2);
	vec3 left;
	vec3 right;
	float a = dial(p + vec2(1.25, 0.0), revs, 7.0, left);
	float b = dial(p - vec2(1.25, 0.0), pace, 6.0, right);
	vec3 ink = left * a + right * b;
	ink += vec3(0.1, 1.0, 0.2) * (arrow(vec2(-p.x - 0.2, p.y - 0.45) * 0.8) * (0.04 + tell.x * 2.0) + arrow(vec2(p.x - 0.2, p.y - 0.45) * 0.8) * (0.04 + tell.y * 2.0));
	// Tankanzeige als Balken
	vec2 bar = p + vec2(0.0, 0.62);
	ink += vec3(0.8, 0.85, 0.9) * step(abs(bar.x), 0.18) * step(abs(bar.y), 0.035) * mix(0.12, 0.8, step(bar.x, tell.w * 0.36 - 0.18));
	ALBEDO = vec3(0.012) + ink * 0.35;
	EMISSION = ink * mix(0.12, 0.9, tell.z);
	ROUGHNESS = 0.35;
}
