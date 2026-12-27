class_name InspectionBay
extends Node3D
## Prüfplatz neben dem Wareneingang. Am Pult beginnt eine Schicht als Prüfer: Lieferungen rollen
## auf die Waage, man vergleicht sie mit dem Protokoll, streicht an, was nicht stimmt, sperrt
## schlechte Kisten und stempelt. Das Spiel im Spiel, mit eigener Laufbahn.

## Die Schicht hat begonnen.
signal shift_started
## Eine neue Lieferung steht auf der Waage.
signal arrived(delivery: Delivery)
## Anstriche, Sperren oder der Zeiger haben sich geändert.
signal changed
## Gestempelt: was stimmte, was nicht, und die Punkte dafür.
signal judged(result: Dictionary, gained: int)
## Durchleuchtet: `hot`, wenn etwas in der Kiste steckt.
signal scanned(hot: bool)
## Feierabend. summary: {shift, pay, rank_before, rank, record, news}
signal shift_ended(summary: Dictionary)
## Jemand steht am Pult und will etwas.
signal desk_used

enum State { IDLE, WAITING, ARRIVING, CHECKING, LEAVING }

## Hier darf nichts gebaut werden.
const AREA := Rect2(-8.8, -17.8, 5.9, 6.5)
## Mitte der Waage und Platz des Pults.
const SPOT := Vector3(-6.3, 0, -14.3)
const DESK := Vector3(-4.1, 0, -12.9)
const HATCH := Vector3(-6.3, 0, Hall.NORTH)
const PLATE := 0.05
const REACH := 3.2
const ROLL_TIME := 2.1
## So lange bleibt eine gestempelte Lieferung noch stehen, damit man die Auflösung sieht.
const SHOW_TIME := 1.5
const SCAN_TIME := 0.5
## Die ersten Lieferungen der allerersten Schicht: erst eine gute, dann je ein deutlicher Fehler.
const LESSONS: Array[Array] = [[], [&"fehlmenge"], [&"faul"]]

var career: Career
var shift: Shift
var delivery: Delivery
var pallet: CheckedPallet
var state := State.IDLE
var flags: Array[StringName] = []
## Zeile, auf der der Zeiger von Pfeiltasten und Steuerkreuz steht.
var cursor := 0
## Worauf man gerade schaut: {index, front} oder leer.
var aimed := {}
## Wie weit der Durchleuchter mit der anvisierten Kiste ist, 0 bis 1.
var scan := 0.0
var rng := RandomNumberGenerator.new()
## Steht schon fest, was als Nächstes kommt, wird nicht gewürfelt. Für Tests und Fotos.
var next_delivery: Delivery

var _game: Game
var _lessons: Array[Array] = []
var _display: Array[Label3D] = []
var _lamp: MeshInstance3D
var _shown_weight := -1.0
var _blocked := 0.0


func _init(game: Game) -> void:
	_game = game
	career = game.career
	name = "InspectionBay"


func _ready() -> void:
	rng.randomize()
	_build()
	_show_weight()
	_light(Color(0.25, 0.9, 0.4))


func _process(delta: float) -> void:
	_roll_display(delta)
	if shift == null:
		if not career.greeted and _at_work() and _game.player.global_position.distance_to(DESK) < 6.0:
			career.greeted = true
			_game.message.emit("Der Prüfplatz: Am Pult beginnst du eine Schicht als Wareneingangsprüfer.")
		return
	if state == State.WAITING:
		shift.time_left -= delta
		_blocked -= delta
		if shift.is_closing():
			end_shift()
		elif _blocked <= 0.0:
			_next()
		return
	shift.tick(delta)
	if state != State.CHECKING:
		return
	if shift.is_over():
		_game.message.emit("Feierabend. Die letzte Lieferung geht ungeprüft zurück.")
		end_shift()
		return
	_watch(delta)


func _unhandled_input(event: InputEvent) -> void:
	# Der linke Stick gehört dem Gehen: Nur Tasten und das Steuerkreuz bedienen das Protokoll.
	if state != State.CHECKING or not _at_work() or event is InputEventJoypadMotion:
		return
	var rows := Inspection.rows(shift.rank)
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		var row: int = event.physical_keycode - KEY_1
		if row >= 0 and row < rows.size():
			cursor = row
			toggle_flag(rows[row])
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("ui_down") or event.is_action_pressed("ui_up"):
		cursor = wrapi(cursor + (1 if event.is_action_pressed("ui_down") else -1), 0, rows.size())
		changed.emit()
	elif event.is_action_pressed("ui_right") or event.is_action_pressed("ui_left"):
		toggle_flag(rows[cursor])
	elif event.is_action_pressed("fork_up"):
		stamp(false)
	elif event.is_action_pressed("fork_down"):
		stamp(true)
	else:
		return
	get_viewport().set_input_as_handled()


## Ältere Spielstände können hier noch ein Regal stehen haben.
func _is_built_over() -> bool:
	for rack: Node3D in get_tree().get_nodes_in_group("racks"):
		if _game.is_ancestor_of(rack) and AREA.grow(-0.4).has_point(Vector2(rack.global_position.x, rack.global_position.z)):
			return true
	return false


## Steht die Figur selbst am Prüfplatz, zu Fuß und ohne Menü?
func _at_work() -> bool:
	var player := _game.player
	return player.has_control() and player.vehicle == null and player.global_position.distance_to(SPOT) < 9.0


func is_on_shift() -> bool:
	return shift != null


## Rang, mit dem gerade geprüft wird, sonst der eigene.
func rank() -> int:
	return shift.rank if shift else career.rank()


func start_shift() -> bool:
	if shift != null:
		return false
	if _is_built_over():
		_game.message.emit("Der Prüfplatz ist zugestellt. Erst das Regal dort abreißen.")
		return false
	shift = Shift.new(career.rank(), career.shifts)
	shift.grade = career.grade()
	_lessons.clear()
	if career.shifts == 0:
		_lessons.assign(LESSONS)
	else:
		# Die erste Schicht lehrt, ab der zweiten gibt es jedes Mal ein anderes Ziel.
		var goals := Shift.GOALS.keys()
		shift.set_goal(goals[rng.randi_range(0, goals.size() - 1)])
	state = State.WAITING
	_blocked = 0.0
	_light(Color(1.0, 0.72, 0.1))
	shift_started.emit()
	Noises.play(self, &"shutter", HATCH + Vector3.UP * 1.2, -8.0, 1.2)
	return true


## Beendet die Schicht und zahlt aus, auch mittendrin vom Pult aus.
func end_shift() -> void:
	if shift == null:
		return
	if pallet:
		_send_away(true)
	var ended := shift
	shift = null
	state = State.IDLE
	delivery = null
	flags.clear()
	var summary := career.add(ended)
	summary.shift = ended
	summary.pay = _game.pay_inspection(ended.pay(), SPOT) if ended.points > 0 else 0
	if summary.rank > summary.rank_before or summary.grade > summary.grade_before or ended.stars() == Shift.STARS.size():
		Confetti.rain(_game, SPOT + Vector3.UP * 4.5, 3.0, 90)
	_light(Color(0.25, 0.9, 0.4))
	Noises.play(self, &"horn", HATCH + Vector3.UP * 2.0, -14.0, 1.5)
	shift_ended.emit(summary)


## Streicht eine Zeile des Protokolls an oder nimmt den Anstrich zurück.
func toggle_flag(row: StringName) -> void:
	if state != State.CHECKING or row not in Inspection.rows(shift.rank):
		return
	if row in flags:
		flags.erase(row)
	else:
		flags.append(row)
	changed.emit()


## Sperrt die Kiste oder gibt sie wieder frei.
func toggle_mark(index: int) -> void:
	if state != State.CHECKING:
		return
	var marked := pallet.toggle_mark(index)
	Noises.play(self, &"crate", pallet.to_global(pallet.place(index).origin), -7.0, 1.5 if marked else 1.2)
	Pad.rumble(0.3, 0.08)
	changed.emit()


## Stempelt die Lieferung. Freigeben geht nur ohne Anstrich, Reklamieren nur mit.
func stamp(release: bool) -> bool:
	if state != State.CHECKING:
		return false
	var touched := not flags.is_empty() or not pallet.marks.is_empty()
	if release and touched:
		_game.message.emit("Angestrichen oder gesperrt heißt reklamieren. Sonst erst die Markierungen wegnehmen.")
		return false
	if not release and not touched:
		_game.message.emit("Erst anstreichen oder sperren, was nicht stimmt.")
		return false
	var result := Inspection.judge(delivery, shift.rank, flags, pallet.marks)
	result.seconds = shift.clock
	result.express = delivery.express
	var gained := shift.settle(result)
	for index: int in result.missed_crates:
		pallet.lit(index, Color(1.0, 0.2, 0.15, 0.4))
		if delivery.flaws[index] == &"schmuggel":
			result.loot = delivery.loot
	for index: int in pallet.marks:
		if delivery.flaws[index] == &"schmuggel" and delivery.loot not in career.loot:
			career.loot.append(delivery.loot)
			result.new_loot = delivery.loot
	Pad.rumble(0.6 if result.correct else 0.9, 0.12 if result.correct else 0.3)
	Noises.play(self, &"wood", DESK + Vector3.UP, -3.0, 0.8)
	judged.emit(result, gained)
	_send_away(false)
	return true


## Text für den Hinweis in der Bildmitte; leer, wenn hier gerade nichts zu tun ist.
func offer() -> String:
	if _game.player.vehicle:
		return ""
	if state == State.CHECKING and not aimed.is_empty():
		if aimed.index in pallet.marks:
			return "E  Sperre aufheben"
		var found := ""
		if aimed.index in pallet.scanned:
			found = "   ·   Durchleuchtet: %s" % ("Etwas steckt darin!" if delivery.flaws[aimed.index] == &"schmuggel" else "nichts")
		return "E  Kiste sperren" + found
	if _faces_desk():
		return "E  Prüfpult" if shift == null else "E  Prüfpult   ·   Schicht beenden"
	return ""


## Taste E. Antwort: Hat der Prüfplatz sie verbraucht?
func use() -> bool:
	if _game.player.vehicle:
		return false
	if state == State.CHECKING and not aimed.is_empty():
		toggle_mark(aimed.index)
		return true
	if _faces_desk():
		desk_used.emit()
		return true
	return false


func _faces_desk() -> bool:
	var player := _game.player
	var to := DESK + Vector3.UP * 1.0 - player.global_position - Vector3.UP * Player.EYE_HEIGHT
	return to.length() < 2.6 and gaze().dot(to.normalized()) > 0.75


## Blickrichtung der Figur.
func gaze() -> Vector3:
	var rig := _game.player.rig
	return -Basis.from_euler(Vector3(rig.pitch, rig.yaw, 0)).z


## Verfolgt den Blick: hebt die anvisierte Kiste hervor und durchleuchtet sie ab dem passenden Rang.
func _watch(delta: float) -> void:
	var before: int = aimed.get("index", -1)
	aimed = {}
	if _at_work():
		aimed = pallet.aim(_game.player.global_position + Vector3.UP * Player.EYE_HEIGHT, gaze(), REACH)
	var now: int = aimed.get("index", -1)
	pallet.show_aim(now)
	if now != before:
		scan = 0.0
	if now < 0 or shift.rank < Inspection.SCANNER_RANK or now in pallet.scanned:
		scan = 0.0
		return
	scan += delta / SCAN_TIME
	if scan >= 1.0:
		scan = 0.0
		var hot := pallet.scan(now)
		Pad.rumble(0.8 if hot else 0.15, 0.25 if hot else 0.05)
		scanned.emit(hot)


## Würfelt die nächste Lieferung und lässt sie aus der Luke auf die Waage rollen.
func _next() -> void:
	if not _plate_is_free():
		_game.message.emit("Die Waage am Prüfplatz ist zugestellt. Räum sie frei.")
		_blocked = 4.0
		return
	if next_delivery:
		delivery = next_delivery
		next_delivery = null
	else:
		var forced: Variant = _lessons.pop_front() if not _lessons.is_empty() else null
		delivery = Inspection.generate(rng, shift.rank, shift.checked + 1, 60 + shift.day * 3, forced, shift.grade)
	flags.clear()
	cursor = 0
	aimed = {}
	pallet = CheckedPallet.new(delivery)
	pallet.position = HATCH + Vector3(0, PLATE, -1.4)
	add_child(pallet)
	pallet.reset_physics_interpolation()
	state = State.ARRIVING
	_light(Color(1.0, 0.72, 0.1))
	Noises.play(self, &"shutter", HATCH + Vector3.UP * 1.2, -10.0, 1.4)
	var rolling := pallet
	var tween := pallet.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(pallet, "position:z", SPOT.z, ROLL_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void:
		if rolling == pallet and state == State.ARRIVING:
			_land())


func _land(told := false) -> void:
	# Ist inzwischen etwas auf die Waage gefahren, wartet die Palette, ohne fest zu werden.
	if not _plate_is_free():
		if not told:
			_game.message.emit("Die Waage am Prüfplatz ist zugestellt. Räum sie frei.")
		var waiting := pallet
		var wait := pallet.create_tween()
		wait.tween_interval(0.5)
		wait.tween_callback(func() -> void:
			if waiting == pallet and state == State.ARRIVING:
				_land(true))
		return
	state = State.CHECKING
	shift.clock = 0.0
	pallet.set_solid(true)
	_step_aside()
	_shown_weight = 0.0
	Noises.play(self, &"wood", SPOT, -6.0, 0.7)
	arrived.emit(delivery)


## Schickt die Palette zurück durch die Luke. `unjudged`: ohne Urteil, es folgt nichts mehr.
func _send_away(unjudged: bool) -> void:
	var leaving := pallet
	pallet = null
	aimed = {}
	scan = 0.0
	state = State.LEAVING
	_shown_weight = -1.0
	_show_weight()
	if leaving == null:
		return
	leaving.show_aim(-1)
	leaving.set_solid(false)
	var tween := leaving.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_interval(0.0 if unjudged else SHOW_TIME)
	tween.tween_property(leaving, "position:z", HATCH.z - 1.4, ROLL_TIME * 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	if not unjudged:
		# Die nächste rollt an, sobald diese durch die Luke ist.
		tween.tween_callback(func() -> void:
			if shift == null or state != State.LEAVING:
				return
			if shift.is_closing():
				end_shift()
			else:
				state = State.WAITING
				_blocked = 0.0)
	tween.tween_callback(leaving.queue_free)


## Fahrzeuge und Lagerpaletten auf der Waage halten den Betrieb auf.
func _plate_is_free() -> bool:
	var plate := Rect2(SPOT.x - 0.9, SPOT.z - 1.1, 1.8, 2.2)
	for node: Node3D in get_tree().get_nodes_in_group("vehicles") + get_tree().get_nodes_in_group("pallets"):
		if plate.has_point(Vector2(node.global_position.x, node.global_position.z)) and node.global_position.y < 1.0:
			return false
	return true


## Wer auf der Waage steht, wenn die Palette ankommt, tritt zur Seite.
func _step_aside() -> void:
	var player := _game.player
	var offset := player.global_position - SPOT
	if player.vehicle == null and absf(offset.x) < 0.75 and absf(offset.z) < 0.95:
		player.global_position = SPOT + Vector3(offset.x, 0.02, 1.3)
		player.reset_physics_interpolation()


func _light(color: Color) -> void:
	if _lamp:
		_lamp.material_override = Geo.material(color, 0.4, 0.0, 2.5)


## Die Anzeige läuft auf den Wert der Waage hoch, statt zu springen.
func _roll_display(delta: float) -> void:
	if state != State.CHECKING or delivery == null or _shown_weight < 0.0 or is_equal_approx(_shown_weight, delivery.weight):
		return
	_shown_weight = move_toward(_shown_weight, delivery.weight, delta * maxf(delivery.weight * 2.2, 60.0))
	_show_weight()


func _show_weight() -> void:
	var text := "– – –"
	if _shown_weight >= 0.0 and delivery:
		text = "%d kg" % roundi(_shown_weight)
		if shift and shift.rank >= int(Inspection.CHECKS[&"kuehlung"].rank) and is_equal_approx(_shown_weight, delivery.weight):
			text += "\n" + Inspection.degrees(delivery.temperature)
	for label in _display:
		label.text = text


## Was gerade auf der Anzeige der Waage steht.
func display_text() -> String:
	return _display[0].text if not _display.is_empty() else ""


func _build() -> void:
	var steel := Geo.paint(Color(0.55, 0.57, 0.6), 0.85)
	var dark := Geo.material(Color(0.09, 0.1, 0.12), 0.6, 0.3)
	var yellow := Geo.material(Color(0.95, 0.72, 0.08), 0.6)
	var black := Geo.material(Color(0.06, 0.06, 0.07), 0.7)
	var geo := Geo.new()
	# Waage: flache Stahlplatte mit gelbem Rand
	geo.box(yellow, Vector3(1.86, 0.03, 2.3), SPOT + Vector3(0, 0.015, 0))
	geo.box(steel, Vector3(1.7, PLATE, 2.14), SPOT + Vector3(0, PLATE / 2.0, 0), Vector3.ZERO, 0.008)
	# Rollenbahn von der Luke zur Waage
	var from := HATCH.z + 0.05
	var to := SPOT.z - 1.15
	for side: float in [-0.5, 0.5]:
		geo.box(dark, Vector3(0.07, 0.07, to - from), Vector3(SPOT.x + side * 1.04, 0.035, (from + to) / 2.0))
	var z := from + 0.12
	while z < to:
		geo.cylinder(steel, 0.022, 0.96, Vector3(SPOT.x, 0.05, z), Vector3(0, 0, 90), -1.0, 8)
		z += 0.17
	# Luke in der Nordwand: Rahmen, dunkle Öffnung, Streifenvorhang
	var hatch := HATCH + Vector3(0, 0, 0.03)
	geo.box(black, Vector3(1.5, 1.9, 0.02), hatch + Vector3(0, 0.95, 0))
	for side: float in [-1.0, 1.0]:
		geo.box(yellow, Vector3(0.14, 2.04, 0.12), hatch + Vector3(side * 0.82, 1.02, 0.04), Vector3.ZERO, 0.01)
	geo.box(yellow, Vector3(1.78, 0.14, 0.12), hatch + Vector3(0, 1.97, 0.04), Vector3.ZERO, 0.01)
	var strip := Geo.material(Color(0.16, 0.2, 0.18), 0.25, 0.1)
	for i in 8:
		geo.box(strip, Vector3(0.17, 1.84, 0.012), hatch + Vector3(-0.665 + i * 0.19, 0.94, 0.05 + 0.012 * (i % 2)))
	# Anzeige der Waage: Mast mit Würfel, von allen Seiten lesbar
	var post := SPOT + Vector3(1.15, 0, -1.25)
	geo.cylinder(dark, 0.045, 2.05, post + Vector3(0, 1.025, 0), Vector3.ZERO, -1.0, 10)
	geo.box(dark, Vector3(0.3, 0.03, 0.3), post + Vector3(0, 0.015, 0))
	geo.box(black, Vector3(0.62, 0.44, 0.62), post + Vector3(0, 2.26, 0), Vector3.ZERO, 0.02)
	# Pult: Stehtisch mit schräger Platte, Klemmbrett und Stempel
	geo.box(dark, Vector3(0.08, 1.0, 0.08), DESK + Vector3(-0.36, 0.5, 0))
	geo.box(dark, Vector3(0.08, 1.0, 0.08), DESK + Vector3(0.36, 0.5, 0))
	geo.box(dark, Vector3(0.9, 0.04, 0.5), DESK + Vector3(0, 0.02, 0))
	geo.box(Geo.textured("wood", Color(0.75, 0.6, 0.42), 1.6), Vector3(0.96, 0.04, 0.62), DESK + Vector3(0, 1.05, 0), Vector3(14, 0, 0), 0.008)
	geo.box(Geo.material(Color(0.33, 0.2, 0.1), 0.7), Vector3(0.26, 0.012, 0.36), DESK + Vector3(-0.2, 1.085, 0.0), Vector3(14, 0, 0))
	geo.sheet(Geo.paper(false), Vector2(0.22, 0.31), DESK + Vector3(-0.2, 1.094, 0.0), Vector3(-76, 0, 0))
	geo.cylinder(Geo.material(Color(0.7, 0.1, 0.08), 0.5), 0.04, 0.05, DESK + Vector3(0.22, 1.1, 0.05), Vector3.ZERO, -1.0, 12)
	geo.cylinder(Geo.textured("wood", Color(0.5, 0.33, 0.2), 2.0), 0.022, 0.09, DESK + Vector3(0.22, 1.165, 0.05), Vector3.ZERO, -1.0, 10)
	# Schild über dem Pult
	geo.box(dark, Vector3(0.04, 0.95, 0.04), DESK + Vector3(-0.44, 1.5, -0.24))
	geo.box(dark, Vector3(0.04, 0.95, 0.04), DESK + Vector3(0.44, 1.5, -0.24))
	geo.box(Geo.material(Color(0.08, 0.2, 0.42), 0.5), Vector3(1.0, 0.3, 0.03), DESK + Vector3(0, 1.9, -0.24))
	var body := geo.instance(self, "Fixtures", true)
	body.layers = Layers.INDOOR
	# Außen ein Blechkasten vor der Luke: Dort wartet die Palette, ohne dass man sie im Hof sieht.
	var outside := Geo.new()
	outside.box(Geo.paint(Color(0.2, 0.22, 0.25)), Vector3(1.9, 2.1, 2.2), HATCH + Vector3(0, 1.05, -1.42), Vector3.ZERO, 0.03)
	outside.box(yellow, Vector3(1.96, 0.1, 2.26), HATCH + Vector3(0, 0.05, -1.42))
	var annex := outside.instance(self, "Annex", true)
	annex.layers = Layers.OUTDOOR
	# Bodenmarkierung: schwarz-gelber Rahmen um den Platz
	var paint := Geo.new()
	var frame := Rect2(SPOT.x - 1.9, SPOT.z - 1.6, 3.8, 3.5)
	var stripes := 0
	for edge: Array in [[frame.position, Vector2(frame.end.x, frame.position.y)], [Vector2(frame.position.x, frame.end.y), frame.end],
			[frame.position, Vector2(frame.position.x, frame.end.y)], [Vector2(frame.end.x, frame.position.y), frame.end]]:
		var start: Vector2 = edge[0]
		var length: float = start.distance_to(edge[1])
		var along: Vector2 = (edge[1] - start) / length
		var done := 0.0
		while done < length - 0.01:
			var piece := minf(0.38, length - done)
			var middle := start + along * (done + piece / 2.0)
			paint.box(yellow if stripes % 2 == 0 else black, Vector3(piece if along.x != 0.0 else 0.12, 0.006, piece if along.y != 0.0 else 0.12),
					Vector3(middle.x, 0.004, middle.y))
			done += piece
			stripes += 1
	var lines := paint.instance(self, "Paint")
	lines.layers = Layers.INDOOR
	lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var floor_text := Geo.sign_text(self, "PRÜFPLATZ", Vector3(SPOT.x, 0.012, frame.end.y + 0.42), 0.42, Hall.FLOOR_INK)
	floor_text.rotation_degrees.x = -90
	floor_text.render_priority = 1
	floor_text.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_text.layers = Layers.INDOOR
	var backing := Geo.new()
	backing.box(yellow, Vector3(2.9, 0.006, 0.66), Vector3(SPOT.x, 0.003, frame.end.y + 0.42))
	var field := backing.instance(self, "Field")
	field.layers = Layers.INDOOR
	field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sign_label := Geo.sign_text(self, "WARENPRÜFUNG", DESK + Vector3(0, 1.9, -0.22), 0.11, Color(0.95, 0.96, 0.98))
	sign_label.font = Ui.font(Ui.BOLD)
	sign_label.layers = Layers.INDOOR
	# Leuchtziffern an allen vier Seiten des Würfels
	for side in 4:
		var turn := side * 90.0
		var label := Geo.sign_text(self, "", post + Vector3(0, 2.26, 0) + Vector3(0, 0, 0.315).rotated(Vector3.UP, deg_to_rad(turn)),
				0.15, Color(1.0, 0.55, 0.12), turn)
		label.font = Ui.font(Ui.BOLD)
		label.shaded = false
		label.line_spacing = -18.0
		label.layers = Layers.INDOOR
		_display.append(label)
	# Signalleuchte über der Luke
	_lamp = MeshInstance3D.new()
	var bulb := SphereMesh.new()
	bulb.radius = 0.09
	bulb.height = 0.18
	_lamp.mesh = bulb
	_lamp.position = hatch + Vector3(0, 2.2, 0.08)
	_lamp.layers = Layers.INDOOR
	_lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_lamp)
	# Fest sind nur Pult und Mast; über Waage und Rollenbahn geht und fährt man hinweg.
	var solid := StaticBody3D.new()
	solid.collision_layer = Layers.WORLD
	solid.collision_mask = 0
	add_child(solid)
	Geo.collider(solid, Vector3(0.96, 1.15, 0.6), DESK + Vector3(0, 0.575, 0), "Desk")
	Geo.collider(solid, Vector3(0.16, 2.4, 0.16), post + Vector3(0, 1.2, 0), "Post")
