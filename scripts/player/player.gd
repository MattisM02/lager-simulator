class_name Player
extends CharacterBody3D
## Spielfigur: gehen, umsehen, Kisten tragen, in Fahrzeuge steigen.
## Ohne Hud gibt Esc nur die Maus frei, ein Linksklick fängt sie wieder; sonst öffnet es die Pause.

## Eine Kiste wurde von Hand auf diese Palette gestellt.
signal packed(pallet: Pallet)
signal series_learned
signal desk_used

const WALK_SPEED := Balance.WALK_SPEED
const ACCELERATION := 35.0
const AIR_ACCELERATION := 8.0
const JUMP_VELOCITY := Balance.JUMP_VELOCITY
const MOUSE_SENSITIVITY := 0.0022
const MAX_PITCH := CameraRig.MAX_PITCH
const BACK_REACH := 0.4
const EYE_HEIGHT := 1.65
const REACH := 2.6
## Was man nicht ansieht, ist bis hier gemeint; genau voraus reicht es 0,7 m weiter.
const NEAR := 1.9
const MAX_CARRIED := Balance.MAX_CARRIED
const FORK_BUTTONS := [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_RIGHT]

## Aus für Werkzeuge, die die Szene zeigen, ohne die Maus zu übernehmen.
@export var capture_mouse := true

## So weit ist ein Schritt.
const STRIDE := 0.85
## Höher (m) türmt sich Regalware nicht vor der Brust.
const HELD_HEIGHT := 0.5
## Taste gedrückt halten: Nach HOLD Sekunden geht es weiter, dann alle NEXT Sekunden ein Griff.
const HOLD := 0.4
const NEXT := 0.4

const SPRINT := Balance.SPRINT
const BREATH := Balance.BREATH
const RECOVER := Balance.RECOVER
## Wer ganz außer Puste war, rennt erst ab diesem Rest wieder. Sonst stottert es.
const SECOND_WIND := 0.3

var vehicle: Vehicle
## Puste zum Rennen, 0 bis 1.
var breath := 1.0
var sprinting := false
var _winded := false
var upgrade_wall: UpgradeWall
var carried: Array[StringName] = []
## Wer vom Personal gerade ansprechbar ist und wie man die Person anspornt.
var crew: Crew
## Was das Absetzen der Ladung hier bringt.
var drop_hint := func(on: Vehicle) -> String: return "Absetzen   ·   %s" % on.load_pallet.describe()
## (Palette, abstellen?) -> {text, tone, back}: was die nächste Kiste für den eigenen Auftrag bedeutet.
## Text für die Taste am Leitstand.
var desk_hint := func() -> String: return ""
var crate_hint := func(pallet: Pallet, _puts: bool) -> Dictionary: return {"text": pallet.describe(), "tone": 0, "back": false}
## Ist diese Ware in der Hand für den eigenen Auftrag übrig?
var spare_hint := func(_good: StringName) -> bool: return false
var mark := CrateMark.new()
## Vorschau beim Stapeln von Regalware.
var stacker := Stacker.new()
## Eingedrückte Packungen auf dem Arm, je Ware.
var hurt := {}
## Bruch in den Händen; er muss in den Müllbehälter.
var scraps: Array[StringName] = []
## Wer die Vorschau schon gedreht hat, braucht den Hinweis darauf nicht mehr.
var knows_turn := false
## Ausbauten: Gehtempo und Kisten auf einmal.
var walk_factor := 1.0
var max_carried := MAX_CARRIED
## Solange ein Menü offen ist, steuert die Tastatur die Figur nicht und die Maus ist frei.
var in_menu := false:
	set(value):
		in_menu = value
		_update_mouse()

var _eye := EYE_HEIGHT
var _reach := 0.0
var _stride := 0.0
var _carry_nodes: Array[MeshInstance3D] = []
## Wo jede davon in den Händen sitzt.
var _carry_places: Array[Transform3D] = []
## Woher die oberste Kiste gerade in die Hände wandert und wie weit sie ist (1 = da).
var _grab_from: Array[Transform3D] = []
var _grab := 1.0
## Beim Abstellen begleiten die Hände die Kiste: von wo, wohin, wie weit schon.
var _put_from := Vector3.ZERO
var _put_to := Vector3.ZERO
var _put := 1.0
## Palette, an der die gehaltene Taste weiterarbeitet, in welche Richtung und wann die nächste Kiste dran ist.
var _series: Pallet
var _series_puts := false
var _series_wait := 0.0
## Wer die Taste schon gehalten hat, braucht den Hinweis darauf nicht mehr.
var knows_series := false
## Die getragene Kiste hat Gewicht: Sie wippt beim Gehen, hängt beim Drehen nach und sackt beim Greifen ab.
var _heft := Vector3.ZERO
var _last_yaw := 0.0
## Kiste, an der die rechte Hand gerade ist, im Raum der Figur.
var _right_at := Vector3.ZERO

# Der Kamerakopf ist top_level und dreht sich ohne Physik-Interpolation: Umsehen reagiert
# sofort, die Position folgt trotzdem weich zwischen zwei Physik-Schritten.
@onready var rig: CameraRig = $Head
@onready var _shape: CollisionShape3D = $Shape
@onready var _avatar: Avatar = $Avatar
@onready var _far_shadow := FarShadow.new(_avatar)


func _ready() -> void:
	add_to_group("player")
	add_child(mark)
	add_child(stacker)
	collision_layer = Layers.PLAYER
	collision_mask = Layers.SOLID
	process_physics_priority = 10
	rig.yaw = global_rotation.y
	rig.follow(global_position + Vector3.UP * _eye, null, [], 0.0)
	if capture_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and captured:
		look((event as InputEventMouseMotion).screen_relative)
	elif event is InputEventMouseButton and event.is_pressed() and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if in_menu:
			return
		zoom(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
	elif event.is_action_pressed("toggle_plan"):
		rig.toggle_plan()
		_update_mouse()
	elif event.is_action_pressed("toggle_view") and not in_menu:
		rig.toggle_view()
	elif event.is_action_pressed("ui_cancel") and event is InputEventKey:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif rig.is_plan() or in_menu:
		return
	elif event.is_action_pressed("interact"):
		interact()
	elif event.is_action_pressed("turn_pack") and not vehicle:
		turn_pack()
	elif vehicle and event is InputEventKey and event.is_pressed() and event.physical_keycode in [KEY_1, KEY_2, KEY_3]:
		vehicle.set_fork_level(event.physical_keycode - KEY_1)
	elif vehicle and event is InputEventJoypadButton and event.is_pressed() and event.button_index in FORK_BUTTONS:
		vehicle.set_fork_level(FORK_BUTTONS.find(event.button_index))
	elif event.is_action_pressed("capture_mouse") and capture_mouse and not captured:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_eye = lerpf(_eye, vehicle.eye_height if vehicle else EYE_HEIGHT, 1.0 - exp(-9.0 * delta))
	var reach := vehicle.eye_reach if vehicle else 0.0
	if vehicle is PalletJack and rig.is_first_person():
		# Wer im Stehen steil nach unten schaut, beugt sich vor, sonst sieht er in den eigenen Kragen.
		reach += 0.3 * smoothstep(0.25, 0.85, -rig.pitch)
	_reach = lerpf(_reach, reach, 1.0 - exp(-9.0 * delta))
	var exclude: Array[RID] = [get_rid()]
	if vehicle:
		exclude.append(vehicle.get_rid())
	var here := get_global_transform_interpolated()
	rig.follow(here.origin + Vector3.UP * _eye - here.basis.z * _reach + _over_shoulder(here.basis), vehicle, exclude, delta)


## Wer im Fahrzeug nach hinten schaut, beugt sich über die Schulter. Bliebe das Auge vorn,
## blickte man in den eigenen Kragen.
func _over_shoulder(basis_now: Basis) -> Vector3:
	if not vehicle or rig.zoom >= CameraRig.THIRD_NEAR:
		return Vector3.ZERO
	var turned := (1.0 - cos(rig.yaw)) / 2.0
	var first_person := 1.0 - rig.zoom / CameraRig.THIRD_NEAR
	var weight := smoothstep(0.3, 0.85, turned) * first_person
	# Zur Seite hin über die Schulter hinweg, nicht durch sie hindurch.
	var over := smoothstep(0.2, 0.5, turned) * absf(sin(rig.yaw)) * 0.13 * first_person
	return (basis_now.z * (BACK_REACH + _reach) - basis_now.x * sin(rig.yaw) * 0.16) * weight + Vector3.UP * over


func _physics_process(delta: float) -> void:
	_far_shadow.update()
	_go_on(delta)
	_show_mark()
	if vehicle:
		_breathe(delta, false)
		global_transform = vehicle.body.global_transform * Transform3D(Basis.IDENTITY, vehicle.seat)
		_avatar.rotation = Vector3.ZERO
		_avatar.update(vehicle, 0.0, false, rig.yaw, rig.is_first_person())
		return

	if not is_on_floor():
		velocity += get_gravity() * delta
	elif has_control() and Input.is_action_just_pressed("jump"):
		velocity.y = JUMP_VELOCITY
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back") if has_control() else Vector2.ZERO
	if input != Vector2.ZERO:
		rig.hurry()
	_breathe(delta, input != Vector2.ZERO)
	var target := Basis(Vector3.UP, rig.yaw) * Vector3(input.x, 0.0, input.y) * WALK_SPEED * walk_factor * (SPRINT if sprinting else 1.0)
	var acceleration := ACCELERATION if is_on_floor() else AIR_ACCELERATION
	var walk := Vector3(velocity.x, 0.0, velocity.z).move_toward(target, acceleration * delta)
	velocity = Vector3(walk.x, velocity.y, walk.z)
	move_and_slide()
	if is_on_floor():
		_stride += Vector2(velocity.x, velocity.z).length() * delta
		if _stride > STRIDE * (1.25 if sprinting else 1.0):
			_stride = 0.0
			Noises.play(self, &"step", global_position, -15.0, 0.9 if carried else 1.0)

	if walk.length() > 0.3 and not rig.is_first_person():
		_avatar.rotation.y = lerp_angle(_avatar.rotation.y, atan2(-walk.x, -walk.z), 1.0 - exp(-12.0 * delta))
	elif rig.is_first_person():
		_avatar.rotation.y = rig.yaw
	_avatar.update(null, walk.length(), not _carry_nodes.is_empty() or _put < 1.0, rig.yaw - _avatar.rotation.y, rig.is_first_person(), rig.pitch)
	var turn := angle_difference(_last_yaw, rig.yaw) / delta
	_last_yaw = rig.yaw
	var bob := sin(_stride / STRIDE * PI) * 0.022 * minf(walk.length() / WALK_SPEED, 1.0)
	_heft = _heft.lerp(Vector3(clampf(turn * 0.012, -0.05, 0.05), bob, 0), 1.0 - exp(-9.0 * delta))
	for i in _carry_nodes.size():
		_carry_nodes[i].transform = Transform3D(Basis(Vector3.UP, _avatar.rotation.y), Vector3.UP * 0.95).translated_local(_heft) * _carry_places[i]
	if _grab < 1.0 and not _carry_nodes.is_empty():
		_grab = minf(_grab + delta / 0.26, 1.0)
		for i in mini(_grab_from.size(), _carry_nodes.size()):
			var node := _carry_nodes[-1 - i]
			node.transform = (global_transform.affine_inverse() * _grab_from[-1 - i]).interpolate_with(node.transform, smoothstep(0.0, 1.0, _grab))
		if _grab == 1.0:
			_heft.y = -0.055
	if _put < 1.0:
		_put = minf(_put + delta / 0.24, 1.0)
	var seat := _avatar.global_transform.affine_inverse()
	if not _carry_nodes.is_empty() or _put < 1.0:
		# Die rechte Hand greift nach der bewegten Kiste und geht dann zurück an die unterste.
		var put_at := seat * _put_from.lerp(_put_to, smoothstep(0.0, 1.0, _put))
		var lowest := put_at if _carry_nodes.is_empty() else seat * (_carry_nodes[0].global_position if not (scraps or Goods.is_pack(carried[0])) \
				else to_global(Vector3(0, 0.95, 0) + (Vector3(0, 0, -0.52) + _heft).rotated(Vector3.UP, _avatar.rotation.y)))
		var goal := put_at if _put < 1.0 else seat * _carry_nodes[-1].global_position if _grab < 1.0 else lowest
		_right_at = goal if _carry_nodes.size() < 2 else _right_at.lerp(goal, 1.0 - exp(-20.0 * delta))
		_avatar.hold(lowest, _right_at)


## Umschalt halten: rennen, bis die Puste ausgeht. Mit Kisten auf dem Arm geht sie doppelt so schnell aus.
func _breathe(delta: float, moving: bool) -> void:
	_winded = breath <= 0.0 or _winded and breath < SECOND_WIND
	sprinting = moving and not _winded and Input.is_action_pressed("sprint")
	breath = clampf(breath + (-delta / BREATH * (2.0 if carried else 1.0) if sprinting else delta / RECOVER), 0.0, 1.0)
	rig.sprint = move_toward(rig.sprint, 1.0 if sprinting else 0.0, delta * 4.0)


## Steuert die Figur gerade (und nicht die Planung)?
func has_control() -> bool:
	return not rig.is_plan() and not in_menu


## Ein Schritt näher heran (-1) oder weiter weg (1).
func zoom(steps: int) -> void:
	rig.wheel(steps)
	_update_mouse()


## Dreht den Blick um eine Mausbewegung in Pixeln.
func look(mouse_delta: Vector2) -> void:
	rig.look(mouse_delta, MOUSE_SENSITIVITY)


## Blickrichtung als Drehung um X (Neigung) und Y (Richtung) in Radiant.
func get_look_angles() -> Vector2:
	return Vector2(rig.pitch, rig.yaw)


func enter(target: Vehicle) -> void:
	vehicle = target
	vehicle.driver = self
	velocity = Vector3.ZERO
	_shape.set_deferred("disabled", true)
	rig.set_vehicle(vehicle)


## Steigt links, rechts oder hinter dem Fahrzeug aus, wo Platz ist.
func leave() -> void:
	if absf(vehicle.speed) > 1.2:
		return
	for offset: Vector3 in [Vector3(-1.05, 0, 0), Vector3(1.05, 0, 0), Vector3(0, 0, 1.9), Vector3(0, 0, -1.9)]:
		var spot := vehicle.to_global(offset + Vector3(0, 0, vehicle.seat.z))
		if not _is_free(spot):
			continue
		var facing := vehicle.global_rotation.y + rig.yaw
		vehicle.driver = null
		vehicle.speed = 0.0
		vehicle = null
		_shape.set_deferred("disabled", false)
		global_transform = Transform3D(Basis.IDENTITY, spot + Vector3.UP * 0.01)
		rig.yaw = wrapf(facing, -PI, PI)
		return


func equip(shoes: int, harness: int, level: int) -> void:
	_avatar.equip(shoes, harness, level)


## Taste E: aussteigen, einsteigen, Kiste nehmen oder abstellen.
func interact() -> void:
	if vehicle:
		leave()
		return
	var upgrade := aimed_upgrade()
	if upgrade != &"":
		upgrade_wall.buy(upgrade)
		return
	if at_desk():
		desk_used.emit()
		return
	var bin := bin_in_reach()
	if bin:
		_throw_away(bin)
		return
	_show_mark()
	var target := find_target()
	var helper := helper_in_reach()
	if helper:
		crew.cheer(helper)
	elif target is Vehicle:
		enter(target)
	elif target is Fallen:
		_pick_up(target)
	elif target is Pallet and stacker.pallet == target:
		_put_piece()
	elif target is Pallet and (target as Pallet).stack:
		_take_piece(target)
	elif target is Pallet:
		_series = target
		_series_puts = _should_put(_series)
		_series_wait = HOLD
		_move_crate(_series, _series_puts)


## So viele Kisten umfasst der nächste Griff: gleiche, höchstens GRIP_CRATES und höchstens most, und nur,
## was noch auf den Arm oder die Palette passt.
func grip(pallet: Pallet, puts: bool, most := INF) -> int:
	var from := carried if puts else pallet.crates
	if from.is_empty():
		return 0
	var good: StringName = from[-1]
	var least := mini(mini(Goods.grip(good), from.size()), pallet.capacity() - pallet.crates.size() if puts else room_for(good))
	if most < least:
		least = int(most)
	var result := 0
	while result < least and from[-1 - result] == from[-1]:
		result += 1
	return result


## So viele von dieser Ware passen noch auf den Arm. Regalware trägt man griffweise und nicht zusammen mit Kisten.
func room_for(good: StringName) -> int:
	if scraps:
		return 0
	if not Goods.is_pack(good):
		return 0 if carried and Goods.is_pack(carried[0]) else max_carried - carried.size()
	if carried and not Goods.is_pack(carried[0]):
		return 0
	var started := carried.count(good) % Goods.grip(good)
	if started:
		return Goods.grip(good) - started
	var grips := 0
	for each in _kinds():
		grips += ceili(float(carried.count(each)) / Goods.grip(each))
	return Goods.grip(good) if grips < max_carried * Balance.CARRIED_GRIPS / MAX_CARRIED else 0


## Sind die Hände voll?
func is_laden() -> bool:
	return not carried.is_empty() and room_for(carried.back()) <= 0


func _kinds(of := carried) -> Array[StringName]:
	var result: Array[StringName] = []
	for good in of:
		if good not in result:
			result.append(good)
	return result


## Taste Q: dreht die Packungen in der Hand, mit leeren Händen nimmt sie das Angesehene wieder vom Stapel.
func turn_pack() -> void:
	if carried and Goods.is_pack(carried.back()):
		knows_turn = true
		stacker.turn(carried.back())
		Noises.play(get_parent(), &"crate", global_position + Vector3.UP, -14.0, 1.5)
		return
	var pallet := _stack_in_reach()
	if pallet:
		_take_piece(pallet)


## Der angefangene Stapel, vor dem man steht, auch auf einem Fahrzeug.
func _stack_in_reach() -> Pallet:
	var best: Pallet = null
	for pallet: Pallet in Pallet.near(get_tree(), global_position, NEAR + 0.6) + _carried_pallets():
		var away := pallet.global_position.distance_to(global_position)
		if pallet.stack and pallet.rack == null and away < NEAR + 0.6 and (best == null or away < best.global_position.distance_to(global_position)):
			best = pallet
	return best


func eye() -> Vector3:
	return global_position + Vector3.UP * EYE_HEIGHT


func _put_piece() -> void:
	if not stacker.can_put():
		# Dort hält es nicht: Es bleibt in der Hand.
		Pad.rumble(0.2, 0.15)
		Noises.play(get_parent(), &"wood", stacker.global_position, -12.0, 1.6)
		return
	var good: StringName = carried.back()
	var pallet := stacker.pallet
	var filled := stacker.fills != null
	var count := stacker.piece.count - (stacker.fills.count if filled else 0)
	var from: Array[Transform3D] = []
	for i in count:
		from.append(_carry_nodes[-1 - i].global_transform)
	_put_from = from[0].origin
	_put_to = stacker.global_position
	_put = 0.0
	var broken := mini(hurt.get(good, 0), count)
	hurt[good] = hurt.get(good, 0) - broken
	stacker.put(broken)
	carried.resize(carried.size() - count)
	if not filled:
		pallet.fly_in(from)
	Pad.rumble(0.35, 0.09)
	PackSounds.play(get_parent(), PackSounds.of(good), _put_to)
	packed.emit(pallet)
	_show_carried()


func _take_piece(pallet: Pallet) -> void:
	var piece := piece_in_view(pallet)
	if piece == null:
		return
	var from: Array[Transform3D] = []
	for i in piece.count:
		from.append(pallet.global_transform * Transform3D(Basis.IDENTITY, Vector3.UP * Pallet.SIZE.y) * PackView.spot(piece, i))
	pallet.take_piece(piece)
	_receive(piece.good, piece.count, piece.hurt, from)


## Der Block, den man von diesem Stapel nehmen kann, oder null.
func piece_in_view(pallet: Pallet) -> Stack.Piece:
	var piece := Stacker.seen(pallet, eye(), _gaze())
	return piece if piece and piece.count <= _room_whole(piece) else null


func _room_whole(piece: Stack.Piece) -> int:
	return piece.count if carried.is_empty() else room_for(piece.good)


## Der Müllbehälter in Reichweite, wenn man Bruch trägt, sonst null.
func bin_in_reach() -> Node3D:
	if scraps:
		for bin: Node3D in get_tree().get_nodes_in_group("bins"):
			if bin.global_position.distance_to(global_position) < NEAR + 0.4:
				return bin
	return null


func _throw_away(bin: Node3D) -> void:
	scraps.clear()
	_put_to = bin.global_position + Vector3.UP
	_put_from = _carry_nodes[0].global_position if _carry_nodes else _put_to
	_put = 0.0
	PackSounds.play(get_parent(), &"glass", _put_to)
	_show_carried()


func _pick_up(heap: Fallen) -> void:
	if heap.broken:
		for i in heap.count:
			scraps.append(heap.good)
		_grab_from.clear()
		for i in heap.count:
			_grab_from.append(Transform3D(Basis.IDENTITY, heap.grip_point()))
		_grab = 0.0
		PackSounds.play(get_parent(), &"glass", heap.global_position)
		heap.take_some(heap.count)
		_show_carried()
		return
	var count := mini(room_for(heap.good), heap.count)
	var from: Array[Transform3D] = []
	for i in count:
		from.append(Transform3D(Basis.IDENTITY, heap.grip_point()))
	_receive(heap.good, count, heap.take_some(count), from)


func _receive(good: StringName, count: int, broken: int, from: Array[Transform3D]) -> void:
	hurt[good] = hurt.get(good, 0) + broken
	for i in count:
		carried.append(good)
	_grab_from = from
	_grab = 0.0
	Pad.rumble(0.35, 0.09)
	PackSounds.play(get_parent(), PackSounds.of(good), from[0].origin)
	_sort_carried()
	_show_carried()


## Was zuerst auf die Palette soll, liegt obenauf: das Schwere vor dem Leichten.
func _sort_carried() -> void:
	var kinds := _kinds()
	if kinds.size() < 2 or not Goods.is_pack(carried[0]):
		return
	kinds.sort_custom(Stack.sturdier)
	kinds.reverse()
	var sorted: Array[StringName] = []
	for good in kinds:
		for i in carried.count(good):
			sorted.append(good)
	if sorted != carried:
		carried.assign(sorted)
		_grab = 1.0


func _grip_now(pallet: Pallet, puts: bool, hint: Dictionary) -> int:
	return maxi(hint.get("count", grip(pallet, puts)), 1)


func _move_crate(pallet: Pallet, puts: bool) -> void:
	var count := _grip_now(pallet, puts, crate_hint.call(pallet, puts))
	Pad.rumble(0.35, 0.09)
	var good: StringName = carried[-1] if puts else pallet.crates[-1]
	if Goods.is_pack(good):
		PackSounds.play(get_parent(), PackSounds.of(good), pallet.global_position + Vector3.UP * 0.6)
	else:
		Noises.play(get_parent(), &"crate", pallet.global_position + Vector3.UP * 0.6, -5.0, 0.85 if puts else 1.1)
	if puts:
		var from: Array[Transform3D] = []
		for i in count:
			from.append(_carry_nodes[-1 - i].global_transform)
		if pallet.add_crates(carried[-1], count):
			carried.resize(carried.size() - count)
			# Eingedrücktes tauscht man am Lagerplatz gegen heile Ware.
			hurt[good] = maxi(hurt.get(good, 0) - count, 0)
			pallet.fly_in(from)
			_put_from = from[0].origin
			_put_to = pallet.top_place().origin
			_put = 0.0
			packed.emit(pallet)
	else:
		_grab_from.clear()
		_grab = 0.0
		for i in count:
			_grab_from.append(pallet.global_transform * pallet._place_of(pallet.crates.size() - 1 - i))
			carried.append(good)
		for i in count:
			pallet.crates.pop_back()
		pallet._refresh()
		_sort_carried()
	_show_carried()


## Solange die Taste gehalten wird, folgt Griff auf Griff. Schluss ist, wenn die Hände voll oder leer
## sind, der Blick woanders liegt oder die nächste Kiste für den Auftrag falsch wäre.
func _go_on(delta: float) -> void:
	if not is_instance_valid(_series) or not has_control() or not Input.is_action_pressed("interact"):
		_series = null
		return
	_series_wait -= delta
	if _series_wait > 0.0:
		return
	if find_target() != _series or _should_put(_series) != _series_puts or not _fits_on(_series, _series_puts):
		_series = null
		return
	_series_wait = NEXT
	if not knows_series:
		knows_series = true
		series_learned.emit()
	_move_crate(_series, _series_puts)


## Darf die nächste Kiste ohne neuen Tastendruck folgen? Fertig Gepacktes nimmt die Folge nicht zurück.
func _fits_on(pallet: Pallet, puts: bool) -> bool:
	var hint: Dictionary = crate_hint.call(pallet, puts)
	return hint.tone >= 0 and not (hint.back and hint.tone == 0)


const DROP_KEY := "F  "
## So lautet der Hinweis, wenn Absetzen möglich ist, an dieser Stelle aber nichts bringt.
const DROP := "Absetzen"
const IDLE_DROP := DROP_KEY + DROP


## Der letzte Hinweis gilt einer Kiste, die der eigene Auftrag nicht braucht.
var unwanted := false


## Text für den Hinweis unten in der Bildmitte. task: was an der Gabel dran ist, falls schon bekannt.
func prompt(task := {}) -> String:
	unwanted = false
	if vehicle:
		if task.is_empty():
			task = vehicle.fork_task()
		match task.do:
			&"store":
				return _storing_prompt(task.slot)
			&"pick":
				return "R  Aufnehmen   ·   %s" % (task.pallet as Pallet).describe()
			&"pick_empty":
				return "R  Leere Palette aufnehmen"
			&"lift":
				return "R  Antippen hebt auf Ebene %d   ·   %s" % [task.level + 1, "Platz frei" if vehicle.load_pallet else "Ware da"]
			&"enter":
				return "W  Hineinfahren   ·   %s" % ("Fach ist frei" if vehicle.load_pallet else "Palette liegt vor dir")
			&"sink":
				return "F  Antippen senkt die Gabel"
		if vehicle.load_pallet:
			return DROP_KEY + drop_hint.call(vehicle)
		return ""
	var upgrade := aimed_upgrade()
	if upgrade != &"":
		return upgrade_wall.offer(upgrade)
	if at_desk():
		return desk_hint.call()
	var helper := helper_in_reach()
	if helper:
		return "E  %s anspornen   ·   %d s doppelt schnell, lernt doppelt" % [helper.title(), CrewMember.BOOST]
	if bin_in_reach():
		return "E  Bruch wegwerfen"
	var target := find_target()
	if target is Fallen:
		return "E  %s aufheben" % (target as Fallen).title()
	if carried.is_empty() and (target is Vehicle or target == null or target is Pallet and (target as Pallet).stack):
		var result := "E  %s fahren" % (target as Vehicle).title if target is Vehicle else ""
		var stacked := target as Pallet if target is Pallet else _stack_in_reach()
		var piece := piece_in_view(stacked) if stacked else null
		if piece:
			result += "%s  %s wieder nehmen" % ["E" if target is Pallet else "   ·   Q" if result else "Q", Goods.title(piece.good)]
		return result
	if target is Pallet:
		var pallet := target as Pallet
		if stacker.pallet == pallet:
			var there: Dictionary = crate_hint.call(pallet, true)
			unwanted = there.tone < 0
			var state := stacker.text()
			return "E  %s abstellen   ·   %s%s" % [Goods.title(carried.back()), state if state else there.text, "" if knows_turn else "   ·   Q  drehen"]
		if _should_put(pallet):
			var there: Dictionary = crate_hint.call(pallet, true)
			unwanted = there.tone < 0
			return "E  %s abstellen   ·   %s%s" % [Goods.title(carried.back()), there.text, "" if unwanted else _series_hint(carried.size() - Goods.grip(carried.back()) + 1)]
		var hint: Dictionary = crate_hint.call(pallet, false)
		unwanted = hint.tone < 0
		return "E  %s %s   ·   %s%s" % [Goods.title(pallet.crates.back()), "zurücknehmen" if hint.back else "nehmen", hint.text,
				"" if hint.back or hint.tone < 0 else _series_hint(_more_after(pallet, hint))]
	return ""


## So viele kämen nach diesem Griff noch, wenn man die Taste hält; größer als 1 heißt mehr als einer.
func _more_after(pallet: Pallet, hint: Dictionary) -> int:
	var good: StringName = pallet.crates.back()
	var left: int = mini(pallet.crates.size(), hint.get("left", pallet.crates.size()))
	if Goods.is_pack(good):
		return 2 if left > Goods.grip(good) and carried.is_empty() else 0
	return mini(left, max_carried - carried.size()) - Balance.GRIP_CRATES + 1


func _series_hint(left: int) -> String:
	return "   ·   halten für mehr" if left > 1 and not knows_series else ""


func helper_in_reach() -> CrewMember:
	if vehicle or crew == null:
		return null
	var looking := -rig.camera.global_basis.z
	# Neben Ware oder Fahrzeug muss man die Person schon ansehen, sonst gilt der Griff der Kiste.
	var busy := find_target() != null
	if busy and looking.y < -0.35:
		return null
	return crew.in_reach(global_position, Vector3(looking.x, 0, looking.z).normalized(), 0.96 if busy else 0.6)


## Rahmt die Kisten ein, um die es bei E gerade geht.
func _show_mark() -> void:
	var pallet: Pallet = null
	if not (vehicle or in_menu or rig.is_plan() or aimed_upgrade() != &"" or helper_in_reach()):
		pallet = find_target() as Pallet
	if pallet and carried and Stacker.takes(pallet, carried.back()):
		mark.fade()
		var there: Dictionary = crate_hint.call(pallet, true)
		stacker.aim(pallet, carried.back(), maxi(there.get("count", grip(pallet, true)), 1), eye(), _gaze())
		return
	stacker.fade()
	if pallet == null and carried.is_empty() and not (vehicle or in_menu or rig.is_plan()):
		# Neben dem BT zeigt der Rahmen, was Q wieder herunternähme, aber nur, wenn man es ansieht.
		pallet = _stack_in_reach()
	if pallet and pallet.stack:
		var piece := piece_in_view(pallet)
		if piece:
			var size := piece.size()
			mark.show_at(pallet.frame_of(AABB(piece.at + Vector3(-size.x / 2, Pallet.SIZE.y, -size.z / 2), size)), -1 if piece.risk >= 0.5 or piece.hurt else 0)
			return
		mark.fade()
		return
	if pallet == null:
		var lying := null if vehicle or in_menu or rig.is_plan() else find_target() as Fallen
		if lying:
			mark.show_at(lying.frame(), 0)
			return
		mark.fade()
		return
	var puts := _should_put(pallet)
	var hint: Dictionary = crate_hint.call(pallet, puts)
	# Was richtig auf der eigenen Palette steht, soll niemand wieder wegnehmen.
	if hint.back and hint.tone == 0:
		mark.fade()
		return
	mark.show_at(pallet.grip_frame(_grip_now(pallet, puts, hint), puts), hint.tone)


## Zielhilfe beim Einlagern: was es gerade bringt und wohin noch.
func _storing_prompt(slot: Dictionary) -> String:
	if not vehicle.load_pallet.fresh:
		return "F  Einlagern"
	var way := vehicle.offset_to(slot)
	if way.length() <= Game.PRECISE:
		return "F  Einlagern   ·   Punktlandung! " + Pallet.precise_bonus
	# Links und rechts so, wie man es gerade sieht: Am BT blickt man oft gegen die Gabel.
	var aside := (vehicle.global_basis * way).dot(Basis(Vector3.UP, rig.yaw).x)
	var where := "nach rechts" if aside > 0.0 else "nach links"
	if absf(way.z) > absf(way.x):
		where = "tiefer" if signf(way.z) == signf(vehicle.load_z) else "zurück"
	return "F  Einlagern   ·   %s   ·   Mitte: %d cm %s" % [Pallet.bonus, ceili(way.length() * 100.0), where]


## Fach der Ausbauwand, auf das man schaut, oder leer.
func aimed_upgrade() -> StringName:
	if vehicle or upgrade_wall == null or global_position.distance_to(upgrade_wall.global_position) > 5.0:
		return &""
	return upgrade_wall.aimed_at(_look(_gaze(), REACH))


## Steht man am Tisch des Leitstands und blickt darauf? Was man direkt anschaut, geht vor.
func at_desk() -> bool:
	if vehicle or not Hall.DESK_SPOT.has_point(Vector2(global_position.x, global_position.z)) or _gaze().z > -0.5:
		return false
	var hit := _look(_gaze(), REACH)
	return hit.is_empty() or not _usable(hit.collider)


func _gaze() -> Vector3:
	return -Basis.from_euler(Vector3(rig.pitch, rig.yaw, 0)).z


func _look(forward: Vector3, reach: float) -> Dictionary:
	var eye := global_position + Vector3.UP * EYE_HEIGHT
	var query := PhysicsRayQueryParameters3D.create(eye, eye + forward * reach, Layers.SOLID, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query)


## Fahrzeug oder Palette, auf die man schaut - sonst die nächste direkt vor einem.
func find_target() -> Node3D:
	var forward := _gaze()
	var hit := _look(forward, REACH)
	if hit and _usable(hit.collider):
		return hit.collider
	var best: Node3D = null
	var best_score := NEAR
	var flat := Vector3(forward.x, 0, forward.z).normalized()
	var around := get_tree().get_nodes_in_group("vehicles")
	around.append_array(Pallet.near(get_tree(), global_position, NEAR + 1.0))
	around.append_array(_carried_pallets())
	around.append_array(get_tree().get_nodes_in_group("lying"))
	for node: Node3D in around:
		var offset := node.global_position - global_position
		if absf(offset.y) > 0.6 or not _usable(node):
			continue
		offset.y = 0.0
		var score := offset.length() - 0.7 * flat.dot(offset.normalized())
		if score < best_score:
			best_score = score
			best = node
	return best


func _usable(node: Object) -> bool:
	if node is Vehicle:
		return carried.is_empty() and scraps.is_empty()
	if node is Pallet:
		var pallet := node as Pallet
		return _should_put(pallet) or (not pallet.crates.is_empty() and room_for(pallet.crates.back()) > 0 and (pallet.stack == null or carried.is_empty() and not _on_vehicle(pallet)))
	if node is Fallen:
		return carried.is_empty() and scraps.is_empty() if (node as Fallen).broken else room_for((node as Fallen).good) > 0
	return false


## Die oberste Kiste in der Hand, wenn der eigene Auftrag sie nicht mehr braucht, sonst leer.
func spare_crate() -> StringName:
	return carried.back() if not carried.is_empty() and spare_hint.call(carried.back()) else &""


## Auf dieselbe Ware legt man nicht zurück, solange man noch eine Hand frei hat und die Kiste gebraucht wird.
func _should_put(pallet: Pallet) -> bool:
	if carried.is_empty() or pallet.is_full():
		return false
	if not pallet.accepts(carried.back()) and (Goods.is_pack(carried.back()) or pallet.is_sorted() or pallet.stack):
		return false
	if Stacker.takes(pallet, carried.back()):
		return true
	# Mit freier Hand vor Ware, die dem Auftrag noch fehlt: nehmen, nicht die andere Kiste darauf abladen.
	if room_for(pallet.crates.back() if pallet.crates else carried.back()) > 0 and not pallet.crates.is_empty() and not _on_vehicle(pallet) and crate_hint.call(pallet, false).tone > 0:
		return false
	var pure := pallet.contents().size() == 1 and pallet.crates[0] == carried[0]
	return is_laden() or not pure or _on_vehicle(pallet) or spare_crate() != &""


func _on_vehicle(pallet: Pallet) -> bool:
	return pallet.get_parent().get_parent() is Vehicle


## Paletten auf abgestellten Fahrzeugen: Kisten legt man direkt auf den BT.
func _carried_pallets() -> Array[Node]:
	var result: Array[Node] = []
	for other: Vehicle in get_tree().get_nodes_in_group("vehicles"):
		result.append_array(other.loads())
	return result


func carry(crates: Array) -> void:
	carried.assign(crates)
	hurt.clear()
	_show_carried()


func _show_carried() -> void:
	var shown := scraps if scraps else carried
	while _carry_nodes.size() > shown.size():
		_carry_nodes.pop_back().queue_free()
	for i in shown.size():
		if i == _carry_nodes.size():
			var node := MeshInstance3D.new()
			add_child(node)
			_carry_nodes.append(node)
		_carry_nodes[i].mesh = Packs.mesh(shown[i], true) if scraps else Goods.crate_mesh(shown[i])
	_carry_places = _places_in_hand(shown)


## Kisten zwei hintereinander, dann die nächste Lage. Regalware griffweise übereinander und so weit verkleinert,
## dass man darüber hinwegsieht.
func _places_in_hand(shown: Array[StringName]) -> Array[Transform3D]:
	var result: Array[Transform3D] = []
	if shown.is_empty() or not Goods.is_pack(shown[0]):
		for i in shown.size():
			result.append(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, i / 2 * Goods.CRATE_SIZE.y, -0.52 - i % 2 * (Goods.CRATE_SIZE.x + 0.01))))
		return result
	var y := 0.0
	for good in _kinds(shown):
		var left := shown.count(good)
		while left > 0:
			var many := mini(left, Goods.grip(good))
			var size := Stack.block(good, many)
			for i in many:
				result.append(Transform3D(Basis(Vector3.UP, 0.0 if size.x >= size.z else PI / 2), Vector3(0, y, 0)) * Transform3D(Basis.IDENTITY, Stack.cell(good, i)))
			y += size.y
			left -= many
	var part := minf(1.0, HELD_HEIGHT / y)
	for i in result.size():
		result[i] = Transform3D(Basis.from_scale(Vector3.ONE * part), Vector3(0, 0, -0.55)) * result[i]
	return result


func _is_free(at: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _shape.shape
	query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.95)
	query.collision_mask = Layers.SOLID
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _update_mouse() -> void:
	if capture_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if rig.is_plan() or in_menu else Input.MOUSE_MODE_CAPTURED
