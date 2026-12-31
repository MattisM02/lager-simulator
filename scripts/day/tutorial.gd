class_name Tutorial
extends Node3D
## Der Rundgang am ersten Tag: Matze, der alte Chef, geht voraus, zeigt knapp und sagt, was zu tun ist, mehr nicht. Er hält einen nie fest: Wer vorläuft oder
## etwas schon kann, überspringt den Schritt, und jeder Schritt endet, sobald das getan ist, worum es geht.
## Wohin man muss und welche Taste gilt, zeigen Wegweiser und Hinweis wie sonst auch; hier steht nur, wo Matze ist.
## Was er sagt, steht in MatzeLines, Tempo und Geduld in Balance (TUTORIAL). Der Zustand sind einfache Werte, siehe to_save().

## Die Schritte der Reihe nach. id: auch der Topf in MatzeLines.
## at: sein Platz, oder room: im Flur neben der Tür dieses Raums, auf die er dann zeigt, oder follow: &"ziel" neben das, worauf der Wegweiser zeigt, &"spieler" neben den Spieler.
## points: dorthin zeigt er. until: fertig, sobald das stimmt, siehe _is(). stay: fertig so viele Sekunden, nachdem er es gesagt hat.
## way: dorthin zeigt so lange der Wegweiser, mit dem Text und Zeichen aus sign. calm: Kein Missgeschick lenkt ihn ab.
## own: zählt erst, wenn er dort ankommt. Im wiederholten Rundgang ist es längst getan und überspränge sonst alles davor.
## hail: so weit ruft er (Meter). now: sagt es gleich und nicht erst dort.
const STEPS: Array[Dictionary] = [
	{"id": &"empfang", "at": LANDING, "hail": 16.0, "near": 5.5},
	{"id": &"kantine", "room": &"kantine", "stay": 0.3},
	{"id": &"umkleide", "room": &"herren", "until": &"umgezogen", "now": true},
	{"id": &"uhr", "at": Vector3(Entrance.CLOCK.x - 3.0, 0, Entrance.CLOCK.z + 0.8), "points": Vector3(Entrance.WEST, 1.4, Entrance.CLOCK.z), "until": &"gestempelt", "now": true},
	{"id": &"ameise", "follow": &"ziel", "until": &"ameise", "hail": 14.0, "now": true},
	{"id": &"wareneingang", "at": GOODS_IN + Vector3(3.0, 0, 1.5), "points": GOODS_IN + Vector3(-9.0, 0.8, 9.0), "stay": 0.3, "way": GOODS_IN, "sign": ["Wareneingang", &"palette"]},
	{"id": &"palette", "follow": &"ziel", "until": &"davor", "now": true},
	{"id": &"anheben", "follow": &"ziel", "until": &"palette", "now": true},
	{"id": &"packen", "follow": &"ziel", "until": &"gegriffen", "now": true},
	{"id": &"stapeln", "follow": &"ziel", "until": &"gepackt", "now": true},
	{"id": &"versand", "points": SHIPPING, "stay": 1.0, "now": true},
	{"id": &"verladen", "follow": &"ziel", "until": &"verladen", "now": true},
	{"id": &"gang", "at": GANG + Vector3(2.2, 0, 0.6), "points": GANG + Vector3(0, 1.4, -8.0), "until": &"gang", "own": true, "now": true, "way": GANG, "sign": ["Gang 1 öffnen", &"fach"]},
	{"id": &"fertig", "follow": &"spieler", "stay": 0.3, "calm": true},
]
## Vor dem Wareneingang, auf dem Weg vom Flur zu den leeren Paletten: So wird es kein Umweg.
const GOODS_IN := Vector3(Areas.INBOUND.position.x + Areas.INBOUND.size.x + 6.0, 0, Areas.INBOUND.position.y - 6.0)
## Mitte des Versandstellplatzes.
const SHIPPING := Vector3(Areas.SHIPPING.position.x + Areas.SHIPPING.size.x / 2, 0.8, Areas.SHIPPING.position.y + Areas.SHIPPING.size.y / 2)
## Vor Gang 1, am Anfang des Mittelwegs.
const GANG := Vector3(Areas.WEST_WAY.position.x + Areas.WEST_WAY.size.x / 2, 0, Areas.AISLE_1.position.y + Areas.AISLE_1.size.y + 2.5)
## Platz am Stehtisch der Kantine, an dem er später seinen Kaffee trinkt.
const SEAT := Vector3(Entrance.CANTEEN_TABLES[2].x - 0.9, 0, Entrance.CANTEEN_TABLES[2].z)
const LANDING := Vector3(Entrance.LANDING.position.x + 0.6, 0, Entrance.LANDING.position.y + 0.4)
## So weit neben dem, worum es geht, steht er.
const ASIDE := 3.2
## Springt das Ziel zwischen Ware und Ameise hin und her, bleibt er stehen, solange es ihm so nah ist (Meter).
const STAYS := 7.0
## So lange zeigt er auf etwas (Sekunden).
const POINTING := 2.2
## Nach so vielen Sekunden Warten dreht er sich wieder um und wippt; so oft schaut er dann auf die Uhr und so lange.
const TURNED := 5.0
const WATCH := Vector2(7.0, 2.0)
## So nah ist angerempelt und angefahren (Meter), und so lange ist danach Ruhe (Sekunden).
const BUMP := Vector2(0.62, 1.7)
const TRUCE := 7.0
## Mindestens so viele Sekunden zwischen zwei Lauten.
const HUSH := 3.5
## Dieses Gerät zieht man an der Deichsel, statt aufzusteigen.
const HAND_JACK := &"Hand-Ameise"
## Was er zu einem Missgeschick sagt.
const MISHAPS := {&"sanft": &"anstoss", &"heil": &"bruch"}

var matze: Matze
## Der laufende Schritt in STEPS, -1 = kein Rundgang.
var step := -1
## Trinkt er heute in der Kantine seinen Kaffee?
var visits := false

## Falsch, solange andere mitspielen: Dann führt er niemanden herum, siehe stand_down().
var alone := true

var _game: Game
var _lines := MatzeLines.new()
## Hat er zum Schritt schon etwas gesagt, und was kommt davor noch?
var _told := false
var _pending := &""
## Sekunden seit dem Satz zum Schritt, seit dem letzten Fortschritt und bis zur nächsten Reaktion.
var _since := 0.0
var _quiet := 0.0
var _patience := Balance.TUTORIAL_PATIENCE.x
var _truce := 0.0
var _pointed := 0.0
var _holding := false
var _paid := false
## Läuft die Uhr des ersten Auftrags schon? Nur im ersten neuen Spiel.
var _timed := true
## Woran er sieht, dass es vorangeht, siehe _notice().
var _seen := []
var _closest := INF
var _wanted := false
var _beside := Vector3.INF
var _target := Vector3.INF
var _think := 0.0
## Wie lange er schon wippt, und Ruhe bis zum nächsten Laut.
var _nags := 0
var _tap := 0.0
var _hush := 0.0


func _init(game: Game) -> void:
	name = "Tutorial"
	_game = game


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_game.paid.connect(func(_amount: int, _at: Vector3, by_hand: bool) -> void: _paid = _paid or by_hand)


# --- Was andere wissen wollen -------------------------------------------------------------------


func is_on() -> bool:
	return step >= 0


## Am ersten Tag tritt der Rundgang an die Stelle der Ansage.
func replaces_meeting() -> bool:
	return is_on() and _game.day.number == 1


## [Text, Ort, Zeichen], wohin der Wegweiser zeigt, wo er sonst schon weiter wäre.
func way() -> Array:
	return [STEPS[step].sign[0], STEPS[step].way, STEPS[step].sign[1]] if is_on() and STEPS[step].has("way") else []


## Steht man da, wo er einem Gang 1 verkaufen will?
func sells() -> bool:
	return is_on() and STEPS[step].id == &"gang"


## Seine Sprechblase im Bild: Der Wegweiser weicht ihr aus.
func bubble() -> Rect2:
	var camera := get_viewport().get_camera_3d()
	return matze.bubble(camera) if matze and camera and _game.player.global_position.distance_to(matze.global_position) < Balance.TUTORIAL_FAR else Rect2()


# --- Beginn und Ende ----------------------------------------------------------------------------


## Der Rundgang beginnt, im neuen Spiel oben an der Treppe.
func start() -> void:
	if not alone:
		return
	_enter(0)
	_paid = false
	_timed = Balance.TUTORIAL_TIME <= 0.0
	var order := Order.best_for(_game.orders, null)
	if order:
		order.shorten(Balance.TUTORIAL_CRATES)
	_appear(LANDING)


## Noch einmal, aus dem Menü. Was schon getan ist, lässt er aus; vor der Ansage und nach Feierabend wartet er.
func repeat() -> void:
	if not alone:
		return
	if not _game.day.phase in [Day.Phase.MORNING, Day.Phase.WORK] or not _game.day.running:
		_wanted = true
		return
	_wanted = false
	_paid = false
	_enter(0)
	_pending = &"wieder"
	if _game.day.phase == Day.Phase.MORNING:
		_appear(LANDING if _game.player.global_position.y < Entrance.FLOOR - 0.5 else _near_player())
	else:
		_appear(_near_player())


## Andere spielen mit: Matze geht sofort, auch mitten im Rundgang. Der gilt nicht als gesehen und kommt im nächsten neuen Spiel wieder.
func stand_down() -> void:
	alone = false
	step = -1
	visits = false
	_wanted = false
	_pending = &""
	if matze:
		matze.queue_free()
		matze = null


func skip() -> void:
	if is_on():
		_say(&"ende")
		_leave()


func _leave() -> void:
	step = -1
	_pending = &""
	visits = true
	Settings.change(&"rundgang", 1)
	Settings.save()
	matze.points = Vector3.INF
	matze.stroll = Balance.TUTORIAL_PACE[0]
	_walk(SEAT)


## Ein neuer Morgen: Ein Rundgang von gestern ist vorbei, und nur an manchen Tagen sitzt er noch da.
func new_day(number: int) -> void:
	if is_on():
		step = -1
		Settings.change(&"rundgang", 1)
		Settings.save()
	visits = number > 1 and number % Balance.TUTORIAL_VISITS == 0
	_show_guest()
	if _wanted:
		repeat()


func _show_guest() -> void:
	if visits:
		_appear(SEAT)
	elif matze:
		matze.queue_free()
		matze = null


func _appear(at: Vector3) -> void:
	if matze == null:
		matze = Matze.new()
		# Er weicht aus wie das Personal.
		matze.grid = _game.crew.grid()
		matze.lanes = _game.crew.lanes()
		matze.around = _game.crew.around()
		add_child(matze)
	matze.points = Vector3.INF
	matze.stand_at(at)
	_holding = false


## Ein paar Schritte vor dem Spieler, wo Platz ist.
func _near_player() -> Vector3:
	var player := _game.player
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, player.rig.yaw)
	return _free_beside(player.global_position + ahead * 2.0) if _game.in_warehouse(player.global_position) else LANDING if not Entrance.covers(player.global_position) \
			else Vector3(Entrance.HALLWAY, 0, clampf(player.global_position.z - 3.0, Entrance.NORTH + 1.0, Entrance.SOUTH - 1.0))


## Ab jetzt drängt der erste Auftrag, als gewöhnlicher Eilauftrag mit mehr Zeit.
func _hurry() -> void:
	_timed = true
	var order := Order.best_for(_game.orders, null)
	if order and _game.rush_order() == null:
		order.rush = Balance.TUTORIAL_TIME
		_game.rushed.emit(order)


# --- Ablauf -------------------------------------------------------------------------------------


func _process(delta: float) -> void:
	if matze == null or not _game.day.running or _game.curtained:
		return
	_truce = maxf(_truce - delta, 0.0)
	_pointed = maxf(_pointed - delta, 0.0)
	_quiet += delta
	if is_on():
		_go_on(delta)
	elif visits:
		_sit()
	if matze == null:
		return
	if _pointed == 0.0:
		matze.points = Vector3.INF
	var waits := is_on() and _quiet > TURNED and matze.points == Vector3.INF
	# Gesagt ist gesagt: Er kehrt einem den Rücken, bis es ihm zu lange dauert.
	var away := is_on() and _told and not waits and _pointed == 0.0 and not matze.is_talking()
	var there := _game.player.global_position
	matze.act(delta, matze.position * 2.0 - there if away else there, waits, waits and fmod(_quiet, WATCH.x) < WATCH.y)
	_sound_foot(delta, waits)
	if is_on():
		_feel()


func _enter(at: int) -> void:
	step = at
	_told = false
	_since = 0.0
	_quiet = 0.0
	_patience = Balance.TUTORIAL_PATIENCE.x
	_beside = Vector3.INF
	_target = Vector3.INF
	_closest = INF
	_think = 0.0


## Ist das getan? Gefragt wird nach dem Zustand, nicht nach dem Weg dorthin: So gilt auch, was man ohne Matze getan hat.
func _is(mark: StringName) -> bool:
	var player := _game.player
	match mark:
		&"umgezogen":
			return _game.day.changed
		&"gestempelt":
			return _game.day.is_working()
		&"ameise":
			return player.vehicle is PalletJack
		&"davor":
			return player.vehicle is PalletJack and player.vehicle.fork_task().do == &"pick"
		&"palette":
			return _jacks().any(func(jack: PalletJack) -> bool: return jack.load_pallet != null and not jack.load_pallet.fresh)
		&"gegriffen":
			return not player.carried.is_empty() and _is(&"palette")
		&"gepackt":
			return _jacks().any(func(jack: PalletJack) -> bool: return jack.load_pallet != null and _game.finished_order(jack.load_pallet) != null)
		&"verladen":
			return _paid
		&"gang":
			return _game.progress.count(&"gang") > 0
	return false


func _go_on(delta: float) -> void:
	# Das Späteste, was schon getan ist, zählt.
	for i in range(STEPS.size() - 1, step - 1, -1):
		if STEPS[i].has("until") and (i == step or not STEPS[i].has("own")) and _is(STEPS[i].until):
			_advance(i)
			break
	if not _timed and _is(&"ameise"):
		_hurry()
	var now := STEPS[step]
	var gap := _gap()
	_notice()
	_move(delta, now, gap)
	if _pending:
		if not matze.is_talking():
			_say(_pending)
			_pending = &""
		return
	if not _told:
		# Die nächste Anweisung wartet nicht auf die letzte, die ist ja getan.
		var may := _quiet > 0.7 if now.has("now") else matze.is_resting() and not matze.is_talking()
		# Hinter dem Hallenplan sähe man ihn nicht.
		if may and not _game.player.in_menu and not _holding and gap < now.get("hail", 14.0 if now.has("now") else 9.0):
			_told = true
			_quiet = 0.0
			_say(_words(now.id))
			matze.points = _pointing_at(now)
			_pointed = POINTING if matze.points.is_finite() else 0.0
	elif not matze.is_talking():
		_since += delta
	if _told and (now.has("near") and gap < now.near and _since > 0.0 or now.has("stay") and _since > now.stay and (gap < 9.0 or not now.has("way"))):
		_advance(step)
		return
	if _quiet > _patience and not matze.is_talking() and _truce == 0.0 and not now.has("calm"):
		# Mal ein Wort, mal noch einmal, was zu tun ist.
		_nags += 1
		_say(&"fern" if gap > Balance.TUTORIAL_FAR else &"warten" if _nags % 2 or not _told else _words(now.id))
		_patience = minf(_patience * Balance.TUTORIAL_PATIENCE.y, Balance.TUTORIAL_PATIENCE.z)
		_quiet = 0.0


## Wer näher kommt oder Kisten bewegt, ist an der Arbeit: Dann meckert er nicht.
func _notice() -> void:
	var player := _game.player
	var load_pallet := player.vehicle.load_pallet if player.vehicle else null
	var now := [player.vehicle, load_pallet, player.carried.size()]
	var to := _target if _target.is_finite() else STEPS[step].get("way", matze.goal()) as Vector3
	var far := player.global_position.distance_to(to)
	if now != _seen or far < _closest - 1.0:
		_seen = now
		_closest = minf(far, _closest)
		if _told or _quiet > 1.0:
			_quiet = 0.0


func _advance(done: int) -> void:
	if done + 1 >= STEPS.size():
		_leave()
		return
	_enter(done + 1)


func _pointing_at(now: Dictionary) -> Vector3:
	if now.has("room"):
		return Entrance._threshold(now.room, 0.0) + Vector3.UP * 1.2
	if now.has("points"):
		return now.points
	if now.get("follow") == &"ziel" and _target.is_finite():
		return _target + Vector3.UP * 0.6
	return Vector3.INF


# --- Wege ---------------------------------------------------------------------------------------


func _move(delta: float, now: Dictionary, gap: float) -> void:
	var player := _game.player.global_position
	_think -= delta
	if _think <= 0.0:
		_think = 0.5
		var to := _place_for(now)
		if to.is_finite() and to.distance_to(matze.goal()) > 0.3:
			_walk(to)
		elif to.is_finite() and matze.is_resting() and matze.position.distance_to(to) > 1.5:
			# Unterwegs aufgegeben, weil etwas im Weg stand: noch einmal.
			_walk(to)
		elif matze.needs_way():
			matze.take_way(path(matze.position, matze.aim()))
	var end := matze.goal()
	var ahead := player.distance_to(end) < matze.position.distance_to(end)
	# Ein Stück voraus, aber nicht außer Sicht: Dort wartet er und wippt mit dem Fuß.
	_holding = not ahead and gap > (Balance.TUTORIAL_GAP.y if _holding else Balance.TUTORIAL_GAP.x) and not matze.is_resting() and not _in_door()
	matze.pauses = _holding
	matze.stroll = Balance.TUTORIAL_PACE[2] if ahead else remap(clampf(gap, Balance.TUTORIAL_LEAD.x, Balance.TUTORIAL_LEAD.y), Balance.TUTORIAL_LEAD.x, Balance.TUTORIAL_LEAD.y, Balance.TUTORIAL_PACE[1], Balance.TUTORIAL_PACE[0])


## Der feste Platz eines Schritts, INF = er richtet sich nach dem Spieler. Türen kennt nur der Eingang: Zieht ein Raum um, zieht Matze mit.
static func place(entry: Dictionary) -> Vector3:
	if not entry.has("room"):
		return entry.get("at", Vector3.INF)
	var before := Entrance._threshold(entry.room, -1.0)
	var out := (before - Entrance._threshold(entry.room, 0.0)).normalized()
	# Neben der Tür, nicht davor
	return before + (Vector3(0, 0, -2.4) if absf(out.x) > 0.5 else Vector3(1.9 * signf(Entrance.HALLWAY - before.x + 0.01), 0, 0))


## In der Haustür bleibt er nicht stehen.
func _in_door() -> bool:
	return Vector2(matze.position.x - Entrance.PORCH.position.x, matze.position.z - Entrance.FRONT_DOOR).length() < 1.8


func _place_for(now: Dictionary) -> Vector3:
	if now.has("at") or now.has("room"):
		return place(now)
	var player := _game.player
	if now.get("follow") == &"spieler":
		return _free_beside(player.global_position) if _gap() > 3.5 else Vector3.INF
	if now.get("follow") == &"ziel":
		var led := Guide.next_step(_game)
		if led.is_empty() or not (led.at as Vector3).is_finite() or not _game.in_warehouse(led.at):
			return Vector3.INF
		if not _target.is_finite() or _target.distance_to(led.at) > 1.5 and _beside.distance_to(led.at) > STAYS:
			_closest = INF
			_target = led.at
			_beside = _free_beside(_target)
		return _beside
	return Vector3.INF


## Ein freier Platz neben etwas, möglichst nah bei ihm und nicht zwischen dem Spieler und der Sache.
func _free_beside(at: Vector3) -> Vector3:
	var grid := _game.crew.grid()
	var player := _game.player.global_position
	var line := (player - at) * Vector3(1, 0, 1)
	var best := Vector3.INF
	var least := INF
	# Hier entlang wird an die Palette herangefahren.
	var lane := Vector3.RIGHT if Game.lane_at(at) >= 0 else Vector3.BACK
	for stack in _game.hall.empty_stacks():
		if stack.origin.distance_to(at) < 0.5:
			lane = stack.basis.z
	for i in 12:
		var out := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 12)
		var spot := at * Vector3(1, 0, 1) + out * ASIDE
		if grid.is_usable() and not grid.is_free(spot):
			continue
		var cost := spot.distance_to(matze.position) if matze else 0.0
		cost += 8.0 * maxf(out.dot(line.normalized()) - 0.4, 0.0)
		cost += 5.0 * absf(out.dot(lane))
		if cost < least:
			least = cost
			best = spot
	return best


func _walk(to: Vector3) -> void:
	matze.walk(path(matze.position, to))


## Fußweg durch Türen und Flur; in der Halle um alles herum.
func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var result := PackedVector3Array([from])
	var at := from
	for i in 16:
		var here := Entrance._zone(at)
		var next := to if here == Entrance._zone(to) and here != &"flur" else Entrance.route(at, to)
		if here == &"lager" and next.x < Entrance.WEST:
			result.append_array(_game.crew.grid().path(at, next).slice(1))
		else:
			result.append(next)
		at = next
		if at.distance_to(to) < 0.05:
			break
	if result[-1].distance_to(to) > 0.05:
		result.append(to)
	return result


## Abstand über den Boden; eine Treppe dazwischen zählt mit.
func _gap() -> float:
	return matze.global_position.distance_to(_game.player.global_position)


# --- Launen -------------------------------------------------------------------------------------


func _say(pool: StringName) -> void:
	if randf() < 0.5:
		_voice([&"matze_grumble", &"matze_throat"].pick_random())
	matze.grumble(_lines.pick(pool))


## Angerempelt oder beinahe überfahren.
func _feel() -> void:
	if _truce > 0.0:
		return
	var player := _game.player
	var vehicle := player.vehicle
	if vehicle:
		if absf(vehicle.speed) > 0.6 and _gap() < BUMP.y:
			_react(&"fuesse")
	elif not player.carried.is_empty() and player.spare_crate() != &"":
		_react(&"falsch")
	elif _gap() < BUMP.x and Vector2(player.velocity.x, player.velocity.z).length() > 0.8:
		_react(&"rempeln")


## Etwas ist passiert, siehe Day.upset().
func hear(what: StringName) -> void:
	if is_on() and matze and _truce == 0.0 and MISHAPS.has(what) and _gap() < Balance.TUTORIAL_FAR:
		_react(MISHAPS[what])


func _react(pool: StringName) -> void:
	# Was zu tun ist, geht vor.
	if not _told and matze.is_talking() or _pending or STEPS[step].has("calm"):
		return
	_truce = TRUCE
	_say(pool)


## In der Kantine: höchstens ein Wort je Besuch.
func _sit() -> void:
	if _gap() < 3.2 and matze.is_resting() and _truce == 0.0 and not matze.is_talking():
		_say(&"spaeter")
		_truce = 25.0
	elif _gap() < 4.5 and _truce > 0.0 and _truce < 5.0:
		# Wer stehen bleibt, bekommt nicht noch einen.
		_truce = 5.0


func _sound_foot(delta: float, waits: bool) -> void:
	_hush = maxf(_hush - delta, 0.0)
	if not waits or matze.is_talking():
		_tap = 0.0
		return
	_tap += delta
	# Erst tippt der Fuß, dann seufzt er oder klimpert mit den Schlüsseln.
	if _hush == 0.0:
		_voice(&"matze_tap" if _tap < 4.0 else [&"matze_sigh", &"matze_keys", &"matze_tap"].pick_random())


## Seine Laute, nie dicht hintereinander. Ein Klang, den es noch nicht gibt, bleibt stumm.
func _voice(id: StringName) -> void:
	if _hush > 0.0 or not Noises.SHOTS.has(id):
		return
	_hush = HUSH
	var up := 0.05 if id == &"matze_tap" else 1.0 if id == &"matze_keys" else 1.6
	Noises.play(matze, id, matze.global_position + Vector3.UP * up)


## Der Topf zu einem Schritt: Nicht auf jedes Gerät steigt man auf.
func _words(id: StringName) -> StringName:
	if id != &"ameise":
		return id
	var jacks := _jacks()
	if _target.is_finite():
		jacks.sort_custom(func(a: Vehicle, b: Vehicle) -> bool: return a.global_position.distance_to(_target) < b.global_position.distance_to(_target))
	return &"handameise" if jacks and jacks[0].title == HAND_JACK else id


func _jacks() -> Array:
	return _game.get_tree().get_nodes_in_group("vehicles").filter(func(vehicle: Vehicle) -> bool: return vehicle is PalletJack)


# --- Spielstand ---------------------------------------------------------------------------------


func to_save() -> Dictionary:
	return {"step": STEPS[step].id if is_on() else &"", "visits": visits}


## Ältere Spielstände kennen Matze nicht und bekommen ihn auch nicht ungefragt.
func from_save(data: Dictionary) -> void:
	step = -1
	for i in STEPS.size():
		if STEPS[i].id == data.get("step", &""):
			step = i
	visits = data.get("visits", false)


## Nach dem Laden: Er wartet da, wo es weitergeht. Am Morgen steht man wieder am Auto, also er oben an der Treppe.
func resume() -> void:
	if not is_on():
		_show_guest()
		return
	var at := step
	_enter(at)
	if _game.day.phase == Day.Phase.MORNING:
		_appear(LANDING)
	else:
		_appear(place(STEPS[at]) if place(STEPS[at]).is_finite() else _near_player())
