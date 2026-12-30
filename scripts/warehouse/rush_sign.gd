class_name RushSign
extends Node3D
## Leuchttafel über dem Tor, zu dem gerade ein Eilauftrag gehört, mit ablaufender Zeit.

const SIZE := Vector2(3.7, 1.5)

var _time: Array[Label3D] = []
var _glow: StandardMaterial3D
var _shown := -1
var _pulse := 0.0


func _init(title := "EILAUFTRAG", tint := Color(1.0, 0.72, 0.15)) -> void:
	name = "RushSign"
	visible = false
	_glow = Geo.material(Color(1.0, 0.55, 0.05), 0.4, 0.0, 2.0).duplicate()
	var dark := Geo.material(Color(0.02, 0.022, 0.028), 0.35)
	var wire := Geo.material(Color(0.75, 0.75, 0.75), 0.6)
	var geo := Geo.new()
	geo.box(dark, Vector3(SIZE.x, SIZE.y, 0.1), Vector3.ZERO, Vector3.ZERO, 0.02)
	for side: float in [-1.0, 1.0]:
		geo.box(_glow, Vector3(SIZE.x, 0.05, 0.12), Vector3(0, side * (SIZE.y / 2 - 0.02), 0))
		geo.box(_glow, Vector3(0.05, SIZE.y, 0.12), Vector3(side * (SIZE.x / 2 - 0.02), 0, 0))
		geo.rod(wire, 0.008, Vector3(side, SIZE.y / 2, 0), Vector3(side, 2.4, 0))
	geo.instance(self, "Board").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for face: float in [-1.0, 1.0]:
		var turn := 0.0 if face > 0.0 else 180.0
		Geo.sign_text(self, title, Vector3(0, 0.42, face * 0.056), Lettering.HALL, tint, turn)
		_time.append(Geo.sign_text(self, "0:00", Vector3(0, -0.22, face * 0.056), Lettering.GROUND, Color.WHITE, turn))


## Ohne Eilauftrag verschwindet die Tafel.
func show_order(order: Order, delta: float) -> void:
	visible = order != null
	if order:
		_show(order.lane, order.rush, "%s  ×2", delta)


## Dieselbe Tafel für den goldenen Auftrag. Hängt am selben Tor schon der Eilauftrag, geht der vor.
func show_golden(job: Job, rush: Order, delta: float) -> void:
	visible = job != null and not (rush and rush.lane == job.lane)
	if visible:
		_show(job.lane, job.left, "%s", delta)


func _show(lane: int, left: float, text: String, delta: float) -> void:
	position = Vector3(Hall.outbound_lane(lane).get_center().x, 5.42, -10.9)
	# In den letzten 20 Sekunden schlägt sie schneller.
	_pulse += delta * (9.0 if left < 20.0 else 3.5)
	_glow.emission_energy_multiplier = 1.8 + 1.2 * sin(_pulse)
	if ceili(left) != _shown:
		_shown = ceili(left)
		for label in _time:
			label.text = text % Order.clock(left)
