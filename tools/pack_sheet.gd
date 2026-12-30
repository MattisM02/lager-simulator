extends "res://tools/pack_motifs.gd"
## Eine Fläche im Bild einer Ware (PackModels.REGIONS). Gemalt wird unverzerrt in Millimetern, das Modell zieht sie wieder zurecht.
## Links der Umkarton: bei Kartons der Druck, sonst ein Foto der Ware; rechts die einzelne Packung (tools/pack_prints.gd).
## Kartondruck: look.layout ist streifen, ecke, stempel, feld oder rahmen. Ohne Angabe hat jede Marke ihre eigene, immer gleiche Art.

const LAYOUTS: Array[String] = ["streifen", "ecke", "stempel", "feld", "rahmen"]
## Runde Ware ohne Umkarton
const ROUND: Array[String] = ["eimer", "fass", "kanne", "kaktus", "zwerg"]
const LIGHT := Color(0.97, 0.96, 0.93)
const BLACK := Color(0.1, 0.09, 0.09)

var region := ""
var good := &""
var look := {}
var title := ""
## Breite und Höhe in Millimetern
var span := Vector2.ONE
## Foto dieser Seite, wenn es eines gibt
var photo: Texture2D


func _init(what: StringName, where: String, wide: Vector2) -> void:
	good = what
	region = where
	span = wide * 1000.0
	look = PackModels.look_of(good)
	title = Packs.CATALOG[good].title
	var area: Rect2 = PackModels.REGIONS[region]
	position = area.position
	size = area.size
	clip_contents = true


func _draw() -> void:
	_place = Transform2D(0.0, size / span, 0.0, Vector2.ZERO)
	draw_set_transform_matrix(_place)
	accent = look.accent
	if region in ["vorn", "seite", "oben"]:
		if photo:
			draw_texture_rect(photo, Rect2(Vector2.ZERO, span), false)
			if look.form != "lose":
				_sticker()
		else:
			_carton()
	else:
		_panel(span)


static func readable(on: Color) -> Color:
	return BLACK if on.get_luminance() > 0.38 else LIGHT


# --- Umkarton ---

func _carton() -> void:
	paper = look.get("board", look.get("paper", PackModels.KRAFT))
	ink = readable(paper)
	draw_rect(Rect2(Vector2.ZERO, span), paper)
	match region:
		"vorn": _carton_front()
		"seite": _carton_side()
		"oben": _carton_top()


func _layout() -> String:
	return look.get("layout", LAYOUTS[absi(String(look.brand).hash()) % LAYOUTS.size()])


func _carton_front() -> void:
	var w := span.x
	var h := span.y
	var edge := minf(w, h) * 0.06
	var foot := minf(h * 0.17, 60.0)
	var room := Rect2(edge, edge, w - edge * 2, h - foot - edge * 1.4)
	var on := readable(accent)
	var unit := minf(room.size.x, room.size.y)
	var strong := accent if absf(accent.get_luminance() - paper.get_luminance()) > 0.2 else ink
	var tall := h > w * 0.95
	match _layout():
		"streifen":
			var band := Rect2(0, h * 0.2, w, h * 0.32)
			draw_rect(band, accent)
			var r := band.size.y * 0.56
			var x := w * 0.06 + r * 1.12
			_motif(look.motif, Vector2(x, band.get_center().y), r)
			var left := x + r * 1.4
			_text(look.brand, Rect2(left, band.position.y + band.size.y * 0.14, w - left - edge, band.size.y * 0.72), on, bold)
			_text(title, Rect2(left, band.end.y + h * 0.04, w - left - edge, h * 0.16), ink, bold)
		"ecke":
			if tall:
				draw_rect(Rect2(0, 0, w, h * 0.46), accent)
				_motif(look.motif, Vector2(w / 2, h * 0.23), minf(w * 0.3, h * 0.17))
				_text(look.brand, Rect2(edge, h * 0.49, w - edge * 2, h * 0.16), ink, bold)
				_text(title, Rect2(edge * 2, h * 0.66, w - edge * 4, h * 0.11), ink, medium)
			else:
				var x := minf(h * 0.8, w * 0.42)
				draw_colored_polygon([Vector2(0, 0), Vector2(x * 0.92, 0), Vector2(x * 1.12, h), Vector2(0, h)], accent)
				_motif(look.motif, Vector2(x * 0.48, h * 0.42), minf(x * 0.36, h * 0.3))
				_text(look.brand, Rect2(x * 1.18, edge, w - x * 1.18 - edge, h * 0.36), ink, bold)
				_text(title, Rect2(x * 1.18, h * 0.46, w - x * 1.18 - edge, h * 0.2), ink, medium)
		"stempel":
			# Einfarbig aufgestempelt wie auf einem schlichten Versandkarton
			var tone := strong
			draw_rect(Rect2(room.position, room.size), tone, false, edge * 0.22)
			var r := minf(room.size.y * 0.32, room.size.x * 0.17)
			_motif(look.motif, Vector2(room.position.x + r * 1.4, room.get_center().y), r)
			var left := room.position.x + r * 2.8
			var wide := room.end.x - left - edge * 0.6
			_text(look.brand, Rect2(left, room.position.y + room.size.y * 0.1, wide, room.size.y * 0.44), tone, bold)
			draw_rect(Rect2(left, room.position.y + room.size.y * 0.58, wide, edge * 0.16), tone)
			_text(title, Rect2(left, room.position.y + room.size.y * 0.64, wide, room.size.y * 0.25), tone, medium)
		"feld":
			var field := Rect2(w * 0.5 - minf(room.size.x, unit * 1.9) / 2, room.position.y, minf(room.size.x, unit * 1.9), room.size.y)
			_rounded(field, unit * 0.12, accent)
			var r := minf(field.size.y * 0.24, field.size.x * 0.26)
			_motif(look.motif, Vector2(w / 2, field.position.y + field.size.y * 0.3), r)
			_text(look.brand, Rect2(field.position.x + edge, field.position.y + field.size.y * 0.58, field.size.x - edge * 2, field.size.y * 0.22), on, bold)
			_text(title, Rect2(field.position.x + edge, field.position.y + field.size.y * 0.81, field.size.x - edge * 2, field.size.y * 0.14), on, medium)
		"rahmen":
			draw_rect(Rect2(0, 0, w, edge * 0.8), accent)
			draw_rect(Rect2(0, h - foot - edge * 0.4, w, edge * 0.3), accent)
			var r := minf(room.size.y * 0.42, room.size.x * 0.2)
			_motif(look.motif, Vector2(room.end.x - r * 1.15, room.get_center().y + edge * 0.3), r)
			var wide := room.size.x - r * 2.6
			_text(look.brand, Rect2(room.position.x, room.position.y + room.size.y * 0.16, wide, room.size.y * 0.46), strong, bold)
			_text(title, Rect2(room.position.x, room.position.y + room.size.y * 0.66, wide, room.size.y * 0.24), ink, medium)
	_foot(Rect2(edge, h - foot, w - edge * 2, foot - edge * 0.5))
	if look.form == "regalkarton":
		_perforation()


## Fußzeile: Transportzeichen links, Inhalt in der Mitte, Strichcode rechts
func _foot(box: Rect2) -> void:
	var mark := minf(box.size.y, box.size.x * 0.12)
	_signs(box.position + Vector2(0, box.size.y), mark)
	var code := Rect2(box.end.x - minf(box.size.x * 0.24, mark * 2.4), box.position.y, minf(box.size.x * 0.24, mark * 2.4), box.size.y)
	_barcode(code)
	_text(look.note, Rect2(box.position.x + mark * 2.6, box.position.y + box.size.y * 0.12, code.position.x - box.position.x - mark * 3.0, box.size.y * 0.72), ink, medium)


## Hier oben, zerbrechlich oder vor Nässe schützen
func _signs(foot: Vector2, mark: float) -> void:
	for i in 2:
		var x := foot.x + mark * (0.25 + i * 0.45)
		draw_line(Vector2(x, foot.y - mark * 0.12), Vector2(x, foot.y - mark * 0.7), ink, mark * 0.1)
		draw_colored_polygon([Vector2(x - mark * 0.18, foot.y - mark * 0.6), Vector2(x, foot.y - mark), Vector2(x + mark * 0.18, foot.y - mark * 0.6)], ink)
	draw_line(foot, foot + Vector2(mark * 0.95, 0), ink, mark * 0.08)
	var c := foot.x + mark * 1.65
	if Packs.CATALOG[good].get("spill", [0, 0, false])[2]:
		draw_colored_polygon([Vector2(c - mark * 0.28, foot.y - mark), Vector2(c + mark * 0.28, foot.y - mark), Vector2(c + mark * 0.14, foot.y - mark * 0.48), Vector2(c - mark * 0.14, foot.y - mark * 0.48)], ink)
		draw_line(Vector2(c, foot.y - mark * 0.5), Vector2(c, foot.y), ink, mark * 0.08)
		draw_line(Vector2(c - mark * 0.24, foot.y), Vector2(c + mark * 0.24, foot.y), ink, mark * 0.08)
	else:
		var dome := PackedVector2Array()
		for i in 13:
			dome.append(Vector2(c, foot.y - mark * 0.5) + Vector2.from_angle(PI + i * PI / 12) * mark * 0.42)
		draw_colored_polygon(dome, ink)
		draw_line(Vector2(c, foot.y - mark * 0.5), Vector2(c, foot.y - mark * 0.08), ink, mark * 0.07)
		draw_arc(Vector2(c - mark * 0.09, foot.y - mark * 0.08), mark * 0.09, 0, PI, 8, ink, mark * 0.07)


func _barcode(code: Rect2) -> void:
	draw_rect(code, Color.WHITE)
	var dice := RandomNumberGenerator.new()
	dice.seed = String(good).hash()
	var x := code.position.x + code.size.x * 0.07
	while x < code.end.x - code.size.x * 0.1:
		var bar := code.size.x * dice.randf_range(0.01, 0.035)
		draw_rect(Rect2(x, code.position.y + code.size.y * 0.1, bar, code.size.y * 0.62), Color(0.08, 0.08, 0.08))
		x += bar + code.size.x * dice.randf_range(0.012, 0.035)
	_text("%d %06d %06d" % [dice.randi_range(1, 9), dice.randi_range(0, 999999), dice.randi_range(0, 999999)],
			Rect2(code.position + code.size * Vector2(0.06, 0.75), code.size * Vector2(0.88, 0.2)), Color(0.08, 0.08, 0.08), medium)


## Regalfertiger Karton: Entlang der gestrichelten Linie reißt man im Laden den Deckel ab.
func _perforation() -> void:
	var low := span.y * (1.0 - float(look.low))
	var points: Array[Vector2] = [Vector2(0, low * 0.62), Vector2(span.x * 0.12, low), Vector2(span.x * 0.88, low), Vector2(span.x, low * 0.62)]
	for i in 3:
		draw_dashed_line(points[i], points[i + 1], Color(ink, 0.55), 1.6, 7.0)


func _carton_side() -> void:
	var w := span.x
	var h := span.y
	var edge := minf(w, h) * 0.07
	var hole := h > 160.0
	if _layout() in ["streifen", "rahmen"]:
		draw_rect(Rect2(0, h * 0.2, w, h * 0.32) if _layout() == "streifen" else Rect2(0, 0, w, edge * 0.7), accent)
	# Das Klebeband reicht von oben ein Stück um die Kante.
	draw_rect(Rect2(w / 2 - 24, 0, 48, minf(55.0, h * 0.2)), Color(PackModels.TAPE, 0.85))
	if hole:
		var wide := minf(90.0, w * 0.34)
		_rounded(Rect2(w / 2 - wide / 2, h * 0.2 + 6, wide, 26), 13, Color(0.05, 0.04, 0.03))
	var top := h * 0.2 + 40.0 if hole else h * 0.12
	var on := readable(accent) if _layout() == "streifen" and top < h * 0.42 else ink
	_text(look.brand, Rect2(edge, top, w - edge * 2, h * 0.52 - top), on, bold)
	# Versandetikett
	var sheet := Rect2(w * 0.5 - edge * 0.2, h * 0.58, w * 0.5 - edge, h * 0.36)
	draw_rect(sheet, Color(0.98, 0.98, 0.97))
	_text(title, Rect2(sheet.position + sheet.size * Vector2(0.06, 0.06), sheet.size * Vector2(0.88, 0.24)), BLACK, bold)
	_text(look.note, Rect2(sheet.position + sheet.size * Vector2(0.06, 0.32), sheet.size * Vector2(0.6, 0.15)), BLACK, medium)
	_barcode(Rect2(sheet.position + sheet.size * Vector2(0.06, 0.5), sheet.size * Vector2(0.88, 0.48)))
	_signs(Vector2(edge, h * 0.94), minf(h * 0.24, w * 0.18))


func _carton_top() -> void:
	var w := span.x
	var h := span.y
	var tape := 48.0 if h > 240.0 else h * 0.2
	draw_rect(Rect2(0, h / 2 - tape / 2, w, tape), PackModels.TAPE)
	draw_rect(Rect2(0, h / 2 - tape / 2, w, tape * 0.12), PackModels.TAPE.lightened(0.25))
	draw_rect(Rect2(0, h / 2 - 1.0, w, 2.0), PackModels.TAPE.darkened(0.35))
	# Stoß der Laschen darunter
	for x: float in [0.0, w]:
		draw_line(Vector2(x, 0), Vector2(x, h), paper.darkened(0.4), 3.0)
	_text(look.brand, Rect2(w * 0.08, h * 0.08, w * 0.5, (h - tape) / 2 - h * 0.14), Color(ink, 0.75), bold)


## Kleiner weißer Aufkleber auf der Folie
func _sticker() -> void:
	if region != "vorn" or not Packs.case_of(good).hull in ["tray", "folie"]:
		return
	var wide := minf(105.0, span.x * 0.3)
	var box := Rect2(span.x * 0.97 - wide, span.y - wide * 0.62 - span.y * 0.03, wide, wide * 0.62)
	draw_rect(box, Color(0.98, 0.98, 0.97))
	_text(title, Rect2(box.position + box.size * Vector2(0.05, 0.05), box.size * Vector2(0.9, 0.26)), BLACK, bold)
	_barcode(Rect2(box.position + box.size * Vector2(0.05, 0.34), box.size * Vector2(0.9, 0.62)))


func _rounded(box: Rect2, r: float, color: Color) -> void:
	# Etwas weniger als ein Halbkreis, sonst fallen Ecken zusammen.
	r = minf(r, minf(box.size.x, box.size.y) * 0.48)
	var points := PackedVector2Array()
	for corner in 4:
		var middle := Vector2(box.end.x - r if corner in [0, 3] else box.position.x + r, box.end.y - r if corner < 2 else box.position.y + r)
		for i in 7:
			points.append(middle + Vector2.from_angle((corner + i / 6.0) * PI / 2) * r)
	draw_colored_polygon(points, color)


# --- Einzelne Packung ---

func _panel(wide: Vector2) -> void:
	var label := region == "label"
	paper = look.paper if label or region == "top" or not look.has("board") else look.board
	ink = readable(paper)
	draw_rect(Rect2(Vector2.ZERO, wide), paper)
	if look.get("item") == "rolle" and label:
		return
	if region == "top":
		draw_rect(Rect2(0, wide.y * 0.36, wide.x, wide.y * 0.28), accent.lerp(paper, 0.35))
		draw_rect(Rect2(Vector2.ZERO, wide), Color(0, 0, 0, 0.5), false, minf(wide.x, wide.y) * 0.05)
		return
	if region == "side":
		_side(wide)
		return
	# Farbfläche hinter dem Bild, damit jede Sorte von weitem anders wirkt
	var tall := wide.y > wide.x * (0.72 if label else 1.05)
	if label and look.get("item") in ROUND:
		# Die Schrift bleibt vorn auf der Rundung, wo das Foto von vorn sie noch gerade sieht.
		draw_rect(Rect2(0, wide.y * 0.6, wide.x, wide.y * 0.4), accent)
		_place = _place.translated_local(Vector2(wide.x * (0.24 if look.item == "fass" else 0.33 if look.item == "zwerg" else 0.29), 0))
		draw_set_transform_matrix(_place)
		wide.x *= 0.52 if look.item == "fass" else 0.34 if look.item == "zwerg" else 0.42
		tall = true
	var unit := minf(wide.x, wide.y)
	if label or look.form in ["sechser", "sack", "karton"]:
		if tall:
			draw_rect(Rect2(0, wide.y * 0.62, wide.x, wide.y * 0.38), accent)
			draw_rect(Rect2(0, wide.y * 0.6, wide.x, wide.y * 0.008), accent)
		else:
			var x := unit * 0.66
			draw_colored_polygon([Vector2(0, 0), Vector2(x * 0.95, 0), Vector2(x * 1.15, wide.y), Vector2(0, wide.y)], accent)
	else:
		draw_rect(Rect2(0, wide.y * 0.9, wide.x, wide.y * 0.1), accent)
	var on_accent := readable(accent)
	# Auf dem einzelnen Produkt steht nur sein eigener Inhalt.
	var note: String = look.note.split(" × ")[-1] if label else look.note
	if look.form == "weinkarton":
		# Oben ist der Ausschnitt, der Aufdruck sitzt darunter.
		_motif(look.motif, Vector2(wide.x * 0.5, wide.y * 0.55), unit * 0.13)
		_text(look.brand, Rect2(wide.x * 0.1, wide.y * 0.68, wide.x * 0.8, wide.y * 0.11), accent, bold)
		_text(title + "  ·  " + look.note, Rect2(wide.x * 0.1, wide.y * 0.8, wide.x * 0.8, wide.y * 0.055), ink, medium)
	elif tall:
		_text(look.brand, Rect2(wide.x * 0.1, wide.y * (0.09 if look.form == "sack" else 0.05), wide.x * 0.8, wide.y * 0.14), accent if absf(accent.get_luminance() - paper.get_luminance()) > 0.2 else ink, bold)
		_motif(look.motif, Vector2(wide.x * 0.5, wide.y * 0.4), minf(wide.x * 0.34, wide.y * 0.19))
		_text(title, Rect2(wide.x * 0.07, wide.y * 0.67, wide.x * 0.86, wide.y * 0.15), on_accent, bold)
		_text(note, Rect2(wide.x * 0.25, wide.y * 0.86, wide.x * 0.5, wide.y * 0.07), on_accent, medium)
	else:
		_motif(look.motif, Vector2(unit * 0.44, wide.y * 0.48), unit * (0.27 if not look.form in ["regalkarton", "tablett"] or label else 0.34))
		var x := unit * (0.84 if look.form == "karton" else 0.8)
		var room := wide.x - x - unit * 0.08
		_text(look.brand, Rect2(x, wide.y * 0.12, room, wide.y * 0.32), ink, bold)
		_text(title, Rect2(x, wide.y * 0.47, room, wide.y * 0.2), ink, medium)
		_text(note, Rect2(x, wide.y * 0.71, room * 0.7, wide.y * 0.12), ink, medium)
	if label:
		# Fuge zwischen den Produkten
		draw_rect(Rect2(Vector2.ZERO, wide), Color(0, 0, 0, 0.45), false, unit * 0.022)


## Schmalseite: Transportzeichen, Sorte und Strichcode
func _side(wide: Vector2) -> void:
	if look.form == "sechser":
		_motif(look.motif, wide / 2.0, minf(wide.x, wide.y) * 0.32)
		return
	if look.form == "kasten" or look.form == "tablett" and wide.y < 60.0:
		_text(look.brand, Rect2(wide.x * 0.1, wide.y * 0.25, wide.x * 0.8, wide.y * 0.5), ink, bold)
		return
	var tall := wide.y * (0.4 if look.form == "regalkarton" else 0.0)
	var room := Rect2(wide.x * 0.08, tall + (wide.y - tall) * 0.08, wide.x * 0.84, (wide.y - tall) * 0.84)
	_text(look.brand, Rect2(room.position, room.size * Vector2(1, 0.26)), ink, bold)
	_text(title + "  " + look.note, Rect2(room.position + room.size * Vector2(0, 0.29), room.size * Vector2(1, 0.15)), ink, medium)
	var mark := minf(room.size.y * 0.4, room.size.x * 0.22)
	_signs(Vector2(room.position.x, room.end.y), mark)
	_barcode(Rect2(room.end.x - room.size.x * 0.42, room.end.y - mark, room.size.x * 0.42, mark))
