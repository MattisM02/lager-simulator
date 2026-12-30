class_name DecoPrint
## Kinderbilder, Listen und Zettel der Räume aus einem gemeinsamen Bild, je Sprache eines.
## Beide Bilder malt tools/deco_prints.gd aus ITEMS.

const PRINTS := {"de": "res://assets/textures/deco_prints.png", "en": "res://assets/textures/deco_prints_en.png"}
const ITEMS := {
	"kind_stapler": Rect2(4, 4, 248, 176), "kind_lkw": Rect2(260, 4, 248, 176), "kind_katze": Rect2(516, 4, 248, 176), "kind_haus": Rect2(772, 4, 248, 176),
	"kind_banane": Rect2(4, 188, 176, 248), "turnier": Rect2(188, 188, 248, 352), "telefonliste": Rect2(444, 188, 176, 256),
	"mannschaft": Rect2(628, 188, 392, 248), "zettel": Rect2(4, 444, 88, 88), "zettel_herz": Rect2(96, 444, 88, 88), "faltblatt": Rect2(444, 452, 88, 176),
	"faltblatt_2": Rect2(540, 452, 88, 176), "raetsel": Rect2(636, 444, 240, 244), "spielkarte": Rect2(4, 548, 60, 90), "kartenruecken": Rect2(72, 548, 60, 90),
	"spiel_a": Rect2(140, 548, 248, 46), "spiel_b": Rect2(140, 602, 248, 46), "spiel_c": Rect2(140, 656, 248, 46),
	"schichtplan": Rect2(4, 712, 352, 248), "geburtstag": Rect2(364, 712, 176, 248),
	"strichliste": Rect2(548, 712, 176, 248), "kicker": Rect2(732, 712, 248, 132), "handschuh": Rect2(732, 852, 120, 100), "messlatte": Rect2(988, 712, 32, 304),
}

static var _look: StandardMaterial3D


static func material() -> StandardMaterial3D:
	if _look == null:
		_look = StandardMaterial3D.new()
		_look.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_look.roughness = 0.75
		speak()
	return _look


## Nimmt das Bild in der eingestellten Sprache.
static func speak() -> void:
	if _look:
		_look.albedo_texture = spoken(PRINTS)


## Das Bild aus {"de": Pfad, "en": Pfad} für die eingestellte Sprache
static func spoken(prints: Dictionary) -> Texture2D:
	return load(prints["de" if TranslationServer.get_locale().begins_with("de") else "en"])


static func put(geo: Geo, item: String, height: float, place: Transform3D) -> void:
	VehiclePrint.stick(geo, material(), ITEMS[item], height, place)


static func wide(item: String, height: float) -> float:
	var area: Rect2 = ITEMS[item]
	return height * area.size.x / area.size.y
