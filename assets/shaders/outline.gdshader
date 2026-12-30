shader_type canvas_item;
// Nur die Form eines Bildes, in einem Ton.

uniform vec4 tint : source_color = vec4(1.0);

void fragment() {
	COLOR = vec4(tint.rgb, texture(TEXTURE, UV).a);
}
