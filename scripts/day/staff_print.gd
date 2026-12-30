class_name StaffPrint
## Pläne, Schilder, Bilder und Bildschirme für Chefbüro, Kantine, Flur und Treppe aus einem gemeinsamen Bild je Sprache.
## Beide Bilder malt tools/staff_prints.gd aus ITEMS.

const PRINTS := {"de": "res://assets/textures/staff_prints.png", "en": "res://assets/textures/staff_prints_en.png"}
const ITEMS := {
	"speiseplan": Rect2(4, 4, 264, 368), "hausordnung": Rect2(276, 4, 240, 320), "jahresplan": Rect2(524, 4, 496, 260),
	"hallenplan": Rect2(524, 272, 380, 260), "erste_hilfe": Rect2(912, 272, 108, 108), "loescher": Rect2(912, 388, 108, 108),
	"unfallfrei": Rect2(4, 380, 264, 176), "urkunde": Rect2(276, 332, 176, 232), "fluchtplan": Rect2(460, 540, 300, 212),
	"berge": Rect2(4, 564, 220, 156), "see": Rect2(232, 572, 220, 156), "eingang": Rect2(4, 736, 440, 108),
	"besucher": Rect2(4, 852, 300, 116), "durst": Rect2(312, 852, 260, 72), "hunger": Rect2(312, 932, 260, 72),
	"ladeplatz": Rect2(452, 760, 250, 84), "leergut": Rect2(710, 760, 250, 84), "presse": Rect2(580, 852, 172, 168),
	"plan_schirm": Rect2(768, 540, 252, 142), "zahlen_schirm": Rect2(760, 852, 260, 146), "kaffee_schirm": Rect2(768, 690, 100, 62),
	"tablett": Rect2(876, 690, 144, 62),
}

static var _look: StandardMaterial3D
static var _lit: StandardMaterial3D


static func material() -> StandardMaterial3D:
	if _look == null:
		_look = StandardMaterial3D.new()
		_look.albedo_texture = DecoPrint.spoken(PRINTS)
		_look.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_look.roughness = 0.6
	return _look


## Nimmt das Bild in der eingestellten Sprache.
static func speak() -> void:
	if _look:
		_look.albedo_texture = DecoPrint.spoken(PRINTS)
	if _lit:
		_lit.albedo_texture = _look.albedo_texture
		_lit.emission_texture = _look.albedo_texture


## Dasselbe Bild, das von selbst leuchtet: Bildschirme und beleuchtete Blenden.
static func lit() -> StandardMaterial3D:
	if _lit == null:
		_lit = material().duplicate()
		_lit.albedo_color = Color(0.25, 0.25, 0.25)
		_lit.emission_enabled = true
		_lit.emission_texture = _lit.albedo_texture
		_lit.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		_lit.emission = Color.WHITE
		_lit.roughness = 0.25
	return _lit


static func put(geo: Geo, item: String, height: float, place: Transform3D, lights_up := false) -> void:
	VehiclePrint.stick(geo, lit() if lights_up else material(), ITEMS[item], height, place)


## Breite eines Aushangs, wenn er height hoch ist.
static func wide(item: String, height: float) -> float:
	var area: Rect2 = ITEMS[item]
	return height * area.size.x / area.size.y
