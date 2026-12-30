// Gold lebt davon, was sich darin spiegelt, und in der grauen Halle ist das fast nichts. Darum spiegelt es hier zusätzlich
// eine gedachte Lampenreihe: unten Bronze, darüber Gold, dazwischen helle Streifen, die beim Drehen wandern.
vec3 gold_shine(vec3 normal, vec3 view, mat4 to_view) {
	vec3 up = normalize((to_view * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 way = reflect(-view, normal);
	float high = dot(way, up);
	float side = way.x;
	vec3 shine = mix(vec3(0.16, 0.06, 0.004), vec3(0.72, 0.41, 0.06), smoothstep(-0.7, 0.35, high));
	float lamps = smoothstep(0.3, 0.42, high) * smoothstep(0.62, 0.5, high) + smoothstep(0.78, 0.92, high);
	lamps += 0.6 * smoothstep(0.62, 0.72, side) * smoothstep(0.9, 0.8, side);
	return mix(shine, vec3(1.0, 0.86, 0.5), clamp(lamps, 0.0, 1.0));
}
