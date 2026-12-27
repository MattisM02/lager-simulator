shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;
// Stretchfolie: fast durchsichtig, Falten fangen das Licht. Ohne echte Beleuchtung, denn die
// würde für jede Folie alle Hallenlampen ein zweites Mal rechnen. Der Glanz der Decke ist gemalt.

uniform sampler2D wrinkles : repeat_enable, filter_linear_mipmap_anisotropic;

varying vec3 local;
varying vec3 side;

void vertex() {
	local = VERTEX;
	side = abs(NORMAL);
}

void fragment() {
	vec2 uv = side.y > 0.5 ? local.xz : (side.x > 0.5 ? local.zy : local.xy);
	float a = texture(wrinkles, uv * vec2(0.35, 1.7) + 0.1).r;
	float b = texture(wrinkles, uv * vec2(1.1, 3.1) + uv.yx * 0.4).r;
	float fold = smoothstep(0.52, 0.8, a * 0.55 + b * 0.45);
	vec3 bent = normalize(NORMAL + vec3(dFdx(a + b), dFdy(a + b), 0.0) * 2.5);
	vec3 mirrored = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, bent), 0.0)).xyz;
	// Spiegelt die Folie zur Decke, leuchten dort die Lampenreihen auf.
	float ceiling = smoothstep(0.1, 0.7, mirrored.y);
	float lamps = pow(0.5 + 0.5 * cos(mirrored.x / max(mirrored.y, 0.15) * 5.0), 6.0) * ceiling;
	float edge = pow(1.0 - clamp(dot(VIEW, NORMAL), 0.0, 1.0), 4.0);
	// Schräg gewickelte Bahnen: Wo sie überlappen, liegt die Folie doppelt.
	float lap = fract(local.y * 2.4 + uv.x * 0.22);
	float double_layer = side.y > 0.5 ? 0.0 : smoothstep(0.7, 0.72, lap) * 0.025 + smoothstep(0.975, 0.99, lap) * 0.07;
	ALBEDO = mix(vec3(0.42, 0.44, 0.46), vec3(0.95, 0.97, 1.0), clamp(lamps + fold * 0.4, 0.0, 1.0));
	ALPHA = clamp(0.03 + double_layer + fold * 0.18 + lamps * 0.1 + edge * 0.2, 0.0, 0.5);
}
