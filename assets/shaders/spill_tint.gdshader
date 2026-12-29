shader_type spatial;
render_mode blend_mul, unshaded, depth_draw_never, shadows_disabled, fog_disabled;
// Was eine Lache an Licht schluckt: Nasser Beton wird dunkler, die Farbe der Flüssigkeit kommt mit der
// Tiefe dazu. Dünner Wein färbt den Boden also nur ein, statt ihn wie Lack zuzudecken.

#include "spill_shape.gdshaderinc"
/** So hell bleibt nasser Beton. */
uniform float wet = 0.66;
/** Wie kräftig Buntes und wie kräftig Dunkles je 2 mm Tiefe schluckt. */
uniform float tinting = 0.75;
uniform float darkening = 0.6;
/** Am Rand trocknet zuerst, was in der Flüssigkeit steckt: ein feiner dunkler Saum. */
uniform float seam = 0.3;
/** So viel der Tiefe färbt noch ganz am Rand. */
uniform float shallow = 0.35;
varying vec2 spot;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 at = fray(spot);
	vec4 here = shape(at);
	vec2 cover = covered(spot, here.r);
	float all = max(cover.x, cover.y);
	if (all < 0.004) {
		discard;
	}
	vec4 tone = texture(color_map, (at - origin) / map_size);
	float bright = max(max(tone.r, max(tone.g, tone.b)), 0.004);
	vec3 hue = max(tone.rgb / bright, vec3(0.02));
	float rim = (1.0 - smoothstep(EDGE, EDGE + 0.32, here.r)) * cover.x;
	// Zum Rand hin läuft die Lache dünn aus, dort scheint der Boden durch.
	float thin = mix(shallow, 1.0, smoothstep(EDGE, EDGE + 1.6, here.r));
	float deep = max(here.r * thin, 1.1 * cover.y) / 2.0 + seam * rim * tone.a;
	vec3 swallowed = -log(hue) * tone.a * tinting - log(bright) * tone.a * tone.a * tone.a * darkening;
	ALBEDO = mix(vec3(1.0), mix(wet, wet * 0.9, rim) * exp(-swallowed * deep), all);
}
