shader_type canvas_item;
// Alles dahinter weich und etwas dunkler, siehe EveningView. Liest nur das fertige Bild, sieht also auf jeder Grafikstufe gleich aus.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
// 0 klar, 1 ganz weich
uniform float amount = 0.0;
// Unschärfe in Bildpunkten bei 720 Zeilen
uniform float reach = 14.0;
uniform float dark = 0.4;

const int TAPS = 24;
const float GOLDEN = 2.39996;

void fragment() {
	float radius = reach * amount / (SCREEN_PIXEL_SIZE.y * 720.0);
	// Zwischen den Stichproben mittelt die kleinere Bildstufe, sonst sähe man Punkte.
	float level = max(log2(max(radius, 1.0) * 0.45), 0.0);
	vec3 sum = vec3(0.0);
	for (int i = 0; i < TAPS; i++) {
		float turn = float(i) * GOLDEN;
		float far = sqrt((float(i) + 0.5) / float(TAPS)) * radius;
		sum += textureLod(screen, SCREEN_UV + vec2(cos(turn), sin(turn)) * far * SCREEN_PIXEL_SIZE, level).rgb;
	}
	COLOR = vec4(sum / float(TAPS) * (1.0 - dark * amount), 1.0);
}
