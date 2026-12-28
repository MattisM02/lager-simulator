shader_type spatial;
render_mode depth_draw_always;
// Außenhaut der Halle: Trapezblech, vom Wetter gezeichnet. Innen gilt weiter der helle Wandanstrich.

uniform sampler2D panel_diff : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D panel_nor : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stains : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float top = 7.0;
uniform vec3 coat = vec3(0.66, 0.665, 0.66);
// Licht, das Hof und Wiese zurückwerfen: Ohne es wirken Wände im Schatten stumpf. Nachts 0.
uniform float bounce = 0.0;
// Wie verschieden die Blechtafeln sind.
uniform float uneven = 0.1;
global uniform float rain;

varying vec3 at;
varying vec3 out_normal;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 along = cross(vec3(0.0, 1.0, 0.0), out_normal);
	vec2 uv = vec2(dot(at, along), at.y);
	vec2 tile = uv * vec2(0.5, -0.5);

	float cloud = texture(stains, uv * 0.07).r;
	float fine = texture(stains, uv * vec2(0.6, 0.45) + 0.2).r;
	// Regenläufer von der Dachkante, ungleich lang; Spritzwasser über dem Sockel
	float run = texture(stains, vec2(uv.x * 0.55, uv.y * 0.018)).r;
	float thin = texture(stains, vec2(uv.x * 1.9 + 0.5, uv.y * 0.03)).r;
	float from_top = top - uv.y;
	float runs = (smoothstep(0.42, 0.72, run) * 0.6 + smoothstep(0.5, 0.75, thin) * 0.4) * (1.0 - smoothstep(0.3, 2.0 + 4.0 * cloud, from_top));
	float splash = (1.0 - smoothstep(1.2, 1.9 + cloud, uv.y)) * (0.4 + 0.6 * fine);
	float dirt = clamp(runs * 0.5 + splash * 0.45 + (cloud - 0.4) * 0.22, 0.0, 0.7);

	// Senkrechte Stöße alle 6 m, wo die Bleche überlappen
	float joint = abs(fract(uv.x / 6.0) - 0.5) * 6.0;
	float width = max(fwidth(uv.x), 0.012);
	float seam = (1.0 - smoothstep(width, width * 2.0, joint)) * min(1.0, 0.012 / width * 1.5);

	vec3 paint = texture(panel_diff, tile).rgb * coat;
	float own = fract(sin(floor(uv.x / 6.0 + 0.5) * 12.9898 + floor(out_normal.x + out_normal.z * 2.0 + 0.5)) * 43758.5453);
	paint *= 1.0 + (own - 0.5) * uneven;
	ALBEDO = mix(paint, vec3(0.2, 0.185, 0.155), dirt) * (1.0 - 0.6 * seam);
	// Unten kommt mehr davon an als unter der Dachkante, vom Himmel etwas Blau.
	EMISSION = ALBEDO * mix(vec3(0.9, 0.95, 0.8), vec3(0.75, 0.9, 1.15), clamp(uv.y / top, 0.0, 1.0)) * bounce * (1.0 - 0.6 * rain);
	ROUGHNESS = mix(0.5, 0.95, dirt);
	SPECULAR = 0.4;
	vec3 bump = texture(panel_nor, tile).xyz * 2.0 - 1.0;
	// Aus der Ferne flacher: Die Umgebungsverschattung zeichnet sonst Ringe auf die Rillen.
	bump.xy *= mix(1.4, 0.3, smoothstep(2.0, 11.0, distance(at, CAMERA_POSITION_WORLD)));
	vec3 world = normalize(along * bump.x + vec3(0.0, 1.0, 0.0) * bump.y + out_normal * max(0.2, sqrt(max(0.0, 1.0 - dot(bump.xy, bump.xy)))));
	NORMAL = normalize((VIEW_MATRIX * vec4(world, 0.0)).xyz);
}
