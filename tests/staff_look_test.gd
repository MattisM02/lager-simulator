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
	var jack := PalletJack.new()
	add_child(jack)
	var straight := jack.hands[1].position
	jack._hold_wheel(jack._wheel, 38.0, 5.0, 0.163, 0.022, 0.2)
	var far := jack.hands[1].position
	jack._hold_wheel(jack._wheel, 38.0, Vehicle.WHEEL_FOLLOW, 0.163, 0.022, 0.2)
	check(far.is_equal_approx(jack.hands[1].position), "Hand dreht über den Anschlag hinaus")
	check(far.distance_to(straight) > 0.03 and far.distance_to(straight) < 0.09, "Hand folgt dem Rad nicht maßvoll")
	jack.queue_free()
