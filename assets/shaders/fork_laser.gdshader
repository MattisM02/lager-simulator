shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, depth_test_disabled, cull_disabled;
// Gabellaser: Rahmen um das Ziel, dazu die Linie der Gabel mit ihrer Mitte. UV.x = Meter quer ab der
// Mitte des Ziels, UV.y = Meter über seinem Boden.

const vec3 OFF = vec3(1.0, 0.16, 0.08);
const vec3 AIM = vec3(1.0, 0.62, 0.08);
const vec3 FITS = vec3(0.15, 1.0, 0.42);

/** Breite und Höhe des Rahmens. */
uniform vec2 frame = vec2(0.86, 1.3);
/** Wo die Gabel gerade steht. */
uniform vec2 fork = vec2(0.0);
uniform float side_fits = 0.0;
uniform float height_fits = 0.0;
uniform float strength = 1.0;

float line(float d, float width) {
	return smoothstep(width + 0.006, width - 0.002, abs(d)) + exp(-abs(d) * 38.0) * 0.28;
}

void fragment() {
	// Nur die Ecken des Rahmens, damit die Ware dahinter frei bleibt.
	vec2 p = vec2(abs(UV.x), abs(UV.y - frame.y * 0.5));
	vec2 half_frame = frame * 0.5;
	vec2 corner = step(half_frame - 0.24, p) * step(p, half_frame + 0.02);
	float edge = max(line(p.x - half_frame.x, 0.018) * corner.y, line(p.y - half_frame.y, 0.018) * corner.x);
	float both = side_fits * height_fits;

	float ends = smoothstep(0.62, 0.5, abs(UV.x - fork.x));
	float beam = line(UV.y - fork.y, 0.015) * ends;
	// Strich in der Gabelmitte, Gegenstück am Boden des Ziels.
	float tick = line(UV.x - fork.x, 0.015) * smoothstep(0.13, 0.11, abs(UV.y - fork.y));
	float goal = line(UV.x, 0.015) * smoothstep(0.17, 0.15, UV.y) * step(0.0, UV.y);

	vec3 color = mix(AIM, FITS, both) * max(edge, goal * 0.8);
	color += mix(OFF, FITS, height_fits) * beam + mix(OFF, FITS, side_fits) * tick;
	float light = max(max(edge, goal * 0.8), max(beam, tick));
	ALBEDO = color / max(light, 0.001) * 1.5;
	ALPHA = clamp(light, 0.0, 1.0) * mix(0.88, 1.0, both) * strength;
}
