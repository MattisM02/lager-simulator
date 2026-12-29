class_name VehiclePrint
## Aufdrucke und Schilder der Fahrzeuge aus einem gemeinsamen Bild: Je Fahrzeug kostet das nur eine
## Fläche, egal wie viele Schilder darauf kleben. Das Bild malt tools/vehicle_prints.gd aus ITEMS.

const PRINTS := "res://assets/textures/vehicle_prints.png"
const SHEET := 1024.0
## Name -> [Feld im Bild in Bildpunkten, Breite zu Höhe ergibt sich daraus]
const ITEMS := {
	"nordhub_dunkel": Rect2(0, 0, 480, 96),
	"nordhub_hell": Rect2(512, 0, 480, 96),
	"max_2000": Rect2(0, 104, 440, 64),
	"max_1600": Rect2(512, 104, 440, 64),
	"liion": Rect2(0, 176, 160, 160),
	"pruefung": Rect2(168, 176, 128, 128),
	"verbot_mitfahren": Rect2(304, 176, 128, 128),
	"warnung_fuss": Rect2(440, 176, 144, 128),
	"warnung_hand": Rect2(592, 176, 144, 128),
	"warnung_strom": Rect2(744, 176, 144, 128),
	"traglast": Rect2(0, 344, 320, 224),
	"typenschild": Rect2(328, 344, 288, 160),
	"anleitung": Rect2(624, 344, 160, 224),
	"tasten": Rect2(792, 344, 224, 96),
	"tasten_lenker": Rect2(792, 448, 224, 64),
	"quetschgefahr": Rect2(328, 512, 288, 56),
	"warnstreifen": Rect2(0, 576, 512, 48),
	"inventar": Rect2(520, 576, 224, 80),
	"pult_links": Rect2(0, 816, 320, 200),
	"pult_rechts": Rect2(328, 816, 240, 200),
	"reinigung": Rect2(576, 816, 440, 72),
	"schmutzwasser": Rect2(576, 896, 216, 56),
	"frischwasser": Rect2(800, 896, 216, 56),
	"rutschgefahr": Rect2(576, 960, 440, 56),
	"0": Rect2(0, 664, 88, 144), "1": Rect2(96, 664, 88, 144), "2": Rect2(192, 664, 88, 144), "3": Rect2(288, 664, 88, 144),
	"4": Rect2(384, 664, 88, 144), "5": Rect2(480, 664, 88, 144), "6": Rect2(576, 664, 88, 144), "7": Rect2(672, 664, 88, 144),
	"8": Rect2(768, 664, 88, 144), "9": Rect2(864, 664, 88, 144),
}

static var _look: StandardMaterial3D


static func material() -> StandardMaterial3D:
	if _look == null:
		_look = StandardMaterial3D.new()
		_look.albedo_texture = load(PRINTS)
		_look.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_look.roughness = 0.55
		# Ohne das Kennzeichen bekäme das ganze Fahrzeug je Material einen eigenen Schatten.
		_look.set_meta(Geo.FLAT, true)
	return _look


## Klebt ein Schild auf. at ist seine Mitte, height die Höhe in Metern, turn in Grad wie bei Geo.
static func put(geo: Geo, item: String, height: float, at: Vector3, turn := Vector3.ZERO) -> void:
	stick(geo, material(), ITEMS[item], height, Transform3D(Basis.from_euler(turn * (PI / 180.0)), at))


## Ausschnitt area aus einem Sammelbild als Fläche, zeigt nach +Z von place.
static func stick(geo: Geo, look: Material, area: Rect2, height: float, place: Transform3D) -> void:
	var half := Vector2(height * area.size.x / area.size.y, height) / 2.0
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-half.x, half.y, 0), Vector3(half.x, half.y, 0), Vector3(half.x, -half.y, 0), Vector3(-half.x, -half.y, 0)])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([area.position / SHEET, Vector2(area.end.x, area.position.y) / SHEET, area.end / SHEET, Vector2(area.position.x, area.end.y) / SHEET])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	geo.append(look, arrays, place, place.basis)


## Fahrzeugnummer aus einzelnen Ziffern, height ist die Höhe einer Ziffer.
static func number(geo: Geo, digits: String, height: float, at: Vector3, turn := Vector3.ZERO) -> void:
	var step := height * 0.56
	var along := Basis.from_euler(turn * (PI / 180.0)).x
	for i in digits.length():
		put(geo, digits[i], height, at + along * step * (i - (digits.length() - 1) / 2.0), turn)
