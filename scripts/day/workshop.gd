class_name Workshop
extends Node3D
## Palettenwerkstatt unter dem Chefbüro, vorerst nur zum Ansehen. Ursprung: Mitte der Rückwand am Boden, der Raum liegt
## in +z. Richtet sich nach Breite (mindestens 7,5 m) und Tiefe (mindestens 4,5 m); vor der Werkbank bleibt FREE frei für ein späteres Minispiel.

## Fläche vor der Bank in eigenen Koordinaten, dort steht nichts.
const FREE := Rect2(-1.9, 1.1, 3.8, 3.0)
const LAMP_LIGHT := Color(1.0, 0.76, 0.46)
const SEEN_FROM := 45.0

## Gemischt aus Farbresten: Hallenblau, Gelb, Ziegelrot
const BIRDHOUSES: Array[Color] = [Color(0.13, 0.22, 0.31), Color(0.58, 0.44, 0.19), Color(0.33, 0.13, 0.09)]

var _wide: float
var _deep: float
var _high: float
var _geo := Geo.new()
var _body := StaticBody3D.new()


## wide, deep: lichte Maße des Raums, high: Höhe der Decke
func _init(wide: float, deep: float, high := 3.6) -> void:
	name = "Workshop"
	_wide = wide
	_deep = deep
	_high = high


func _ready() -> void:
	_body.collision_layer = Layers.WORLD
	_body.collision_mask = 0
	add_child(_body)
	_furnish()
	var mesh := _geo.instance(self, "WorkshopMesh", true)
	mesh.visibility_range_end = SEEN_FROM
	_geo = null


func _furnish() -> void:
	var left := -_wide / 2
	var right := _wide / 2
	# Bank in der Mitte der Rückwand
	_put(WorkshopParts.bench(), Vector3(0, 0, 0.04))
	_solid(Vector3(3.0, 0.9, 0.95), Vector3(0, 0.45, 0.52))
	_put(WorkshopParts.job(), Vector3(0, WorkshopParts.BENCH.y, 0.04))
	_put(WorkshopParts.tool_wall(), Vector3.ZERO)
	_put(WorkshopParts.compressor(), Vector3(1.95, 0, 0.02))
	_solid(Vector3(0.8, 0.7, 0.45), Vector3(1.95, 0.35, 0.32))
	# Nagler mit Schlauch über die Bank zum Kessel
	_put(WorkshopParts.nailer(), Vector3(0.95, WorkshopParts.BENCH.y, 0.72), 28.0)
	var end := RoomParts.at(0.95, WorkshopParts.BENCH.y, 0.72, Vector3(0, 28, 0)) * Vector3(0.26, 0.24, 0)
	var top := WorkshopParts.BENCH.y + 0.012
	_geo.hose(hose_look(), 0.007, [end, end + Vector3(0.09, -0.03, -0.03), Vector3(1.33, top + 0.02, 0.55), Vector3(1.2, top, 0.34), Vector3(1.36, top, 0.22),
			Vector3(1.53, top - 0.06, 0.3), Vector3(1.6, 0.4, 0.45), Vector3(1.55, 0.03, 0.72), Vector3(1.75, 0.012, 0.86), Vector3(2.1, 0.012, 0.8), Vector3(2.3, 0.05, 0.6), Vector3(2.28, 0.3, 0.42), Vector3(2.2, 0.5, 0.34)], 6)
	# Links neues Holz und die Säge, rechts erst kaputt, dann repariert
	var rack := 1.75 if _wide > 8.5 else 2.35
	_put(WorkshopParts.timber_rack(), Vector3(left + 0.04, 0, rack), 90.0)
	_solid(Vector3(0.66, 2.0, 2.56), Vector3(left + 0.37, 1.0, rack))
	_put(WorkshopParts.saw_stand(), Vector3(-2.65, 0, 0.04))
	_solid(Vector3(1.6, 1.0, 0.68), Vector3(-2.65, 0.5, 0.4))
	_put(WorkshopParts.stack(5, true), Vector3(right - 0.06, 0, 1.55), -90.0)
	_solid(Vector3(0.86, 0.75, 1.26), Vector3(right - 0.48, 0.37, 1.55))
	_put(WorkshopParts.stack(8, false), Vector3(right - 0.06, 0, minf(3.05, _deep - 0.75)), -90.0)
	_solid(Vector3(0.84, 1.18, 1.22), Vector3(right - 0.48, 0.59, minf(3.05, _deep - 0.75)))
	_put(WorkshopParts.scrap_box(), Vector3(right - 0.62, 0, 0.04))
	_solid(Vector3(1.06, 1.0, 0.76), Vector3(right - 0.62, 0.5, 0.42))
	# Eine kaputte lehnt an der Wand
	if _wide > 9.5:
		_put(WorkshopParts.pallet(WorkshopParts.old(), [2], [4]), Vector3(2.95, 0.41, 0.19), 0.0, Vector3(78, 0, 0))
		_solid(Vector3(1.2, 0.85, 0.3), Vector3(2.95, 0.42, 0.2))
	# In einem tiefen Raum steht nach vorn hin mehr Holz, die Mitte bleibt Fahrweg.
	if _deep > 7.0:
		_put(WorkshopParts.stack(3, true), Vector3(right - 0.06, 0, 4.6), -90.0)
		_solid(Vector3(0.86, 0.46, 1.26), Vector3(right - 0.48, 0.23, 4.6))
		for i in 2:
			_put(WorkshopParts.pallet(WorkshopParts.old(), [2], [4 - i * 3]), Vector3(left + 0.19 + i * 0.16, 0.41, 4.55 + i * 0.12), 90.0, Vector3(78 - i * 3, 0, 0))
		_solid(Vector3(0.5, 0.85, 1.36), Vector3(left + 0.27, 0.42, 4.6))
		_walls(left, right)
	_put(WorkshopParts.shavings(Vector2(2.6, 1.0), 90, 3), Vector3(0.1, 0, 1.25))
	_put(WorkshopParts.shavings(Vector2(1.7, 1.2), 80, 8), Vector3(-2.6, 0, 0.95))
	_put(WorkshopParts.broken_board(WorkshopParts.old(), 0.4), Vector3(right - 1.55, 0.012, 1.0), 38.0)
	# Eine warme Leuchte über der Bank, das übrige Licht gehört zum Raum
	_lamp(Vector3(0.0, 2.5, 0.75), 5.5, 2.4)


## Die langen Wände: rechts Bohlen auf Konsolen über Kopf, Schürzen und Radio, links das Zeichen der Werkstatt.
func _walls(left: float, right: float) -> void:
	# Die gebauten Wände stehen etwas weiter innen als das Maß des Raums.
	right -= 0.055
	left += 0.05
	_put(DecoParts.wall_timber(4.4), Vector3(right, 2.2, 4.4), -90.0)
	_put(DecoParts.nail_rail(1.5), Vector3(right, 0, 7.35), -90.0)
	for part: Array in [[-0.65, RoomParts.CLOTHS[0]], [-0.21, RoomParts.CLOTHS[2]]]:
		_put(RoomParts.jacket(part[1], false), Vector3(right - 0.085, 1.695, 7.35 + part[0]), -90.0)
	_put(DecoParts.small_shelf(0.6), Vector3(right, 1.3, 6.1), -90.0)
	_put(DecoParts.radio(), Vector3(right - 0.1, 1.312, 6.1), -82.0)
	# Aus Resten entstehen nebenbei Vogelhäuschen: drei fertige auf dem Brett, eins in Arbeit auf der Bank.
	_put(DecoParts.small_shelf(0.95), Vector3(right, 1.5, 5.15), -90.0)
	for i in 3:
		_put(DecoParts.birdhouse(BIRDHOUSES[i]), Vector3(right - 0.1, 1.512, 4.85 + i * 0.3), [-84.0, -97.0, -88.0][i])
	_put(DecoParts.birdhouse(Color(0, 0, 0, 0)), Vector3(-0.84, WorkshopParts.BENCH.y, 0.8), 24.0)
	_put(DecoParts.pallet_sign(), Vector3(left, 1.95, 6.9), 90.0)
	# Vorn links eine Palette auf Böcken in Arbeit, der Nagler hängt am Schlauch von der Wandtrommel.
	var job := Vector3(left + 1.55, 0, 6.3)
	_put(DecoParts.trestle_job(), job, 90.0)
	_solid(Vector3(0.86, 0.95, 1.24), job + Vector3.UP * 0.475)
	_put(WorkshopParts.nailer(), job + Vector3(-0.05, DecoParts.JOB_HIGH, 0.3), 118.0)
	_put(DecoParts.hose_reel(), Vector3(left, 1.45, 5.72), 90.0)
	var end := RoomParts.at(job.x - 0.05, DecoParts.JOB_HIGH, job.z + 0.3, Vector3(0, 118, 0)) * Vector3(0.26, 0.24, 0)
	_geo.hose(hose_look(), 0.007, [Vector3(left + 0.12, 1.3, 5.72), Vector3(left + 0.16, 0.6, 5.76), Vector3(left + 0.24, 0.02, 5.9), Vector3(left + 0.6, 0.012, 6.35), Vector3(left + 0.85, 0.012, 7.0),
			Vector3(job.x - 0.25, 0.02, 7.25), Vector3(job.x - 0.02, 0.5, 7.1), Vector3(end.x, end.y + 0.02, 6.9), end])
	_put(WorkshopParts.shavings(Vector2(1.7, 2.0), 110, 5), job)
	# Winkel auf dem Boden halten die Arbeitsfläche vor der Bank frei.
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var at := FREE.get_center() + FREE.size / 2 * corner
		_geo.box(hose_look(), Vector3(0.6, 0.003, 0.07), Vector3(at.x - corner.x * 0.3, 0.0015, at.y - corner.y * 0.035))
		_geo.box(hose_look(), Vector3(0.07, 0.003, 0.53), Vector3(at.x - corner.x * 0.035, 0.0015, at.y - corner.y * 0.335))


## Gelb von Druckluftschlauch und Bodenmarkierung
static func hose_look() -> Material:
	return Geo.material(Color(0.75, 0.5, 0.08), 0.55)


func _put(piece: Geo, at: Vector3, yaw := 0.0, lean := Vector3.ZERO) -> void:
	RoomParts.pour(_geo, piece, Transform3D(Basis.from_euler(Vector3(deg_to_rad(lean.x), deg_to_rad(yaw + lean.y), deg_to_rad(lean.z))), at))


func _solid(size: Vector3, at: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	_body.add_child(shape)


func _lamp(at: Vector3, reach: float, energy: float) -> void:
	_put(WorkshopParts.lamp(_high - at.y), at)
	var light := OmniLight3D.new()
	light.position = at + Vector3.DOWN * 0.12
	light.omni_range = reach
	light.light_energy = energy
	light.light_color = LAMP_LIGHT
	light.omni_attenuation = 1.1
	light.light_specular = 0.3
	light.distance_fade_enabled = true
	light.distance_fade_begin = 26.0
	light.distance_fade_length = 8.0
	add_child(light)
