// Zwei Stufen der Abnutzung, siehe Wear: x leicht, y mittel.
global uniform vec2 wear_stages;
global uniform vec2 dirt_stages;
global uniform float medium_share;

float wear_dice(ivec2 cell) {
	uint n = uint(cell.x) * 374761393u + uint(cell.y) * 668265263u;
	n = (n ^ (n >> 13u)) * 1274126177u;
	return step(float((n ^ (n >> 16u)) & 65535u) / 65536.0, medium_share);
}

/** Biegt die Normale nach einer Höhe in Metern. Die Steigung kommt aus den Nachbarpunkten, ohne weiteren Blick in eine Textur. */
vec3 dented(vec3 normal, vec3 at, float height) {
	vec3 across = dFdx(at);
	vec3 up = dFdy(at);
	vec3 one = cross(up, normal);
	vec3 two = cross(normal, across);
	float size = dot(across, one);
	return normalize(abs(size) * normal - sign(size) * (dFdx(height) * one + dFdy(height) * two));
}

/** 0 = leicht, 1 = mittel. Felder von size Metern würfeln für sich und gehen weich ineinander über. */
float wear_at(vec2 at, float size) {
	// Verbogen, damit man das Raster nicht sieht.
	at = at / size + 0.32 * sin(at.yx / size * 2.3 + vec2(0.0, 1.7));
	ivec2 cell = ivec2(floor(at));
	vec2 f = smoothstep(0.3, 0.7, fract(at));
	return mix(mix(wear_dice(cell), wear_dice(cell + ivec2(1, 0)), f.x),
			mix(wear_dice(cell + ivec2(0, 1)), wear_dice(cell + ivec2(1, 1)), f.x), f.y);
}
