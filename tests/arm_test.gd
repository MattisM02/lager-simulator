extends TestCase
## Der Arm an der Deichsel bleibt ruhig: Der Ellbogen zeigt nach außen hinten, klappt nie nach innen oder ganz durch, und die
## Hand bleibt am Griff. Gemessen je Bild bei 30, 60 und 144 Bildern je Sekunde.

const FREE := Vector3(0, 0, 7)
## Blickrichtung, Dauer (s), rennt: losgehen, in die Kurve, zurück, stehen, rennend herum, stehen.
const WAY := [[0.0, 1.4, false], [1.5, 1.6, false], [0.0, 1.6, false], [0.0, 0.3, null], [-1.4, 1.0, true], [-2.8, 1.8, true], [-2.8, 0.4, null]]

var _game: Game
var _skeleton: Skeleton3D
var _rig: WorkerRig
var _jack: HandJack
var _rate := 60.0
var _before := {}
## Je Hand: größte Drehung des Ellbogens um den Arm (Grad je s), sein größtes Tempo (m/s), wie weit außen er mindestens bleibt
## (m), kleinste Beuge (Grad), wie weit die Hand am Griff wandert (m), Bilder am Griff, Richtungswechsel.
var _found := {}


func test_handjack_arm_stays_calm_at_30() -> void:
	await _pull(30)


func test_handjack_arm_stays_calm_at_60() -> void:
	await _pull(60)


func test_handjack_arm_stays_calm_at_144() -> void:
	await _pull(144)


func test_handjack_arm_of_the_staff_stays_calm() -> void:
	await _start()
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
	_jack = _game.add_vehicle(HandJack.new(), FREE + Vector3(5, 0, 4), 0.0)
	await physics_frames(5)
	member.give(Duty.new().mount(_jack).drive(FREE + Vector3(0, 0, 3)).drive(FREE + Vector3(0, 0, -3)).dismount())
	_watch(member)
	for i in 1500:
		await physics_frames(1)
		if member.duty == null or member.duty.is_done():
			break
	_judge("Personal")


func clean_up() -> void:
	Engine.time_scale = 1.0
	await super()


func _start() -> void:
	_game = add_scene("res://scenes/main.tscn")
	_found.clear()
	_before.clear()
	_rate = 60.0
	_game.weather._left = INF
	await physics_frames(10)


func _pull(rate: int) -> void:
	await _start()
	var player := _game.player
	_jack = _game.add_vehicle(HandJack.new(), FREE, 0.0)
	player.global_position = FREE + Vector3(0.6, 0, -1.8)
	player.rig.zoom = 0.2
	player.rig.zoom_target = 0.2
	player.rig.yaw = 0.0
	player.enter(_jack)
	await physics_frames(60)
	_rate = rate
	_watch(player)
	# Der Testlauf zeichnet fest 60 Bilder. Läuft die Zeit schneller oder langsamer, dauert jedes Bild so lange wie bei rate.
	Engine.time_scale = 60.0 / rate
	for leg: Array in WAY:
		if leg[2] != null:
			Input.action_press("move_forward")
		if leg[2]:
			Input.action_press("sprint")
		for i in roundi(float(leg[1]) * rate):
			player.rig.yaw = lerp_angle(player.rig.yaw, leg[0], 1.0 - pow(0.95, 60.0 / rate))
			await physics_frames(1)
		Input.action_release("move_forward")
		Input.action_release("sprint")
	Engine.time_scale = 1.0
	_judge("%d Bilder" % rate)


func _watch(person: Node) -> void:
	_skeleton = person.find_children("*", "Skeleton3D", true, false)[0]
	_rig = _skeleton.find_children("*", "WorkerRig", true, false)[0]
	_skeleton.skeleton_updated.connect(_look)


func _look() -> void:
	if _rig._arm_step == 0.0:
		# Dasselbe Bild wird noch einmal gerechnet. Gezeichnet wird erst das Ergebnis danach.
		return
	for i in 2:
		var side := "L" if i == 0 else "R"
		if _rig._weights[i] < 1.0 or _jack.hands.size() < 2 or _jack.hands[i] == null or _jack._to_fork:
			_before.erase(side)
			continue
		var out := 1.0 if i == 0 else -1.0
		var shoulder := _skeleton.get_bone_global_pose(_skeleton.find_bone("Bip01 %s UpperArm" % side)).origin
		var elbow := _skeleton.get_bone_global_pose(_skeleton.find_bone("Bip01 %s Forearm" % side)).origin
		var hand := _skeleton.get_bone_global_pose(_skeleton.find_bone("Bip01 %s Hand" % side)).origin
		var way := shoulder.direction_to(hand)
		var off := (elbow - shoulder).slide(way)
		var found: Dictionary = _found.get_or_add(side, {"turn": 0.0, "pace": 0.0, "round": 0.0, "out": 1.0, "bend": 180.0, "slides": 0.0, "count": 0, "back_and_forth": 0, "way": 0.0})
		found.count += 1
		found.out = minf(found.out, off.x * out)
		found.bend = minf(found.bend, rad_to_deg((elbow - shoulder).angle_to(hand - elbow)))
		var grip := _rig._tubes[i].frame.origin.distance_to(hand) as float
		if side in _before:
			var was: Array = _before[side]
			var turn := rad_to_deg((was[0] as Vector3).slide(way).signed_angle_to(off, way)) * _rate
			found.turn = maxf(found.turn, absf(turn))
			# Beim Umdrehen geht der Arm einmal um den Körper herum. Das darf schneller sein als beim Ziehen.
			var kind := "round" if absf(_jack._spin) > 1.0 else "pace"
			found[kind] = maxf(found[kind], ((elbow - shoulder) - was[1]).length() * _rate)
			found.slides = maxf(found.slides, absf(grip - was[2]))
			if absf(turn) > 20.0:
				if signf(turn) == -found.way:
					found.back_and_forth += 1
				found.way = signf(turn)
		_before[side] = [off, elbow - shoulder, grip]


func _judge(who: String) -> void:
	_skeleton.skeleton_updated.disconnect(_look)
	var count := 0
	for side: String in _found:
		var it: Dictionary = _found[side]
		count += it.count
		var trembles: float = it.back_and_forth * _rate / maxf(it.count, _rate)
		print("    Arm %s %s, %d Bilder am Griff: dreht %.0f Grad/s, %.2f m/s, beim Umdrehen %.2f, außen %.0f cm, Beuge ab %.0f Grad, wechselt %.1f-mal je s, Hand wandert %.1f mm" % [who, side, it.count, it.turn, it.pace, it.round, it.out * 100, it.bend, trembles, it.slides * 1000])
		check(it.turn < 360.0, "%s %s: Ellbogen kippt mit %.0f Grad je Sekunde" % [who, side, it.turn])
		check(it.pace < 2.0, "%s %s: Ellbogen springt mit %.1f m/s" % [who, side, it.pace])
		check(it.round < 3.0, "%s %s: Ellbogen springt beim Umdrehen mit %.1f m/s" % [who, side, it.round])
		check(it.out > 0.02, "%s %s: Ellbogen klappt nach innen: %.2f m" % [who, side, it.out])
		check(it.bend > 20.0, "%s %s: Arm durchgestreckt: %.0f Grad" % [who, side, it.bend])
		check(trembles < 6.0, "%s %s: Ellbogen zittert, %.1f Wechsel je Sekunde" % [who, side, trembles])
		check(it.slides < 0.01, "%s %s: Hand rutscht am Griff um %.3f m" % [who, side, it.slides])
	check(count > _rate * 2.0, "%s: nur %d Bilder am Griff gemessen" % [who, count])
