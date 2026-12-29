class_name SwingDoor
extends Node3D
## Drehtür in einer Öffnung. Sie schwingt von dem weg, der kommt, und fällt hinter ihm zu.
## Nur für Leute zu Fuß: Vor einem Fahrzeug bleibt sie geschlossen.

enum Kind { STEEL, WOOD, GLASS }
## So nah geht sie auf, so weit weg fällt sie zu.
const NEAR := 1.45
const FAR := 1.9
const WIDE := 1.72
const SPEED := 4.2
const THICK := 0.05

var width := 1.0
var height := 2.05
var kind := Kind.WOOD
## Von der Seite, die nach +Z zeigt, braucht es einen Handgriff.
var by_hand := false
## Öffnet sich nie: Man sieht nur durch.
var locked := false
## Darf man gerade von +Z her durch? Von der anderen Seite geht es immer.
var allowed := func() -> bool: return true

## Geht auch für das Personal auf.
var for_crew := false

var _leaf := Node3D.new()
var _shape: CollisionShape3D
var _wanted := 0.0
var _swing := 0.0


func _init(wide: float, look := Kind.WOOD) -> void:
	width = wide
	kind = look


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_leaf.position.x = -width / 2
	add_child(_leaf)
	_build_leaf()
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	add_child(body)
	_shape = Geo.collider(body, Vector3(width, height, 0.12), Vector3(0, height / 2, 0))


func _build_leaf() -> void:
	var geo := Geo.new()
	var steel := Geo.material(Color(0.66, 0.68, 0.7), 0.35, 0.8)
	var middle := Vector3(width / 2, height / 2, 0)
	var wide := width - 0.02
	if kind == Kind.GLASS:
		var frame := Geo.material(Color(0.13, 0.14, 0.15), 0.4, 0.6)
		for x: float in [0.045, width - 0.045]:
			geo.box(frame, Vector3(0.07, height, THICK), Vector3(x, height / 2, 0), Vector3.ZERO, 0.008)
		for y: float in [0.09, height - 0.05]:
			geo.box(frame, Vector3(wide - 0.12, 0.17 if y < 1.0 else 0.09, THICK), Vector3(width / 2, y, 0))
		geo.box(Entrance.clear_glass(), Vector3(wide - 0.14, height - 0.25, 0.012), Vector3(width / 2, height / 2 + 0.03, 0))
		# Matte Streifen, damit niemand dagegenläuft
		for i in 2:
			geo.box(Geo.material(Color(0.9, 0.93, 0.95), 0.9), Vector3(wide - 0.14, 0.03, 0.016), Vector3(width / 2, 1.38 + i * 0.08, 0))
	else:
		var skin: Material = Geo.paint(Color(0.2, 0.26, 0.33)) if kind == Kind.STEEL else Geo.textured("wood", Color(0.86, 0.75, 0.6), 0.9)
		geo.box(skin, Vector3(wide, height - 0.02, THICK), middle, Vector3.ZERO, 0.006)
		# Trittblech mit Schrammen vom vielen Aufstoßen
		for side: float in [-1.0, 1.0]:
			geo.box(steel, Vector3(wide - 0.08, 0.26, 0.003), Vector3(width / 2, 0.17, side * (THICK / 2 + 0.0015)))
			geo.box(Geo.material(Color(0.3, 0.3, 0.31), 0.8), Vector3(wide * 0.5, 0.008, 0.001), Vector3(width * 0.56, 0.21, side * (THICK / 2 + 0.0035)), Vector3(0, 0, 4))
			geo.box(Geo.material(Color(0.3, 0.3, 0.31), 0.8), Vector3(wide * 0.3, 0.006, 0.001), Vector3(width * 0.42, 0.13, side * (THICK / 2 + 0.0035)), Vector3(0, 0, -7))
		if kind == Kind.STEEL:
			for side: float in [-1.0, 1.0]:
				geo.box(Geo.material(Color(0.05, 0.07, 0.09), 0.1, 0.3), Vector3(0.24, 0.62, 0.004), Vector3(width * 0.7, 1.45, side * (THICK / 2 + 0.002)))
	for side: float in [-1.0, 1.0]:
		var grip := Vector3(width - 0.1, 1.05, side * (THICK / 2))
		if kind == Kind.GLASS:
			geo.rod(steel, 0.016, grip + Vector3(-0.03, -0.35, side * 0.055), grip + Vector3(-0.03, 0.35, side * 0.055), 8)
			for y: float in [-0.27, 0.27]:
				geo.rod(steel, 0.01, grip + Vector3(-0.03, y, 0), grip + Vector3(-0.03, y, side * 0.055), 6)
		else:
			geo.box(steel, Vector3(0.045, 0.2, 0.008), grip + Vector3(0, 0, side * 0.004), Vector3.ZERO, 0.004)
			geo.rod(steel, 0.011, grip, grip + Vector3(0, 0, side * 0.055), 8)
			geo.rod(steel, 0.011, grip + Vector3(0, 0, side * 0.055), grip + Vector3(-0.12, 0, side * 0.055), 8)
	var mesh := geo.instance(_leaf, "Leaf")
	mesh.layers = Layers.INDOOR | Layers.OUTDOOR
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func is_open() -> bool:
	return absf(_wanted) > 0.0


## 0 = zu, 1 = ganz offen.
func openness() -> float:
	return absf(_swing) / WIDE


## Schwingt weg von einer Stelle in der Welt.
func open(from: Vector3) -> void:
	if is_open():
		return
	_wanted = WIDE * (1.0 if to_local(from).z > 0.0 else -1.0)
	DaySounds.play(self, &"glass_door" if kind == Kind.GLASS else &"door_open", global_position + Vector3.UP)


func _physics_process(delta: float) -> void:
	if locked:
		return
	# Im Mehrspieler sind es mehrere: Es zählt, wer am nächsten steht.
	var player: Player = null
	var here := Vector3.INF
	var away := INF
	for each: Player in get_tree().get_nodes_in_group("player"):
		var at := to_local(each.global_position)
		var gap := Vector2(maxf(absf(at.x) - width / 2, 0.0), at.z).length() if absf(at.y) < 1.0 and not each.vehicle else INF
		if player == null or gap < away:
			player = each
			here = at
			away = gap
	var guest := _guest() if for_crew else Vector3.INF
	if guest.is_finite():
		away = 0.0
	if guest.is_finite() and not is_open():
		open(guest)
	elif is_open():
		if away > FAR:
			_wanted = 0.0
			DaySounds.play(self, &"door_close", global_position + Vector3.UP)
	elif away < NEAR and (here.z < 0.0 or not by_hand and allowed.call()):
		open(player.global_position)
	if _swing != _wanted:
		_swing = move_toward(_swing, _wanted, SPEED * delta)
		_leaf.rotation.y = _swing
	# Solange man selbst nicht durch darf, bleibt der Durchgang zu, auch wenn sie für andere offen steht.
	var free: bool = openness() > 0.25 and allowed.call()
	if _shape.disabled != free:
		_shape.disabled = free


## Wo jemand vom Personal gerade hindurchwill, sonst INF.
func _guest() -> Vector3:
	for member: Node3D in get_tree().get_nodes_in_group("crew"):
		if member.global_position.distance_squared_to(global_position) < NEAR * NEAR:
			return member.global_position
	return Vector3.INF
