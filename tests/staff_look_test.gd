extends TestCase
## Aussehen des Personals: Haltung, Hände, Blinzeln. Und die Hände am Lenkrad.

const FEET: Array[String] = ["Bip01 L Foot", "Bip01 R Foot"]
const HAND := "Bip01 L Hand"


func _avatar(habit: StringName) -> Avatar:
	var avatar := Avatar.new()
	avatar.outfit = Crew.outfit(1)
	add_child(avatar)
	avatar.stand(habit)
	return avatar


func _settle(avatar: Avatar, frames: int) -> void:
	for i in frames:
		avatar.update(null, 0.0, false, 0.0, false)
		await get_tree().process_frame


## Wo die Knochen im fertigen Bild stehen: Nur im Signal gilt die Pose samt Haltung.
func _pose(avatar: Avatar) -> Dictionary:
	var skeleton: Skeleton3D = avatar.find_children("*", "Skeleton3D", true, false)[0]
	var result := {}
	var note := func() -> void:
		for bone: String in FEET + ([HAND] as Array[String]):
			result[bone] = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin
	skeleton.skeleton_updated.connect(note)
	await _settle(avatar, 3)
	skeleton.skeleton_updated.disconnect(note)
	return result


func test_habits_move_hands_but_not_feet() -> void:
	var plain := _avatar(&"")
	await _settle(plain, 90)
	var usual := await _pose(plain)
	plain.queue_free()
	for habit: StringName in WorkerStance.HANDS:
		var avatar := _avatar(habit)
		await _settle(avatar, 90)
		var pose := await _pose(avatar)
		check((pose[HAND] as Vector3).distance_to(usual[HAND]) > 0.08, "%s: Hand bleibt hängen" % habit)
		for foot in FEET:
			check(absf(pose[foot].y - usual[foot].y) < 0.06, "%s: %s steht nicht am Boden" % [habit, foot])
		avatar.queue_free()


func test_every_crew_habit_exists() -> void:
	for i in Crew.LOOKS.size():
		var habit: StringName = Crew.outfit(i).get("habit", &"")
		check(habit == &"" or habit in WorkerStance.HANDS or habit in WorkerStance.ONE_SIDED, "Unbekannte Haltung %s" % habit)


func test_hands_follow_the_wheel_only_so_far() -> void:
	var car := Scrubber.new()
	add_child(car)
	car._hold_wheel(car._wheel, 38.0, 0.0, 0.163, 0.022, 0.2)
	var straight := car.hands[1].position
	car._hold_wheel(car._wheel, 38.0, 5.0, 0.163, 0.022, 0.2)
	var far := car.hands[1].position
	car._hold_wheel(car._wheel, 38.0, Vehicle.WHEEL_FOLLOW, 0.163, 0.022, 0.2)
	check(far.is_equal_approx(car.hands[1].position), "Hand dreht über den Anschlag hinaus")
	check(far.distance_to(straight) > 0.03 and far.distance_to(straight) < 0.09, "Hand folgt dem Rad nicht maßvoll")
	car.queue_free()


func test_players_differ_in_more_than_one_color() -> void:
	for i in PlayerLook.LOOKS.size():
		var mine := PlayerLook.of(i)
		check(_apart(mine.vest, mine.helmet) > 0.3, "Spieler %d: Helm wie Weste" % i)
		check(absf(mine.ink.get_luminance() - mine.vest.get_luminance()) > 0.2, "Spieler %d: Nummer kaum lesbar" % i)
		for j in i:
			check(_apart(mine.vest, PlayerLook.of(j).vest) > 0.3, "Westen %d und %d gleich" % [i, j])


func test_a_marked_player_keeps_the_look_after_equipping() -> void:
	var avatar := Avatar.new()
	add_child(avatar)
	avatar.equip(0, 0, 1)
	avatar.mark_player(1)
	check(avatar._body_look.get_shader_parameter("vest") == PlayerLook.of(1).vest, "Weste hat nicht die Spielerfarbe")
	check(avatar._helmet_look.get_shader_parameter("badge") == 2, "Helm ohne Nummer")


func test_far_vehicles_are_one_mesh_per_part() -> void:
	var truck := Scrubber.new()
	add_child(truck)
	var hull := 0
	for node: MeshInstance3D in truck.find_children("Far", "MeshInstance3D", true, false):
		check(node.mesh.get_surface_count() == 1, "Fernnetz mit mehreren Flächen")
		check(is_equal_approx(node.visibility_range_begin, (node.get_parent() as MeshInstance3D).visibility_range_end), "Lücke zwischen nah und fern")
		hull += (node.get_parent() as MeshInstance3D).mesh.get_surface_count()
	check(hull > 20, "Fernansicht spart kaum etwas: %d" % hull)


func _apart(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


## Fängt mitten im Spiel jemand mit Glatze an, ist sein Schädel schon beim Laden geglättet.
func test_bald_heads_are_ready_after_loading() -> void:
	Avatar.warm_up(range(Crew.LOOKS.size()).map(Crew.outfit))
	var ready := HeadShape._domes.size()
	check(ready > 0, "Beim Laden wird kein Schädel geglättet")
	for small: bool in Looks.HEADS:
		for i in Looks.HEADS[small].size():
			# Diese lassen sich nicht rasieren.
			if Looks.HEADS[small][i] in Looks.FULL_HAIR:
				continue
			for hairdo: StringName in [&"rasiert", &"irokese"]:
				var avatar := Avatar.new()
				add_child(avatar)
				avatar.wear({"look": {&"body": 2 if small else 0, &"head": i, &"hairdo": HairStyles.LIST.find(hairdo), &"bare": 1, &"jaw": 2, &"ears": 7}})
				avatar.queue_free()
	check(HeadShape._domes.size() == ready, "Ein Schädel wird erst mitten im Spiel geglättet")
