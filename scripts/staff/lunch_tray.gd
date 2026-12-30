class_name LunchTray
extends Node3D
## Tablett mit Teller und Becher für die Mittagspause. Erst trägt es jemand, dann steht es auf dem Tisch, und wer davor
## sitzt, isst, trinkt und schaut zum Nachbarn. −Z zeigt zur Tischmitte, der Ursprung liegt unter dem Tablett.

const SIZE := Vector3(0.42, 0.012, 0.28)
## So hält man es im Gehen: vor dem Bauch.
const HELD := Vector3(0, 1.0, -0.38)
## Ein Durchgang in Sekunden und wann darin was geschieht: von, bis.
const ROUND := 13.0
const BITES: Array[Vector2] = [Vector2(0.4, 2.4), Vector2(2.9, 4.9)]
const DRINK := Vector2(6.0, 8.8)
const LOOK := Vector2(9.4, 12.2)
const LOOK_TURN := 0.75

const PLATE := Vector3(0.03, 0.05, 0.01)
const CUP := Vector3(-0.145, 0.058, -0.06)
## Ruhende Hände neben dem Teller, links und rechts, und am Rand, solange es getragen wird
const RESTS: Array[Vector3] = [Vector3(-0.17, 0.03, 0.1), Vector3(0.18, 0.04, 0.09)]
const EDGES: Array[Vector3] = [Vector3(-0.21, 0.0, 0.04), Vector3(0.21, 0.0, 0.04)]
const FOODS: Array[Color] = [Color(0.72, 0.5, 0.2), Color(0.55, 0.2, 0.1), Color(0.4, 0.46, 0.16)]

static var _dishes := {}

var hands: Array[Node3D] = []
## Kopfdrehung gerade, für Avatar.update
var look := 0.0
## Auf welcher Seite der Nachbar sitzt: 1 links, -1 rechts
var neighbour := 1.0

var _time := 0.0
var _cup: Node3D
var _fork: Node3D


func _init(kind: int) -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Nicht alle heben gleichzeitig die Gabel.
	_time = fmod(kind * 3.7, ROUND)
	_show(&"dish%d" % (kind % FOODS.size()), self, _dish.bind(FOODS[kind % FOODS.size()]))
	_cup = Node3D.new()
	add_child(_cup)
	_show(&"cup", _cup, _mug)
	for i in 2:
		var hand := Node3D.new()
		hand.position = EDGES[i]
		add_child(hand)
		hands.append(hand)
	_fork = Node3D.new()
	hands[1].add_child(_fork)
	_show(&"fork", _fork, _cutlery)
	_cup.position = CUP
	_fork.hide()


## Unterwegs zwischen Händen und Tisch. down: 0 getragen, 1 abgestellt.
func carry(who: Transform3D, place: Transform3D, down: float) -> void:
	var held := Transform3D(who.basis.orthonormalized(), who * HELD)
	global_transform = held.interpolate_with(place, down)
	for i in 2:
		hands[i].position = EDGES[i].lerp(RESTS[i], smoothstep(0.85, 1.0, down))
	_cup.transform = Transform3D(Basis.IDENTITY, CUP)
	_fork.hide()
	look = 0.0


## Ein Bild beim Essen. mouth: Ort des Mundes in der Welt.
func eat(delta: float, mouth: Vector3) -> void:
	_time = fmod(_time + delta, ROUND)
	var lips := to_local(mouth)
	var bite := 0.0
	for part in BITES:
		bite = maxf(bite, _swing(part))
	var dip := maxf(_swing(Vector2(BITES[0].x - 0.4, BITES[0].x + 0.8)), _swing(Vector2(BITES[1].x - 0.6, BITES[1].x + 0.6)))
	hands[1].position = RESTS[1].lerp(PLATE + Vector3(0.07, 0.04, 0.05), dip).lerp(lips + Vector3(0.07, -0.05, -0.07), bite)
	_fork.show()
	var drinks := _swing(DRINK)
	var reach := smoothstep(DRINK.x - 0.6, DRINK.x, _time) * (1.0 - smoothstep(DRINK.y, DRINK.y + 0.6, _time))
	_cup.transform = Transform3D(Basis(Vector3.RIGHT, 0.7 * drinks), CUP.lerp(lips + Vector3(0, -0.02, -0.05), drinks))
	hands[0].position = RESTS[0].lerp(_cup.position + Vector3(-0.045, 0, 0.012), reach)
	look = neighbour * LOOK_TURN * smoothstep(LOOK.x, LOOK.x + 0.7, _time) * (1.0 - smoothstep(LOOK.y - 0.7, LOOK.y, _time))


## Hin und zurück in dieser Zeit, oben mit einer kleinen Ruhe.
func _swing(span: Vector2) -> float:
	return smoothstep(0.0, 0.85, sin(clampf(inverse_lerp(span.x, span.y, _time), 0.0, 1.0) * PI))


static func _show(key: StringName, parent: Node3D, build: Callable) -> void:
	if not _dishes.has(key):
		_dishes[key] = (build.call() as Geo).mesh()
	var shown := MeshInstance3D.new()
	shown.mesh = _dishes[key]
	parent.add_child(shown)


static func _dish(food: Color) -> Geo:
	var geo := Geo.new()
	var tray := Geo.material(Color(0.5, 0.24, 0.12), 0.6)
	geo.box(tray, SIZE, Vector3(0, SIZE.y / 2, 0), Vector3.ZERO, 0.005)
	RoomParts.loft(geo, KitchenParts.plate_white(), [[0.0, 0.06, 0.06], [0.012, 0.1, 0.1], [0.02, 0.105, 0.105], [0.013, 0.09, 0.09], [0.009, 0.001, 0.001]],
			RoomParts.at(PLATE.x, SIZE.y, PLATE.z), 20)
	var top := SIZE.y + 0.01
	RoomParts.loft(geo, Geo.material(food, 0.6), [[0.0, 0.045, 0.036], [0.012, 0.042, 0.032], [0.02, 0.022, 0.018], [0.022, 0.001, 0.001]], RoomParts.at(PLATE.x - 0.02, top, PLATE.z + 0.015), 12)
	RoomParts.loft(geo, Geo.material(Color(0.88, 0.8, 0.55), 0.8), [[0.0, 0.034, 0.03], [0.014, 0.028, 0.024], [0.022, 0.001, 0.001]], RoomParts.at(PLATE.x + 0.04, top, PLATE.z - 0.03), 12)
	for i in 7:
		geo.box(Geo.material(Color(0.3, 0.5, 0.12), 0.5), Vector3.ONE * 0.011, Vector3(PLATE.x - 0.035 + 0.011 * (i % 4), top + 0.006, PLATE.z - 0.052 + 0.012 * (i / 4)), Vector3(0, i * 25, 0), 0.004)
	geo.box(Geo.material(Color(0.93, 0.92, 0.88), 0.95), Vector3(0.07, 0.003, 0.12), Vector3(-0.15, SIZE.y + 0.0015, 0.05), Vector3(0, 6, 0))
	return geo


static func _mug() -> Geo:
	var geo := Geo.new()
	geo.cylinder(KitchenParts.plate_white(), 0.03, 0.09, Vector3.ZERO, Vector3.ZERO, 0.036, 14)
	geo.cylinder(Geo.material(Color(0.12, 0.05, 0.02), 0.3), 0.032, 0.002, Vector3(0, 0.0455, 0), Vector3.ZERO, -1.0, 14)
	return geo


## Gabel in der Faust, die Spitze zeigt zur Mitte und nach vorn unten.
static func _cutlery() -> Geo:
	var geo := Geo.new()
	geo.rod(RoomParts.steel(), 0.0035, Vector3(0.02, 0.02, 0.03), Vector3(-0.05, -0.012, -0.03), 6)
	geo.box(RoomParts.steel(), Vector3(0.03, 0.003, 0.018), Vector3(-0.062, -0.017, -0.04), Vector3(0, -40, 0))
	return geo
