extends TestCase
## Wie Mitarbeiter fahren: Rad und Deichsel schlagen erst ein, dann folgt das Gerät um seine Lastachse. Nichts springt, weder das
## Gelenk der Hand-Ameise noch Arme und Kopf der Figur.

const FREE := Vector3(0, 0, 7)
const BONES: Array[String] = ["L UpperArm", "R UpperArm", "L Forearm", "R Forearm", "L Hand", "R Hand", "Spine1", "Head"]

var _game: Game


func test_crew_drive_hand_jack_follows_its_joint() -> void:
	await _round(HandJack.new(), 24.0)


func test_crew_drive_jack_follows_its_wheel() -> void:
	await _round(PalletJack.new(), 14.0)


## Einmal um die Ecke und zurück; most: So weit (Grad) dreht sich ein Glied der Figur höchstens von Bild zu Bild.
func _round(vehicle: Vehicle, most: float) -> void:
	_game = add_scene("res://scenes/main.tscn")
	_game.weather._left = INF
	await physics_frames(10)
	_game._order_timer = 1000.0
	_game.player.crew = null
	_game.progress.owned[&"personal"] = 1
	for i in 600:
		await physics_frames(1)
		if _game.crew.grid().is_usable() and _game.crew._rooms.is_usable():
			break
	_game.orders.clear()
	_game.player.global_position = FREE + Vector3(11, 0, 4)
	var member := _game.crew.members()[0]
	member.position = FREE + Vector3(4, 0, 3)
	member.rest(member.position)
	_game.add_vehicle(vehicle, FREE + Vector3(5, 0, 4), 0.0)
	await physics_frames(5)
	var duty := Duty.new().mount(vehicle).drive(FREE + Vector3(0, 0, 3)).drive(FREE + Vector3(0, 0, -3)).dismount()
	member.give(duty)
	var skeleton: Skeleton3D = member.find_children("*", "Skeleton3D", true, false)[0]
	var poses := {}
	var jump := [0.0, ""]
	var look := func() -> void:
		for bone: String in BONES:
			var now := skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 " + bone)).basis.get_rotation_quaternion()
			if bone in poses:
				var by := rad_to_deg((poses[bone] as Quaternion).angle_to(now))
				if by > jump[0]:
					jump.assign([by, "%s bei Schritt %d" % [bone, duty.at]])
			poses[bone] = now
	skeleton.skeleton_updated.connect(look)
	var was := vehicle.transform
	var steer := vehicle.steer
	var rate := 0.0
	var jerk := 0.0
	var bent := 0.0
	var slips: Array[float] = []
	for i in 60 * 40:
		await get_tree().physics_frame
		if duty.is_over():
			break
		var now := vehicle.transform
		var axle := Vector3(0, 0, vehicle.axle_z)
		var yaw := angle_difference(was.basis.get_euler().y, now.basis.get_euler().y) * 60.0
		if absf(yaw) > 0.05:
			slips.append(absf(((now * axle - was * axle) * 60.0).dot(now.basis.x)))
		bent = maxf(bent, absf(vehicle.steer))
		var next := (vehicle.steer - steer) * 60.0
		jerk = maxf(jerk, absf(next - rate))
		rate = next
		steer = vehicle.steer
		was = now
	skeleton.skeleton_updated.disconnect(look)
	check(duty.reason == Duty.DONE, "Endet mit „%s“ bei Schritt %d" % [duty.reason, duty.at])
	check(rad_to_deg(bent) > 35.0, "Schlägt nur %.0f Grad ein" % rad_to_deg(bent))
	check(jerk < 0.6, "Lenkung springt: %.2f rad/s von einem Bild zum nächsten" % jerk)
	slips.sort()
	check(slips.size() > 60 and slips[slips.size() * 3 / 4] < 0.15, "Lastachse rutscht quer: %s m/s" % [slips[slips.size() * 3 / 4] if slips else NAN])
	check(jump[0] < most, "%s dreht sich in einem Bild um %.0f Grad" % [jump[1], jump[0]])
	print("    Drehsprung der Figur %.0f Grad (%s), Lenkung %.2f rad/s je Bild" % [jump[0], jump[1], jerk])
