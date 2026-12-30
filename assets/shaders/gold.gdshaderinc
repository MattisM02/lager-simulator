// Gold lebt davon, was sich darin spiegelt, und in der grauen Halle ist das fast nichts. Darum spiegelt es hier zusätzlich
// eine gedachte Lampenreihe: unten Bronze, darüber Gold, dazwischen helle Streifen, die beim Drehen wandern.
vec3 gold_shine(vec3 normal, vec3 view, mat4 to_view) {
	vec3 up = normalize((to_view * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 way = reflect(-view, normal);
	float high = dot(way, up);
	float side = way.x;
	// Metall ist überwiegend dunkel und nur in schmalen Streifen hell; gleichmäßig gelb sähe es aus wie Kunststoff.
	float sky = smoothstep(-0.55, 0.75, high);
	vec3 shine = mix(vec3(0.035, 0.012, 0.001), vec3(0.62, 0.32, 0.035), sky * sky);
	float lamps = smoothstep(0.36, 0.42, high) * smoothstep(0.54, 0.48, high) + smoothstep(0.86, 0.95, high);
	lamps += 0.7 * smoothstep(0.66, 0.74, side) * smoothstep(0.88, 0.8, side);
	lamps += 0.35 * smoothstep(-0.7, -0.78, side) * smoothstep(-0.95, -0.86, side);
	// Der Boden wirft ein wenig Licht von unten zurück.
	shine += vec3(0.16, 0.075, 0.01) * smoothstep(-0.6, -1.0, high);
	return mix(shine, vec3(1.0, 0.8, 0.4), clamp(lamps, 0.0, 1.0));
}
