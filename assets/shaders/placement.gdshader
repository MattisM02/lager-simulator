// Boden unter der Vorschau: Raster, Umriss der Standfläche und Pfeil nach vorn.
shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform vec3 tint : source_color = vec3(0.2, 0.9, 0.4);
uniform vec2 footprint = vec2(2.86, 1.2);
uniform float turn = 0.0;
uniform float grid = 0.5;
uniform bool arrow = true;

varying vec3 world;
varying vec3 center;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	center = MODEL_MATRIX[3].xyz;
}

float line(float distance_to_line, float width) {
	float blur = fwidth(distance_to_line) + 0.0001;
	return 1.0 - smoothstep(width - blur, width + blur, abs(distance_to_line));
}

void fragment() {
	vec2 at = world.xz - center.xz;
	vec2 cell = (fract(world.xz / grid + 0.5) - 0.5) * grid;
	// Ableitung der stetigen Koordinate, sonst flimmert es an den Zellgrenzen.
	vec2 blur = fwidth(world.xz) + 0.0001;
	vec2 lines = 1.0 - smoothstep(vec2(0.008), vec2(0.008) + blur, abs(cell));
	float mesh = max(lines.x, lines.y) * 0.5 * (1.0 - smoothstep(1.5, 4.5, length(at)));

	float c = cos(turn);
	float s = sin(turn);
	vec2 local = vec2(c * at.x - s * at.y, s * at.x + c * at.y);
	vec2 edge = abs(local) - footprint * 0.5 - 0.06;
	float outside = length(max(edge, 0.0)) + min(max(edge.x, edge.y), 0.0);
	float area = (1.0 - smoothstep(-0.02, 0.0, outside)) * 0.28;
	float border = line(outside, 0.035);

	// Spitze vor der Vorderseite (-Z)
	float ahead = -local.y - footprint.y * 0.5 - 0.3;
	float tip = arrow ? step(0.0, ahead) * step(abs(local.x), 0.32 * (1.0 - ahead / 0.4)) * step(ahead, 0.4) : 0.0;

	float amount = max(max(mesh, area), max(border, tip) * 0.95);
	ALBEDO = mix(vec3(1.0), tint, max(max(area * 3.0, border), tip));
	ALPHA = amount;
}
