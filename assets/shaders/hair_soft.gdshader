shader_type spatial;
// Nur für den schmalen Streifen feiner Härchen am Ansatz: gemischt statt mit Schwellwert, damit sie dünn auslaufen.
render_mode cull_disabled, depth_draw_never;
#define SOFT
#include "res://assets/shaders/hair.gdshaderinc"
