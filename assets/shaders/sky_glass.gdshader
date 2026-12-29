shader_type spatial;
// Fenster und Lichtkuppeln von drinnen: Dahinter steht derselbe Himmel wie draußen, statt einer hellblauen Fläche.

uniform sampler2D panorama : source_color, filter_linear, repeat_enable;
uniform vec3 tint = vec3(0.9);
uniform float warmth = 1.0;
/** So weit ist der Himmel der Szene um die Senkrechte gedreht. */
uniform float turned = 0.0;
/** Farbe und Helligkeit des Glases, wo man nicht klar hindurchsieht. */
uniform vec3 milk : source_color = vec3(0.71, 0.86, 0.985);
uniform float power = 1.0;
/** 1 = klare Scheibe, 0 = milchige Kuppel. */
uniform float clear = 1.0;
global uniform float rain;
global uniform float clouds;
global uniform vec4 day_sky;
/** Schräge der Strahlen und Drehung des Himmels zur Tageszeit, siehe daylight.gd */
global uniform vec2 day_lean;

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 ray = normalize(at - CAMERA_POSITION_WORLD);
	float around = turned - day_lean.y;
	ray = vec3(ray.x * cos(around) + ray.z * sin(around), ray.y, ray.z * cos(around) - ray.x * sin(around));
	vec2 spot = vec2(fract(atan(ray.x, -ray.z) / TAU + 1.0), acos(clamp(ray.y, -1.0, 1.0)) / PI);
	vec3 color = textureLod(panorama, spot, 0.0).rgb;
	// Umgefärbt wie in sky.gdshader. Die Sonne selbst darf nur gleißen, nicht alles überstrahlen.
	vec3 plain = vec3(min(dot(color, vec3(0.3, 0.5, 0.2)), 1.2));
	vec3 hue = tint * day_sky.rgb;
	float cover = max(rain, clouds);
	color = min(mix(plain, color, warmth * day_sky.a) * hue, vec3(2.2));
	vec3 cloud = vec3(0.86, 0.94, 1.03) * mix(0.42, 0.3, smoothstep(0.0, 0.5, ray.y)) * clamp(dot(hue, vec3(0.4)), 0.0, 1.0) * mix(1.75, 1.0, rain);
	color = mix(color, cloud, cover * 0.88);
	vec3 haze = milk * day_sky.rgb * power * (1.0 - 0.45 * rain - 0.12 * (cover - rain));
	ALBEDO = vec3(0.02);
	// Drinnen ist es dunkler als draußen: Das Auge sieht den Himmel heller als im Freien.
	EMISSION = mix(haze, color * 1.1 + haze * 0.05, clear);
	ROUGHNESS = 0.12;
	SPECULAR = 0.4;
}
