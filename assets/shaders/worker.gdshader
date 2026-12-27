shader_type spatial;
// Arbeiter: dieselben Texturen, aber jede Person mit eigener Weste, Hose, Helm- und Hautfarbe.
// Welche Stelle was ist, verrät ihre Farbe: Weste und Helm sind kräftig orange, Stoff ist blau.

uniform sampler2D colors : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic;
uniform float rough = 0.8;
// Alpha 0 = Farbe der Textur behalten.
uniform vec4 vest : source_color = vec4(0.0);
uniform vec4 cloth : source_color = vec4(0.0);
uniform vec3 skin = vec3(1.0);
// Der Helm ist ganz aus einem Stück, auch verblichene Stellen gehören dazu.
uniform bool shell = false;

void fragment() {
	vec3 color = texture(colors, UV).rgb;
	float high = max(color.r, max(color.g, color.b));
	float low = min(color.r, min(color.g, color.b));
	float strong = (high - low) / max(high, 0.001);
	float orange = smoothstep(0.82, 0.92, strong) * step(color.g, color.r) * step(color.b, color.g) * smoothstep(0.1, 0.25, color.r);
	if (shell) {
		orange = smoothstep(0.2, 0.4, strong);
	}
	float blue = smoothstep(0.3, 0.55, strong) * step(color.r, color.b) * step(color.g, color.b);
	float warm = smoothstep(0.12, 0.25, strong) * step(color.g, color.r) * (1.0 - orange);
	color *= mix(vec3(1.0), skin, warm);
	color = mix(color, vest.rgb * color.r * 1.15, orange * vest.a);
	color = mix(color, cloth.rgb * color.b * 2.6, blue * cloth.a);
	ALBEDO = min(color, vec3(1.0));
	NORMAL_MAP = texture(bumps, UV).rgb;
	ROUGHNESS = rough;
}
