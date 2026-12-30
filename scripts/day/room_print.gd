class_name RoomPrint
## Etiketten, Aufkleber und Aushänge der Räume am Eingang aus einem gemeinsamen Bild je Sprache, wie VehiclePrint.
## Beide Bilder malt tools/room_prints.gd aus ITEMS.

const PRINTS := {"de": "res://assets/textures/room_prints.png", "en": "res://assets/textures/room_prints_en.png"}
const SHEET := 1024.0
## Kartons im Lagerraum und im Vorrat, sie heißen im Bild wie hier.
const STORE_GOODS: Array[String] = ["KLEBEBAND", "ETIKETTEN", "HANDSCHUHE", "WARNWESTEN", "KANTENSCHUTZ", "BATTERIEN", "PUTZTÜCHER", "STRETCHFOLIE"]
const LARDER_GOODS: Array[String] = ["KAFFEE", "SERVIETTEN", "BECHER", "NUDELN", "ZUCKER", "MEHL", "TOMATEN", "TEE"]
const STICKERS: Array[String] = ["stern", "blitz", "lachen", "herz", "ball", "welle"]

static var _look: StandardMaterial3D
static var _items := {}


## Name -> Feld im Bild
static func items() -> Dictionary:
	if _items.is_empty():
		var goods := STORE_GOODS + LARDER_GOODS
		for i in goods.size():
			_items[goods[i]] = Rect2(4 + (i % 4) * 256, 4 + (i / 4) * 112, 248, 104)
		for i in STICKERS.size():
			_items[STICKERS[i]] = Rect2(4 + i * 112, 456, 104, 104)
		for i in 10:
			_items[str(i)] = Rect2(4 + i * 48, 572, 40, 68)
		_items.merge({
			"putzplan": Rect2(4, 652, 264, 368), "haende": Rect2(276, 652, 176, 240), "ordnung": Rect2(460, 652, 256, 176),
			"rutschig": Rect2(724, 456, 144, 200), "spannung": Rect2(876, 456, 144, 128), "reiniger": Rect2(724, 664, 96, 136),
			"seife": Rect2(828, 664, 96, 136), "sicherungen": Rect2(460, 836, 420, 184), "leiter": Rect2(276, 900, 176, 120),
			"wasser": Rect2(888, 808, 132, 212), "frei": Rect2(932, 664, 40, 40), "besetzt": Rect2(976, 664, 40, 40),
		})
	return _items


static func material() -> StandardMaterial3D:
	if _look == null:
		_look = StandardMaterial3D.new()
		_look.albedo_texture = DecoPrint.spoken(PRINTS)
		_look.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_look.alpha_scissor_threshold = 0.5
		_look.roughness = 0.65
	return _look


## Nimmt das Bild in der eingestellten Sprache.
static func speak() -> void:
	if _look:
		_look.albedo_texture = DecoPrint.spoken(PRINTS)


static func put(geo: Geo, item: String, height: float, place: Transform3D) -> void:
	VehiclePrint.stick(geo, material(), items()[item], height, place)


static func number(geo: Geo, digits: String, height: float, place: Transform3D) -> void:
	for i in digits.length():
		put(geo, digits[i], height, place * Transform3D(Basis.IDENTITY, Vector3(height * 0.56 * (i - (digits.length() - 1) / 2.0), 0, 0)))
