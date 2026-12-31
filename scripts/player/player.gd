class_name Player
extends CharacterBody3D
## Spielfigur: gehen, umsehen, Kisten tragen, in Fahrzeuge steigen.
## Ohne Hud gibt Esc nur die Maus frei, ein Linksklick fängt sie wieder; sonst öffnet es die Pause.

## Eine Kiste wurde von Hand auf diese Palette gestellt.
signal packed(pallet: Pallet)
signal desk_used
## Die Ameise soll kommen.
signal called

const WALK_SPEED := Balance.WALK_SPEED
const JUMP_VELOCITY := Balance.JUMP_VELOCITY
const MOUSE_SENSITIVITY := 0.0022
const MAX_PITCH := CameraRig.MAX_PITCH
const BACK_REACH := 0.4
## So weit bleibt das Auge am Steuer vor dem eigenen Hals: geradeaus, beim Umsehen und senkrecht nach unten.
const NECK_GAP := Vector3(0.07, 0.14, 0.34)
## So weit hebt man auf dem Rad beim Umsehen den Kopf.
const OVER_BARS := 0.16
const EYE_HEIGHT := 1.65
const HANDS_HEIGHT := 0.95
const HANDS_LOWEST := 0.3
const REACH := 2.6
## Was man nicht ansieht, ist bis hier gemeint; genau voraus reicht es 0,7 m weiter.
const NEAR := 1.9
const FORK_LEVELS: Array[StringName] = [&"fork_level_1", &"fork_level_2", &"fork_level_3", &"fork_level_4", &"fork_level_5"]

## Aus für Werkzeuge, die die Szene zeigen, ohne die Maus zu übernehmen.
@export var capture_mouse := true

## So weit ist ein Schritt.
const STRIDE := 0.85

const RECOVER := Balance.RECOVER
## Wer ganz außer Puste war, rennt erst ab diesem Rest wieder. Sonst stottert es.
const SECOND_WIND := 0.3

## Eingelagerte Paletten, seit zuletzt etwas gepackt wurde.
var stored_in_row := 0
var vehicle: Vehicle
## Puste zum Rennen, 0 bis 1.
var breath := 1.0
var sprinting := false
var _winded := false
var upgrade_wall: UpgradeWall
var carried: Array[StringName] = []
## Wer vom Personal gerade ansprechbar ist und wie man die Person anspornt.
var crew: Crew
## Einteilung des Personals: Wen man anspricht, dem gibt man mit R eine andere Aufgabe.
var staff: Staffing
## Handgriffe des Arbeitstags: Tür, Spind, Stempeluhr, Auto. offer() nennt ihn, use() macht ihn.
var day: Day
## Was das Absetzen der Ladung hier bringt.
var drop_hint := func(on: Vehicle) -> String: return tr("Absetzen   ·   %s") % on.load_pallet.describe()
## (Palette, abstellen?) -> {text, tone, back}: was die nächste Kiste für den eigenen Auftrag bedeutet.
## Text für die Taste am Leitstand.
var desk_hint := func() -> String: return ""
var crate_hint := func(pallet: Pallet, _puts: bool, _seen := &"") -> Dictionary: return {"text": pallet.describe(), "tone": 0, "back": false}
## Ist diese Ware in der Hand für den eigenen Auftrag übrig?
var spare_hint := func(_good: StringName) -> bool: return false
## Dasselbe wie crate_hint für eine Kiste, die am Boden liegt.
var good_hint := func(_good: StringName) -> Dictionary: return {"text": "", "tone": 0, "back": false}
var mark := CrateMark.new()
## Vorschau beim Stapeln von Regalware.
var stacker := Stacker.new()
## Eingedrückte Packungen auf dem Arm, je Ware.
var hurt := {}
## Wer die Vorschau schon gedreht hat, braucht den Hinweis darauf nicht mehr.
var knows_turn := false
## Der unterste Griff in der Hand, vom Körper aus gesehen und so groß, wie er gezeigt wird.
var _held_box := AABB()
## Sack für Kaputtes und Zeichen beim Aufräumen.
var tidy := Tidy.new(self)
var throwing := Throwing.new(self)
## Platz für die Kisten in der Hand
var load_room := LoadRoom.new(self)
## Kamera von oben.
var plan_view := PlanView.new(self)
## Ausbauten: Gehtempo und Kisten auf einmal.
var walk_factor := 1.0
var sprint_factor := Balance.SPRINT
## Sekunden, die der Atem beim Rennen reicht.
var breath_time := Balance.BREATH
## So viel schneller geht man mit Ware in der Hand, und so viele Meter weiter reicht der Arm (Tragegurt, Flinke Hände).
var laden_factor := 1.0
var longer_arm := 0.0
## So viele Obstkisten nimmt ein Griff (Vierergriff).
var fruit_grip := 1
## Solange ein Menü offen ist, steuert die Tastatur die Figur nicht und die Maus ist frei.
var in_menu := false:
	set(value):
		in_menu = value
		update_mouse()

var _eye := EYE_HEIGHT
var crouching: Crouching
## Rutschweite, für den Ausbau.
var slide_factor := 1.0
## So weit lehnt man sich gerade neben die Last (m, rechts ist positiv).
var _lean := 0.0
## Aufstieg über die Trittstufe: von wo aus und wie weit (1 = oben).
var _climb_from := Vector3.ZERO
var _climbed := 1.0
## Fahrtrichtung, zu der der Blick zuletzt gegangen ist.
var _travel := 0.0
var _reach := 0.0
## Wie weit der Kopf beim Umsehen aus seiner Lage gereckt ist, im Raum des Sitzes.
var _craned := Vector3.ZERO
var _stride := 0.0
var _carry_nodes: Array[MeshInstance3D] = []
## Wo jede davon in den Händen sitzt.
var _carry_places: Array[Transform3D] = []
## Wie die Last ungedreht in der Hand liegt, und wie weit sie gedreht ist und werden soll (rad).
var _carry_base: Array[Transform3D] = []
var _turn := 0.0
var _turn_to := 0.0
## Wie durchsichtig der Griff gerade ist.
var _through := 0.0
## Woher die oberste Kiste gerade in die Hände wandert und wie weit sie ist (1 = da).
var _grab_from: Array[Transform3D] = []
var _grab := 1.0
## Beim Abstellen begleiten die Hände die Kiste: von wo, wohin, wie weit schon.
var _put_from := Vector3.ZERO
var _put_to := Vector3.ZERO
var _put := 1.0
## E bei voller Fahrt: Das Fahrzeug bremst, und sobald es langsam genug ist, steigt man ab.
var getting_off := false
var _runs := false
## Will rennen und hat Luft, auch im Ducken und Rutschen.
var wants_run := false
## Eben vom Steuer aus aufgeladen: So lange steigt E nicht ab, sonst sitzt man nach dem letzten Teil plötzlich nicht mehr.
var _loaded := 0.0
## Zu früh gedrückt: So lange zählt E noch.
var _early := 0.0
## Die getragene Kiste hat Gewicht: Sie wippt beim Gehen, hängt beim Drehen nach und sackt beim Greifen ab.
var _heft := Vector3.ZERO
var _last_yaw := 0.0
## Kiste, an der die rechte Hand gerade ist, im Raum der Figur.
## Die Hände an der Ware, [links, rechts], im Raum der Ware; {} = frei.
var _rests: Array[Dictionary] = [{}, {}]
## Halbe Breite dessen, was zuletzt gegriffen wurde.
var _grip_half := 0.29
## Haltung aus Balance.HOLDS und ihre Höhe, die weich nachläuft.
var _pose := HoldPose.of([])
var _high := HANDS_HEIGHT
## Soll die Ware in der Hand auf die angesehene Palette?
var _places := false
## So weit ist jede Packung noch von ihrem neuen Platz im Arm weg, wenn sich die Haltung ändert.
var _settles: Array[Vector3] = []
## Bückt sich (0 bis 1), und wie tief es zum Griff hinuntergeht.
var _stoop := 0.0
var _reach_low := 0.0

# Der Kamerakopf ist top_level und dreht sich ohne Physik-Interpolation: Umsehen reagiert
# sofort, die Position folgt trotzdem weich zwischen zwei Physik-Schritten.
@onready var rig: CameraRig = $Head
@onready var _shape: CollisionShape3D = $Shape
@onready var _avatar: Avatar = $Avatar
@onready var _far_shadow := FarShadow.new(_avatar)


func _ready() -> void:
	add_to_group("player")
	crouching = Crouching.new(self, _shape)
	add_child(mark)
	add_child(stacker)
	add_child(tidy)
	add_child(throwing)
	add_child(load_room)
	add_child(plan_view)
	add_child(WayOut.new(self))
	collision_layer = Layers.PLAYER
	collision_mask = Layers.SOLID | Layers.SLOPE | Layers.STAFF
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
	elif event.is_action_pressed("toggle_plan") and not in_menu:
		toggle_plan()
	elif event.is_action_pressed("toggle_view") and not in_menu:
		rig.toggle_view()
	elif event.is_action_pressed("ui_cancel") and event is InputEventKey:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif rig.is_plan() or in_menu:
		return
	elif event.is_action_pressed("capture_mouse") and capture_mouse and not captured:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact"):
		interact()
	elif event.is_action_pressed("turn_pack") and not vehicle and carried:
		turn_pack()
	elif event.is_action_pressed("turn_pack") and not vehicle and staff and staff.choose_next(staff_in_reach()):
		Noises.play(self, &"agree", global_position)
	elif event.is_action_pressed("take_back") and not vehicle:
		take_back()
	elif event.is_action_pressed("call_jack") and not vehicle:
		called.emit()
	elif event.is_action_pressed("throw") and not vehicle:
		throwing.begin()
	elif event.is_action_pressed("put_down") and not vehicle:
		put_down()
	elif vehicle:
		for level in FORK_LEVELS.size():
			if event.is_action_pressed(FORK_LEVELS[level]):
				vehicle.set_fork_level(level)


## Augen über dem Boden oder dem Sitz.
func eye_height() -> float:
	return vehicle.eye_height if vehicle else EYE_HEIGHT - crouching.drop()


func _process(delta: float) -> void:
	_eye = lerpf(_eye, eye_height(), 1.0 - exp((-9.0 if vehicle else -Balance.EYE_EASE.y if Assist.calm() else -Balance.EYE_EASE.x) * delta))
	var reach := vehicle.eye_reach if vehicle else 0.0
	if (vehicle is PalletJack or vehicle is Forklift) and not vehicle.walks and rig.is_first_person():
		# Wer steil nach unten schaut, beugt sich vor, sonst sieht er in den eigenen Kragen.
		reach += 0.3 * smoothstep(0.25, 0.85, -rig.pitch)
	_reach = lerpf(_reach, reach, 1.0 - exp(-9.0 * delta))
	_avatar.eye_lag = Vector3(0, minf(_eye - eye_height(), 0.0), maxf(reach - _reach, 0.0))
	var exclude: Array[RID] = [get_rid()]
	if vehicle:
		exclude.append(vehicle.get_rid())
	var here := get_global_transform_interpolated()
	if vehicle and Assist.calm() and not vehicle.walks:
		# Ohne das Wiegen des Aufbaus.
		here = vehicle.get_global_transform_interpolated() * Transform3D(Basis.IDENTITY, vehicle.seat)
	var ahead := -here.basis.z
	if vehicle and vehicle.seat_turn != 0.0:
		# Quer sitzend beugt man sich dorthin, wohin man schaut.
		ahead = ahead.rotated(Vector3.UP, rig.yaw)
	_turn_view()
	var eye := here.origin + Vector3.UP * (_eye - _give()) + ahead * _reach
	var over := _over_shoulder(here.basis)
	# Im Raum des Sitzes geglättet, damit das Auge nicht ruckt, wenn die Maus stehen bleibt.
	_craned = _craned.lerp(here.basis.inverse() * (over + _past_neck(eye + over, here.basis)), 1.0 - exp(-12.0 * delta))
	rig.follow(_climb(eye + here.basis * _craned + _past_load(here, delta), delta), null if vehicle and vehicle.walks else vehicle, exclude, delta)


## Wer sich am Steuer umsieht oder mit einer Kiste vor dem Bauch nach unten schaut, beugt den Kopf vor: Sonst blickt er in den eigenen Kragen.
## Quer sitzend weicht stattdessen der Körper aus, siehe Avatar.
func _past_neck(eye: Vector3, basis_now: Basis) -> Vector3:
	var push := Vector3.ZERO
	var holds := vehicle == null and carried and not Goods.is_pack(carried[0])
	if (holds or vehicle and vehicle.seat_turn == 0.0) and rig.is_first_person():
		var gaze := -Vector3.BACK.rotated(Vector3.UP, rig.yaw)
		# Wer eine Hand-Ameise zieht, geht frei: Da zählt der Winkel zum eigenen Körper.
		var aside := absf(wrapf(rig.yaw - (_avatar.rotation.y if vehicle.walks else 0.0), -PI, PI)) if vehicle else 0.0
		var gap := lerpf(NECK_GAP.x, NECK_GAP.y, maxf(smoothstep(0.1, 0.35, aside), smoothstep(0.3, 0.8, -rig.pitch)))
		# Senkrecht nach unten reicht der Blick weiter zurück als bis zu den Füßen.
		gap = lerpf(gap, NECK_GAP.z, smoothstep(0.5, 1.4, -rig.pitch))
		push = gaze * clampf(gap - (eye - _avatar.neck()).dot(basis_now * gaze), 0.0, NECK_GAP.z)
		if vehicle is Bicycle:
			# Auf dem Rad halten die Hände den Körper weit vorn: Da reckt man sich zusätzlich über die eigene Schulter.
			push.y = OVER_BARS * smoothstep(0.1, 0.8, aside)
	return basis_now * push


## Über die Trittstufen auf den Sitz.
func _climb(eye: Vector3, delta: float) -> Vector3:
	if vehicle == null or _climbed >= 1.0:
		return eye
	_climbed = minf(_climbed + delta / Assist.CLIMB_TIME, 1.0) if vehicle.steps and rig.is_first_person() else 1.0
	# Die Figur sitzt schon oben: Von unten sähe man sie ohne Kopf.
	_avatar.visible = _climbed >= 1.0
	if _climbed >= 1.0:
		return eye
	# Erst an die unterste Stufe heran, dann Tritt für Tritt hinauf und über den Rand auf den Sitz.
	var way: Array[Vector3] = [_climb_from]
	for step in vehicle.steps:
		way.append(vehicle.to_global(step) + Vector3.UP * minf(EYE_HEIGHT, vehicle.seat.y + vehicle.eye_height - step.y))
	way.append(eye)
	var along := smoothstep(0.0, 1.0, _climbed) * (way.size() - 1)
	var at := mini(int(along), way.size() - 2)
	return way[at].lerp(way[at + 1], smoothstep(0.0, 1.0, along - at) * 0.4 + (along - at) * 0.6)


## Auf dem Quersitz schaut man mühelos nach beiden Seiten: Wechselt die Fahrtrichtung, geht der Blick einmal mit.
## Wer selbst umherschaut, behält seinen Blick.
func _turn_view() -> void:
	if vehicle == null or vehicle.seat_turn == 0.0 or not rig.is_first_person() or not has_control() or not Assist.docks():
		_travel = 0.0
		return
	var way := signf(vehicle.speed) if absf(vehicle.speed) > Assist.TURN_FROM else 0.0
	if way != 0.0 and way != _travel:
		_travel = way
		rig.turn_to(0.0 if way > 0.0 else PI)


## Wer im Fahrzeug nach hinten schaut, beugt sich über die Schulter. Bliebe das Auge vorn,
## blickte man in den eigenen Kragen.
func _over_shoulder(basis_now: Basis) -> Vector3:
	if not vehicle or vehicle.walks or vehicle.seat_turn != 0.0 or rig.zoom >= CameraRig.THIRD_NEAR:
		return Vector3.ZERO
	var turned := (1.0 - cos(rig.yaw)) / 2.0
	var first_person := 1.0 - rig.zoom / CameraRig.THIRD_NEAR
	var weight := smoothstep(0.3, 0.85, turned) * first_person
	# Zur Seite hin über die Schulter hinweg, nicht durch sie hindurch.
	var over := smoothstep(0.2, 0.5, turned) * absf(sin(rig.yaw)) * 0.13 * first_person
	return (basis_now.z * (BACK_REACH + _reach) - basis_now.x * sin(rig.yaw) * 0.16) * weight + Vector3.UP * over


## Sprung und Landung am Körper; fall ist das Tempo vor dem Aufkommen (nach oben positiv).
func _leap(fall: float, delta: float) -> void:
	var leap := _avatar.leap
	var flew := leap.state == Leap.AIR
	var gap := 0.0
	if not is_on_floor():
		var query := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.1, global_position + Vector3.DOWN * 4.0, Layers.SOLID, [get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		gap = global_position.y - hit.position.y if hit else 4.0
	leap.update(delta, is_on_floor(), Vector3(velocity.x, fall, velocity.z), gap, minf(carried.size() / 4.0, 1.0))
	if flew and is_on_floor():
		LandNoises.land(self, fall, carried.size())
		if fall < -Balance.LEAP.soft_from:
			# Die Ware sackt beim Aufkommen kurz durch.
			_heft.y -= minf(-fall * 0.012, 0.09)


## So weit geben die Augen beim Aufkommen nach.
func _give() -> float:
	if vehicle or Assist.calm() or _avatar.leap.state != Leap.LANDING:
		return 0.0
	return _avatar.leap.sink * Balance.LEAP.camera


## Hohe Last im Blick: Man lehnt sich zur Seite und schaut an ihr vorbei, statt nur auf Kartons.
func _past_load(here: Transform3D, delta: float) -> Vector3:
	var wanted := 0.0
	if vehicle and vehicle.load_pallet and not vehicle.walks and rig.is_first_person():
		var top := vehicle.fork_height + vehicle.load_pallet.height()
		var bottom := vehicle.fork_height
		var eye := vehicle.seat.y + vehicle.eye_height
		var way := Vector3(0, 0, signf(vehicle.load_z))
		var facing := (Vector3.FORWARD.rotated(Vector3.UP, rig.yaw)).dot(way)
		if top > eye - Assist.LEAN_LOW and bottom < eye:
			# Zu der Seite, zu der man ohnehin schaut.
			var side := -signf(sin(rig.yaw)) if absf(sin(rig.yaw)) > 0.1 else (signf(_lean) if _lean else -1.0)
			wanted = side * Assist.LEAN_OUT * smoothstep(0.5, 0.85, facing)
	if wanted:
		var from := here.origin + Vector3.UP * _eye
		var query := PhysicsRayQueryParameters3D.create(from, from + here.basis.x * (wanted + signf(wanted) * 0.2), Layers.SOLID, [get_rid(), vehicle.get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit:
			wanted = signf(wanted) * maxf(from.distance_to(hit.position) - 0.2, 0.0)
	_lean = lerpf(_lean, wanted, 1.0 - exp(-7.0 * delta))
	return here.basis.x * _lean


func _physics_process(delta: float) -> void:
	_far_shadow.update()
	_go_on(delta)
	_show_mark()
	if vehicle:
		if vehicle.walks:
			_go_along(delta)
			return
		_breathe(delta, false)
		global_transform = vehicle.body.global_transform * Transform3D(Basis.IDENTITY, vehicle.seat)
		var turn := vehicle.seat_turn
		_avatar.rotation = Vector3(0, turn, 0)
		_avatar.update(vehicle, 0.0, false, rig.yaw - turn, rig.is_first_person(),
				rig.pitch if vehicle.seat_turn != 0.0 and rig.is_first_person() else 0.0)
		return

	if not is_on_floor():
		velocity += get_gravity() * delta
	if crouching.jumps(has_control() and Input.is_action_just_pressed("jump"), delta):
		velocity.y = JUMP_VELOCITY * (1.0 - minf(carried.size() * Balance.JUMP_PER_CRATE, Balance.JUMP_LOADED))
		Noises.play(self, &"jump", global_position)
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back") if can_move() else Vector2.ZERO
	if input != Vector2.ZERO:
		rig.hurry()
	_breathe(delta, input != Vector2.ZERO)
	var wish := (Basis(Vector3.UP, rig.walk_yaw()) * Vector3(input.x, 0.0, input.y)).normalized()
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	crouching.update(has_control() and Input.is_action_pressed("crouch"), wish, flat, delta)
	var target := Basis(Vector3.UP, rig.walk_yaw()) * Vector3(input.x, 0.0, input.y) * WALK_SPEED * walk_factor * (laden_factor if carried else 1.0) * crouching.pace() * (sprint_factor if sprinting else 1.0)
	var walk := crouching.stride(flat, target, delta)
	if crouching.state == Crouching.SLIDES:
		walk = crouching.way
	velocity = Vector3(walk.x, velocity.y, walk.z)
	var from := global_position
	_turn_hand(delta)
	load_room.before_move(delta, _lowered(), _aside())
	var fall := velocity.y
	# Treppab bleibt man auch im schnellsten Lauf auf den Stufen. Wer rutscht, darf über die Kante hinaus.
	floor_snap_length = Balance.STEP_DOWN.y if crouching.state == Crouching.SLIDES else Balance.STEP_DOWN.x
	move_and_slide()
	_leap(fall, delta)
	_push_pallets(walk, delta)
	crouching.after_move()
	if is_on_floor() and not is_on_wall() and walk.length() > 1.0 and global_position.distance_to(from) < 0.001:
		# Die Physik rechnet sich selten an einer Stelle des ebenen Bodens fest: ein Haar anheben, und es geht weiter.
		global_position.y += 0.005
	if is_on_floor() and crouching.state != Crouching.SLIDES:
		_stride += Vector2(velocity.x, velocity.z).length() * delta
		if _stride > STRIDE * (1.25 if sprinting else 1.0):
			_stride = 0.0
			if Office.on_stairs(global_position):
				Noises.play(self, &"stair", global_position)
			else:
				Noises.play(self, Noises.step_at(global_position), global_position,
						(3.0 if sprinting else -7.0 if crouching.state == Crouching.DUCKS else 0.0) + carried.size() * 0.5, 0.93 if carried else 1.0)

	if input != Vector2.ZERO and rig.is_plan():
		# Wer wieder herunterkommt, schaut dorthin, wohin er gelaufen ist.
		rig.yaw = lerp_angle(rig.yaw, atan2(-walk.x, -walk.z), 1.0 - exp(-12.0 * delta))
	if walk.length() > 0.3 and not rig.is_first_person():
		_avatar.rotation.y = load_room.turn(_avatar.rotation.y, lerp_angle(_avatar.rotation.y, atan2(-walk.x, -walk.z), 1.0 - exp(-12.0 * delta)))
	elif rig.is_first_person():
		_avatar.rotation.y = load_room.turn(_avatar.rotation.y, rig.yaw)
	load_room.after_move(delta)
	_avatar.low = crouching.low
	_avatar.flat = crouching.flat
	_avatar.hugs = carried and Goods.is_pack(carried[0])
	_avatar.strain = move_toward(_avatar.strain, _pose.lean if carried else 0.0, delta * 0.4)
	if _grab < 1.0 or _put < 1.0:
		var deep := (_put_to.y if _put < 1.0 else _grab_from[-1].origin.y) - global_position.y
		_reach_low = clampf(1.0 - deep / Balance.STOOP_FROM, 0.0, 1.0) * Balance.STOOP_MOST
	_stoop = lerpf(_stoop, 0.0, 1.0 - exp(-Balance.STOOP_EASE * 0.5 * delta)) if _grab == 1.0 and _put == 1.0 else lerpf(_stoop, _reach_low, 1.0 - exp(-Balance.STOOP_EASE * 2.0 * delta))
	_avatar.stoop = _stoop
	_high = lerpf(_high, _pose.height, 1.0 - exp(-Balance.HOLD_EASE * delta))
	_avatar.update(null, walk.length(), not _carry_nodes.is_empty() or _put < 1.0, rig.yaw - _avatar.rotation.y, rig.is_first_person(), rig.pitch)
	var turn := angle_difference(_last_yaw, rig.yaw) / delta
	_last_yaw = rig.yaw
	var bob: float = 0.0 if Assist.calm() else sin(_stride / STRIDE * PI) * 0.022 * (_pose.bob if carried else 1.0) * minf(walk.length() / WALK_SPEED, 1.0)
	_heft = _heft.lerp(Vector3(clampf(turn * 0.012 * _pose.sway, -0.07, 0.07) * (1.0 - load_room.pull), bob, 0), 1.0 - exp(-9.0 / maxf(_pose.sway, 0.5) * delta))
	for i in _carry_nodes.size():
		_carry_nodes[i].transform = Transform3D(Basis(Vector3.UP, _avatar.rotation.y), Vector3.UP * carry_height()).translated_local(_heft + load_room.offset(i) + (_settles[i] if i < _settles.size() else Vector3.ZERO)) * _carry_places[i]
	_see_through(delta)
	if not _carry_nodes.is_empty():
		# Zum Wurf ausgeholt: Die Last kommt hoch und zurück.
		for node in _carry_nodes:
			node.position += throwing.lift().rotated(Vector3.UP, _avatar.rotation.y) * (1.0 - load_room.pull)
	# So weit ist die unterste noch von ihrem Platz in den Armen weg.
	var lag := Vector3.ZERO
	for i in _settles.size():
		_settles[i] *= exp(-Balance.HOLD_EASE * delta)
	if _grab < 1.0 and not _carry_nodes.is_empty():
		_grab = minf(_grab + delta / 0.26, 1.0)
		for i in mini(_grab_from.size(), _carry_nodes.size()):
			var node := _carry_nodes[-1 - i]
			var rest := node.position
			node.transform = (global_transform.affine_inverse() * _grab_from[-1 - i]).interpolate_with(node.transform, smoothstep(0.0, 1.0, _grab))
			if node == _carry_nodes[0]:
				lag = global_basis * (node.position - rest)
		if _grab == 1.0:
			_heft.y = -0.055
	if _put < 1.0:
		_put = minf(_put + delta / 0.24, 1.0)
	var seat := _avatar.global_transform.affine_inverse()
	if not _carry_nodes.is_empty() or _put < 1.0:
		_hold_hands(seat, seat.basis * lag, delta)


## Legt die Hände an die Ware, wie es die Haltung sagt. Die rechte greift nach dem, was gerade kommt oder geht.
func _hold_hands(seat: Transform3D, lag: Vector3, delta: float) -> void:
	var put_at := seat * _put_from.lerp(_put_to, smoothstep(0.0, 1.0, _put))
	var shift := put_at - Vector3(0, Avatar.GRIP_UP, 0) if _carry_nodes.is_empty() else Vector3.UP * carry_height() + _heft + load_room.offset(0) + _settles[0] + lag
	var rests := HoldPose.hands(_pose, _held_box)
	if _carry_nodes.is_empty():
		rests = HoldPose.hands(HoldPose.REACH, AABB(Vector3(-_grip_half, 0, -0.06), Vector3(_grip_half * 2, 0.2, 0.0)))
	elif _put < 1.0 or _grab < 1.0:
		var goal := (put_at if _put < 1.0 else seat * _carry_nodes[-1].global_position) - shift
		rests[1] = HoldPose.hands(HoldPose.REACH, AABB(goal - Vector3(_grip_half, 0, 0.06), Vector3(_grip_half * 2, 0.2, 0.0)))[1]
		if rests[0].is_empty() and _carry_nodes.size() == 1:
			rests[0] = HoldPose.hands(HoldPose.REACH, AABB(goal - Vector3(_grip_half, 0, 0.06), Vector3(_grip_half * 2, 0.2, 0.0)))[0]
	for i in 2:
		if rests[i].is_empty():
			_rests[i] = {}
			continue
		var fresh := _rests[i].is_empty() or i == 1 and _carry_nodes.size() < 2 and (_grab < 1.0 or _put < 1.0)
		_rests[i] = {"at": rests[i].at if fresh else (_rests[i].at as Transform3D).interpolate_with(rests[i].at, 1.0 - exp(-20.0 * delta)), "bend": rests[i].bend}
	var there: Array[Dictionary] = []
	for rest in _rests:
		there.append({"at": Transform3D(Basis.IDENTITY, shift) * (rest.at as Transform3D), "bend": rest.bend} if rest else {})
	_avatar.hold(there)


## Höhe der Hände beim Tragen. Wer sich duckt, nimmt die Last mit hinunter.
func carry_height() -> float:
	return maxf(_high + (minf(_eye - EYE_HEIGHT, 0.0) if vehicle == null else 0.0), HANDS_LOWEST)


## So weit (m) sinkt ein hoher Griff beim Setzen, damit Palette und Vorschau frei zu sehen sind.
func _lowered() -> float:
	if not _sets():
		return 0.0
	return clampf(_held_top() - Balance.SET_VIEW, 0.0, Balance.SET_LOWEST)


## So weit (m) nimmt man einen breiten Griff dabei nach rechts.
func _aside() -> float:
	if not _sets():
		return 0.0
	return Balance.SET_ASIDE * smoothstep(Balance.SET_WIDE.x, Balance.SET_WIDE.y, load_room.bounds().size.x)


## Zielt man gerade aus den eigenen Augen mit Ware auf eine Palette, auf die sie soll?
func _sets() -> bool:
	if carried.is_empty() or vehicle or not rig.is_first_person():
		return false
	return stacker.visible or _places and (Goods.is_pack(carried[0]) or carried.size() >= Balance.SET_CRATES)


## Ein großer Griff Regalware wird beim Zielen durchsichtig, sonst verdeckt er die Palette.
func _see_through(delta: float) -> void:
	var goal := Balance.SET_THROUGH if _sets() and Goods.is_pack(carried[0]) and _held_top() - HANDS_HEIGHT > Balance.SET_BULKY else 0.0
	if is_equal_approx(goal, _through):
		return
	_through = move_toward(_through, goal, delta * 4.0)
	for node in _carry_nodes:
		for part: GeometryInstance3D in node.find_children("*", "GeometryInstance3D", true, false) + ([node] if node is GeometryInstance3D else []):
			part.transparency = _through
			part.material_overlay = _veil() if _through > 0.0 else null


## Schreibt nur Tiefe: Vom durchscheinenden Griff sieht man so bloß die vorderste Fläche. Sonst leuchteten bei weißer Ware
## zehn Lagen übereinander.
static var _depth_only: ShaderMaterial
static func _veil() -> ShaderMaterial:
	if _depth_only == null:
		_depth_only = ShaderMaterial.new()
		_depth_only.shader = load("res://assets/shaders/grip_veil.gdshader")
		_depth_only.render_priority = -1
	return _depth_only


func _held_top() -> float:
	var top := HANDS_HEIGHT
	for i in _carry_places.size():
		top = maxf(top, HANDS_HEIGHT + _carry_places[i].origin.y + _held_size().y)
	return top


## Außenmaß dessen, was man in der Hand hat.
func _held_size() -> Vector3:
	return Goods.unit_size(carried.back(), carried.count(carried.back()))


## Nimmt alles aus den Händen und gibt zurück, wie viele Packungen davon eingedrückt sind.
func _empty_hands() -> int:
	var good: StringName = carried.back()
	var broken := mini(hurt.get(good, 0), carried.size())
	hurt.clear()
	carried.clear()
	return broken


func _fill_hands(good: StringName, many: int) -> void:
	for i in many:
		carried.append(good)


## Tempo beim Rennen mit leeren Händen (m/s).
func run_pace() -> float:
	return WALK_SPEED * walk_factor * sprint_factor


## Umschalt halten: rennen, bis die Puste ausgeht. Mit Kisten auf dem Arm geht sie doppelt so schnell aus.
func _breathe(delta: float, moving: bool) -> void:
	_winded = breath <= 0.0 or _winded and breath < SECOND_WIND
	if Assist.taps():
		_runs = moving and _runs != Input.is_action_just_pressed("sprint")
	else:
		_runs = Input.is_action_pressed("sprint")
	wants_run = moving and not _winded and _runs
	sprinting = wants_run and crouching.state == Crouching.STANDS
	var hurries := sprinting or wants_run and crouching.state == Crouching.SLIDES
	breath = clampf(breath + (-delta / breath_time * (2.0 if carried else 1.0) if hurries else delta / RECOVER), 0.0, 1.0)
	rig.sprint = move_toward(rig.sprint, 1.0 if hurries else 0.0, delta * 4.0)


## Steuert die Figur gerade (und nicht die Planung)?
func toggle_plan() -> void:
	if rig.is_plan() or PlanView.can_open(self):
		rig.toggle_plan()
	update_mouse()


## Laufen und fahren geht auch von oben, greifen nur aus der Nähe.
func can_move() -> bool:
	return not in_menu


func has_control() -> bool:
	return not rig.is_plan() and not in_menu


## Ein Schritt näher heran (-1) oder weiter weg (1).
func zoom(steps: int) -> void:
	if steps > 0 and not rig.is_plan() and rig.zoom_target + CameraRig.WHEEL_STEP > CameraRig.THIRD_FAR and not PlanView.can_open(self):
		rig.zoom_target = CameraRig.THIRD_FAR
		return
	rig.wheel(steps)
	update_mouse()


## Dreht den Blick um eine Mausbewegung in Pixeln.
func look(mouse_delta: Vector2) -> void:
	rig.look(mouse_delta, MOUSE_SENSITIVITY)


## Blickrichtung als Drehung um X (Neigung) und Y (Richtung) in Radiant.
func get_look_angles() -> Vector2:
	return Vector2(rig.pitch, rig.yaw)


func enter(target: Vehicle) -> void:
	crouching.reset()
	_climb_from = rig.global_position
	_climbed = 0.0
	_travel = 0.0
	vehicle = target
	vehicle.driver = self
	getting_off = false
	velocity = Vector3.ZERO
	_shape.set_deferred("disabled", true)
	if not vehicle.walks:
		rig.set_vehicle(vehicle)


## Geht an der Deichsel wie sonst auch: Kamera und Laufrichtung gehören der Person, nicht dem Gerät.
func _go_along(delta: float) -> void:
	_breathe(delta, walk_wish() != Vector3.ZERO)
	if walk_wish() != Vector3.ZERO:
		rig.hurry()
	global_transform = Transform3D(Basis.IDENTITY, vehicle.to_global(vehicle.seat))
	_avatar.rotation = Vector3(0, vehicle.global_rotation.y + vehicle.walker_turn, 0)
	_avatar.update(vehicle, 0.0, false, rig.yaw - _avatar.rotation.y, rig.is_first_person(), rig.pitch)


## Wohin man gerade laufen will, im Raum der Halle; Länge bis 1.
func walk_wish() -> Vector3:
	if not can_move():
		return Vector3.ZERO
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if has_control():
		# Gas und Bremse am Gamepad gehen auch hier.
		input = (input - Vector2(0.0, Pad.triggers())).limit_length()
	return Basis(Vector3.UP, rig.walk_yaw()) * Vector3(input.x, 0.0, input.y)


## Steigt links, rechts oder hinter dem Fahrzeug aus, wo Platz ist.
func leave() -> void:
	if absf(vehicle.speed) > vehicle.leave_speed:
		return
	var moving := vehicle.speed
	var usual: Array[Vector3] = []
	if vehicle.steps:
		# Wieder über die Trittstufen hinunter.
		usual.append(Vector3(0, 0, vehicle.steps[0].z - vehicle.seat.z - 0.55))
	# In Fahrt zu der Seite, von der das Fahrzeug wegschwenkt.
	var side := vehicle.drifts_to()
	usual += [Vector3(-1.05 if side >= 0.0 else 1.05, 0, 0), Vector3(1.05 if side >= 0.0 else -1.05, 0, 0), Vector3(0, 0, 1.9), Vector3(0, 0, -1.9)]
	if vehicle.walks:
		# Wer nebenher geht, lässt einfach los.
		usual.push_front(Vector3(vehicle.seat.x, 0, 0))
	for offset: Vector3 in usual + _wider_steps():
		var spot := vehicle.to_global(offset + Vector3(0, 0, vehicle.seat.z))
		if not (vehicle.walks and offset == usual[0]) and not _is_free(spot) or offset not in usual and _wall_between(spot):
			continue
		var facing := rig.yaw if vehicle.walks else vehicle.global_rotation.y + rig.yaw
		vehicle.driver = null
		velocity = -vehicle.global_basis.z * signf(moving) * minf(absf(moving) * Balance.HOP_PACE, Balance.HOP_MOST)
		if vehicle.leave_speed > Assist.STEP_OFF:
			vehicle.roll_out()
		else:
			vehicle.speed = 0.0
		vehicle = null
		_avatar.show()
		spot.y = maxf(spot.y, Hall.ground_at(spot))
		getting_off = false
		_shape.set_deferred("disabled", false)
		global_transform = Transform3D(Basis.IDENTITY, spot + Vector3.UP * 0.01)
		rig.yaw = wrapf(facing, -PI, PI)
		return


## Ist ringsum alles zugestellt, geht es über die Hindernisse hinweg ins Freie: Eingesperrt wird niemand.
func _wider_steps() -> Array[Vector3]:
	var result: Array[Vector3] = []
	for far: float in [1.5, 2.2, 3.0, 4.0]:
		for i in 8:
			result.append(Vector3(-far, 0, 0).rotated(Vector3.UP, i * TAU / 8))
	return result


## Über Paletten und Kisten hinweg, aber nicht durch die Hallenwand.
func _wall_between(spot: Vector3) -> bool:
	var up := Vector3.UP * 3.0
	var query := PhysicsRayQueryParameters3D.create(global_position + up, spot + up, Layers.WORLD)
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Weiter, wo man aufgehört hat. Steht dort inzwischen etwas, bleibt es beim gewohnten Anfang.
func resume(at: Vector3, yaw: float, pitch: float, seat: Vehicle) -> void:
	if seat:
		if seat.walks:
			# An der Deichsel geht man selbst. Sonst liefe man erst vom Hallentor zum Gerät.
			global_position = at
		enter(seat)
		_eye = seat.eye_height
		_climbed = 1.0
		_reach = seat.eye_reach
	else:
		var start := global_transform
		global_position = Vector3(at.x, maxf(at.y, Hall.ground_at(at)) + 0.01, at.z)
		_make_sure_of_room(start)
	rig.set_look(yaw, pitch)
	reset_physics_interpolation()


## Erst nach zwei Schritten weiß die Physik, was alles dasteht.
func _make_sure_of_room(start: Transform3D) -> void:
	for i in 2:
		await get_tree().physics_frame
		if not is_inside_tree():
			return
	if not vehicle and not _is_free(global_position + Vector3.UP * 0.02):
		global_transform = start
		reset_physics_interpolation()


func equip(shoes: int, harness: int, level: int) -> void:
	_avatar.equip(shoes, harness, level)


## Arbeitskleidung an oder noch in eigenen Sachen.
func dress(for_work: bool) -> void:
	_avatar.dress(for_work)


## Farben der Sachen im Spind, siehe Clothes.
func clothes(for_work: bool) -> Dictionary:
	return _avatar.clothes(for_work)


## Taste E: aussteigen, einsteigen, Kiste nehmen oder abstellen.
func interact() -> void:
	_early = 0.0
	if vehicle:
		var beside := crate_beside()
		if beside:
			_pick_up(beside)
			_loaded = Assist.STAY_SEATED
		elif _loaded > 0.0:
			return
		elif absf(vehicle.speed) > vehicle.leave_speed:
			getting_off = true
		else:
			leave()
		return
	if day and day.use():
		return
	var upgrade := aimed_upgrade()
	if upgrade != &"":
		upgrade_wall.buy(upgrade)
		return
	if at_desk():
		desk_used.emit()
		return
	_show_mark()
	var target := find_target()
	var helper := helper_in_reach()
	if helper:
		crew.cheer(helper)
	elif target is Vehicle:
		enter(target)
	elif target is Pallet and stacker.pallet == target:
		_put_piece()
	elif target is Pallet and (target as Pallet).stack:
		_take_piece(target)
	elif target is Shards:
		(target as Shards).pick_up()
	elif target is Pallet:
		if not _should_put(target) and _crate_seen(target) >= 0:
			_take_crate(target)
		else:
			_move_crate(target, _should_put(target))
	elif tidy.bin_in_reach() and (target == null or tidy.is_full()):
		tidy.empty_into(tidy.bin_in_reach())
	elif target:
		_pick_up(target)
	elif wrong_pallet():
		# Falsche Ware: Sie bleibt in der Hand, und das hört und spürt man.
		Pad.rumble(0.2, 0.15)
		Noises.play(get_parent(), &"wood", wrong_pallet().global_position + Vector3.UP * 0.6, -12.0, 1.6)
	elif Assist.aims():
		_early = Assist.BUFFER


## Nimmt das eine angesehene Teil vom Boden, je Druck eines: zu Fuß in die Hände, am Steuer gleich auf die eigene Palette.
func _pick_up(thing: Node3D) -> void:
	if thing is Fallen and Goods.is_pack(thing.good) and not Tidy.is_broken(thing):
		_pick_up_heap(thing)
		return
	Pad.rumble(0.35, 0.09)
	var from: Transform3D = thing.frame().orthonormalized()
	var broken := Tidy.is_broken(thing)
	Noises.play(get_parent(), &"sweep" if broken else &"crate", from.origin, 0.0 if broken else -5.0, 1.0 if broken else 1.1)
	if broken:
		tidy.toss_in(thing)
		return
	var things := gather(thing)
	var many: int = thing.count if thing is LooseCrate else 1
	var good: StringName = thing.take()
	if vehicle:
		var pallet := vehicle.load_pallet
		if pallet.add_crates(good, many):
			var way: Array[Transform3D] = [from]
			pallet.fly_in(way)
			packed.emit(pallet)
		return
	_grab_from.clear()
	_grab = 0.0
	_grab_from.append(from)
	for other: Node3D in things.slice(1):
		_grab_from.append(other.frame().orthonormalized())
		other.take()
	_fill_hands(good, many + things.size() - 1)
	_show_carried()


## Was ein Griff nach thing vom Boden mitnimmt: Heile Obstkisten derselben Sorte daneben kommen mit, thing zuerst. Am Steuer nur thing.
func gather(thing: Node3D) -> Array[Node3D]:
	var result: Array[Node3D] = [thing]
	if vehicle or Goods.is_pack(thing.good) or Tidy.is_broken(thing):
		return result
	var left: int = good_hint.call(thing.good).get("left", fruit_grip)
	var near := get_tree().get_nodes_in_group("lying").filter(func(other: Node3D) -> bool:
		return other != thing and other.good == thing.good and not Tidy.is_broken(other) and not (other is LooseCrate and other.flying) \
				and other.global_position.distance_to(thing.global_position) < Balance.GATHER)
	near.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.distance_squared_to(thing.global_position) < b.global_position.distance_squared_to(thing.global_position))
	for other: Node3D in near.slice(0, maxi(mini(fruit_grip, left) - 1, 0)):
		result.append(other)
	return result


## Stellt die Einheit aus den Händen vor die Füße, egal wo man steht.
func put_down() -> void:
	if carried.is_empty() or vehicle:
		return
	Pad.rumble(0.25, 0.07)
	if Goods.is_pack(carried.back()):
		_put_down_pack()
		return
	_let_go(Basis(Vector3.UP, rig.yaw) * Vector3.FORWARD * 0.5)
	Noises.play(get_parent(), &"crate", global_position, -6.0, 0.8)


## Wirft die Einheit aus den Händen, immer als Ganzes, dorthin, wohin man blickt; swing von 0 (fallen lassen) bis 1 (voll ausgeholt).
func throw_crate(swing: float) -> void:
	if carried.is_empty() or vehicle:
		return
	Pad.rumble(lerpf(0.25, 0.7, swing), lerpf(0.07, 0.14, swing))
	var push := throwing.push(swing, Goods.unit_kilo(carried.back(), carried.size()))
	for crate in _let_go(Vector3.ZERO):
		crate.linear_velocity = Vector3.ZERO
		crate.launch(push, Basis(Vector3.UP, rig.yaw).x * -Assist.THROW_SPIN * swing * randf_range(0.3, 1.0))
	throwing.kick(swing)
	Noises.play(get_parent(), &"crate", global_position + Vector3.UP, -10.0, 1.2)


## Mitte der obersten Kiste in den Händen.
func top_crate() -> Vector3:
	return _carry_nodes[-1].global_position + Vector3.UP * 0.12 if _carry_nodes else eye()


## Ein Umkarton bleibt ganz, Obstkisten fallen einzeln.
func _let_go(push: Vector3) -> Array[LooseCrate]:
	var places: Array[Transform3D] = []
	var middle := Vector3.ZERO
	for node in _carry_nodes:
		places.append(node.global_transform.orthonormalized())
		middle += node.global_position / _carry_nodes.size()
	if not places.all(_has_room):
		# Vor der Wand oder einem Regal: genau dort, wo man selbst steht.
		for i in places.size():
			var at := places[i].origin + global_position - middle
			places[i].origin = Vector3(at.x, maxf(places[i].origin.y, global_position.y + 0.1), at.z)
	var units := Goods.units(carried)
	_empty_hands()
	var result: Array[LooseCrate] = []
	for i in units.size():
		result.append(LooseCrate.drop(get_parent(), units[i][0], places[i], Vector3(velocity.x, 0, velocity.z) * 0.5 + push, units[i][1]))
	_grab = 1.0
	_show_carried()
	return result


## Regalware kommt ordentlich auf den Boden.
func _put_down_pack() -> void:
	var good: StringName = carried.back()
	var at := load_room.clear_spot(_held_size(), 0.75)
	var from: Array[Transform3D] = [_carry_nodes[-1].global_transform]
	var many := carried.size()
	var broken := _empty_hands()
	Fallen.drop(get_parent(), good, many, broken, at, from, false, true)
	PackNoises.hit(get_parent(), good, at, Balance.SET_DOWN)
	_grab = 1.0
	_show_carried()


func _has_room(at: Transform3D) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Goods.CRATE_SIZE * 0.9
	query.shape = box
	query.transform = at.translated_local(Vector3.UP * Goods.CRATE_SIZE.y / 2)
	query.collision_mask = Layers.SOLID
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Kiste am Boden, die man vom Steuer aus auf die eigene Palette nehmen kann: nur was der Auftrag braucht oder schon
## darauf steht, und nur, wenn man hinsieht. Sonst bleibt E das Absteigen.
func crate_beside() -> Node3D:
	if vehicle == null or vehicle.load_pallet == null or vehicle.load_pallet.is_full() or absf(vehicle.speed) > Assist.STEP_OFF:
		return null
	var gaze := -Basis.from_euler(Vector3(rig.pitch, vehicle.global_rotation.y + rig.yaw, 0)).z
	var eye := global_position + Vector3.UP * vehicle.eye_height
	# Regalware stapelt man zu Fuß.
	var crate := Reach.looked_at(get_tree(), eye, gaze, Assist.VEHICLE_WIDTH if Assist.aims() else Assist.LOOK_WIDTH_EXACT, Assist.VEHICLE_REACH, func(thing: Node3D) -> bool: return thing is not Fallen and not Tidy.is_broken(thing))
	if crate == null:
		return null
	var tone: int = good_hint.call(crate.good).tone
	return crate if tone > 0 or tone == 0 and crate.good in vehicle.load_pallet.crates else null


func _look_width() -> float:
	return Assist.LOOK_WIDTH if Assist.aims() else Assist.LOOK_WIDTH_EXACT


## So viele Packungen oder Kisten nimmt ein Griff höchstens.
func unit_of(good: StringName) -> int:
	return Goods.unit(good) if Goods.is_pack(good) else fruit_grip


## Man trägt immer genau eine Einheit: Karton, Tray, Kiste oder Kasten, mit dem Vierergriff bis zu vier Obstkisten.
func has_free_hands() -> bool:
	return carried.is_empty()


## Dreht die Ware in der Hand um 90 Grad, die Vorschau gleich mit. Das bleibt so, bis die Hände leer sind.
func turn_pack() -> void:
	if carried.is_empty():
		return
	knows_turn = true
	stacker.turn()
	_turn_to += PI / 2
	Noises.play(get_parent(), &"crate", global_position + Vector3.UP, -10.0, 1.5)


## Die Drehung in der Hand läuft nach. Ist es zu eng, wartet sie, bis wieder Platz ist.
func _turn_hand(delta: float) -> void:
	if is_equal_approx(_turn, _turn_to) or carried.is_empty():
		return
	var next := move_toward(_turn, _turn_to, clampf((_turn_to - _turn) * Assist.TURN_EASE, Assist.TURN_LEAST, Assist.TURN_MOST) * delta)
	var places := _turned_places(next)
	if not load_room.takes(places, _carry_meshes()):
		return
	_turn = next
	_carry_places = places
	_measure_grip()


## Die Last um ihre Mitte gedreht. Hinten bleibt sie gleich nah am Körper.
func _turned_places(angle: float) -> Array[Transform3D]:
	if angle == 0.0:
		return _carry_base
	var meshes := _carry_meshes()
	var before := LoadRoom.around(_carry_base, meshes)
	var middle := before.get_center()
	var turn := Transform3D(Basis.IDENTITY, middle) * Transform3D(Basis(Vector3.UP, angle), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -middle)
	var result: Array[Transform3D] = []
	for place in _carry_base:
		result.append(turn * place)
	var back := Vector3(0, 0, before.end.z - LoadRoom.around(result, meshes).end.z)
	for i in result.size():
		result[i] = Transform3D(Basis.IDENTITY, back) * result[i]
	return result


func _carry_meshes() -> Array[Mesh]:
	var result: Array[Mesh] = []
	for node in _carry_nodes:
		result.append(node.mesh)
	return result


## Zweite Taste für dasselbe wie E mit freien Händen: nimmt das Angesehene wieder von der Palette. Anders als E steigt sie
## nie auf.
func take_back() -> void:
	var pallet := find_target() as Pallet
	if pallet == null:
		pallet = _stack_in_reach()
	if pallet == null or carried:
		return
	if pallet.stack:
		_take_piece(pallet)
	elif _crate_seen(pallet) >= 0:
		_take_crate(pallet)


## Der angefangene Stapel, vor dem man steht, auch auf einem Fahrzeug.
## Die Palette, an der man gerade stapelt: die mit der Vorschau, sonst der nächste Stapel in Reichweite.
func stack_at_hand() -> Pallet:
	return stacker.pallet if stacker.visible and is_instance_valid(stacker.pallet) else _stack_in_reach()


## Hebt kurz die Hand, wenn sie frei ist.
func greet() -> void:
	_avatar.greet()


func _stack_in_reach() -> Pallet:
	var best: Pallet = null
	for pallet: Pallet in Pallet.near(get_tree(), global_position, NEAR + 0.6) + _carried_pallets():
		var away := pallet.global_position.distance_to(global_position)
		if pallet.stack and pallet.rack == null and away < NEAR + 0.6 and (best == null or away < best.global_position.distance_to(global_position)):
			best = pallet
	return best


func eye() -> Vector3:
	return global_position + Vector3.UP * eye_height()


func _put_piece() -> void:
	if not stacker.can_put():
		# Dort hält es nicht: Es bleibt in der Hand.
		Pad.rumble(0.2, 0.15)
		Noises.play(get_parent(), &"wood", stacker.global_position, -12.0, 1.6)
		return
	var good: StringName = carried.back()
	var pallet := stacker.pallet
	var filled := stacker.fills != null
	var from: Array[Transform3D] = [_carry_nodes[-1].global_transform]
	_put_from = from[0].origin
	_put_to = stacker.global_position
	_put = 0.0
	stacker.put(_empty_hands())
	if not filled:
		pallet.fly_in(from)
	Pad.rumble(0.35, 0.09)
	PackNoises.hit(get_parent(), good, _put_to, Balance.SET_DOWN)
	packed.emit(pallet)
	_show_carried()


func _take_piece(pallet: Pallet) -> void:
	var piece := piece_in_view(pallet)
	if piece == null:
		return
	var from := pallet.global_transform * Transform3D(Basis.IDENTITY, Vector3.UP * Pallet.SIZE.y) * PackView.spot(piece)
	var taken := pallet.take_from(piece)
	_receive(taken.good, taken.count, taken.hurt, from)


## Gepacktes Obst: die Kiste, die man ansieht und nehmen kann, sonst -1. Vom Vorrat nimmt man weiter die oberste.
func _crate_seen(pallet: Pallet) -> int:
	if pallet.stack or pallet.rack or pallet.is_sorted() or pallet.crates.is_empty() or carried \
			or not _on_vehicle(pallet) and not crate_hint.call(pallet, false, pallet.crates.back()).back:
		return -1
	return pallet.crate_seen(eye(), _gaze(), REACH + longer_arm)


func _take_crate(pallet: Pallet) -> void:
	var i := _crate_seen(pallet)
	Pad.rumble(0.35, 0.09)
	Noises.play(get_parent(), &"crate", pallet.global_position + Vector3.UP * 0.6)
	var left: int = crate_hint.call(pallet, false, pallet.crates[i]).get("left", 0)
	# Mehrere kommen von oben, eine einzelne genau dort heraus, wohin man schaut.
	_take_fruit(pallet, pallet.crates[i], left, i if take_count(pallet, pallet.crates[i], left) == 1 else -1)


func _take_fruit(pallet: Pallet, good: StringName, left: int, seen := -1) -> void:
	var many := take_count(pallet, good, left)
	_grab_from = pallet.take_crates(good, many, seen)
	_grab = 0.0
	_fill_hands(good, many)
	_show_carried()


## Der Umkarton, den man hier nehmen kann, oder null.
func piece_in_view(pallet: Pallet) -> Stack.Piece:
	return Stacker.seen(pallet, eye(), _gaze()) if carried.is_empty() else null


func _pick_up_heap(heap: Fallen) -> void:
	var from := Transform3D(Basis.IDENTITY, heap.grip_point())
	var many := mini(heap.count, Goods.unit(heap.good))
	_receive(heap.good, many, heap.take_some(many), from)


func _receive(good: StringName, many: int, broken: int, from: Transform3D) -> void:
	hurt[good] = broken
	_fill_hands(good, many)
	_grab_from = [from] as Array[Transform3D]
	_grab = 0.0
	Pad.rumble(0.35, 0.09)
	PackNoises.hit(get_parent(), good, from.origin, Balance.SET_DOWN)
	_show_carried()


## So viel nimmt ein Griff von dieser Palette: einen vollen Umkarton oder so viele Obstkisten, wie man tragen kann.
## Fehlt dem Auftrag weniger (left), weniger.
func take_count(pallet: Pallet, good: StringName, left := 0) -> int:
	var many := mini(unit_of(good), pallet.crates.count(good))
	return mini(many, left) if left > 0 else many


## So viel aus der Hand stellt ein Druck auf diese Palette. Obst macht nur die angefangene Lage voll, der Rest bleibt in der Hand.
func put_count(pallet: Pallet) -> int:
	var many := mini(carried.size(), pallet.capacity() - pallet.crates.size())
	return many if Goods.is_pack(carried.back()) else mini(many, Pallet.LAYER - pallet.crates.size() % Pallet.LAYER)


func _move_crate(pallet: Pallet, puts: bool) -> void:
	var hint: Dictionary = crate_hint.call(pallet, puts)
	Pad.rumble(0.35, 0.09)
	var good: StringName = carried[-1] if puts else pallet.crates[-1]
	if Goods.is_pack(good):
		PackNoises.hit(get_parent(), good, pallet.global_position + Vector3.UP * 0.6, Balance.SET_DOWN)
	else:
		Noises.play(get_parent(), &"crate" if not puts else &"crate_wood" if pallet.crates.is_empty() else &"crate_put",
				pallet.global_position + Vector3.UP * 0.6)
	if puts:
		var many := put_count(pallet)
		var from: Array[Transform3D] = []
		for node in _carry_nodes.slice(-1 if Goods.is_pack(good) else -many):
			from.append(node.global_transform)
		if pallet.add_crates(good, many):
			carried.resize(carried.size() - many)
			# Eingedrücktes tauscht man am Lagerplatz gegen heile Ware.
			hurt.clear()
			pallet.fly_in(from)
			_put_from = from[-1].origin
			_put_to = pallet.top_place().origin
			_put = 0.0
			packed.emit(pallet)
	else:
		# Falsches kommt heraus, wo auch immer es steckt.
		var wrong: StringName = hint.get("good", &"")
		if wrong or not Goods.is_pack(good):
			_take_fruit(pallet, wrong if wrong else good, hint.get("left", 0))
		else:
			_grab_from.clear()
			_grab = 0.0
			_grab_from.append(pallet.global_transform * pallet._place_of(pallet.crates.size() - 1))
			var many := take_count(pallet, good, hint.get("left", 0))
			_fill_hands(good, many)
			pallet.crates.resize(pallet.crates.size() - many)
			pallet._refresh()
	_show_carried()


## Holt nach, was die Taste E eben noch nicht konnte: absteigen nach dem Bremsen oder greifen, sobald etwas in Reichweite ist.
func _go_on(delta: float) -> void:
	if not has_control():
		_early = 0.0
		getting_off = false
	if getting_off and absf(vehicle.speed) <= vehicle.leave_speed:
		getting_off = false
		leave()
	_loaded = maxf(_loaded - delta, 0.0)
	if _early > 0.0:
		_early -= delta
		# Ein Fach der Ausbauwand kostet Geld: Das kauft nur ein Druck, der ihm gilt.
		if not vehicle and aimed_upgrade() == &"" and find_target():
			_early = 0.0
			interact()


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
		var beside := crate_beside()
		if beside:
			return _lying_prompt(beside, "E  %s aufladen")
		if task.is_empty():
			task = vehicle.fork_task()
		match task.do:
			&"store":
				return _storing_prompt(task.slot)
			&"pick":
				return tr("R  Aufnehmen   ·   %s") % (task.pallet as Pallet).describe()
			&"pick_empty":
				return tr("R  Leere Palette aufnehmen")
			&"deeper":
				return tr("Weiter einfahren: Die Gabel ist noch nicht weit genug drin")
			&"lift":
				return tr("R  Antippen hebt auf Ebene %d   ·   %s") % [task.level + 1, tr("Platz frei" if vehicle.load_pallet else "Ware da")]
			&"enter":
				return tr("W  Hineinfahren   ·   %s") % tr("Fach ist frei" if vehicle.load_pallet else "Palette liegt vor dir")
			&"sink":
				return tr("F  Antippen senkt die Gabel")
		if vehicle.load_pallet:
			return DROP_KEY + drop_hint.call(vehicle)
		return vehicle.hint()
	var step := day.offer() if day else ""
	if step != "":
		return tr(step)
	var upgrade := aimed_upgrade()
	if upgrade != &"":
		return upgrade_wall.offer(upgrade)
	if at_desk():
		return desk_hint.call()
	var helper := helper_in_reach()
	var offer := staff.offer(staff_in_reach()) if staff and not carried else ""
	if helper:
		return tr("E  %s anspornen   ·   ×2 für %d s") % [helper.title(), helper.boost_time] + ("   ·   " + offer if offer else "")
	if offer:
		return offer
	var target := find_target()
	if tidy.bin_in_reach() and (target == null or tidy.is_full()):
		return tr("E  Wegwerfen")
	if target is Shards:
		return tr("E  Scherben aufheben")
	if carried.is_empty() and (target is Vehicle or target == null or target is Pallet and (target as Pallet).stack):
		var result := tr("E  %s führen" if target is HandJack else "E  %s fahren") % Words.inside((target as Vehicle).title) if target is Vehicle else ""
		var stacked := target as Pallet if target is Pallet else _stack_in_reach()
		var piece := piece_in_view(stacked) if stacked else null
		if piece:
			result += tr("%s  %s wieder nehmen") % ["E" if target is Pallet else "   ·   Q" if result else "Q", Goods.title(piece.good)]
		return result
	if target is Pallet:
		var pallet := target as Pallet
		if stacker.pallet == pallet:
			var there: Dictionary = crate_hint.call(pallet, true)
			unwanted = there.tone < 0
			var state := stacker.text()
			return tr("E  %s abstellen   ·   %s%s") % [Goods.title(carried.back()), state if state else tr(there.text), "" if knows_turn else tr("   ·   R  drehen")]
		if _should_put(pallet):
			var there: Dictionary = crate_hint.call(pallet, true)
			unwanted = there.tone < 0
			if _is_home(pallet, carried.back()):
				return tr("E  %s zurücklegen") % _named(carried.back(), put_count(pallet))
			return tr("E  %s abstellen   ·   %s") % [_named(carried.back(), put_count(pallet)), tr(there.text)]
		var seen := _crate_seen(pallet)
		var hint: Dictionary = crate_hint.call(pallet, false, pallet.crates[seen]) if seen >= 0 else crate_hint.call(pallet, false)
		unwanted = hint.tone < 0
		if seen >= 0:
			return tr("E  %s zurücknehmen   ·   %s") % [_named(pallet.crates[seen], take_count(pallet, pallet.crates[seen], hint.get("left", 0))), tr(hint.text)]
		var good: StringName = hint.get("good", pallet.crates.back())
		var name := _named(good, take_count(pallet, good, hint.get("left", 0)))
		return tr("E  %s zurücknehmen   ·   %s" if hint.back else "E  %s nehmen   ·   %s") % [name, tr(hint.text)]
	if target:
		return _lying_prompt(target, "E  %s nehmen")
	if wrong_pallet():
		unwanted = true
		return tr("Falsche Ware: %s gehört nicht hierher") % Goods.title(carried.back())
	# Auch wo nichts sie nimmt, etwa vor der vollen Palette: Sonst weiß niemand, wie man sie loswird.
	if _hands_block() or carried and _look(_gaze(), REACH + longer_arm):
		return tr("put_down  %s abstellen") % Goods.title(carried.back())
	return ""


## „4× Äpfel“, wenn ein Druck mehrere Obstkisten bewegt.
func _named(good: StringName, many: int) -> String:
	return Goods.title(good) if many < 2 or Goods.is_pack(good) else "%d× %s" % [many, Goods.title(good)]


func _lying_prompt(thing: Node3D, verb: String) -> String:
	if Tidy.is_broken(thing):
		return tr("E  %s einsammeln   ·   kaputt") % Goods.title(thing.good)
	var hint: Dictionary = good_hint.call(thing.good)
	unwanted = hint.tone < 0
	return tr(verb) % _named(thing.good, gather(thing).size()) + ("   ·   " + tr(hint.text) if hint.text else "")


## Steht man mit vollen Händen vor einem Fahrzeug, auf das man so nicht kann?
func _hands_block() -> bool:
	if carried.is_empty():
		return false
	var facing := Basis(Vector3.UP, rig.yaw) * Vector3.FORWARD
	return get_tree().get_nodes_in_group("vehicles").any(func(other: Vehicle) -> bool:
		# Hat es eine Palette mit Platz, gehört die Kiste dorthin und nicht auf den Boden.
		if other.loads().any(func(pallet: Pallet) -> bool: return not pallet.is_full()):
			return false
		var way := other.global_position - global_position
		return way.length() < NEAR and way.normalized().dot(facing) > 0.6)


## Wen vom Personal man gerade ansieht: Nummer in staff.people(), -1 wenn niemand.
func staff_in_reach() -> int:
	if vehicle or staff == null:
		return -1
	var looking := -rig.camera.global_basis.z
	var busy := find_target() != null
	if busy and looking.y < -0.35:
		return -1
	return staff.person_in_reach(global_position, Vector3(looking.x, 0, looking.z).normalized(), 0.96 if busy else 0.6)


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
	_places = false
	var pallet: Pallet = null
	var target: Node3D = null
	if not (in_menu or rig.is_plan() or aimed_upgrade() != &"" or helper_in_reach()):
		target = crate_beside() if vehicle else find_target()
		pallet = target as Pallet
	if pallet and carried and Stacker.takes(pallet, carried.back()):
		mark.fade()
		var there: Dictionary = crate_hint.call(pallet, true)
		stacker.soft = Pad.active and Assist.aims()
		stacker.aim(pallet, carried.back(), carried.size(), eye(), _gaze(), there.get("lines", {}))
		return
	stacker.fade()
	if target and target.is_in_group("lying"):
		mark.show_at(target.frame(), CrateMark.BROKEN if Tidy.is_broken(target) else good_hint.call(target.good).tone)
		return
	if pallet == null and carried.is_empty() and not (vehicle or in_menu or rig.is_plan()):
		# Neben der Ameise zeigt der Rahmen, was Q wieder herunternähme, aber nur, wenn man es ansieht.
		pallet = _stack_in_reach()
	if pallet and pallet.stack:
		# Kippt der Stapel schon, zählt der rote Rahmen; der gelbe stünde sonst am alten Platz.
		var piece: Stack.Piece = null if pallet.is_warning() else piece_in_view(pallet)
		if piece:
			var size := piece.size()
			mark.show_at(pallet.frame_of(AABB(piece.at + Vector3(-size.x / 2, Pallet.SIZE.y, -size.z / 2), size)), -1 if piece.risk >= 0.5 or piece.hurt else 0)
			return
		mark.fade()
		return
	if pallet == null:
		mark.fade()
		return
	var puts := _should_put(pallet)
	_places = puts
	var seen := -1 if puts else _crate_seen(pallet)
	if seen >= 0:
		var there: Dictionary = crate_hint.call(pallet, false, pallet.crates[seen])
		var wrong: bool = there.tone > 0
		var taken := take_count(pallet, pallet.crates[seen], there.get("left", 0))
		if taken > 1 and pallet.crates.slice(-taken).count(pallet.crates[seen]) == taken:
			mark.show_at(pallet.grip_frame(taken, false), -1 if wrong else 0)
			return
		mark.show_at((pallet.global_transform * pallet._place_of(seen)).translated_local(Vector3.UP * Goods.CRATE_SIZE.y / 2), -1 if wrong else 0)
		return
	var hint: Dictionary = crate_hint.call(pallet, puts)
	# Was richtig auf der eigenen Palette steht, soll niemand wieder wegnehmen.
	if hint.back and hint.tone == 0:
		mark.fade()
		return
	if hint.has("good"):
		mark.show_at(pallet.place_of(hint.good).translated_local(Vector3.UP * Goods.CRATE_SIZE.y / 2), -1)
		return
	var many := 1
	if pallet.stack == null:
		many = put_count(pallet) if puts else take_count(pallet, pallet.crates[-1], hint.get("left", 0))
	mark.show_at(pallet.grip_frame(maxi(many, 1), puts), hint.tone)


## Zielhilfe beim Einlagern: was es gerade bringt und wohin noch.
func _storing_prompt(slot: Dictionary) -> String:
	if not slot.pallet.fresh:
		return tr("F  Einlagern")
	var way := vehicle.offset_to(slot)
	if vehicle.fits_exactly(slot):
		return tr("F  Einlagern   ·   Punktlandung! %s") % Pallet.precise_bonus
	# Links und rechts so, wie man es gerade sieht: An der Ameise blickt man oft gegen die Gabel.
	var aside := (vehicle.global_basis * way).dot(Basis(Vector3.UP, rig.yaw).x)
	var where := "nach rechts" if aside > 0.0 else "nach links"
	if absf(way.z) > absf(way.x):
		where = "tiefer" if signf(way.z) == signf(vehicle.load_z) else "zurück"
	return tr("F  Einlagern   ·   %s   ·   Mitte: %d cm %s") % [Pallet.bonus, ceili(way.length() * 100.0), tr(where)]


## Fach der Ausbauwand, auf das man schaut, oder leer.
func aimed_upgrade() -> StringName:
	if vehicle or upgrade_wall == null or global_position.distance_to(upgrade_wall.global_position) > 5.0:
		return &""
	return upgrade_wall.aimed_at(_look(_gaze(), REACH))


## Steht man am Tisch des Leitstands und blickt darauf? Was man direkt anschaut, geht vor.
func at_desk() -> bool:
	if vehicle or not Hall.DESK_SPOT.has_point(Vector2(global_position.x, global_position.z)) or _gaze().x > -0.5:
		return false
	var hit := _look(_gaze(), REACH)
	return hit.is_empty() or not _usable(hit.collider)


func _gaze() -> Vector3:
	return -Basis.from_euler(Vector3(rig.pitch, rig.yaw, 0)).z


func _look(forward: Vector3, reach: float) -> Dictionary:
	var eye := global_position + Vector3.UP * eye_height()
	var query := PhysicsRayQueryParameters3D.create(eye, eye + forward * reach, Layers.SOLID, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query)


## Kiste am Boden, Fahrzeug oder Palette, auf die man schaut - sonst das nächste Fahrzeug oder die nächste Palette vor einem.
func find_target() -> Node3D:
	var forward := _gaze()
	var hit := _look(forward, REACH + longer_arm)
	if not hit.is_empty() and hit.collider is Vehicle and carried.is_empty():
		hit.collider = _load_in_view(hit)
	var clear := hit.is_empty() or not _usable(hit.collider)
	# Vor Ware, die man ansieht, muss die Kiste am Boden schon genau gemeint sein.
	var seen := Reach.looked_at(get_tree(), eye(), forward, _look_width() if clear else Assist.LOOK_WIDTH_EXACT, Assist.FLOOR_REACH, _usable)
	if seen and (clear or eye().distance_to(seen.grip_point()) < eye().distance_to(hit.position) + 0.3):
		return seen
	if not clear:
		return _ordered_beside(hit.collider, forward) if hit.collider is Pallet else hit.collider
	# Mit Ware in der Hand reicht es, ungefähr zu ihrer Palette zu schauen, auch wenn daneben andere Ware steht.
	var home := _home_in_view(forward, Assist.HOME_BESIDE if not hit.is_empty() and hit.collider is Pallet else Assist.HOME_ANGLE)
	if home and not hit.is_empty() and hit.collider is Pallet:
		return home
	var best: Node3D = null
	var best_score := NEAR
	var flat := Vector3(forward.x, 0, forward.z).normalized()
	var around := get_tree().get_nodes_in_group("vehicles")
	around.append_array(Pallet.near(get_tree(), global_position, NEAR + 1.0))
	around.append_array(_carried_pallets())
	around.append_array(get_tree().get_nodes_in_group("shards"))
	for node: Node3D in around:
		var offset := node.global_position - global_position
		if absf(offset.y) > 0.6 or not _usable(node):
			continue
		offset.y = 0.0
		var score := Reach.score(offset, flat)
		if score < best_score:
			best_score = score
			best = node
	if best is Shards:
		# Zwischen Scherben liegen oft ganze Packungen: Die sieht man zuerst, also kommen sie auch zuerst weg.
		for heap: Node3D in get_tree().get_nodes_in_group("lying"):
			var score := Reach.score((heap.global_position - global_position) * Vector3(1, 0, 1), flat) - Balance.HEAP_FIRST
			if score < best_score and _usable(heap):
				best_score = score
				best = heap
	return best if best else home


## Die Vorratspalette mit derselben Ware, zu der man mit der Einheit in der Hand ungefähr schaut, oder null.
func _home_in_view(forward: Vector3, widest: float) -> Pallet:
	return _pallet_in_view(forward, widest, _is_home) if carried else null


## Die Palette in Reichweite, die der Blickrichtung am nächsten liegt. Hinauf und hinunter darf man frei schauen: Ob sie voll
## oder fast leer ist, spielt keine Rolle. fits(Palette, Ware in der Hand): Kommt sie in Frage?
func _pallet_in_view(forward: Vector3, widest: float, fits: Callable) -> Pallet:
	var best: Pallet = null
	var least := widest
	for pallet: Pallet in Pallet.near(get_tree(), global_position, Assist.HOME_REACH + longer_arm):
		var way := pallet.global_position - global_position
		if absf(way.y) > 0.6 or Vector2(way.x, way.z).length() > Assist.HOME_REACH + longer_arm:
			continue
		var angle := absf(Vector2(forward.x, forward.z).angle_to(Vector2(way.x, way.z)))
		if angle < least and fits.call(pallet, carried.back()):
			least = angle
			best = pallet
	return best


## Vorrat, zu dem diese Ware gehört und auf dem noch Platz ist.
func _is_home(pallet: Pallet, good: StringName) -> bool:
	return pallet.stack == null and not pallet.is_reserve() and not pallet.is_full() and not _on_vehicle(pallet) and good in pallet.crates and _is_supply(pallet)


## Reine Ware, aus der noch niemand einen Auftrag packt.
func _is_supply(pallet: Pallet) -> bool:
	return pallet.begun < 0.0 and pallet.contents().size() == 1 and not crate_hint.call(pallet, true).get("own", false)


## Vorrat einer anderen Ware.
func _is_foreign(pallet: Pallet, good: StringName) -> bool:
	return pallet.crates and good not in pallet.crates and not pallet.is_reserve() and not _on_vehicle(pallet) and _is_supply(pallet)


## Mit Ware in der Hand vor der Palette einer anderen: die Palette, sonst null.
func wrong_pallet() -> Pallet:
	if carried.is_empty() or vehicle:
		return null
	var seen := _look(_gaze(), REACH + longer_arm).get("collider") as Pallet
	if seen:
		return seen if _is_foreign(seen, carried.back()) else null
	return _pallet_in_view(_gaze(), Assist.HOME_BESIDE, _is_foreign)


## Knapp daneben gezielt: Liegt gleich neben Ware, die niemand bestellt hat, die bestellte, ist die gemeint.
func _ordered_beside(pallet: Pallet, forward: Vector3) -> Pallet:
	if not Assist.aims() or pallet.stack or pallet.crates.is_empty() or _should_put(pallet) or crate_hint.call(pallet, false).tone >= 0:
		return pallet
	var side := forward.cross(Vector3.UP).normalized()
	for turn: Vector2 in Assist.BESIDE:
		var way := forward.rotated(Vector3.UP, turn.x * Assist.beside()).rotated(side, turn.y * Assist.beside())
		var other := _look(way, REACH + longer_arm).get("collider") as Pallet
		if other and other != pallet and other.stack == null and not other.crates.is_empty() and _usable(other) and not _should_put(other) \
				and crate_hint.call(other, false).tone > 0:
			return other
	return pallet


## Blickt man auf die Ladung eines Fahrzeugs, meint man die Ware, sonst das Fahrzeug. Volle Vorratspaletten fährt man nur.
func _load_in_view(hit: Dictionary) -> Object:
	var on: Vehicle = hit.collider
	if on.shape_owner_get_owner(on.shape_find_owner(hit.shape)) != on._load_shape:
		return on
	for pallet: Pallet in on.loads():
		if piece_in_view(pallet) if pallet.stack else _crate_seen(pallet) >= 0:
			return pallet
	return on


func _usable(node: Object) -> bool:
	if node is Vehicle:
		# In den Stapler des Einlagerers steigt niemand ein.
		return carried.is_empty() and (node as Vehicle).worker == null and (node as Vehicle).is_in_group("vehicles")
	if node is Shards:
		return true
	if node is Pallet:
		var pallet := node as Pallet
		# Reserve oben im Regal kommt nur als ganze Palette mit dem Stapler herunter.
		if pallet.is_reserve():
			return false
		return _should_put(pallet) or (not pallet.crates.is_empty() and carried.is_empty())
	if not (node is Node and (node as Node).is_in_group("lying")):
		return false
	return not tidy.is_full() if Tidy.is_broken(node) else carried.is_empty()


## Die oberste Kiste in der Hand, wenn der eigene Auftrag sie nicht mehr braucht, sonst leer.
func spare_crate() -> StringName:
	return carried.back() if not carried.is_empty() and spare_hint.call(carried.back()) else &""


## Auf den Auftrag oder zurück zu ihrer Ware. Fremde Ware auf einer Vorratspalette wäre ein Durcheinander.
func _should_put(pallet: Pallet) -> bool:
	if carried.is_empty() or pallet.is_full():
		return false
	var good: StringName = carried.back()
	if not pallet.accepts(good) and (Goods.is_pack(good) or pallet.is_sorted() or pallet.stack):
		return false
	return Stacker.takes(pallet, good) or pallet.crates.is_empty() or good in pallet.crates or _on_vehicle(pallet) or not _is_supply(pallet)


func _on_vehicle(pallet: Pallet) -> bool:
	return pallet.get_parent().get_parent() is Vehicle


## Paletten auf abgestellten Fahrzeugen: Kisten legt man direkt auf die Ameise.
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
	var shown := Goods.units(carried)
	while _carry_nodes.size() > shown.size():
		_carry_nodes.pop_back().queue_free()
	for i in shown.size():
		if i == _carry_nodes.size():
			var node := MeshInstance3D.new()
			add_child(node)
			_carry_nodes.append(node)
		_carry_nodes[i].mesh = Goods.unit_mesh(shown[i][0], shown[i][1])
	_through = 0.0
	var before := _carry_places
	if shown:
		_pose = HoldPose.of(carried)
		if before.is_empty():
			_high = _pose.height
	_carry_base = HoldPose.places(carried, _pose)
	if shown.is_empty():
		_turn = 0.0
		_turn_to = 0.0
		stacker.turned = false
	_carry_places = _turned_places(_turn)
	_settles.clear()
	for i in shown.size():
		var kept := i < before.size() and not Assist.calm()
		_settles.append((before[i].origin - _carry_places[i].origin).limit_length(0.5) if kept else Vector3.ZERO)
	_measure_grip()
	load_room.refill(_carry_places, _carry_meshes())


## Die Einheit, wie sie gerade liegt: Daran halten die Hände.
func _measure_grip() -> void:
	if carried.is_empty():
		_held_box = AABB()
		return
	_held_box = LoadRoom.around(_carry_places, _carry_meshes())
	_grip_half = _held_box.size.x / 2


func _is_free(at: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = crouching.standing()
	query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.95)
	query.collision_mask = Layers.SOLID
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func update_mouse() -> void:
	if capture_mouse:
		Input.mouse_mode = plan_view.mouse_mode()


## Leere Paletten gibt der Boden auch zu Fuß her, volle nicht.
func _push_pallets(walk: Vector3, delta: float) -> void:
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var pallet := hit.get_collider() as Pallet
		if pallet == null or hit.get_normal().y > 0.9 or Shoving.kilo(pallet) > Balance.PUSH_FOOT:
			continue
		var way := Vector3(-hit.get_normal().x, 0, -hit.get_normal().z).normalized()
		var force := way.dot(walk.limit_length(Balance.PUSH_FOOT_PACE))
		if force > 0.1:
			Shoving.shove(pallet, way * force * delta, hit.get_position(), [get_rid()])
		return
