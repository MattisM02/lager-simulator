extends TestCase
## Wie sich die Figuren bewegen: Füße bleiben stehen, nichts springt, nicht alle gehen gleich.

const WALK := 1.45
## cm/s; mehr sieht nach Schlittschuh aus.
const SLIP := 10.0
## Grad je Bild für Rumpf, Kopf und Arme. Die Beine drehen beim Abrollen und im Schwung von Natur aus bis zu 11.
const JERK := 8.0
const JERK_LEGS := 13.0

var _who: Avatar
var _watch: MotionWatch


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


func _check_jerk(what: String) -> void:
	check(_watch.jerk.upper < JERK, "%s: %s springt um %.1f Grad" % [what, _watch.jerk_at.upper, _watch.jerk.upper])
	check(_watch.jerk.legs < JERK_LEGS, "%s: %s springt um %.1f Grad" % [what, _watch.jerk_at.legs, _watch.jerk.legs])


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
		_who.update(null, speed, false, 0.0, first_person)
		await get_tree().process_frame
