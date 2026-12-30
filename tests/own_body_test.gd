extends TestCase
## Ich-Sicht am Steuer: Der eigene Körper bleibt unten im Bild. Er gerät nie vor die Augen, und nichts an ihm steht ab.

const FREE := Vector3(0, 0.02, 8)
## So hoch (Grad unter der Waagerechten) dürfen Rumpf, Hals und Schultern im Bild höchstens reichen.
const HIGHEST := -25.0
## Die Oberarme greifen nach vorn: In der Kurve auf dem Rad kommen sie bis -21.
const ARMS_HIGHEST := -15.0
## Kein Punkt liegt weiter als eine Armlänge von dem Knochen, dem er vor allem gehört.
const ARM := 0.7
## So stark (m/s) darf sich das Tempo des Auges beim Umsehen von Bild zu Bild ändern, bei 60 Bildern wie in der CI. Starr an der Maus waren es bis 1,9.
const SOFT := 0.5
const TORSO := ["Bip01 Spine", "Bip01 Spine1", "Bip01 Spine2", "Bip01 Neck", "Bip01 Head", "Bip01 L Clavicle", "Bip01 R Clavicle"]
const ARMS := ["Bip01 L UpperArm", "Bip01 R UpperArm"]
## Lenken und Fahren, dann Blick: Richtung und Neigung.
const DRIVES := [[KEY_W, KEY_A], [KEY_W, KEY_D], [KEY_S, KEY_A], [KEY_W]]
const LOOKS: Array[Vector2] = [Vector2(0, 0), Vector2(0.4, -0.35), Vector2(-0.4, -0.35), Vector2(0.3, 0.2), Vector2(-0.3, 0.2), Vector2(1.3, 0),
		Vector2(-1.3, 0), Vector2(PI / 2, 0), Vector2(-PI / 2, 0), Vector2(2.8, -0.1), Vector2(0, -1.1), Vector2(0, -1.53)]

var _game: Game
var _player: Player
## Je Fläche: Punkte, Knochen, Gewichte, Hautbindung, Dreiecke des Rumpfs
var _pieces: Array[Dictionary] = []


func test_own_body_stays_low_on_the_jack() -> void:
	await _start()
	await _ride(_vehicle("Ameise"))


func test_own_body_stays_low_on_bt_and_twin_jack() -> void:
	await _start()
	for made: Vehicle in [LongJack.new(), TwinJack.new()]:
		await _ride(_game.add_vehicle(made, FREE + Vector3(6, 0, 0), 0.0))


func test_own_body_stays_low_on_the_forklift() -> void:
	await _start()
	_game.lend_forklift()
	await _ride(_vehicle("Gabelstapler"))


func test_own_body_stays_low_on_the_others() -> void:
	await _start()
	for title: String in ["Hand-Ameise", "Scheuersaugmaschine", "Fahrrad"]:
		await _ride(_vehicle(title))


func test_own_body_stays_low_as_the_widest() -> void:
	await _start()
	await _ride_as(Matze.LOOK.duplicate())


func test_own_body_stays_low_as_the_slimmest() -> void:
	await _start()
	await _ride_as(_look("f101", {"girth": -0.012, "bulk": -0.004}))


func test_own_body_stays_low_as_a_slim_man() -> void:
	await _start()
	await _ride_as(_look("m107", {"girth": -0.012, "bulk": -0.004}))


func test_own_body_stays_low_with_belly_and_thick_jacket() -> void:
	await _start()
	await _ride_as(_look("m108", {"girth": 0.06, "bulk": 0.016}))


## Wer mit einer Kiste vor dem Bauch nach unten schaut, hält sie weiter fest.
func test_hands_stay_on_the_crate_when_looking_down() -> void:
	await _start()
	for outfit: Dictionary in [{}, Matze.LOOK.duplicate(), _look("f101", {"girth": -0.012, "bulk": -0.004})]:
		if outfit:
			_wear(outfit)
		_player.rig.zoom = 0.0
		_player.rig.zoom_target = 0.0
		_player.global_position = FREE
		_player.carry([&"aepfel"] as Array[StringName])
		var level := 0.0
		for pitch: float in [0.0, -0.6, -1.1, -1.53]:
			_player.rig.pitch = pitch
			await physics_frames(50)
			await _player._avatar._rig.modification_processed
			var skeleton: Skeleton3D = _player._avatar._rig.get_skeleton()
			var off := 0.0
			for i in 2:
				var hand := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 %s Hand" % ["L", "R"][i])).origin
				off = maxf(off, hand.distance_to(_player._avatar._carry_hands[i].global_position))
			if pitch == 0.0:
				level = off
			print("    Hände an der Kiste, %s, Blick %.2f: %.3f m" % [outfit.get("body", "Spielfigur"), pitch, off])
			check(off < minf(level + 0.02, 0.11), "%s, Blick %.2f: Hände %.2f m von der Kiste, geradeaus %.2f m" % [outfit.get("body", "Spielfigur"), pitch, off, level])
		_player.carry([] as Array[StringName])
		await physics_frames(10)


## Der Kaffeebecher bleibt weg, solange beide Hände am Steuer oder an der Ware sind.
func test_mug_is_put_away_at_the_wheel() -> void:
	await _start()
	_wear(Matze.LOOK.duplicate())
	var mug := _player._avatar._mug
	_player.global_position = FREE
	await physics_frames(5)
	check(mug != null and mug.visible, "zu Fuß kein Becher")
	for title: String in ["Ameise", "Hand-Ameise"]:
		_place(_vehicle(title))
		_player.enter(_vehicle(title))
		await physics_frames(5)
		check(not mug.visible, "%s: Becher in der Hand am Griff" % title)
		_player.leave()
		await physics_frames(5)
		check(mug.visible, "%s: Becher nach dem Absteigen weg" % title)
	_player.carry([&"aepfel"] as Array[StringName])
	await physics_frames(5)
	check(not mug.visible, "Becher in der Hand an der Kiste")


## Umsehen in einem Zug: Das Auge wandert dabei, aber nie mit einem Ruck.
func test_looking_around_moves_the_eye_softly() -> void:
	await _start()
	_game.lend_forklift()
	var bt := _game.add_vehicle(LongJack.new(), FREE + Vector3(6, 0, 0), 0.0)
	for vehicle: Vehicle in [_vehicle("Ameise"), bt, _vehicle("Gabelstapler"), _vehicle("Scheuersaugmaschine"), _vehicle("Fahrrad")]:
		_place(vehicle)
		_player.enter(vehicle)
		_player.rig.zoom = 0.0
		_player.rig.zoom_target = 0.0
		_player.rig.yaw = 0.0
		_player.rig.pitch = 0.0
		await physics_frames(70)
		var before := vehicle.to_local(_player.rig.camera.global_position)
		var pace := Vector3.ZERO
		var fastest := 0.0
		var jerk := 0.0
		var jerk_at := 0.0
		# 90 Grad in einer halben Sekunde, zur Seite, zurück, nach unten und wieder hoch.
		for i in 240:
			var part := i % 60
			var turned := minf(part / 30.0, 1.0)
			match i / 60:
				0: _player.rig.yaw = turned * PI / 2.0
				1: _player.rig.yaw = (1.0 - turned) * PI / 2.0
				2: _player.rig.pitch = -turned * 1.53
				3: _player.rig.pitch = -(1.0 - turned) * 1.53
			await get_tree().process_frame
			var now := vehicle.to_local(_player.rig.camera.global_position)
			var step := (now - before) * 60.0
			before = now
			if i > 1:
				fastest = maxf(fastest, step.length())
				if (step - pace).length() > jerk:
					jerk = (step - pace).length()
					jerk_at = i
			pace = step
		print("    Auge auf %s: höchstens %.2f m/s, Sprung %.2f m/s bei Bild %d" % [vehicle.title, fastest, jerk, jerk_at])
		check(jerk < SOFT, "%s: Das Auge springt beim Umsehen um %.2f m/s in einem Bild (Bild %d)" % [vehicle.title, jerk, jerk_at])
		_player.leave()
		vehicle.global_position = Vector3(18, 0, 6)
		await physics_frames(3)


func _look(body: String, build: Dictionary) -> Dictionary:
	for i in Crew.LOOKS.size():
		if Crew.outfit(i).body == body:
			return Crew.outfit(i).merged(build, true)
	check(false, "niemand mit Körper %s" % body)
	return Matze.LOOK.duplicate()


func _ride_as(outfit: Dictionary) -> void:
	_wear(outfit)
	await _ride(_vehicle("Ameise"), outfit)


func _wear(outfit: Dictionary) -> void:
	_player._avatar.hide()
	var avatar := Avatar.new()
	avatar.outfit = outfit
	_player.add_child(avatar)
	_player._avatar = avatar


func _ride(vehicle: Vehicle, outfit := {}) -> void:
	check(vehicle != null, "Fahrzeug fehlt")
	if vehicle == null:
		return
	_place(vehicle)
	_player.enter(vehicle)
	_player.rig.zoom = 0.0
	_player.rig.zoom_target = 0.0
	await physics_frames(70)
	check(_player.rig.is_first_person(), "%s: nicht in der Ich-Sicht" % vehicle.title)
	_collect(outfit)
	check(not _pieces.is_empty(), "%s: kein Körper gefunden" % vehicle.title)
	var name_here: String = vehicle.title + (" als %s, Bauch %s" % [outfit.body, outfit.girth] if outfit else "")
	for keys: Array in DRIVES:
		_place(vehicle)
		for key: Key in keys:
			_send(key, true)
		await physics_frames(30)
		for view in LOOKS:
			if vehicle.global_position.distance_to(FREE) > 5.0:
				vehicle.global_position = FREE
				vehicle.reset_physics_interpolation()
			# Nach Zeit, nicht nach Bildern: Erst dann ruht auch das Auge, gleich wie schnell das Spiel läuft.
			var left := 0.6
			while left > 0.0:
				left -= get_process_delta_time()
				_player.rig.yaw = lerpf(_player.rig.yaw, view.x, 0.3)
				_player.rig.pitch = lerpf(_player.rig.pitch, view.y, 0.3)
				await get_tree().process_frame
			await _player._avatar._rig.modification_processed
			var seen := _seen()
			check(seen.high < HIGHEST, "%s, Tasten %s, Blick %s: %s reicht bis %.0f Grad" % [name_here, keys, view, seen.who, seen.high])
			check(seen.arms < ARMS_HIGHEST, "%s, Tasten %s, Blick %s: Oberarm reicht bis %.0f Grad" % [name_here, keys, view, seen.arms])
			check(seen.far < ARM, "%s, Tasten %s, Blick %s: Punkt %.2f m von %s" % [name_here, keys, view, seen.far, seen.far_who])
		for key: Key in keys:
			_send(key, false)
	_player.leave()
	vehicle.global_position = Vector3(18, 0, 6)
	await physics_frames(3)


func _collect(outfit: Dictionary) -> void:
	_pieces.clear()
	for piece: MeshInstance3D in _player._avatar.find_children("*", "MeshInstance3D", true, false):
		if piece.skin == null:
			continue
		var skeleton: Skeleton3D = piece.get_node(piece.skeleton)
		var names: Array[String] = []
		var numbers: Array[int] = []
		for bind in piece.skin.get_bind_count():
			var bone := piece.skin.get_bind_bone(bind)
			if bone < 0:
				bone = skeleton.find_bone(piece.skin.get_bind_name(bind))
			numbers.append(bone)
			names.append(skeleton.get_bone_name(bone))
		for surface in piece.mesh.get_surface_count():
			var arrays := piece.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var many := bones.size() / points.size()
			var owners := PackedInt32Array()
			var heads := PackedFloat32Array()
			for i in points.size():
				var top := i * many
				var head := 0.0
				for k in range(i * many, i * many + many):
					if weights[k] > weights[top]:
						top = k
					if names[bones[k]] == "Bip01 Head":
						head += weights[k]
				owners.append(bones[top])
				heads.append(head)
				# Wie im Shader der Kleidung: Bauch und dicker Stoff.
				var at := points[i]
				var belly := exp(-pow((at.z - 1.06) / 0.17, 2.0))
				if absf(at.x) < 0.3:
					points[i] += Vector3(at.x, 0.0, 0.02 - at.y).normalized() * outfit.get("girth", 0.0) * belly
				if at.z < 1.47:
					points[i] += normals[i] * outfit.get("bulk", 0.0)
			var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var torso := PackedInt32Array()
			for t in range(0, corners.size(), 3):
				var three := corners.slice(t, t + 3)
				# Was ganz am Kopf hängt, ist innen nur ein Punkt.
				if heads[three[0]] + heads[three[1]] + heads[three[2]] > 2.97:
					continue
				var parts := [names[owners[three[0]]], names[owners[three[1]]], names[owners[three[2]]]]
				if parts.any(func(part: String) -> bool: return part in TORSO or part in ARMS):
					torso.append_array(three)
			_pieces.append({"piece": piece, "skeleton": skeleton, "points": points, "bones": bones, "weights": weights, "many": many,
					"names": names, "numbers": numbers, "owners": owners, "torso": torso})


## high und arms: wie hoch (Grad gegen die Waagerechte) Rumpf und Oberarme im Bild reichen, far: der größte Abstand eines Punkts zu seinem Knochen.
func _seen() -> Dictionary:
	var result := {"high": -90.0, "who": "nichts", "arms": -90.0, "far": 0.0, "far_who": ""}
	var camera := get_viewport().get_camera_3d()
	var view := camera.global_transform
	var tall := tan(deg_to_rad(camera.fov) / 2.0)
	for data in _pieces:
		var piece: MeshInstance3D = data.piece
		if not piece.is_visible_in_tree():
			continue
		var skeleton: Skeleton3D = data.skeleton
		var to_eye := view.affine_inverse() * skeleton.get_global_transform_interpolated()
		var poses: Array[Transform3D] = []
		var origins := PackedVector3Array()
		for bind: int in data.numbers.size():
			var bone := to_eye * skeleton.get_bone_global_pose(data.numbers[bind])
			origins.append(bone.origin)
			poses.append(bone * piece.skin.get_bind_pose(bind))
		var points: PackedVector3Array = data.points
		var bones: PackedInt32Array = data.bones
		var weights: PackedFloat32Array = data.weights
		var many: int = data.many
		var at := PackedVector3Array()
		at.resize(points.size())
		for i in points.size():
			var sum := Vector3.ZERO
			for k in range(i * many, i * many + many):
				if weights[k] > 0.0:
					sum += poses[bones[k]] * points[i] * weights[k]
			at[i] = sum
			var away := sum.distance_to(origins[data.owners[i]])
			if away > result.far or is_nan(away):
				result.far = away
				result.far_who = data.names[data.owners[i]]
		var torso: PackedInt32Array = data.torso
		for t in range(0, torso.size(), 3):
			var shown := PackedVector3Array()
			for k in 3:
				var here := at[torso[t + k]]
				var next := at[torso[t + (k + 1) % 3]]
				if here.z < -camera.near:
					shown.append(here)
				if (here.z < -camera.near) != (next.z < -camera.near):
					shown.append(here.lerp(next, (-camera.near - here.z) / (next.z - here.z)))
			# Was auch nur mit einer Ecke am Rumpf hängt, zählt zum Rumpf.
			var arm := range(3).all(func(k: int) -> bool: return data.names[data.owners[torso[t + k]]] not in TORSO)
			for here in shown:
				if absf(here.y) > -here.z * tall or absf(here.x) > -here.z * tall * 16.0 / 9.0:
					continue
				var high := rad_to_deg(asin(clampf((view.basis * here).normalized().y, -1.0, 1.0)))
				if arm:
					result.arms = maxf(result.arms, high)
				elif high > result.high:
					result.high = high
					result.who = data.names[data.owners[torso[t]]]
	return result


func _place(vehicle: Vehicle) -> void:
	vehicle.speed = 0.0
	vehicle.global_position = FREE
	vehicle.rotation = Vector3.ZERO
	vehicle.reset_physics_interpolation()


func _vehicle(title: String) -> Vehicle:
	for vehicle: Vehicle in get_tree().get_nodes_in_group("vehicles"):
		if vehicle.title == title:
			return vehicle
	var made: Vehicle = {"Hand-Ameise": HandJack, "Scheuersaugmaschine": Scrubber, "Fahrrad": Bicycle}[title].new() if title in ["Hand-Ameise",
			"Scheuersaugmaschine", "Fahrrad"] else null
	return _game.add_vehicle(made, FREE + Vector3(6, 0, 0), 0.0) if made else null


func _start() -> void:
	_game = add_scene("res://scenes/main.tscn")
	_player = _game.get_node("Player")
	await physics_frames(10)
	_game._order_timer = 1000.0
	_player.crew = null


func _send(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = down
	Input.parse_input_event(event)
