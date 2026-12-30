class_name VehicleScreen
extends Node3D
## Bildschirm am Fahrzeug: Kopfzeile, große Zahl, Balken und Zeilen mit dem Farbstreifen der Ware.
## Der Ursprung liegt in der Mitte der Scheibe.

const TEXT := Color(0.8, 0.95, 1.0)
const HEAD := Color(0.07, 0.3, 0.42)
const TRACK := Color(0.08, 0.17, 0.23)
const ORANGE := Color(1.0, 0.62, 0.08)
const RED := Color(1.0, 0.2, 0.13)
const GREEN := Color(0.2, 0.85, 0.35)
const DARK := Color(0.01, 0.05, 0.03)
const MARGIN := 0.006
const HEAD_HIGH := 0.02
const ROWS := 4
## Unterkante des Balkens, von oben.
const BAR := 0.066
## Seite mit Zeichen: so viel der Höhe nimmt es ein, darunter steht die Zahl.
const SIGN := 0.36
const SIGN_BIG := 0.026
## Ab hier ist nichts mehr zu lesen.
const READABLE := 8.0

var size: Vector2
## Zeilenhöhe der Schrift in den unteren Zeilen.
var row_high := 0.0155
var _left := 0.0
var _head: Label3D
var _big: Label3D
var _big_high := 0.034
var _sign: GlyphSprite
var _rows: Array[Label3D] = []
var _look: MeshInstance3D
var _shown := {}


## indent: so viel bleibt links frei, etwa für die Höhe der Gabel.
static func create(at_size: Vector2, indent := 0.0) -> VehicleScreen:
	var screen := VehicleScreen.new()
	screen.size = at_size
	screen._left = -at_size.x / 2 + MARGIN + indent
	var top := at_size.y / 2
	screen._head = screen._line(Vector2(-at_size.x / 2 + MARGIN, top - HEAD_HIGH / 2), 0.0125)
	screen._big = screen._line(Vector2(screen._left, top - 0.04), screen._big_high)
	screen._sign = GlyphSprite.new(at_size.y * SIGN)
	screen._sign.position = Vector3(screen._left + screen._sign.side() / 2, top - MARGIN - screen._sign.side() / 2, 0.002)
	screen._sign.visibility_range_end = READABLE
	screen.add_child(screen._sign)
	for i in ROWS:
		screen._rows.append(screen._line(Vector2(screen._left + 0.009, top - 0.076 - i * screen.row_high), 0.0125))
	return screen


func _line(at: Vector2, height: float) -> Label3D:
	var label := Geo.sign_text(self, "", Vector3(at.x, at.y, 0.002), height, TEXT)
	label.font = Ui.font(Ui.BOLD)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.visibility_range_end = READABLE
	label.set_meta("high", label.pixel_size)
	return label


## Alles, was gerade auf dem Bildschirm steht.
func text() -> String:
	return "\n".join(find_children("*", "Label3D", true, false).map(func(label: Label3D) -> String: return label.text))


## head, big: Texte. sign: ein Zeichen statt der Kopfzeile, tint seine Farbe. bar: 0 bis 1, parts: Felder im Balken. rows: [Text, Ware oder leer].
## done färbt alles grün, warn rot. gauge: Gabelhöhe in Metern, top: wie hoch sie kommt.
func show_page(page: Dictionary) -> void:
	if page == _shown:
		return
	_shown = page
	var done: bool = page.get("done", false)
	var warn: bool = page.get("warn", false)
	var right := size.x / 2 - MARGIN
	var sign: StringName = page.get("sign", &"")
	_sign.id = sign
	# Zeichen, Zahl und Zeilen stehen auf einer Achse: in der Mitte der Scheibe oder dessen, was neben dem Pfeil frei ist.
	var stacked := sign != &""
	var axis := (_left + right) / 2 if stacked else _left
	for label: Label3D in [_big] + _rows:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if stacked else HORIZONTAL_ALIGNMENT_LEFT
	_sign.position.x = axis
	_big.position.x = axis
	var rows: Array = page.get("rows", [])
	var drop := _drop(page, rows) if sign != &"" else 0.0
	_sign.position.y = size.y / 2 - MARGIN - _sign.side() / 2 - drop
	_sign.modulate = GREEN if done else page.get("tint", ORANGE)
	_write(_head, page.get("head", ""), right, DARK if done else TEXT)
	_big.position.y = size.y / 2 - (0.04 if sign == &"" else MARGIN + _sign.side() + SIGN_BIG * 0.6 + drop)
	_big.set_meta("high", (_big_high if sign == &"" else SIGN_BIG) / _big.font_size)
	_write(_big, page.get("big", ""), right, GREEN if done else RED if warn else TEXT)
	var geo := Geo.new()
	var top := size.y / 2
	if sign == &"":
		_field(geo, Vector2(-size.x / 2, top - HEAD_HIGH), Vector2(size.x, HEAD_HIGH), GREEN if done else RED if warn else HEAD)
	if page.has("bar"):
		var parts: int = page.get("parts", 1)
		var wide := (right - _left - (parts - 1) * 0.003) / parts
		for i in parts:
			var at := Vector2(_left + i * (wide + 0.003), top - BAR - drop)
			_field(geo, at, Vector2(wide, 0.006), TRACK)
			var full := clampf(page.bar * parts - i, 0.0, 1.0)
			if full > 0.01:
				_field(geo, at, Vector2(wide * full, 0.006), GREEN if done else RED if warn else ORANGE, 0.0004)
	for i in ROWS:
		var row: Array = rows[i] if i < rows.size() else ["", &""]
		_rows[i].position.y = top - 0.076 - i * row_high - drop
		_rows[i].position.x = axis + (0.0045 if row[1] != &"" else 0.0) if stacked else _left + 0.009
		_write(_rows[i], row[0], right, TEXT)
		if row[1] != &"":
			# Farbstreifen und Name sind eine Gruppe.
			var start := _rows[i].position.x - _rows[i].get_aabb().size.x / 2 - 0.009 if stacked else _left
			_field(geo, Vector2(start, _rows[i].position.y - 0.0055), Vector2(0.005, 0.011), Goods.mark(row[1]))
	if page.has("gauge"):
		_gauge(geo, page.gauge, page.top)
	if _look:
		_look.queue_free()
	_look = geo.instance(self, "Look")
	_look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_look.visibility_range_end = READABLE


## Andere Sprache, andere Breiten.
func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and not _shown.is_empty():
		# Erst nach dem Umschalten, vorher nimmt der Baum keine neuen Teile an.
		(func() -> void:
			var page := _shown
			_shown = {}
			show_page(page)).call_deferred()


## Um so viel rückt eine Seite mit Zeichen nach unten, damit alles darauf als Gruppe in der Mitte der Scheibe steht.
func _drop(page: Dictionary, rows: Array) -> float:
	var seen := _sign.seen()
	var begin := MARGIN + _sign.side() * seen.position.y
	var end := MARGIN + _sign.side() * seen.end.y
	if page.get("big", "") != "":
		end = MARGIN + _sign.side() + SIGN_BIG
	if page.has("bar"):
		end = maxf(end, BAR)
	for i in rows.size():
		if rows[i][0] != "":
			end = maxf(end, 0.076 + i * row_high + 0.005)
	return maxf((size.y - begin - end) / 2, 0.0)


## Säule links: Striche an den Regalebenen, der Balken ist die Gabel.
func _gauge(geo: Geo, height: float, top: float) -> void:
	var low := Vector2(-size.x / 2 + MARGIN, -size.y / 2 + MARGIN)
	var high := size.y - HEAD_HIGH - MARGIN * 2
	_field(geo, low, Vector2(0.01, high), TRACK)
	if height > 0.02:
		_field(geo, low, Vector2(0.01, high * minf(height / top, 1.0)), ORANGE, 0.0004)
	for level in Rack.LEVELS:
		var near := absf(level - height) < 0.12
		_field(geo, low + Vector2(0.013, high * level / top), Vector2(0.01, 0.0025), GREEN if near else TEXT)


func _field(geo: Geo, corner: Vector2, extent: Vector2, color: Color, lift := 0.0) -> void:
	var middle := corner + extent / 2
	geo.box(Geo.material(color, 0.4, 0.0, 0.5), Vector3(extent.x, extent.y, 0.0004), Vector3(middle.x, middle.y, 0.0006 + lift))


## Zu lange Texte werden kleiner, nie breiter als die Scheibe.
func _write(label: Label3D, words: String, right: float, color: Color) -> void:
	label.text = tr(words)
	label.modulate = color
	label.pixel_size = label.get_meta("high")
	var wide := label.get_aabb().size.x
	var room := right - label.position.x
	if label.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
		room *= 2.0
	if wide > room:
		label.pixel_size *= room / wide
