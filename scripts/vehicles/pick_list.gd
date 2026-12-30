class_name PickList
extends Node3D
## Der Pickzettel auf dem Klemmbrett: Tor, Ware zum Abhaken, Falsches in Rot und unten der Lohn.
## Der Ursprung liegt in der Mitte des Blatts.

const PAPER := Vector2(0.23, 0.31)
const INK := Color(0.08, 0.08, 0.12)
const PALE := Color(0.5, 0.5, 0.52)
const DONE := Color(0.03, 0.45, 0.14)
const WRONG := Color(0.75, 0.05, 0.03)
const LEFT := -0.102
const ROW := 0.033
## Fünf Sorten; Falsches findet Platz, solange der Auftrag weniger hat.
const ROWS := 5
## So breit darf eine Zeile werden, sonst wird ihre Schrift schmaler.
const WIDE := 0.168
## Ab hier sind die Zeilen zu klein zum Lesen.
const READABLE := 8.0

var _head := _line(Vector2(LEFT, 0.107), 0.017, PALE, Ui.BOLD)
var _gate := _line(Vector2(LEFT, 0.082), 0.03, INK, Ui.BOLD)
var _rows: Array[Label3D] = []
var _pay := _line(Vector2(LEFT, -0.134), 0.026, DONE, Ui.BOLD)
var _stamp := _line(Vector2(0.0, -0.095), 0.03, DONE, Ui.BOLD)
var _marks: MeshInstance3D
var _shown := []


func _init() -> void:
	for i in ROWS:
		_rows.append(_line(Vector2(LEFT + 0.042, 0.043 - i * ROW), 0.02, INK, Ui.BOLD))
	_stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stamp.rotation_degrees.z = 9


func _line(at: Vector2, height: float, color: Color, weight := 400) -> Label3D:
	var label := Geo.sign_text(self, "", Vector3(at.x, at.y, 0.002), height, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.visibility_range_end = READABLE
	label.font = Ui.font(weight)
	return label


## Alles, was gerade auf dem Zettel steht.
func text() -> String:
	return "\n".join(find_children("*", "Label3D", true, false).map(func(label: Label3D) -> String: return label.text))


## pay: der Lohn als Text, leer lassen, wenn er nicht bekannt ist. team: was ohne eigenen Auftrag da steht.
func show_order(order: Order, on_pallet: Pallet, pay := "", team := []) -> void:
	var have := on_pallet.contents() if on_pallet else {}
	var now := [order.number if order else -1, order.lane if order else 0, order.lines.duplicate() if order else {}, have, pay, order != null and order.rush > 0.0, [] if order else team]
	if now == _shown:
		return
	_shown = now
	if _marks:
		_marks.queue_free()
		_marks = null
	for row in _rows:
		row.text = ""
	_head.text = "" if order == null else tr("EILAUFTRAG %d") % order.number if order.rush > 0.0 else tr("AUFTRAG %d") % order.number
	_head.modulate = WRONG if order and order.rush > 0.0 else PALE
	_gate.text = tr("Tor WA %d") % (order.lane + 1) if order else "Kein Auftrag" if team.is_empty() else "Team packt"
	_pay.text = pay if order else ""
	_stamp.text = "FERTIG" if order and on_pallet and order.matches(on_pallet) else ""
	if order == null:
		for i in mini(team.size(), _rows.size()):
			_rows[i].text = team[i]
			_rows[i].modulate = INK
		return
	var geo := Geo.new()
	var ink := Geo.material(INK, 0.9)
	geo.box(ink, Vector3(PAPER.x - 0.026, 0.0012, 0.0004), Vector3(0, 0.062, 0.001))
	geo.box(ink, Vector3(PAPER.x - 0.026, 0.0012, 0.0004), Vector3(0, -0.117, 0.001))
	var at := 0
	for good: StringName in order.lines:
		var wanted: int = order.lines[good]
		var there: int = have.get(good, 0)
		_row(geo, at, "%s %s" % [Goods.share_text(good, there, wanted), Goods.title(good)] if on_pallet else "%d × %s" % [Goods.units_in(good, wanted), Goods.title(good)],
				DONE if there == wanted else WRONG if there > wanted else INK, good)
		if there == wanted:
			_tick(geo, at)
		at += 1
	var foreign: Array = have.keys().filter(func(good: StringName) -> bool: return not order.lines.has(good))
	for good: StringName in foreign.slice(0, _rows.size() - at):
		_row(geo, at, "−%d %s" % [have[good], Goods.title(good)], WRONG, good)
		at += 1
	_marks = geo.instance(self, "Marks")
	_marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marks.visibility_range_end = READABLE


## Beim nächsten Auffrischen wird in der neuen Sprache geschrieben.
func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		_shown = []


## Eine Zeile mit Kästchen und dem Farbstreifen der Ware.
func _row(geo: Geo, index: int, words: String, color: Color, good: StringName) -> void:
	_rows[index].text = words
	_rows[index].modulate = color
	var font: Font = _rows[index].font if _rows[index].font else ThemeDB.fallback_font
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, _rows[index].font_size).x * _rows[index].pixel_size
	_rows[index].scale.x = minf(1.0, WIDE / maxf(wide, 0.001))
	var y := _rows[index].position.y
	geo.box(Geo.material(INK, 0.9), Vector3(0.017, 0.017, 0.0004), Vector3(LEFT + 0.009, y, 0.0008))
	geo.box(Geo.material(Color(0.93, 0.93, 0.9), 0.8), Vector3(0.0145, 0.0145, 0.0004), Vector3(LEFT + 0.009, y, 0.0012))
	geo.box(Geo.material(Goods.mark(good), 0.7), Vector3(0.008, 0.022, 0.0004), Vector3(LEFT + 0.029, y, 0.001))


func _tick(geo: Geo, index: int) -> void:
	var y := _rows[index].position.y
	var pen := Geo.material(DONE, 0.7)
	geo.box(pen, Vector3(0.0035, 0.012, 0.0004), Vector3(LEFT + 0.005, y - 0.001, 0.0018), Vector3(0, 0, 40))
	geo.box(pen, Vector3(0.0035, 0.025, 0.0004), Vector3(LEFT + 0.0145, y + 0.005, 0.0018), Vector3(0, 0, -35))
