shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
// Kontaktschatten unter zwei Füßen: x, z, Richtung, Stärke (0 = Fuß in der Luft).

uniform vec4 left = vec4(0.1, 0.0, 0.0, 1.0);
uniform vec4 right = vec4(-0.1, 0.0, 0.0, 1.0);
// Becken über dem Boden, und so hoch (m) ist die Figur gerade über der Fläche.
uniform vec2 hips = vec2(0.0);
uniform float height = 0.0;

varying vec2 at;

void vertex() {
	at = VERTEX.xz;
}

float sole(vec4 foot) {
	vec2 away = at - foot.xy;
	float c = cos(foot.z);
	float s = sin(foot.z);
	vec2 turned = vec2(c * away.x - s * away.y, s * away.x + c * away.y);
	float spread = mix(1.7, 1.0, foot.w);
	float dist = length(turned / (vec2(0.105, 0.2) * spread));
	return foot.w * 0.72 * (1.0 - smoothstep(0.25, 1.0, dist));
}

void fragment() {
	vec2 middle = (left.xy + right.xy + hips) / 3.0;
	// Der Körper hält das Licht der ganzen Decke ab: weich, zur Mitte hin dichter
	float body = max(0.0, 1.0 - length(at - middle) / 0.95);
	float around = 0.72 * body * body * (3.0 - 2.0 * body);
	ALBEDO = vec3(0.02);
	// Über dem Boden verlieren erst die Sohlen, dann der ganze Fleck an Kraft.
	float near = 1.0 - smoothstep(0.0, 0.35, height);
	around /= 1.0 + 2.5 * height;
	ALPHA = 1.0 - (1.0 - sole(left) * near) * (1.0 - sole(right) * near) * (1.0 - around);
}
