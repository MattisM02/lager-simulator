// Stoffe der Arbeitskleidung: Weste aus dünnem Gewirk, Hemd und Hose aus Köper, Reflexband.
// Gerechnet wird in der Lage im Bild (UV): Alle Teile liegen dort fadengerade und gleich groß.

/** Ein Schritt im Bild sind so viele Millimeter Stoff. */
const float CLOTH_MM = 1830.0;

/** Wie gut man ein Muster dieser Breite (mm) noch erkennt, 0 bis 1. Weiter weg flimmert es sonst. */
float cloth_seen(vec2 uv, float wide) {
	float pixel = max(length(dFdx(uv)), length(dFdy(uv))) * CLOTH_MM;
	return 1.0 - smoothstep(0.22, 0.5, pixel / wide);
}

/** Gewirk der Weste: senkrechte Maschenstäbchen mit kleinen Löchern dazwischen. xy = Neigung, z = Höhe 0 bis 1 */
vec3 cloth_knit(vec2 uv) {
	vec2 at = uv * CLOTH_MM / vec2(1.5, 1.9) * TAU;
	at.x += 0.5 * sin(at.y * 0.5) ;
	return vec3(cos(at.x) * 0.5, cos(at.y) * 0.35 * (0.5 + 0.5 * sin(at.x)), 0.5 + 0.3 * sin(at.x) + 0.2 * sin(at.y));
}

/** Köper: feine schräge Rippen. */
vec3 cloth_twill(vec2 uv) {
	float at = (uv.x + uv.y * 0.55) * CLOTH_MM / 1.25 * TAU;
	return vec3(vec2(cos(at)) * vec2(0.5, 0.28), 0.5 + 0.5 * sin(at));
}

/** Weiche Falten, die von Schulter und Brust nach unten hängen und am Saum breiter werden. Höhe 0 bis 1 */
float cloth_drape(sampler2D noise, vec2 uv) {
	float sway = textureLod(noise, uv * 0.7 + 0.31, 6.0).r;
	float broad = textureLod(noise, vec2(uv.x * 1.15 + sway * 0.2, uv.y * 0.3), 5.5).r;
	float fine = textureLod(noise, vec2(uv.x * 2.6 + sway * 0.5, uv.y * 0.9 + 0.4), 5.0).r;
	return broad * 0.75 + fine * 0.25;
}

/** Neigung dieser Falten im Bild. */
vec2 cloth_lean(sampler2D noise, vec2 uv) {
	const float STEP = 0.012;
	float here = cloth_drape(noise, uv);
	return vec2(cloth_drape(noise, uv + vec2(STEP, 0.0)) - here, here - cloth_drape(noise, uv + vec2(0.0, STEP)));
}

/** Goldfaden: dunkel, wo der Stoff wegkippt, hell nur auf den Falten. Einzelne Maschen blitzen. */
vec3 cloth_gold(vec3 normal, vec3 view, mat4 to_view, vec3 weave, float seen) {
	vec3 up = normalize((to_view * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 way = reflect(-view, normal);
	float high = dot(way, up);
	float facing = clamp(dot(normal, view), 0.0, 1.0);
	float glow = smoothstep(-0.75, 0.95, high);
	vec3 shine = mix(vec3(0.045, 0.017, 0.002), vec3(0.4, 0.2, 0.022), glow * glow);
	float thread = mix(1.0, 0.35 + 1.3 * weave.z, seen);
	shine += vec3(0.75, 0.5, 0.17) * pow(clamp(high * 0.5 + 0.5, 0.0, 1.0), 9.0) * thread;
	// Auch senkrechter Stoff fängt Licht von der Seite: So sieht man die Falten bis zum Saum.
	shine += vec3(0.5, 0.29, 0.06) * pow(clamp(way.x * 0.8 + way.z * 0.35 + high * 0.2, 0.0, 1.0), 4.0) * thread;
	return shine * mix(0.55, 1.0, facing);
}
