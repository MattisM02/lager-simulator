shader_type spatial;
// Lkw-Plane: unten vom Spritzwasser grau, Regenläufer von oben, Zugfalten an jedem Gurt.
// UV in Metern: x nach vorn, y nach oben.

uniform vec3 color : source_color;
uniform sampler2D stains : repeat_enable, filter_linear_mipmap_anisotropic;

const float FIRST_STRAP = 0.5;
const float STRAP_GAP = 0.83;

void fragment() {
	float cloud = texture(stains, UV * vec2(0.23, 0.4)).r;
	float fine = texture(stains, UV * vec2(1.3, 1.9) + 0.3).r;
	float streaks = texture(stains, vec2(UV.x * 1.7, UV.y * 0.07)).r;
	// Hinter den Rädern spritzt es am höchsten.
	float wheels = exp(-pow((UV.x - 3.2) / 2.0, 2.0));
	float spray = 1.0 - smoothstep(0.0, 0.55 + 0.35 * wheels, UV.y + (cloud - 0.5) * 0.7);
	float dirt = spray * (0.35 + 0.45 * fine) + smoothstep(0.45, 0.75, streaks) * 0.13 * smoothstep(0.2, 1.7, UV.y);
	dirt = clamp(dirt, 0.0, 0.7);
	ALBEDO = mix(color, vec3(0.13, 0.115, 0.095), dirt);
	ROUGHNESS = mix(0.4, 0.95, clamp(dirt * 1.6 + fine * 0.15, 0.0, 1.0));

	// Jeder Gurt zieht die Plane unten zusammen: Falten laufen fächerförmig von ihm weg.
	float from_strap = (fract((UV.x - FIRST_STRAP) / STRAP_GAP + 0.5) - 0.5) * STRAP_GAP;
	float height = UV.y + 0.05;
	float fan = from_strap / height;
	float pull = cos(fan * 16.0) * exp(-height * 2.2) * exp(-fan * fan * 1.5);
	NORMAL = normalize(NORMAL + dFdx(VERTEX) / length(dFdx(VERTEX)) * pull * 0.13 * sign(from_strap));
}
