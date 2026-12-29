class_name Fittings
extends Node3D
## Ausstattung, die die Halle mit der Lagerstufe von allein bekommt. Man sieht ihr den Fortschritt an.

## Der Reihe nach, je eine auf ihrer Lagerstufe.
const LIST: Array[Dictionary] = [
	{"id": &"fans", "level": 3, "name": "Deckenventilatoren"},
	{"id": &"racks", "level": 5, "name": "Licht über den Reihen"},
	{"id": &"floor", "level": 6, "name": "Frisch versiegelter Boden"},
	{"id": &"strips", "level": 9, "name": "Lichtbänder an den Säulen"},
	{"id": &"banners", "level": 12, "name": "Firmenbanner"},
	{"id": &"trophy", "level": 15, "name": "Die goldene Palette"},
]
const FAN_HEIGHT := 6.72
const FAN_RADIUS := 2.3
## Umdrehung in Bogenmaß je Sekunde.
const FAN_SPEED := 2.2
## Platz an der Ostwand zwischen Leiter und Schrank.
const TROPHY := Vector3(22.95, 0, 0.3)

var _game: Game
var _parts := {}
var _south := 0.0
var _shown_level := -1
## Drehen und schwingen sich im Bild.
var _spinning: Array[Node3D] = []
var _fan_noises: Array[AudioStreamPlayer3D] = []
var _swinging: Array[Node3D] = []
var _prize: Node3D
## Alles über der Schnitthöhe blendet mit dem Dach aus.
var _high: Array[GeometryInstance3D] = []
var _time := 0.0


func _init(game: Game) -> void:
	name = "Fittings"
	Store.lit = false
	_game = game


func _process(delta: float) -> void:
	var level := _game.progress.level
	if _south != _game.hall.south:
		# Beim Ausbau kommen neue Felder dazu.
		_south = _game.hall.south
		_clear()
		_furnish(level)
	elif level != _shown_level:
		var before := _shown_level
		if level < before:
			_clear()
		_furnish(level)
		for fitting in LIST:
			if fitting.level > before and fitting.level <= level:
				_present(fitting.id)
				_game.furnished.emit(fitting)
	_shown_level = level
	_time += delta
	var open := _game.hall.openness()
	for part in _high:
		part.transparency = open
		part.visible = open < 0.99
	for noise in _fan_noises:
		Noises.set_level(noise, 0.2 * (1.0 - open))
	if open < 0.99:
		for fan in _spinning:
			fan.rotation.y = wrapf(fan.rotation.y + delta * FAN_SPEED, -PI, PI)
		for i in _swinging.size():
			_swinging[i].rotation.x = 0.035 * sin(_time * 1.1 + i * 1.7)
	if _prize:
		_prize.rotation.y = wrapf(_prize.rotation.y + delta * 0.5, -PI, PI)


## Sekunden, bis der nächste Flügel an derselben Stelle ist.
static func blade_time() -> float:
	return TAU / 6.0 / FAN_SPEED


func has(id: StringName) -> bool:
	return _parts.has(id)


## Die nächste Ausstattung nach einer Lagerstufe, leer nach der letzten.
static func after(level: int) -> Dictionary:
	for fitting in LIST:
		if fitting.level > level:
			return fitting
	return {}


func _clear() -> void:
	for part: Node3D in _parts.values():
		part.queue_free()
	_parts.clear()
	_spinning.clear()
	_fan_noises.clear()
	_swinging.clear()
	_high.clear()
	_prize = null
	_light_racks(false)
	Hall.polish(0.0)


func _furnish(level: int) -> void:
	for fitting in LIST:
		if fitting.level > level or _parts.has(fitting.id):
			continue
		var root := Node3D.new()
		root.name = String(fitting.id)
		add_child(root)
		_parts[fitting.id] = root
		match fitting.id:
			&"fans": _build_fans(root)
			&"floor": Hall.polish(1.0)
			&"racks": _light_racks(true)
			&"strips": _build_strips(root)
			&"banners": _build_banners(root)
			&"trophy": _build_trophy(root)


func _light_racks(on: bool, pause := 0.0) -> void:
	Store.lit = on
	var racks := get_tree().get_nodes_in_group("stores")
	var from := _game.player.global_position if _game.player else Vector3.ZERO
	racks.sort_custom(func(a: Store, b: Store) -> bool:
		return a.global_position.distance_squared_to(from) < b.global_position.distance_squared_to(from))
	for i in racks.size():
		(racks[i] as Store).show_light(pause * (i + 1))


## Neues stellt sich mit etwas Schwung auf.
func _present(id: StringName) -> void:
	if id == &"racks":
		# Ein Regal nach dem anderen, vom Spieler weg.
		_light_racks(false)
		_light_racks(true, 0.12)
		return
	# Am Teil selbst: Wird es weggeräumt, endet auch seine Bewegung.
	var root: Node3D = _parts[id]
	var tween := root.create_tween()
	if id == &"floor":
		tween.tween_method(Hall.polish, 0.0, 1.0, 2.5)
		return
	for part: Node3D in root.get_children():
		if part is CollisionObject3D:
			continue
		part.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		part.scale = Vector3.ONE * 0.01
		tween.parallel().tween_property(part, "scale", Vector3.ONE, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Mitten der Felder zwischen den Dachbindern.
func _bays() -> Array[float]:
	var result: Array[float] = []
	var z := Hall.NORTH + 13.5
	while z < _south - 3.0:
		result.append(z)
		z += 9.0
	return result


## Dachbinder mit ihren Säulen.
func _beams() -> Array[float]:
	var result: Array[float] = []
	var z := Hall.NORTH + 9.0
	while z < _south - 1.0:
		result.append(z)
		z += 9.0
	return result


## Große, langsame Ventilatoren über der Fahrgasse.
func _build_fans(root: Node3D) -> void:
	var metal := Geo.material(Color(0.78, 0.8, 0.82), 0.35, 0.6)
	var dark := Geo.material(Color(0.08, 0.09, 0.1), 0.5)
	var tip := Geo.paint(Color(1.0, 0.7, 0.05))
	var fan := Geo.new()
	fan.cylinder(dark, 0.2, 0.16, Vector3.ZERO)
	fan.cylinder(metal, 0.27, 0.04, Vector3(0, -0.08, 0))
	for i in 6:
		var turn := Basis(Vector3.UP, TAU * i / 6)
		var degrees := Vector3(12, rad_to_deg(TAU * i / 6), 0)
		fan.box(metal, Vector3(FAN_RADIUS - 0.25, 0.025, 0.2), turn * Vector3(FAN_RADIUS / 2 + 0.05, 0, 0), degrees, 0.008)
		fan.box(tip, Vector3(0.14, 0.03, 0.21), turn * Vector3(FAN_RADIUS, 0, 0), degrees, 0.008)
	var mount := Geo.new()
	mount.rod(dark, 0.035, Vector3(0, 0.05, 0), Vector3(0, Hall.HEIGHT - FAN_HEIGHT, 0))
	mount.box(dark, Vector3(0.3, 0.04, 0.3), Vector3(0, Hall.HEIGHT - FAN_HEIGHT - 0.05, 0))
	for z in _bays():
		var hub := Node3D.new()
		hub.position = Vector3(0, FAN_HEIGHT, z)
		root.add_child(hub)
		_raise(mount.instance(hub, "Mount"))
		var blades := fan.instance(hub, "Blades")
		blades.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_raise(blades)
		_spinning.append(blades)
		var noise := Noises.loop(hub, &"fan", 20.0)
		# Jeder dreht etwas anders, sonst rauschen alle im Gleichschritt.
		noise.pitch_scale = 0.94 + 0.04 * (_fan_noises.size() % 4)
		_fan_noises.append(noise)


func _build_strips(root: Node3D) -> void:
	var glow := Geo.material(Color(1.0, 0.72, 0.28), 0.4, 0.0, 2.6)
	var rail := Geo.material(Color(0.1, 0.11, 0.13), 0.5)
	var low := Geo.new()
	var high := Geo.new()
	for z in _beams():
		for x: float in [-8.0, 8.0]:
			for side: float in [-1.0, 1.0]:
				var face := x + side * 0.23
				low.box(rail, Vector3(0.02, 1.14, 0.1), Vector3(face, 1.8, z))
				low.box(glow, Vector3(0.03, 1.1, 0.045), Vector3(face, 1.8, z))
				high.box(rail, Vector3(0.02, 1.74, 0.1), Vector3(face, 5.0, z))
				high.box(glow, Vector3(0.03, 1.7, 0.045), Vector3(face, 5.0, z))
	var mesh := low.instance(root, "Low")
	mesh.layers = Layers.INDOOR
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_raise(high.instance(root, "High"))


func _build_banners(root: Node3D) -> void:
	var colors: Array[Color] = [Site.color("sign"), Color(0.9, 0.42, 0.03)]
	var pole := Geo.material(Color(0.7, 0.72, 0.75), 0.3, 0.8)
	var index := 0
	for z in _beams():
		for x: float in [-16.0, -4.0, 4.0, 16.0]:
			var hanger := Node3D.new()
			hanger.position = Vector3(x, Hall.HEIGHT - 0.82, z)
			root.add_child(hanger)
			var geo := Geo.new()
			var cloth := Geo.material(colors[index % 2], 0.95)
			geo.rod(pole, 0.02, Vector3(-0.62, 0, 0), Vector3(0.62, 0, 0))
			geo.rod(pole, 0.02, Vector3(-0.56, -1.75, 0), Vector3(0.56, -1.75, 0))
			geo.box(cloth, Vector3(1.1, 1.75, 0.012), Vector3(0, -0.875, 0))
			geo.box(Geo.material(Color(0.93, 0.93, 0.9), 0.95), Vector3(1.1, 0.07, 0.014), Vector3(0, -1.5, 0))
			_raise(geo.instance(hanger, "Cloth"))
			for face: float in [-1.0, 1.0]:
				_raise(Geo.sign_text(hanger, "N", Vector3(0, -0.8, face * 0.014), Lettering.GROUND, Color.WHITE, 0.0 if face > 0.0 else 180.0))
			_swinging.append(hanger)
			index += 1


func _build_trophy(root: Node3D) -> void:
	var gold := Geo.material(Color(1.0, 0.7, 0.2), 0.2, 1.0)
	var stone := Geo.material(Color(0.05, 0.055, 0.065), 0.25)
	var base := Geo.new()
	base.box(stone, Vector3(1.1, 0.12, 1.1), Vector3(0, 0.06, 0), Vector3.ZERO, 0.02)
	base.box(stone, Vector3(0.8, 0.85, 0.8), Vector3(0, 0.54, 0), Vector3.ZERO, 0.03)
	base.box(Geo.material(Color(1.0, 0.72, 0.32), 0.4, 0.0, 0.7), Vector3(0.84, 0.025, 0.84), Vector3(0, 0.965, 0))
	var stand := base.instance(root, "Stand")
	stand.position = TROPHY
	stand.layers = Layers.INDOOR
	var plate := Geo.sign_text(stand, "GOLDENE PALETTE", Vector3(-0.41, 0.62, 0), Lettering.NOTICE, Color(1.0, 0.8, 0.4), -90.0)
	plate.layers = Layers.INDOOR
	# Eine Europalette in Klein, schräg gestellt
	var pallet := Geo.new()
	for x: float in [-0.24, -0.12, 0.0, 0.12, 0.24]:
		pallet.box(gold, Vector3(0.09, 0.02, 0.78), Vector3(x, 0.09, 0), Vector3.ZERO, 0.004)
	for z: float in [-0.35, 0.0, 0.35]:
		pallet.box(gold, Vector3(0.57, 0.02, 0.09), Vector3(0, 0.07, z), Vector3.ZERO, 0.004)
		for x: float in [-0.23, 0.0, 0.23]:
			pallet.box(gold, Vector3(0.1, 0.08, 0.1), Vector3(x, 0.02, z), Vector3.ZERO, 0.006)
	for x: float in [-0.23, 0.0, 0.23]:
		pallet.box(gold, Vector3(0.1, 0.02, 0.78), Vector3(x, -0.03, 0), Vector3.ZERO, 0.004)
	_prize = Node3D.new()
	_prize.position = TROPHY + Vector3(0, 1.45, 0)
	root.add_child(_prize)
	var model := pallet.instance(_prize, "Pallet")
	model.rotation_degrees = Vector3(62, 0, 0)
	model.layers = Layers.INDOOR
	_prize.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	root.add_child(body)
	Geo.collider(body, Vector3(1.1, 1.9, 1.1), TROPHY + Vector3.UP * 0.95)


func _raise(node: GeometryInstance3D) -> void:
	node.layers = Layers.INDOOR
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_high.append(node)
