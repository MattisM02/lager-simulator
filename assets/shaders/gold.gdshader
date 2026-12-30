shader_type spatial;
// Goldene Teile aus dem Automaten.
#include "gold.gdshaderinc"

uniform vec3 tint : source_color = vec3(1.0, 0.8, 0.32);
uniform float rough = 0.25;

void fragment() {
	ALBEDO = tint * 0.75;
	METALLIC = 0.85;
	ROUGHNESS = rough;
	EMISSION = gold_shine(normalize(NORMAL), VIEW, VIEW_MATRIX) * mix(0.75, 0.4, rough);
}
