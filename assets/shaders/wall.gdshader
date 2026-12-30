shader_type spatial;
render_mode depth_draw_always;
// Innenhaut der Halle: Wandblech und Trapezdach. Jede Tafel hat ihren eigenen Ton, dazu Stöße,
// Staub unter der Decke und Abrieb über dem Sockel. Eine Ebene statt drei wie bei Geo.textured.

#include "res://assets/shaders/wear.gdshaderinc"

uniform sampler2D panel_diff : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D panel_nor : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stains : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(0.95, 0.955, 0.95);
// 1 = Wand mit Rillen aus der Textur, 0 = Dach, dort sind sie gebaut.
uniform float ribbed = 1.0;
// Breite und Länge einer Blechtafel in Metern.
uniform vec2 sheet = vec2(3.0, 9.0);
// Wie verschieden die Tafeln sind.
uniform float uneven = 0.09;
uniform float grime = 0.35;
uniform float top = 7.0;
/** Weißer Lack wirft nie alles Licht zurück: So bleibt neben den Lampen Luft nach oben, und die Rillen zeichnen sich ab. */
uniform float white = 0.86;
/** Wie viel weniger Licht unten am Sockel und oben unter der Traufe ankommt. */
uniform float gloom = 0.22;

varying vec3 at;
varying vec3 out_normal;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float worn = wear_at(at.xz, 6.0);
	float wear_level = mix(wear_stages.x, wear_stages.y, worn);
	float dirt_level = mix(dirt_stages.x, dirt_stages.y, worn);
	bool wall = abs(out_normal.y) < 0.5;
	vec3 along = wall ? cross(vec3(0.0, 1.0, 0.0), out_normal) : vec3(1.0, 0.0, 0.0);
	vec2 uv = wall ? vec2(dot(at, along), at.y) : at.xz;
	float cloud = texture(stains, uv * 0.06 + 0.4).r;
	float fine = texture(stains, uv * vec2(0.5, 0.35)).r;

	vec2 cell = floor(uv / sheet);
	float own = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	vec3 color = tint * (1.0 + (own - 0.6) * uneven);
	vec2 joint = (0.5 - abs(fract(uv / sheet) - 0.5)) * sheet;
	vec2 width = max(fwidth(uv), vec2(0.008));
	vec2 seam = (1.0 - smoothstep(width, width * 2.0, joint)) * min(vec2(1.0), 0.012 / width);
	color *= 1.0 - 0.35 * max(seam.x, seam.y);

	float dirt = (cloud - 0.35) * 0.5;
	if (wall) {
		dirt += (1.0 - smoothstep(1.2, 2.3 + cloud, at.y)) * (0.3 + fine);
		dirt += smoothstep(top - 1.8, top, at.y + cloud) * 0.45;
	} else {
		dirt += (fine - 0.45) * 0.8;
	}
	dirt = clamp(dirt, 0.0, 1.0) * grime * (0.3 + 1.3 * dirt_level);
	if (wall) {
		// Läufer von der Traufe herab, unterschiedlich lang; Schrammen auf Gabel- und Palettenhöhe.
		float run = texture(stains, vec2(uv.x * 1.3, uv.y * 0.05 + 0.2)).r;
		dirt += smoothstep(0.47, 0.66, run) * smoothstep(1.0, top, at.y + cloud * 3.0) * dirt_level * 1.1;
		float wipe = texture(stains, uv * vec2(0.22, 3.4) + 0.3).r;
		float height = smoothstep(2.9, 1.9, at.y + cloud);
		color *= 1.0 - smoothstep(0.52, 0.62, wipe) * height * wear_level * 1.2;
		dirt = min(dirt, 0.85);
	}
	color = mix(color, color * vec3(0.55, 0.52, 0.47), dirt);
	color *= white;
	if (wall) {
		float shade = max(1.0 - smoothstep(0.0, 2.6, at.y), smoothstep(top - 2.2, top, at.y) * 0.8);
		color *= 1.0 - gloom * shade * shade;
	}
	ROUGHNESS = mix(0.52, 0.85, clamp(fine * 0.7 + dirt, 0.0, 1.0));
	SPECULAR = 0.4;
	if (ribbed > 0.5 && wall) {
		vec2 tile = uv * vec2(0.5, -0.5);
		color *= texture(panel_diff, tile).rgb;
		vec3 bump = texture(panel_nor, tile).xyz * 2.0 - 1.0;
		vec3 world = normalize(along * bump.x + vec3(0.0, 1.0, 0.0) * bump.y + out_normal * max(0.2, sqrt(max(0.0, 1.0 - dot(bump.xy, bump.xy)))));
		NORMAL = normalize((VIEW_MATRIX * vec4(world, 0.0)).xyz);
	}
	ALBEDO = color;
}
