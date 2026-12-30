shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, cull_disabled;
// Rückfahrhilfe: leuchtende Spur auf dem Boden. UV.x = Meter quer ab der Mitte, UV.y = Meter hinter dem Heck.

uniform vec3 free : source_color = vec3(0.16, 0.72, 1.0);
uniform vec3 hit : source_color = vec3(1.0, 0.09, 0.05);
uniform float half_width = 0.4;
uniform float way = 3.0;
/** Meter bis zum Anstoßen; größer als way = freie Bahn. */
uniform float blocked = 99.0;
uniform float strength = 1.0;

void fragment() {
	float side = abs(UV.x);
	float inside = smoothstep(half_width + 0.01, half_width - 0.01, side);
	float edge = smoothstep(0.035, 0.022, abs(side - half_width));
	float halo = exp(-abs(side - half_width) * 16.0) * smoothstep(half_width + 0.16, half_width + 0.04, side);
	// Winkel laufen in Fahrtrichtung, jeder ganze Meter hat einen festen Strich.
	float arrow = fract((UV.y + side * 0.55 - TIME * 0.9) / 0.5);
	float chevron = smoothstep(0.0, 0.05, arrow) * smoothstep(0.3, 0.25, arrow) * smoothstep(0.28, 0.24, side);
	float metre = smoothstep(0.03, 0.018, abs(UV.y - round(UV.y))) * step(0.5, UV.y) * inside;
	float over = step(blocked, UV.y);
	float bar = smoothstep(0.07, 0.05, abs(UV.y - blocked)) * inside;

	float fade = 1.0 - 0.8 * smoothstep(0.0, way, UV.y);
	float light = max(edge, metre * 0.8) + halo * 0.35 + inside * 0.16 + chevron * 0.4 * (1.0 - over);
	// Hinter dem Hindernis schraffiert, davor eine Haltelinie.
	light += over * inside * 0.3 * step(0.5, fract((UV.x + UV.y) / 0.24));
	ALBEDO = mix(free, hit, max(over, step(0.01, bar))) * 1.7;
	ALPHA = clamp(max(light * fade, bar), 0.0, 0.95) * strength;
}
