extends TestCase
## Wie sich die Figuren bewegen: Füße bleiben stehen, nichts springt, nicht alle gehen gleich.

const WALK := 1.45
## cm/s; mehr sieht nach Schlittschuh aus.
const SLIP := 10.0
## Grad je Bild für Rumpf, Kopf und Arme. Die Beine drehen beim Abrollen und im Schwung von Natur aus bis zu 11.
const JERK := 8.0
const JERK_LEGS := 13.0
## Im Sprint schwingen Unterarm und Fuß von sich aus bis zu 23° je Bild, beim Hinabgleiten ins Rutschen gehen die Beine in 0,15 s nach vorn.
const JERK_RUN := 26.0
const JERK_SLIDE := 45.0

var _who: Avatar
var _watch: MotionWatch
var _carries := false


# Die Füße setzt sonst nur, wer nah an der Kamera ist.
func _enter_tree() -> void:
	WorkerRig.steps_afar = true


func _exit_tree() -> void:
	WorkerRig.steps_afar = false


func test_motion_feet_stay_while_walking() -> void:
	for person in Crew.LOOKS.size():
		await _make(Crew.outfit(person))
		await _walk(1.2, func(_t: float) -> float: return WALK)
		_watch.clear()
		await _walk(2.4, func(_t: float) -> float: return WALK)
		check(_watch.slip(0.5) < SLIP * 0.3, "Person %d: Füße rutschen in der Mitte %.1f cm/s" % [person, _watch.slip(0.5)])
		check(_watch.slip(0.9) < SLIP, "Person %d: Füße rutschen bis %.1f cm/s" % [person, _watch.slip(0.9)])
		check(_watch.width("side") > 1.5, "Person %d: Die Hüfte wandert nur %.1f cm zur Seite" % [person, _watch.width("side")])
		_check_jerk("Person %d geht" % person)


func test_motion_starts_and_stops_softly() -> void:
	for person in Crew.LOOKS.size():
		await _make(Crew.outfit(person))
		await _walk(1.0, func(_t: float) -> float: return 0.0)
		_watch.clear()
		# Los, gehen, anhalten, stehen: mit 3 m/s², in verschiedenen Augenblicken des Schritts
		for long: float in [1.6, 1.85, 2.1]:
			await _walk(long + 1.0, func(t: float) -> float: return clampf(minf(t, long - t) * 3.0, 0.0, WALK))
		_check_jerk("Person %d hält an" % person)


## Lauf und Sprint der Spielfigur, geradeaus.
func test_motion_feet_stay_while_running() -> void:
	for person in [1, 2, 5]:
		for speed: float in [4.5, 6.3]:
			await _make(Crew.outfit(person))
			await _walk(1.0, func(_t: float) -> float: return speed)
			_watch.clear()
			await _walk(1.5, func(_t: float) -> float: return speed)
			check(_watch.slip(0.5) < SLIP, "Person %d, %.1f m/s: Füße rutschen in der Mitte %.1f cm/s" % [person, speed, _watch.slip(0.5)])


## Ausweichen nach links, rechts und zurück, ohne sich zu drehen.
## Losrennen, Sprint, harter Stopp: Der Körper zieht weich nach und steht am Ende genau da, wo die Figur steht.
func test_motion_runs_off_and_brakes_with_weight() -> void:
	for person in [1, 2]:
		await _make(Crew.outfit(person))
		await _walk(0.5, func(_t: float) -> float: return 0.0)
		_watch.clear()
		await _walk(0.8, func(_t: float) -> float: return 4.5)
		await _walk(0.7, func(_t: float) -> float: return 6.3)
		check(_who._rig.sway.x > 0.2, "Person %d lehnt sich im Sprint nur %.2f nach vorn" % [person, _who._rig.sway.x])
		await _walk(0.2, func(_t: float) -> float: return 0.0)
		check(_who._rig.legs.carry.z < -0.03, "Person %d bremst nicht mit dem Körper" % person)
		await _walk(1.0, func(_t: float) -> float: return 0.0)
		_check_jerk("Person %d rennt los und bremst" % person, JERK_RUN, JERK_RUN)
		check(_who._momentum.trail.length() < 0.01, "Person %d steht %.2f m neben sich" % [person, _who._momentum.trail.length()])


## Mit einer Kiste in den Händen bleibt der Körper bei ihr, sonst rissen die Hände ab.
func test_motion_body_stays_with_what_it_carries() -> void:
	await _make(Crew.outfit(1))
	_carries = true
	await _walk(0.5, func(_t: float) -> float: return 0.0)
	await _walk(0.4, func(_t: float) -> float: return 4.5)
	_carries = false
	check(_who._model.position.length() < 0.01, "Der Körper hängt %.2f m hinter der Kiste" % _who._model.position.length())


## Das Tempo darf an keiner Stelle den Gang umspringen lassen.
func test_motion_gaits_blend_with_the_pace() -> void:
	await _make(Crew.outfit(1))
	await _walk(1.0, func(_t: float) -> float: return 1.2)
	_watch.clear()
	await _walk(5.0, func(t: float) -> float: return 1.2 + t)
	_check_jerk("Von 1,2 bis 6,2 m/s", JERK_RUN, JERK_RUN)


## Sprint, rutschen, daraus springen, landen, weiter: Kein Knie schlägt um.
func test_motion_slides_leaps_and_runs_on() -> void:
	await _make(Crew.outfit(1))
	await _walk(1.0, func(_t: float) -> float: return 6.3)
	_watch.clear()
	for i in 150:
		var t := i / 60.0 - 0.7
		var slides := i > 5 and t < 0.0
		var high := maxf(4.2 * t - 4.9 * t * t, 0.0) if t > 0.0 else 0.0
		_who.flat = move_toward(_who.flat, 1.0 if slides else 0.0, 1.0 / 60.0 / Balance.SLIDE_TIME)
		_who.low = move_toward(_who.low, 1.0 if slides else 0.0, 1.0 / 60.0 / 0.18)
		_who.leap.update(1.0 / 60.0, high <= 0.0, Vector3(0, 4.2 - 9.8 * t if high > 0.0 else 0.0, -6.3), high)
		_who.position = Vector3(_who.position.x, high, _who.position.z - 6.3 / 60.0)
		_who.update(null, 6.3, false, 0.0, false)
		await get_tree().process_frame
	_check_jerk("Rutschen und springen", JERK_SLIDE, JERK_SLIDE)
	check(_who._rig.legs._held == 1.0, "Nach der Landung stehen die Füße nicht wieder")


func test_motion_sidesteps_without_skating() -> void:
	for way: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.BACK]:
		await _make(Crew.outfit(1))
		await _walk(1.0, func(_t: float) -> float: return 0.9, false, way)
		_watch.clear()
		await _walk(2.0, func(_t: float) -> float: return 0.9, false, way)
		check(_watch.slip(0.5) < SLIP * 0.5, "Nach %s rutschen die Füße %.1f cm/s" % [way, _watch.slip(0.5)])
		_check_jerk("Ausweichen nach %s" % way)


func test_motion_everyone_walks_their_own_way() -> void:
	var walks := {}
	for person in Crew.LOOKS.size():
		var style := WalkStyle.new(Crew.outfit(person), false)
		var again := WalkStyle.new(Crew.outfit(person), false)
		check(style.walk == again.walk and style.length == again.length, "Person %d geht jedes Mal anders" % person)
		walks["%s %.3f" % [style.walk, style.length]] = true
	check(walks.size() >= Crew.LOOKS.size() - 1, "Nur %d verschiedene Gänge für %d Personen" % [walks.size(), Crew.LOOKS.size()])
	check(WalkStyle.new({}, false).walk == &"walk" and WalkStyle.new(Crew.outfit(3), true).length == 1.0, "Die Spielfigur geht nicht schlicht")


func test_motion_first_person_hip_stays_centred() -> void:
	await _make({})
	await _walk(1.0, func(_t: float) -> float: return WALK, true)
	_watch.clear()
	await _walk(1.5, func(_t: float) -> float: return WALK, true)
	check(_watch.width("side") < 0.2, "In der Ich-Ansicht schaukelt die Hüfte %.1f cm" % _watch.width("side"))


func _check_jerk(what: String, most := JERK, most_legs := JERK_LEGS) -> void:
	check(_watch.jerk.upper < most, "%s: %s springt um %.1f Grad" % [what, _watch.jerk_at.upper, _watch.jerk.upper])
	check(_watch.jerk.legs < most_legs, "%s: %s springt um %.1f Grad" % [what, _watch.jerk_at.legs, _watch.jerk.legs])


func _make(outfit: Dictionary) -> void:
	if is_instance_valid(_who):
		_who.queue_free()
	_who = Avatar.new()
	_who.outfit = outfit
	_who.steps_in_place = true
	add_child(_who)
	var skeleton: Skeleton3D = _who.find_children("Skeleton3D", "Skeleton3D", true, false)[0]
	_watch = MotionWatch.new(skeleton)
	_watch.legs = _who._rig.legs
	skeleton.skeleton_updated.connect(_watch.measure.bind(1.0 / 60.0))


func _walk(seconds: float, pace: Callable, first_person := false, way := Vector3.FORWARD) -> void:
	for i in int(seconds * 60.0):
		var speed: float = pace.call(i / 60.0)
		_who.position += way * speed / 60.0
		_who.update(null, speed, _carries, 0.0, first_person)
		await get_tree().process_frame
