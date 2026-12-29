shader_type spatial;
// Schlauch entlang einer Punktkette (PowerCable). UV.x zählt die Punkte, UV.y läuft einmal um den Schlauch.
// Die Punkte kommen einmal je Physikschritt, dazwischen blendet share.

const int MOST = 48;
uniform vec3 now[MOST];
uniform vec3 before[MOST];
uniform vec3 side[MOST];
uniform int count = 2;
uniform float share = 1.0;
uniform float radius = 0.011;
// Doppelleitung: halber Abstand der beiden Leitungen, 0 = eine. UV2.x sagt, welche (-1 oder 1).
uniform float twin = 0.0;
uniform vec3 tint : source_color = vec3(0.03, 0.03, 0.035);
uniform vec3 tint_right : source_color = vec3(0.55, 0.03, 0.02);
varying float right;

vec3 spot(int i) {
	i = clamp(i, 0, count - 1);
	return mix(before[i], now[i], share);
}

void vertex() {
	int i = min(int(UV.x), count - 2);
	float f = UV.x - float(i);
	vec3 a = spot(i - 1), b = spot(i), c = spot(i + 1), d = spot(i + 2);
	vec3 one = (c - a) * 0.5;
	vec3 two = a - 2.5 * b + 2.0 * c - 0.5 * d;
	vec3 three = 0.5 * (d - a) + 1.5 * (b - c);
	vec3 along = normalize(one + f * (2.0 * two + f * 3.0 * three) + vec3(0.0, 1e-6, 0.0));
	vec3 out_ = mix(side[i], side[i + 1], f);
	out_ = normalize(out_ - along * dot(out_, along));
	float turn = UV.y * TAU;
	NORMAL = cos(turn) * out_ + sin(turn) * cross(along, out_);
	VERTEX = b + f * (one + f * (two + f * three)) + NORMAL * radius + out_ * twin * UV2.x;
	right = step(0.5, UV2.x);
}

void fragment() {
	ALBEDO = mix(tint, tint_right, step(0.5, right));
	ROUGHNESS = 0.62;
	SPECULAR = 0.4;
}
