extends TestCase
## Keni auf der Bank vor dem Eingang: Er nickt zurück, lässt sich nicht schieben und versperrt niemandem den Weg.

var _game: Game
var _player: Player
var _keni: Keni


func test_keni_nods_when_greeted() -> void:
	await _open()
	await _stand(_keni.global_position + Vector3(-0.3, 0.02, -1.5))
	_look_at(_keni.to_global(_keni.spot))
	check(_game.day.offer() == "E  Keni", "Hinweis: „%s“" % _game.day.offer())
	_player.interact()
	check(_player._avatar.is_greeting(), "Der Spieler hebt die Hand nicht")
	await _until(_keni.is_nodding)
	check(_keni.is_nodding() and _keni.count == 1, "Keni nickt nicht")
	_player.interact()
	check(_keni.count == 1, "Man kann ihn mitten im Gruß noch einmal grüßen")
	await _until(func() -> bool: return _keni._greeting <= 0.0)
	# Beim Gast kommt der Gruß eines anderen nur als Zahl an.
	Usable.follow(get_tree(), {&"keni": 2})
	await _until(_keni.is_nodding)
	check(_keni.is_nodding(), "Beim Gast nickt er nicht")


func test_keni_stays_where_he_sits() -> void:
	await _open()
	var before := _keni._avatar.global_position
	await _stand(_keni.global_position + Vector3(0, 0.02, -1.6))
	_player.rig.yaw = PI
	await _walk(1.5)
	check(_keni._avatar.global_position == before, "Keni rutscht")
	check(_player.global_position.z < _keni.global_position.z - 0.6, "Man läuft in ihn hinein: %s" % _keni.to_local(_player.global_position))
	check(_player.global_position.y < 0.2, "Man klettert auf ihn: %s" % _player.global_position)


func test_keni_keeps_his_elbow_on_the_backrest() -> void:
	await _open()
	await _stand(_keni.global_position + Vector3(-0.3, 0.02, -1.5))
	await _until(func() -> bool: return _keni._avatar.visible)
	var rig := _keni._avatar._rig
	var skeleton := rig.get_skeleton()
	var off := [0.0, 0.0, 0]
	rig.modification_processed.connect(func() -> void:
		var elbow := skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 L Forearm")).origin
		var hand := skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 L Hand")).origin
		var way := (hand - elbow).normalized()
		off[0] = maxf(off[0], elbow.distance_to(Vector3(-Keni.ELBOW.x, Keni.ELBOW.y, -Keni.ELBOW.z)))
		off[1] = maxf(off[1], absf(rad_to_deg(asin(-way.y)) - 30.0))
		off[2] += 1)
	_keni.use(_player)
	await physics_frames(150)
	check(off[2] > 50 and off[0] < 0.005, "Der Ellbogen wandert um %.3f m (%d Bilder)" % [off[0], off[2]])
	check(off[1] < 4.0, "Der Unterarm hängt %.0f Grad daneben" % off[1])


func test_keni_ashtray_stands_clear_of_everything() -> void:
	await _open()
	var stand: MeshInstance3D = _keni.get_node("Ashtray")
	var box := stand.global_transform * stand.get_aabb()
	check(box.size.x < Keni.ASHTRAY_SIZE.x * 2 + 0.01 and box.size.z < Keni.ASHTRAY_SIZE.x * 2 + 0.01, "Kippen ragen heraus: %s" % box.size)
	var around := box.grow(0.05)
	var seen := 0
	# Jedes Dreieck von Bank, Geländer, Wand und allem anderen am Eingang, nur nicht der Boden darunter
	for other: MeshInstance3D in _game.entrance.find_children("*", "MeshInstance3D", true, false):
		if other == stand or other.mesh == null or _keni._avatar.is_ancestor_of(other) or not (other.global_transform * other.get_aabb()).intersects(around):
			continue
		seen += 1
		var faces := other.mesh.get_faces()
		for i in range(0, faces.size(), 3):
			var part := AABB(other.global_transform * faces[i], Vector3.ZERO)
			part = part.expand(other.global_transform * faces[i + 1]).expand(other.global_transform * faces[i + 2])
			if part.end.y > 0.02 and part.intersects(around):
				check(false, "Zu dicht am Aschenbecher: %s bei %s" % [other.name, part])
				break
	check(seen > 0, "Nichts in der Nähe geprüft")
	# Fest für Spieler und getragene Kisten
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = BoxShape3D.new()
	(query.shape as BoxShape3D).size = Vector3(0.05, 0.05, 0.05)
	query.collision_mask = Layers.WORLD
	for high: float in [0.1, 0.5, 0.88]:
		query.transform = Transform3D(Basis.IDENTITY, _keni.to_global(Keni.ASHTRAY + Vector3(0, high, 0.12)))
		check(not _player.get_world_3d().direct_space_state.intersect_shape(query).is_empty(), "Der Aschenbecher ist bei %.2f m durchlässig" % high)


func test_keni_never_touches_the_ashtray() -> void:
	await _open()
	await _stand(_keni.global_position + Vector3(-0.3, 0.02, -1.5))
	await _until(func() -> bool: return _keni._avatar.visible)
	var rig := _keni._avatar._rig
	var skeleton := rig.get_skeleton()
	var bones: Array[int] = []
	for bone in skeleton.get_bone_count():
		var title := skeleton.get_bone_name(bone)
		if title.contains(" R ") and ["Forearm", "Hand", "Finger", "Calf", "Foot", "Toe"].any(func(part: String) -> bool: return title.contains(part)):
			bones.append(bone)
	var closest := [INF, 0, INF]
	rig.modification_processed.connect(func() -> void:
		var points: Array[Vector3] = [_keni._smoke.global_position]
		for bone in bones:
			points.append(skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin)
		for at in points:
			var away := _keni.to_local(at) - Keni.ASHTRAY
			if away.y < Keni.ASHTRAY_SIZE.y + 0.06:
				closest[0] = minf(closest[0], Vector2(away.x, away.z).length() - Keni.ASHTRAY_SIZE.x)
		closest[1] += 1
		closest[2] = minf(closest[2], (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 R Hand")).origin).distance_to(_keni.to_global(_keni._breath.position))))
	# Ein ganzer Zug: hoch, ziehen, wieder herunter
	_keni._next = 0.0
	await physics_frames(260)
	check(closest[1] > 100 and closest[2] < 0.3, "Kein ganzer Zug: %s" % [closest])
	# Knochen liegen bis zu 5 cm unter der Haut.
	check(closest[0] > 0.1, "Kenis Arm oder Bein kommt dem Aschenbecher bis auf %.2f m nahe" % closest[0])
	print("Abstand Arm/Bein zum Aschenbecher: %.2f m" % closest[0])


func test_keni_leaves_the_way_to_the_door_free() -> void:
	await _open()
	check(Entrance.LANDING.get_area() > 8.5 and Entrance.LANDING.get_area() < 10.0, "Podest: %.1f m²" % Entrance.LANDING.get_area())
	# Breit wie zwei Leute, vom Fuß der Treppe bis vor die Tür
	for side: float in [-0.45, 0.0, 0.45]:
		await _stand(Vector3(Entrance.STEPS_END - 0.8, Entrance.PARKING_Y + 0.05, Entrance.FRONT_DOOR + side))
		_player.rig.yaw = -PI / 2
		await _walk(3.5)
		check(_player.global_position.x > Entrance.LANDING.end.x - 0.6 and absf(_player.global_position.y) < 0.2,
				"Spur %.2f: Man bleibt hängen bei %s" % [side, _player.global_position])
	# Von der Bank führt der Weg zum Auto über die Stufen, nicht durchs Geländer.
	var at := _keni.global_position + Vector3(-1.2, 0, -0.6)
	var steps := 0
	while at.distance_to(Entrance.CAR_SPOT) > 0.3 and steps < 8:
		var next := Entrance.route(at, Entrance.CAR_SPOT)
		check(not (at.y > -0.5 and next.y < -0.5) or absf(at.z - Entrance.FRONT_DOOR) < 0.6, "Vom Podest geht es quer hinunter: %s nach %s" % [at, next])
		at = next
		steps += 1
	check(steps < 8, "Vom Podest findet man nicht zum Auto")


func _open() -> void:
	_game = add_scene("res://scenes/main.tscn")
	_player = _game.get_node("Player")
	await physics_frames(5)
	_keni = _game.entrance.get_node("Keni")
	_keni._next = 999.0


func _stand(at: Vector3) -> void:
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	await physics_frames(5)


func _look_at(at: Vector3) -> void:
	var way := at - _player.eye()
	_player.rig.yaw = atan2(-way.x, -way.z)
	_player.rig.pitch = atan2(way.y, Vector2(way.x, way.z).length())


func _walk(seconds: float) -> void:
	Input.action_press("move_forward")
	await physics_frames(roundi(seconds * 60))
	Input.action_release("move_forward")
	await physics_frames(3)


func _until(done: Callable) -> void:
	for i in 400:
		if done.call():
			return
		await physics_frames(1)
