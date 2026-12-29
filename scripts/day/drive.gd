class_name Drive
extends RefCounted
## Die Heimfahrt als reine Rechnung: Strecke, Ampeln, Verkehr und wie ruhig man fährt. Gelenkt wird von
## selbst, man gibt Gas und bremst; ab und zu lässt sich etwas entscheiden (CHANCES). Passieren kann nichts: Kurz vor knapp bremst das Auto allein, das kostet nur Ruhe.
## Gebaut und gezeichnet wird in DriveScene, bedient in DriveView. Gleicher Tag, gleiche Fahrt.

## Was unterwegs los ist; jeden Tag eins davon. Dahinter steht der erste Tag, an dem es vorkommt.
const EVENTS := {&"frei": 1, &"trecker": 2, &"bahn": 3, &"baustelle": 4, &"stau": 5}
## Gelegenheiten unterwegs, mit einer Taste. Wer nicht will, fährt einfach vorbei.
## text und sign: So steht es da. kind: So viele nette Gesten zählt es (Balance.DRIVE_KIND).
const CHANCES := {
	&"vorlassen": {"text": "Vorlassen", "sign": &"hand", "kind": 1},
	&"ueberholen": {"text": "Überholen", "sign": &"pfeil", "kind": 0},
	&"feldweg": {"text": "Feldweg nehmen", "sign": &"links", "kind": 0},
	&"anhalten": {"text": "Anhalten", "sign": &"stern", "kind": 0},
	&"winken": {"text": "Dem Zug winken", "sign": &"hand", "kind": 0},
}
## Wo man anhalten kann, und was man mitbringt. Alles davon steht danach auf dem eigenen Armaturenbrett.
const STANDS := {
	&"hofladen": {"name": "Hofladen", "gift": "Ein Kürbis fährt jetzt mit"}, &"eis": {"name": "Eis", "gift": "Der Eisbecher bleibt als Stifthalter"},
	&"flohmarkt": {"name": "Flohmarkt", "gift": "Ein Wackelhund für 50 Cent"}, &"blumen": {"name": "Blumen", "gift": "Eine Sonnenblume für die Fahrt"},
	&"fundkiste": {"name": "Zu verschenken", "gift": "Eine Quietscheente, geschenkt"},
}
## Seitlicher Versatz beim Überholen, auf dem Feldweg, in der Haltebucht
const PASS_SIDE := -3.4
const TRACK_SIDE := 6.4
const BAY_SIDE := 3.6
## Abstand der Mitte der eigenen Spur von der Straßenmitte.
const LANE := 1.75
## So lang ist ein Auto, und so viel Platz bleibt beim Anhalten.
const CAR := 4.4
const SPACE := 2.5
## Was auf der Straße fährt, Häufiges öfter.
const SORTS: Array[StringName] = [&"kombi", &"klein", &"limousine", &"klein", &"transporter", &"kombi", &"lkw"]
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
	## Fährt erst los, wenn man so weit gekommen ist; sonst wäre es längst über alle Berge.
	var starts := 0.0

	## Welches Auto (CarModel.KINDS)
	var sort := &"kombi"

	func length() -> float:
		return CarModel.length_of(&"trecker" if kind == &"trecker" else sort)


## Eine Gelegenheit: from bis to steht sie zur Wahl, at ist die Stelle, um die es geht.
class Chance:
	var kind := &""
	var from := 0.0
	var to := 0.0
	var at := 0.0
	var taken := false
	var done := false
	## Zeit, die noch läuft: Halt in der Bucht oder das Herausfahren des Vorgelassenen.
	var left := 0.0
	var what := &""


var chances: Array[Chance] = []
var day := 0
## Nette Gesten und was man unterwegs mitgenommen hat.
var gestures := 0
var found := &""
## So weit steht der eigene Wagen neben seiner Spur, rechts positiv.
var aside := 0.0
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


func _init(for_day: int) -> void:
	day = for_day
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(["heimfahrt", day])
	event = pick(day)
	_lay_road(dice)
	_place_stops(dice)
	_place_others(dice)
	_place_chances(day)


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


## Wartet jemand darauf, vorgelassen zu werden? Dann steht er an dieser Stelle.
func waiting() -> Chance:
	for chance in chances:
		if chance.kind == &"vorlassen":
			return chance
	return null


# --- Gelegenheiten ------------------------------------------------------------------------------


## Was gerade zur Wahl steht, oder null.
func offered() -> Chance:
	for chance in chances:
		if not chance.taken and at >= chance.from and at <= chance.to and _fits(chance):
			return chance
	return null


func _fits(chance: Chance) -> bool:
	match chance.kind:
		&"ueberholen":
			var slow := _slow()
			return slow != null and slow.at - at > 8.0 and slow.at - at < 45.0 \
					and not others.any(func(other: Other) -> bool: return other.way < 0 and other.at > at - 5.0 and other.at < at + 230.0)
		&"feldweg":
			return others.any(func(other: Other) -> bool: return other.want == Balance.DRIVE_JAM and other.at > at and other.at < at + 60.0)
		&"winken":
			return stops.any(func(stop: Stop) -> bool: return stop.kind == &"bahn" and stop.state == Light.RED and stop.at - at < 45.0)
	return true


func take(chance: Chance) -> void:
	if chance == null or chance.taken:
		return
	chance.taken = true
	gestures += int(CHANCES[chance.kind].kind)
	if chance.kind == &"winken":
		chance.done = true


func _slow() -> Other:
	for other in others:
		if other.kind == &"trecker":
			return other
	return null


## Führt aus, was man gewählt hat. Gibt das Tempo zurück, das der Wagen dafür von selbst fährt, sonst −1.
func _play(delta: float) -> float:
	var wish := -1.0
	var side := 0.0
	for chance in chances:
		if not chance.taken or chance.done:
			continue
		match chance.kind:
			&"ueberholen":
				var slow := _slow()
				chance.done = slow == null or at > slow.at + 11.0
				if not chance.done:
					side = PASS_SIDE
					wish = Balance.DRIVE_LAND
			&"feldweg":
				var beside := others.any(func(other: Other) -> bool: return other.want == Balance.DRIVE_JAM and other.at > at - 16.0 and other.at < at + 70.0)
				chance.done = at > chance.at or not beside
				if not chance.done:
					side = TRACK_SIDE
					wish = Balance.DRIVE_TRACK
			&"anhalten":
				if at > chance.at - 32.0:
					side = BAY_SIDE
				if at > chance.at - 6.0 and speed < 0.4:
					chance.left -= delta
					chance.done = chance.left <= 0.0
					found = chance.what
				wish = Balance.DRIVE_LAND
			&"vorlassen":
				wish = Balance.DRIVE_TOWN
				# Erst wenn man wirklich wartet, traut sich der andere heraus.
				if chance.left == Balance.DRIVE_LET and (speed > 4.0 or chance.at - at > 28.0):
					continue
				chance.left -= delta
				if chance.left <= 0.0:
					chance.done = true
					var guest := _other(&"auto", chance.at + 3.0, Balance.DRIVE_TOWN, 1, length + 60.0)
					guest.speed = 4.0
	# Quer geht es nur so schnell, wie man auch vorwärts fährt.
	aside = move_toward(aside, side, delta * minf(speed * 0.35, 3.2))
	return wish


## Halten vor dem, den man vorlässt, und in der Bucht.
func _halts(from: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	for chance in chances:
		if chance.taken and not chance.done and chance.kind in [&"vorlassen", &"anhalten"]:
			result.append(Vector2(chance.at - (9.0 if chance.kind == &"vorlassen" else 0.0) - from, 0.0))
	return result


## Steht beim Überholen oder auf dem Feldweg jemand nicht mehr im Weg?
func _beside() -> bool:
	return chances.any(func(chance: Chance) -> bool: return chance.taken and not chance.done and chance.kind in [&"ueberholen", &"feldweg"])


func _place_chances(day: int) -> void:
	var land := Vector2(parts[1][0], parts[1][1])
	match event:
		&"trecker":
			_chance(&"ueberholen", land.x + 5.0, land.x + 150.0, 0.0)
		&"stau":
			_chance(&"feldweg", land.x + 20.0, land.x + 130.0, land.y - 34.0)
		&"bahn":
			_chance(&"winken", land.x, land.y, 0.0)
		&"frei":
			var stand := _chance(&"anhalten", land.x + 2.0, land.x + 95.0, land.x + 205.0)
			stand.what = STANDS.keys()[day / 5 % STANDS.size()] if day >= EVENTS.size() else STANDS.keys()[0]
			stand.left = Balance.DRIVE_STAND
	# Im Dorf möchte oft jemand heraus, aber nicht, wenn die Fahrt schon lang genug ist.
	if event == &"baustelle" or event in [&"trecker", &"stau"] and day / 5 % 2 == 0:
		_chance(&"vorlassen", land.y + 40.0, land.y + 92.0, land.y + 134.0).left = Balance.DRIVE_LET


func _chance(id: StringName, from: float, to: float, place: float) -> Chance:
	var chance := Chance.new()
	chance.kind = id
	chance.from = from
	chance.to = to
	chance.at = place
	chances.append(chance)
	return chance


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
	var chosen := _play(delta)
	var wish := limit()
	if chosen > 0.0:
		# Was man gewählt hat, fährt der Wagen selbst; bremsen geht trotzdem.
		wish = minf(chosen, maxf(wish, chosen if _beside() else 0.0))
		gas = maxf(gas, 1.0)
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
	if chosen > 0.0 and must > Balance.DRIVE_COMFORT * 0.75:
		force = minf(force, -must * 1.02)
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
		if other != me and other.way > 0 and not (me == null and (_beside() or aside < -1.6 or aside > 2.0)) and other.at > from and other.at < from + 90.0:
			result.append(Vector2(other.at - other.length() / 2 - from - front - SPACE, other.speed))
	if me == null:
		result.append_array(_halts(from))
	if me and not _beside() and absf(aside) < 2.0 and at > from and at < from + 60.0:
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
			# Solange ein Trecker vor einem fährt, bleibt danach eine Lücke zum Überholen.
			if other.at < at - 40.0 and not (_slow() and at < parts[1][1] - 60.0):
				other.at += 420.0
			continue
		var wish := minf(other.want, limit(other.at)) if at >= other.starts else 0.0
		var force := clampf(wish - other.speed, -2.0, 1.7)
		var ahead := _ahead(other.at, other.length() / 2, other)
		var must := _need(ahead, other.speed)
		if must > 1.2:
			force = -minf(must * 1.1, 8.0)
		other.braking = force < -0.8 or other.speed < 0.2
		other.speed = clampf(other.speed + force * delta, 0.0, maxf(_cap(ahead), other.speed - 8.0 * delta))
		other.at += other.speed * delta
	others = others.filter(func(other: Other) -> bool: return other.way < 0 or other.at < (other.leaves if other.leaves < INF and other.leaves > length else minf(other.leaves, length - 14.0)))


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
	_other(&"auto", 34.0, 13.2, dice.randi_range(0, 5), parts[1][0] - 8.0 if event == &"trecker" else parts[2][0] + 40.0).speed = 6.0
	var land: Vector2 = Vector2(parts[1][0], parts[1][1])
	if event == &"trecker":
		_other(&"trecker", land.x + 40.0, Balance.DRIVE_TRACTOR, 0, land.x + 165.0).starts = land.x - 45.0
	elif event == &"stau":
		for i in 5:
			_other(&"auto", land.x + 95.0 + i * 11.0, Balance.DRIVE_JAM, dice.randi_range(0, 5), land.y - 95.0 + i * 11.0).starts = land.x - 90.0
	for i in 2 if event == &"trecker" else 4:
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
	other.sort = SORTS[(look + int(place)) % SORTS.size()]
	other.leaves = leaves
	others.append(other)
	return other


## Ruhige Fahrt: so viel legt der Tag drauf, 0 wenn es ruckelig war. earned: was der Tag eingebracht hat.
## kindness: Nette Gesten zählen auch dann, wenn es sonst geruckelt hat.
static func bonus(how_calm: float, earned: int, kindness := 0) -> int:
	if how_calm < 0.0:
		return 0
	var result := maxi(roundi(earned * Balance.DRIVE_BONUS), Balance.DRIVE_BONUS_LEAST) if how_calm >= Balance.DRIVE_CALM else 0
	return result + maxi(roundi(earned * Balance.DRIVE_KIND), Balance.DRIVE_BONUS_LEAST) * kindness
