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

/** Fächer aus Knickfalten: Sie treffen sich innen im Gelenk und laufen nach außen auseinander.
 *  along = Weg längs des Glieds ab dem Gelenk (m), round = Winkel ab der Innenseite, reach = wie weit sie außen herum reichen.
 *  Höhe 0 bis 1: runde Wülste, dazwischen schmale Täler */
float cloth_fan(float along, float round, float tight, float spread, float reach) {
	float turn = abs(round);
	float at = along / (tight + spread * turn) + 0.28 * sin(round * 2.3 + along * 31.0);
	float fade = exp(-pow(at / 2.3, 2.0)) * smoothstep(reach, reach * 0.45, turn);
	float wave = sin(at * PI);
	return (sqrt(wave * wave + 0.006) - 1.0) * fade;
}

/** Wo sich Hemd und Hose stauen: Ellenbeuge, Achsel, Kniekehle und über dem Schuh. x = Höhe der Falten, y = Nähe zu einem Gelenk.
 *  at = Ruhepose, along = Weg längs des Arms bis zum Handgelenk, slim = kleine Körper, deren Glieder weiter hinten sitzen */
vec2 cloth_creases(vec3 at, float along, bool slim) {
	vec2 found = vec2(0.0);
	if (abs(at.x) > 0.2 && at.z > 0.88) {
		vec2 off = vec2(at.y, dot(vec2(abs(at.x), at.z), vec2(0.730, 0.683))) - (slim ? vec2(0.042, 1.14) : vec2(0.004, 1.122));
		found.x = cloth_fan(along + 0.27, atan(off.y, -off.x), 0.017, 0.012, 2.6);
		found.x += 0.8 * cloth_fan(along + 0.475, atan(off.x, -off.y), 0.016, 0.016, 2.0);
		found.y = max(exp(-pow((along + 0.27) / 0.075, 2.0)), exp(-pow((along + 0.48) / 0.07, 2.0)));
	} else if (at.z < 0.72 && abs(at.x) < 0.3) {
		vec2 off = vec2(abs(at.x) - 0.106, at.y - (slim ? 0.045 : -0.005));
		found.x = cloth_fan(at.z - 0.5, atan(off.x, off.y), 0.021, 0.013, 2.5);
		// Über dem Schuh sackt das Hosenbein in schrägen Ringen zusammen, vorn am tiefsten.
		// Jeder Wulst läuft nur ein Stück herum und verliert sich, sonst sieht es aus wie Rillen.
		float around = atan(off.x, -off.y) * sign(at.x);
		float sag = at.z - 0.15 + 0.016 * sin(around * 1.6 + 0.6) + 0.006 * sin(around * 3.7);
		found.x += cloth_fan(sag, around, 0.036, 0.003, 4.5) * smoothstep(-0.5, 0.5, sin(around * 1.9 + at.z * 74.0));
		found.y = max(exp(-pow((at.z - 0.5) / 0.09, 2.0)), exp(-pow((at.z - 0.16) / 0.07, 2.0)));
	}
	return found;
}

/** Reflexband im Scheinwerfer: Es wirft das Licht dorthin zurück, wo es herkommt. beam = Ort der Lampe, w = Stärke; ahead = Richtung.
 *  Nur für das Fahrzeug, das man selbst fährt: Die Augen sind dicht an der Lampe, was man sieht, sieht auch sie. */
float cloth_retro(vec3 spot, vec3 normal, vec3 eye, vec4 beam, vec3 ahead) {
	vec3 way = spot - beam.xyz;
	float far = length(way);
	way /= max(far, 0.01);
	float lit = smoothstep(0.86, 0.96, dot(way, ahead)) * smoothstep(17.0, 9.0, far);
	return beam.w * lit * smoothstep(0.15, 0.5, dot(normal, -way)) * smoothstep(0.7, 0.98, dot(way, normalize(spot - eye)));
}
