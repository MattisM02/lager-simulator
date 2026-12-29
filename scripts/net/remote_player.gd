class_name RemotePlayer
extends Player
## Ein Mitspieler: dieselbe Figur, aber ohne eigene Tasten und Kamera. Sie läuft und fährt nach, was über die Leitung kommt.
## Beim Gastgeber ist sie außerdem die Person, für die er die Wünsche dieses Gasts ausführt.

## Zu Fuß: Ort, Blickrichtung, Neigung. Am Steuer: Ort, Richtung, Tempo, Lenkung, Gabel, Blickrichtung, Neigung.
enum { X, Y, Z, YAW, PITCH, FOOT_SIZE }
enum { SEAT_X, SEAT_Z, SEAT_YAW, SPEED, STEER, FORK, LOOK, TILT, SEAT_SIZE }

var peer := 0
var shown_name := ""
## Wo der Mitspieler nach eigener Angabe steht. Gezeigt wird er etwas später.
var claimed := Vector3.ZERO

var _color := Color.WHITE
var _foot := MotionBuffer.new([YAW, PITCH])
var _seat := MotionBuffer.new([SEAT_YAW, LOOK, TILT])
var _time := 0.0
var _tag: Label3D
var _mouth: VoiceMouth
var _gaze_at := Vector2.ZERO
var _strain := 0.0
var _speed_was := 0.0
var _yaw_was := 0.0


static func enter_world(game: Node, number: int, title: String, at: Vector3) -> RemotePlayer:
	var body := (load("res://scenes/player/player.tscn") as PackedScene).instantiate()
	(body.get_node("Head/Camera") as Camera3D).current = false
	body.get_node("Head").process_mode = Node.PROCESS_MODE_DISABLED
	# Der Tausch des Skripts legt alles neu an, der Rahmen der alten Figur bliebe sonst übrig.
	for spare: Node in [body.mark, body.stacker, body.tidy, body.throwing]:
		spare.free()
	body.set_script(RemotePlayer)
	var person := body as RemotePlayer
	person.peer = number
	person.shown_name = title
	person._color = PlayerLook.of(number).vest
	person.position = at
	person.claimed = at
	person.name = "Mitspieler%d" % number
	game.add_child(person)
	return person


func _ready() -> void:
	# In der Gruppe der Spieler: Lkw halten für jeden an, und Türen gehen für jeden auf.
	add_to_group("player")
	for spare: Node in [mark, stacker, throwing]:
		spare.free()
	# Vom Aufräumen bleibt nur der Sack an der Hüfte.
	add_child(tidy)
	tidy.process_mode = Node.PROCESS_MODE_DISABLED
	collision_layer = Layers.PLAYER
	collision_mask = 0
	process_physics_priority = 10
	_foot.jump(PackedFloat32Array([position.x, position.y, position.z, 0.0, 0.0]))
	_tag = Geo.sign_text(self, shown_name, Vector3(0, 2.12, 0), 0.13, _color.lerp(Color.WHITE, 0.35))
	_tag.name = "NameTag"
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.outline_size = 26
	_tag.outline_modulate = Color(0.04, 0.05, 0.08)
	_tag.visibility_range_end = NetRules.TAG_RANGE
	_tag.layers = Layers.FLOATING
	equip(0, 0, 1)


func _process(_delta: float) -> void:
	pass


func _unhandled_input(_event: InputEvent) -> void:
	pass


func has_control() -> bool:
	return false


## Woraus seine Stimme kommt; entsteht beim ersten Wort.
func mouth() -> VoiceMouth:
	if _mouth == null:
		_mouth = VoiceMouth.new()
		add_child(_mouth)
	return _mouth


func tag_height() -> float:
	return _tag.position.y


## Jeder hat seine Farben und seine Nummer an Helm und Weste.
func equip(shoes: int, harness: int, level: int) -> void:
	super(shoes, harness, level)
	if _avatar._works:
		_avatar.mark_player(peer)


func dress(for_work: bool) -> void:
	super(for_work)
	equip.callv(_avatar._gear)


## Eine Bewegung ist angekommen. sent: Uhr des Absenders.
func feed(sent: float, seated: bool, state: PackedFloat32Array) -> void:
	if state.size() != (SEAT_SIZE if seated else FOOT_SIZE):
		return
	if seated:
		if _seat.push(sent, state, _time):
			claimed = Vector3(state[SEAT_X], 0, state[SEAT_Z])
	elif _foot.push(sent, state, _time):
		claimed = Vector3(state[X], state[Y], state[Z])


func enter(target: Vehicle) -> void:
	vehicle = target
	vehicle.driver = self
	velocity = Vector3.ZERO
	_shape.set_deferred("disabled", true)
	var at := vehicle.global_position
	# Der Schritt auf den Sitz ist kein Weg, der gegen das Tempo zählt.
	claimed = Vector3(at.x, 0, at.z)
	_strain = 0.0
	_speed_was = 0.0
	_yaw_was = vehicle.global_rotation.y
	_seat.jump(PackedFloat32Array([at.x, at.z, vehicle.global_rotation.y, 0.0, 0.0, vehicle.fork_height, 0.0, 0.0]))


func leave() -> void:
	if vehicle == null:
		return
	var spot := vehicle.to_global(Vector3(-1.05, 0, vehicle.seat.z))
	get_off(spot)


## Steigt hier ab. Das Fahrzeug bleibt, wo es zuletzt war.
func get_off(spot: Vector3) -> void:
	if vehicle == null:
		return
	if is_instance_valid(vehicle):
		snap()
		vehicle.driver = null
		vehicle.speed = 0.0
	vehicle = null
	_shape.set_deferred("disabled", false)
	global_position = spot
	claimed = spot
	_foot.jump(PackedFloat32Array([spot.x, spot.y, spot.z, _gaze_at.x, 0.0]))
	reset_physics_interpolation()


## Stellt das Fahrzeug dorthin, wo der Mitspieler schon ist: Vor jedem Handgriff an der Gabel zählt der letzte Stand.
func snap() -> void:
	if vehicle:
		_set_vehicle(vehicle, _seat.newest())


## Ruft das Fahrzeug statt seiner eigenen Fahrphysik auf.
func move_vehicle(target: Vehicle) -> void:
	_set_vehicle(target, _seat.sample(_time))


## Was die Ladung bei dieser Fahrt aushält: Bremsen und Kurven, gemessen wie in QuirkWatch.
func measure(delta: float) -> void:
	var slowing := maxf(absf(_speed_was) - absf(vehicle.speed), 0.0) / delta if absf(_speed_was) > QuirkWatch.SLOW else 0.0
	var turning := absf(vehicle.speed * angle_difference(_yaw_was, vehicle.global_rotation.y)) / delta
	var pull := absf(vehicle.speed - _speed_was) / delta
	_speed_was = vehicle.speed
	_yaw_was = vehicle.global_rotation.y
	# Über die Leitung kommt es stufig an: erst glätten, dann werten.
	var way := minf(delta / QuirkWatch.SMOOTH, 1.0)
	_strain = lerpf(_strain, Vector2(slowing, turning).length(), way)
	vehicle.force = lerpf(vehicle.force, Vector2(pull, turning).length(), way)
	for pallet: Pallet in vehicle.loads():
		if not pallet.crates.is_empty():
			pallet.strain = maxf(pallet.strain, _strain)


func _set_vehicle(target: Vehicle, state: PackedFloat32Array) -> void:
	target.global_transform = Transform3D(Basis(Vector3.UP, state[SEAT_YAW]), Vector3(state[SEAT_X], 0, state[SEAT_Z]))
	target.speed = state[SPEED]
	target.steer = state[STEER]
	if target.has_fork:
		target.set_fork_height(state[FORK])
	_gaze_at = Vector2(state[LOOK], state[TILT])


func _physics_process(delta: float) -> void:
	_time += delta
	_far_shadow.update()
	# Mitspieler stoßen sich nicht, sonst versperrten sie einander die Gänge. Dafür blickt man nie in einen Kopf hinein.
	var eye := get_viewport().get_camera_3d()
	_avatar.visible = eye == null or Vector2(eye.global_position.x - global_position.x, eye.global_position.z - global_position.z).length() > NetRules.TOO_CLOSE
	if vehicle:
		global_transform = vehicle.body.global_transform * Transform3D(Basis.IDENTITY, vehicle.seat)
		_avatar.rotation = Vector3.ZERO
		_avatar.update(vehicle, 0.0, false, _gaze_at.x, false)
		_tag.position.y = 2.12 if vehicle.eye_height > 1.4 else 1.7
		return
	_tag.position.y = 2.12
	var state := _foot.sample(_time)
	var before := global_position
	global_position = Vector3(state[X], state[Y], state[Z])
	_gaze_at = Vector2(state[YAW], state[PITCH])
	rig.yaw = _gaze_at.x
	velocity = (global_position - before) / delta
	var walk := Vector3(velocity.x, 0, velocity.z)
	if walk.length() > 0.3:
		_avatar.rotation.y = lerp_angle(_avatar.rotation.y, atan2(-walk.x, -walk.z), 1.0 - exp(-12.0 * delta))
		_stride += walk.length() * delta
		if _stride > STRIDE * (1.25 if walk.length() > WALK_SPEED * 1.2 else 1.0) and position.y < 0.3:
			_stride = 0.0
			Noises.play(self, Noises.step_at(global_position), global_position, 0.0, 1.0)
	elif absf(angle_difference(_avatar.rotation.y, _gaze_at.x)) > 0.9:
		_avatar.rotation.y = lerp_angle(_avatar.rotation.y, _gaze_at.x, 1.0 - exp(-6.0 * delta))
	_avatar.update(null, minf(walk.length(), WALK_SPEED * SPRINT * 1.5), not carried.is_empty(), angle_difference(_avatar.rotation.y, _gaze_at.x), false, _gaze_at.y)
	tidy.rotation.y = _avatar.rotation.y
	_place_hands()


func _place_hands() -> void:
	if _carry_nodes.is_empty():
		return
	for i in _carry_nodes.size():
		_carry_nodes[i].transform = Transform3D(Basis(Vector3.UP, _avatar.rotation.y), Vector3.UP * 0.95) * _carry_places[i]
	var room := _avatar.global_transform.affine_inverse()
	var pack := Goods.is_pack(carried[0])
	var lowest := room * (to_global(Vector3.UP * 0.95 + _held_at().rotated(Vector3.UP, _avatar.rotation.y)) if pack else _carry_nodes[0].global_position)
	_avatar.hold(lowest, lowest if pack else room * _carry_nodes[-1].global_position, _held_box.size.x / 2 if pack else Goods.CRATE_SIZE.z / 2)


# --- Handgriffe, nur beim Gastgeber und erst nach dessen Prüfung ------------------------------------


## Von oben, oder Falsches aus der Mitte.
func take_from(pallet: Pallet, count: int, good: StringName) -> void:
	for i in count:
		pallet.remove_crate(good)
		carried.append(good)
	_sort_carried()
	_show_carried()
	Noises.play(get_parent(), &"crate", pallet.global_position + Vector3.UP * 0.6)


func put_on(pallet: Pallet, count: int) -> void:
	var from := _from_hands(count)
	var good: StringName = carried.back()
	if pallet.add_crates(good, count):
		Noises.play(get_parent(), &"crate_wood" if pallet.crates.size() == count else &"crate_put", pallet.global_position + Vector3.UP * 0.6)
		_hand_over(good, count)
		pallet.fly_in(from)
	_show_carried()


## Stellt die obersten Packungen als Block genau dorthin. fills: der angebrochene Griff, den sie auffüllen.
func set_piece(pallet: Pallet, piece: Stack.Piece, fills: Stack.Piece) -> void:
	var count := piece.count - (fills.count if fills else 0)
	var from := _from_hands(count)
	piece.hurt = mini(_hand_over(piece.good, count) + (fills.hurt if fills else 0), piece.count)
	if fills:
		pallet.stack.pieces.erase(fills)
	pallet.put_piece(piece)
	if fills == null:
		pallet.fly_in(from)
	PackNoises.hit(get_parent(), piece.good, pallet.global_position + piece.at, 0.8)
	_show_carried()


func take_piece(pallet: Pallet, piece: Stack.Piece) -> void:
	pallet.take_piece(piece)
	_receive(piece.good, piece.count, piece.hurt, [pallet.global_transform])


func pick(thing: Node3D) -> void:
	if thing is Fallen:
		var many := mini(room_for(thing.good), thing.count)
		_receive(thing.good, many, thing.take_some(many), [thing.global_transform])
		return
	var from: Transform3D = thing.frame()
	Noises.play(get_parent(), &"crate", from.origin, -5.0, 1.1)
	var good: StringName = thing.take()
	if vehicle:
		vehicle.load_pallet.add_crate(good)
		var way: Array[Transform3D] = [from]
		vehicle.load_pallet.fly_in(way)
		return
	carried.append(good)
	_show_carried()


func let_fall(at: Transform3D, push: Vector3) -> LooseCrate:
	var crate := LooseCrate.drop(get_parent(), carried.pop_back(), at, push)
	hurt[crate.good] = mini(hurt.get(crate.good, 0), carried.count(crate.good))
	_show_carried()
	return crate


## Den obersten Griff Regalware auf den Boden.
func lay(at: Vector3) -> Fallen:
	var good: StringName = carried.back()
	var count := (carried.count(good) - 1) % Goods.grip(good) + 1
	var from := _from_hands(count)
	var heap := Fallen.drop(get_parent(), good, count, _hand_over(good, count), at, from, false, true)
	PackNoises.hit(get_parent(), good, at, 0.5)
	_show_carried()
	return heap


func _from_hands(count: int) -> Array[Transform3D]:
	var result: Array[Transform3D] = []
	for i in count:
		result.append(_carry_nodes[-1 - i].global_transform)
	return result


## Gibt so viele aus der Hand und nennt, wie viele davon eingedrückt sind.
func _hand_over(good: StringName, count: int) -> int:
	var broken := mini(hurt.get(good, 0), count)
	hurt[good] = hurt.get(good, 0) - broken
	carried.resize(carried.size() - count)
	return broken
