class_name Drive
extends RefCounted
## Die Heimfahrt als reine Rechnung: Strecke, Ampeln, Verkehr und wie ruhig man fährt. Gelenkt wird von
## selbst, man gibt Gas und bremst. Passieren kann nichts: Kurz vor knapp bremst das Auto allein, das kostet nur Ruhe.
## Gebaut und gezeichnet wird in DriveScene, bedient in DriveView. Gleicher Tag, gleiche Fahrt.

## Was unterwegs los ist; jeden Tag eins davon. Dahinter steht der erste Tag, an dem es vorkommt.
const EVENTS := {&"frei": 1, &"trecker": 2, &"bahn": 3, &"baustelle": 4, &"stau": 5}
## Abstand der Mitte der eigenen Spur von der Straßenmitte.
const LANE := 1.75
## So lang ist ein Auto, und so viel Platz bleibt beim Anhalten.
const CAR := 4.4
const SPACE := 2.5
## So weit vor dem Ziel geht der Blinker an.
const BLINK := 45.0

enum Light {GREEN, YELLOW, RED}


## Ampel, Bahnübergang oder Baustellenampel. Rot wird sie erst, wenn man kommt: So wartet man höchstens einmal kurz.
class Stop:
	var at := 0.0
	var kind := &"ampel"
	## Zeigt sie heute Rot? Sonst fährt man durch.
	var holds := false
	var state := Light.GREEN
	var left := 0.0
	var wait := 0.0
	var trigger := 0.0
	var done := false

	func tick(delta: float, from: float) -> void:
		if holds and not done and state == Light.GREEN and at - from < trigger and at > from:
			state = Light.YELLOW
			left = Balance.DRIVE_YELLOW
		if state == Light.GREEN:
			return
		left -= delta
		if left > 0.0:
			return
		if state == Light.YELLOW:
			state = Light.RED
			left = wait
		else:
			state = Light.GREEN
			done = true


## Ein anderes Fahrzeug. way: 1 auf der eigenen Spur, −1 entgegen.
class Other:
	var at := 0.0
	var way := 1
	var speed := 0.0
	var want := 14.0
	var kind := &"auto"
	var look := 0
	## Dort biegt es ab und ist weg.
	var leaves := INF
	var braking := false

	func length() -> float:
		return 6.5 if kind == &"trecker" else CAR


var event := &"frei"
## [Anfang, Ende, Art, Tempo in m/s]; Art ist &"gewerbe", &"land", &"ort" oder &"einfahrt".
var parts: Array[Array] = []
var length := 0.0
## Je Meter ein Punkt der Straßenmitte und die Blickrichtung um die Hochachse.
var points := PackedVector3Array()
var turns := PackedFloat32Array()
var stops: Array[Stop] = []
var others: Array[Other] = []
## Wo die Baustelle die eigene Spur sperrt.
var works := Vector2.ZERO

var at := 4.0
var speed := 0.0
## Beschleunigung im letzten Schritt.
var push := 0.0
var braking := false
## Greift gerade der Bremshelfer ein?
var helped := false
## Wie ruhig die Fahrt bisher war, 1 = Milch bleibt Milch.
var calm := 1.0
var seconds := 0.0
var _pedal := 0.0


func _init(day: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(["heimfahrt", day])
	event = pick(day)
	_lay_road(dice)
	_place_stops(dice)
	_place_others(dice)


## Neues kommt an seinem ersten Tag, danach wechselt es ohne Wiederholung von einem Tag zum nächsten.
static func pick(day: int) -> StringName:
	var open := EVENTS.keys().filter(func(id: StringName) -> bool: return day >= int(EVENTS[id]))
	if open.size() < EVENTS.size():
		return open[-1]
	return open[(day * 2 + day / EVENTS.size()) % EVENTS.size()]


func is_home() -> bool:
	return at >= length - 1.5


## Vom Start bis zur Haustür, 0 bis 1.
func share() -> float:
	return clampf(at / length, 0.0, 1.0)


func part_at(place: float) -> Array:
	for part in parts:
		if place < part[1]:
			return part
	return parts[-1]


func limit(place := at) -> float:
	var result: float = part_at(place)[3]
	if works.y > 0.0 and place > works.x - 12.0 and place < works.y + 6.0:
		result = minf(result, Balance.DRIVE_WORKS)
	return result


func blinks() -> bool:
	return at > length - BLINK


## Ort auf der Straße, so weit rechts der Mitte.
func spot(place: float, side := 0.0) -> Transform3D:
	var index := clampf(place, 0.0, points.size() - 1.001)
	var from := int(index)
	var here := points[from].lerp(points[from + 1], index - from)
	var turn := lerp_angle(turns[from], turns[from + 1], index - from)
	var basis := Basis(Vector3.UP, turn)
	return Transform3D(basis, here + basis.x * side)


## Um so viel weicht die eigene Spur an der Baustelle nach links aus.
func shift(place: float) -> float:
	if works.y <= 0.0:
		return 0.0
	return -2.6 * smoothstep(works.x - 16.0, works.x - 2.0, place) * (1.0 - smoothstep(works.y + 1.0, works.y + 15.0, place))


# --- Fahren -------------------------------------------------------------------------------------


## gas und brake von 0 bis 1.
func step(delta: float, gas: float, brake: float) -> void:
	seconds += delta
	for stop in stops:
		stop.tick(delta, at)
	_move_others(delta)
	var wish := limit()
	# Vor einem Ortsschild oder der Einfahrt rollt es von selbst langsamer aus.
	for part in parts:
		if part[0] > at and part[3] < wish:
			wish = minf(wish, sqrt(part[3] * part[3] + 2.0 * Balance.DRIVE_COAST * (part[0] - at)))
	_pedal = move_toward(_pedal, brake, delta * Balance.DRIVE_PEDAL) if brake > 0.0 else 0.0
	var force := -Balance.DRIVE_ROLL
	if brake > 0.0:
		force = -lerpf(Balance.DRIVE_ROLL, Balance.DRIVE_BRAKE, _pedal)
	elif gas > 0.0:
		force = minf((wish - speed) * 1.4, Balance.DRIVE_GAS * gas)
	if speed > wish:
		force = minf(force, maxf((wish - speed) * 1.4, -Balance.DRIVE_COAST * 1.2))
	var ahead := _ahead(at, CAR / 2, null)
	var must := _need(ahead, speed)
	helped = must > Balance.DRIVE_HELP
	if helped:
		force = minf(force, -minf(must * 1.05, Balance.DRIVE_HELP_MOST))
	var before := speed
	speed = maxf(speed + force * delta, 0.0)
	speed = minf(speed, maxf(_cap(ahead), before - Balance.DRIVE_HELP_MOST * delta))
	push = (speed - before) / maxf(delta, 0.0001)
	braking = brake > 0.0 or helped
	at = minf(at + speed * delta, length)
	if speed > 0.3:
		calm = maxf(calm - maxf(-push - Balance.DRIVE_COMFORT, 0.0) * delta * Balance.DRIVE_JOLT, 0.0)


## Was als Nächstes im Weg ist: [Abstand bis dort, wo man hält, Tempo des Hindernisses, …].
func _ahead(from: float, front: float, me: Other) -> PackedVector2Array:
	var result := PackedVector2Array()
	for stop in stops:
		var gap := stop.at - from - front - 0.4
		if stop.state == Light.GREEN or gap < -1.5 or gap > 60.0:
			continue
		# Bei Gelb fährt durch, wer nicht mehr sanft halten kann.
		var fast := me.speed if me else speed
		if stop.state == Light.YELLOW and fast * fast / (2.0 * maxf(gap, 0.05)) > Balance.DRIVE_COMFORT * 1.3:
			continue
		result.append(Vector2(gap, 0.0))
	for other in others:
		if other != me and other.way > 0 and other.at > from and other.at < from + 90.0:
			result.append(Vector2(other.at - other.length() / 2 - from - front - SPACE, other.speed))
	if me and at > from and at < from + 60.0:
		result.append(Vector2(at - CAR / 2 - from - front - SPACE, speed))
	return result


## Wie stark man bremsen muss, um rechtzeitig zu halten oder so langsam zu werden wie der Vordere; 0 = freie Bahn.
static func _need(ahead: PackedVector2Array, fast: float) -> float:
	var most := 0.0
	for hurdle in ahead:
		var slower := maxf(fast - hurdle.y, 0.0)
		most = maxf(most, slower * slower / (2.0 * maxf(hurdle.x, 0.05)))
	return most


## Schneller darf man kurz vor einem Hindernis nicht sein, sonst schöbe man sich mit Gas langsam hinein.
static func _cap(ahead: PackedVector2Array) -> float:
	var result := INF
	for hurdle in ahead:
		if hurdle.x < 6.0:
			result = minf(result, hurdle.y + sqrt(2.0 * Balance.DRIVE_COMFORT * maxf(hurdle.x, 0.0)))
	return result


func need() -> float:
	return _need(_ahead(at, CAR / 2, null), speed)


## An der Baustelle ist nur für eine Richtung Platz: Der Gegenverkehr wartet dahinter, sobald von hier jemand kommt.
func _hold_oncoming(delta: float) -> void:
	var coming := others.filter(func(other: Other) -> bool: return other.way < 0)
	coming.sort_custom(func(a: Other, b: Other) -> bool: return a.at < b.at)
	var narrow := func(place: float) -> bool: return place > works.x - 60.0 and place < works.y + 18.0
	var taken: bool = works.y > 0.0 and (narrow.call(at) or others.any(func(other: Other) -> bool: return other.way > 0 and narrow.call(other.at)))
	var line := works.y + 24.0
	for other: Other in coming:
		var most := INF
		if taken and other.at >= line:
			most = sqrt(6.0 * (other.at - line))
			line = maxf(line + 9.0, line)
		other.speed = minf(move_toward(other.speed, other.want, 2.5 * delta), most)


func _move_others(delta: float) -> void:
	_hold_oncoming(delta)
	for other in others:
		if other.way < 0:
			other.at -= other.speed * delta
			# Wer vorbei ist, kommt weiter vorn wieder: So bleibt der Gegenverkehr dünn, aber da.
			if other.at < at - 40.0:
				other.at += 420.0
			continue
		var wish := minf(other.want, limit(other.at))
		var force := clampf(wish - other.speed, -2.0, 1.7)
		var ahead := _ahead(other.at, other.length() / 2, other)
		var must := _need(ahead, other.speed)
		if must > 1.2:
			force = -minf(must * 1.1, 8.0)
		other.braking = force < -0.8 or other.speed < 0.2
		other.speed = clampf(other.speed + force * delta, 0.0, maxf(_cap(ahead), other.speed - 8.0 * delta))
		other.at += other.speed * delta
	others = others.filter(func(other: Other) -> bool: return other.way < 0 or other.at < minf(other.leaves, length - 14.0))


# --- Strecke ------------------------------------------------------------------------------------


func _lay_road(dice: RandomNumberGenerator) -> void:
	var town := Balance.DRIVE_TOWN
	var land := Balance.DRIVE_LAND
	# Länge und Biegung in Grad, links positiv
	var pieces: Array[Vector2] = [Vector2(Balance.DRIVE_LENGTHS.x, 0.0)]
	var side := 1.0 if dice.randf() < 0.5 else -1.0
	for i in 3:
		pieces.append(Vector2(Balance.DRIVE_LENGTHS.y / 4.0, side * dice.randf_range(18.0, 42.0)))
		side = -side
	pieces.append(Vector2(Balance.DRIVE_LENGTHS.y / 4.0, 0.0))
	pieces.append(Vector2(Balance.DRIVE_LENGTHS.z * 0.6, side * dice.randf_range(5.0, 14.0)))
	pieces.append(Vector2(Balance.DRIVE_LENGTHS.z * 0.4, 0.0))
	pieces.append(Vector2(11.0, -90.0))
	pieces.append(Vector2(6.0, 0.0))
	var place := Vector3.ZERO
	var turn := 0.0
	for piece in pieces:
		var steps := roundi(piece.x)
		for i in steps:
			points.append(place)
			turns.append(turn)
			# Kurven gehen weich auf und zu; das Integral über die Welle ist wieder die ganze Biegung.
			var bend := deg_to_rad(piece.y) / steps
			turn += bend * (1.0 - cos(TAU * (i + 0.5) / steps)) if absf(piece.y) < 89.0 else bend
			place += Vector3(-sin(turn), 0, -cos(turn))
	length = points.size() - 1.0
	var first := Balance.DRIVE_LENGTHS.x
	var second := first + Balance.DRIVE_LENGTHS.y
	parts = [[0.0, first, &"gewerbe", town], [first, second, &"land", land], [second, length - 17.0, &"ort", town], [length - 17.0, length, &"einfahrt", Balance.DRIVE_YARD]]


func _place_stops(dice: RandomNumberGenerator) -> void:
	var first: float = parts[1][0]
	var second: float = parts[1][1]
	# Eine der beiden Ampeln ist rot, außer wenn unterwegs schon etwas aufhält.
	var red := dice.randi_range(0, 1)
	var busy := event in [&"bahn", &"baustelle"]
	_stop(&"ampel", first - 22.0, red == 0 and not busy or busy and dice.randf() < 0.3, dice.randf_range(Balance.DRIVE_RED.x, Balance.DRIVE_RED.y), 62.0)
	_stop(&"ampel", second + 78.0, red == 1 and not busy, dice.randf_range(Balance.DRIVE_RED.x, Balance.DRIVE_RED.y), 62.0)
	var middle := lerpf(first, second, 0.55)
	if event == &"bahn":
		_stop(&"bahn", middle, true, Balance.DRIVE_TRAIN, 140.0)
	elif event == &"baustelle":
		works = Vector2(middle + 12.0, middle + 52.0)
		_stop(&"baustelle", middle, true, Balance.DRIVE_RED.y, 120.0)


func _stop(kind: StringName, place: float, holds: bool, wait: float, trigger: float) -> void:
	var stop := Stop.new()
	stop.kind = kind
	stop.at = place
	stop.holds = holds
	stop.wait = wait
	stop.trigger = trigger
	stops.append(stop)


func _place_others(dice: RandomNumberGenerator) -> void:
	# Vor einem fährt noch jemand vom selben Parkplatz.
	_other(&"auto", 34.0, 13.2, dice.randi_range(0, 5), parts[2][0] + 40.0).speed = 6.0
	var land: Vector2 = Vector2(parts[1][0], parts[1][1])
	if event == &"trecker":
		_other(&"trecker", land.x + 70.0, Balance.DRIVE_TRACTOR, 0, land.x + 215.0)
	elif event == &"stau":
		for i in 5:
			_other(&"auto", land.x + 95.0 + i * 11.0, Balance.DRIVE_JAM, dice.randi_range(0, 5), land.y - 80.0 + i * 11.0)
	for i in 4:
		var other := _other(&"auto", 90.0 + i * 105.0 + dice.randf_range(-20.0, 20.0), 0.0, dice.randi_range(0, 5), INF)
		other.way = -1
		other.speed = 13.0


func _other(kind: StringName, place: float, want: float, look: int, leaves: float) -> Other:
	var other := Other.new()
	other.kind = kind
	other.at = place
	other.want = want
	other.speed = want * 0.8
	other.look = look
	other.leaves = leaves
	others.append(other)
	return other


## Ruhige Fahrt: so viel legt der Tag drauf, 0 wenn es ruckelig war. earned: was der Tag eingebracht hat.
static func bonus(how_calm: float, earned: int) -> int:
	if how_calm < Balance.DRIVE_CALM:
		return 0
	return maxi(roundi(earned * Balance.DRIVE_BONUS), Balance.DRIVE_BONUS_LEAST)
