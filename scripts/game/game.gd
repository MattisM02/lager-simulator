class_name Game
extends Node3D
## Spielablauf: Geld, Wareneingang, Aufträge, Warenausgang. Baut die Startaufstellung.

## Nach dem Umzug steht der Spieler zum ersten Mal in der neuen Halle.
signal moved_in
## Ein Hallenteil steht.
signal built
signal message(text: String)
## Lohn fürs Einlagern, fertig zum Anzeigen.
signal storing_paid(text: String)
## Eine richtige Kiste von Hand gepackt, die wievielte in Folge.
signal gripped(chain: int)
## Eine Lagerstufe hat die Halle neu ausgestattet.
signal furnished(fitting: Dictionary)
## Kaufversuch an der Ausbauwand.
signal wall_used(bought: bool)
## Anruf am Leitstand, done: Ein Auftrag kam zustande.
signal called(done: bool)
## Eine Regalreihe ist voll geworden (true) oder unterbrochen.
signal row_done(gained: bool)
## Ein Auftrag wurde zum Eilauftrag.
signal rushed(order: Order)
## Eine Palette eines größeren Auftrags steht in der Bahn, oder sie wurde zurückgeholt. order.job sagt, wie weit er ist.
signal staged(order: Order)
signal unstaged(order: Order)
## Ein Auftrag mit eigenen Paletten ist abgeschlossen; gleich darauf kommt paid mit der ganzen Summe.
signal job_done(job: Job)
## Diese Ware ist jetzt gefragt.
signal demanded(good: StringName)
## Eine frische Palette von Hand eingelagert.
signal stored(precise: bool)
## Ein Auftrag wurde bezahlt; `at` ist der Ort der Palette im Lager.
signal paid(amount: int, at: Vector3, by_hand: bool)

enum Quality { HIGH, MEDIUM, LOW }
## Voreinstellung der Kamera: alle 20 Sichtebenen.
const EVERYTHING := 0xFFFFF
## Was im Grundlicht Schatten wirft, wie in main.tscn.
const SUN_CASTERS := ~(Layers.SUN_SHIELD | Layers.TREES) & 0xFFFFFFFF
const QUALITY_NAMES: Array[String] = ["Hoch", "Mittel", "Niedrig"]

const START_MONEY := Balance.START_MONEY
const RUSH_TIME := Balance.RUSH_TIME
const RUSH_FACTOR := Balance.RUSH_FACTOR
const DEMAND_TIME := Balance.DEMAND_TIME
const DEMAND_FACTOR := Balance.DEMAND_FACTOR
const DEMAND_PAUSE := Balance.DEMAND_PAUSE
const RUSH_PAUSE := Balance.RUSH_PAUSE
const ORDER_INTERVAL := Balance.ORDER_INTERVAL
const CALL_PAUSE := Balance.CALL_PAUSE
const CALL_FACTOR := Balance.CALL_FACTOR
const CALL_AFTER := Balance.CALL_AFTER
const MAX_ORDERS := Balance.MAX_ORDERS
## So viele Zeilen rechnet das 3D-Bild mindestens; bei 720 Zeilen ändert das nichts.
const LEAST_LINES := 480.0
## Bis zu so vielen Zeilen rechnet Hoch jeden Bildpunkt; darüber füllt FSR 1 den Rest auf.
const FULL_LINES := 1440.0
## Alle so viele Sekunden rechnet die zweite Halle ab.
const WING_PAYOUT := 5.0
const GRIP_TIME := Balance.GRIP_TIME
const MAX_GRIPS := Balance.MAX_GRIPS
const GRIP_PAY := Balance.GRIP_PAY
const STORE_PAY := Balance.STORE_PAY
const PRECISE := Balance.PRECISE
## So nah an einem Platz im Wareneingang belegt eine Palette ihn.
const SLOT_REACH := 1.5
const TOUR_TIME := Balance.TOUR_TIME
const TOUR_STEP := Balance.TOUR_STEP
const TOUR_FULL := Balance.TOUR_FULL
const DELIVERY_TIME := Balance.DELIVERY_TIME
const DELIVERY_CRATES := Balance.DELIVERY_CRATES
## Die Bodenreihen am ersten Tag: Mitte des südwestlichen Stücks, so viele Stücke je Reihe, und was von
## Süden nach Norden und von Westen nach Osten auf jedem Stück steht: [Ware, Kisten] oder leer.
const FIRST_FLOOR := Vector3(-17.0, 0, 5.0)
const FIRST_ROW := 3
## So viele Regale stehen in Gang 1, sobald eine Ware hineingehört.
const FIRST_RACKS := 4
const FIRST_STOCK: Array[Array] = [
	[[&"zitronen", 28], [&"zitronen", 12], [&"zitronen", 28]], [[&"gurken", 28], [&"gurken", 28], [&"gurken", 20]], [[&"aepfel", 28], [&"aepfel", 28], [&"aepfel", 8]],
	[[&"nektarinen", 8], [&"nektarinen", 28], [&"nektarinen", 20]], [[&"aepfel", 28], [&"aepfel", 24], []], [[&"zitronen", 28], [], []],
	[[&"gurken", 16], [&"gurken", 28], []], [[], [&"nektarinen", 28], []], [[&"zitronen", 28], [], []],
]
## Maße der Halle bis Aufteilung 2, nur noch für alte Spielstände: Nordwand, erste Südgrenze, Länge je Ausbau.
const OLD_NORTH := -18.0
const OLD_SOUTH := 12.0
const OLD_EXTENSION := 10.0
const SAVE_PATH := "user://spielstand.dat"
const SAVE_VERSION := 1
const SAVE_INTERVAL := 20.0
## Der Müllbehälter steht zwischen Leitstand und Warenausgang an der Wand.
const BIN := Vector3(-39.1, 0, 12.6)
## So viele heruntergefallene Griffe bleiben höchstens liegen, die ältesten verschwinden.
const MOST_FALLEN := 24

## Tests ohne Fenster brauchen bei gleichem Zufall immer dieselben Aufträge.
var mixes_ahead := DisplayServer.get_name() != "headless"
var _ahead := MixAhead.new()
var money := START_MONEY
const TRAIT_NAMES := {&"zerbrechlich": "zerbrechlich", &"schwer": "schwer", &"empfindlich": "trägt nichts", &"sperrig": "sperrig"}

var orders: Array[Order] = []
var progress := Progress.new()
var report := Report.new()
## Wegweiser zum nächsten Handgriff, Taste H.
var guide_on := true
var marks: PlanMarks
var _seat: Vehicle
var rack_rows := RackRows.new(self)
var spills := Spills.new()
## Angefangener Meter am Steuer.
var _driven := 0.0
var rng := RandomNumberGenerator.new()
## Hinter dem Startbild: Alles zeigen, was sonst erst in der Planung oder im Fahrzeug erscheint.
var warm_up := false
var weather := Weather.new(self)
## Solange der Startvorhang alles verdeckt.
var curtained := false
var parcels: Parcels
var crew: Crew
## Eingang mit Räumen und Parkbuchten, und der Tageslauf vom Auto bis zum Feierabend.
var entrance := Entrance.new(self)
var day := Day.new(self)
var quirk_watch: QuirkWatch
var jobs := Jobs.new(self)
## Die Kette des Lagers: Stationen, Arbeit dazwischen, Phase und Engpass.
var flow := Flow.new(self)
## Gehört die Zahlung, die paid gerade meldet, zu einem Auftrag, den job_done schon angekündigt hat?
var closing_job := false
## Je Ausgang: wann die nächste Palette hineinrollt und wann der Lkw nach einem fertigen Auftrag losfährt, 0 = gar nicht.
var _load_next := {}
var _leave_at := {}
var summon: Summon
var stower: Stower
## Einteilung des Personals: Rollen, Aufgaben, Geräte, Wartegründe.
var staff: Staffing

var _order_count := 0
var _order_timer := ORDER_INTERVAL
var _rush_timer := RUSH_PAUSE.x
## Gefragte Ware, leer = keine, und wie lange noch.
var demand := &""
var demand_left := 0.0
var _demand_timer := DEMAND_PAUSE.x
var _last_demand := &""
## So lange ist die Leitung nach einem Anruf noch besetzt.
var call_left := 0.0
var _rush_sign := RushSign.new()
var _display_timer := 0.0
## Stellplatz im Wareneingang -> Ware, die dorthin unterwegs ist.
var _reserved := {}
## Bestellungen, die noch nicht aus dem Lkw sind: {good, slot, paid, timer, by_hand}.
var _coming: Array[Dictionary] = []
## Je Bahn die verladefertigen Paletten, die auf den Lkw warten.
var _waiting: Array[Array] = [[], [], []]
const FULL_TRUCK := Balance.FULL_TRUCK
## Lohn, der sich je Tor seit der letzten Abfahrt angesammelt hat, und ob man selbst mitgeladen hat.
var _lane_pay: Array[int] = [0, 0, 0]
var _lane_own: Array[bool] = [false, false, false]
var _save_timer := SAVE_INTERVAL
## Paletten, denen das Personal etwas entnommen hat, was man ihnen noch nicht ansieht.
var _emptied: Array[Pallet] = []
## Was an den Greifplätzen fehlt, siehe refill_needs(), und in welchem Physikbild das zuletzt gerechnet wurde.
var _needs: Array[Dictionary] = []
var _needs_at := -1
## Laufende Aufgabe, die den Spielstand schreibt, −1 = keine.
var _saving := -1
## Gespielte Sekunden seit dem Laden, Pausen zählen nicht.
var _clock := 0.0
var _staff_time := 0.0
## Gelesener Spielstand, bis _ready ihn übernommen hat.
var _saved := {}
## Erst wenn der Stand ganz geladen ist, darf ein neuer an seine Stelle.
var may_save := false
## Beim Laden erstattet, siehe _give_back(): Lagerplätze und Paletten. Sie fehlen zu Recht.
var _given_back := Vector2i.ZERO
## Der letzte Versuch zu schreiben schlug fehl, zum Beispiel weil die Platte voll ist.
static var write_failed := false
var _backed_up := true
## Beim Start lag ein Spielstand vor.
var loaded := false

var _quality := Quality.HIGH
## Schaltet bei dauerhaft ruckelndem Bild herunter, bis jemand die Stufe selbst wählt.
var _auto_quality := true
## Niedrig mit weniger Bildpunkten: der letzte Ausweg der Automatik.
var _fewer_pixels := false
var _screen_rate := -1.0
## Auflösung des 3D-Bilds nach Grafikstufe, ehe das Fenster mitredet.
var _lines_scale := 1.0
var _quality_watch := QualityWatch.new()
## Wann das Bild begann und wie lange die Skripte daran rechneten, für die Automatik der Grafikstufe.
var _frame_begun := 0
var _script_time := 0.0
## Was die Regalschilder zeigen sollen, und wie viele Bilder es noch dauert, bis alle es tun.
var _tags_shown := []
var _tags_left := 0

@onready var hall: Hall = $Warehouse
@onready var player: Player = $Player
var _packed_text: Label3D
var fittings: Fittings
var _celebrated := -10000
var _opening := false
var _started := false
var _wing := Wing.new()
var _wing_time := 0.0
## Wie lange der Blick nach oben noch zuerst zu Halle 2 führt.
var _worth_seeing := 0.0
## Richtige Griffe in Folge und die Zeit, die der nächste noch hat.
var grips := 0
var grip_left := 0.0
## So viel Zeit gab der letzte Druck.
var grip_span := GRIP_TIME
## So viele Paletten sind in dieser Tour schon eingelagert.
var tour := 0
var tour_left := 0.0
## Gerade umgezogen, am neuen Standort ist noch nichts passiert.
var arrived := false
## Was der Feierabend gebracht hat und der Morgen meldet.
var _new_goods: Array[StringName] = []
var _new_helmet := false
@onready var _environment: Environment = ($WorldEnvironment as WorldEnvironment).environment
@onready var _fog_begin := _environment.fog_depth_begin


func _ready() -> void:
	# Vor den ersten Regalen: Das Licht vom vorigen Spiel gilt nicht mehr.
	Store.lit = false
	add_to_group("game")
	rng.randomize()
	get_window().size_changed.connect(_fit_lines)
	Site.light(($WorldEnvironment as WorldEnvironment).environment, $Sun, $EveningSun)
	progress.changed.connect(_apply_upgrades)
	progress.changed.connect(_show_storing_pay)
	_show_storing_pay()
	add_child(rack_rows)
	add_child(entrance)
	add_child(day)
	player.day = day
	player.rig.may_plan = may_plan.bind(player)
	progress.goal_reached.connect(func(goal: Dictionary) -> void:
		money += goal.reward
		Confetti.rain(self, player.global_position + Vector3.UP * 4.5, 3.0, 70))
	var fresh_start := not _saved.has("racks")
	Goods.level = 1
	Goods.cool = 0
	Goods.shelved = true
	Goods.kept.clear()
	Goods.unsold.clear()
	add_child(spills)
	var guard := SaveGuard.new()
	OS.add_logger(guard)
	progress.has_jack = false
	var before := _saved
	if not fresh_start:
		from_save(_saved)
		rack_rows.count()
	else:
		progress.variety.start(rng.randi())
		progress.from_save(_saved.get("progress", {}))
		Goods.level = progress.level
		Goods.cool = progress.count(&"kuehle")
		Goods.shelved = progress.count(&"gang") > 0
		_set_up()
		arrived = progress.site > 0
		day.from_save(_saved.get("day", {}))
	var called: Array = _saved.get("call", [-1, true])
	var employed: Dictionary = _saved.get("staff", {})
	_saved = {}
	Stack.easy = progress.stats[&"stacked"] < Stack.strict().first
	_wing.position.y = Hall.YARD_Y
	add_child(_wing)
	marks = PlanMarks.new(self)
	add_child(marks)
	add_child(JamMark.new(self))
	add_child(_rush_sign)
	add_child(SkidMarks.new())
	var traffic := Traffic.new()
	traffic.position.y = Hall.YARD_Y
	add_child(traffic)
	add_child(Pad.new($Player))
	crew = Crew.new()
	add_child(crew)
	# Erst mit Belegschaft: Der Tag hängt gleich deren Namen an die Pinnwand.
	if _keeps_save():
		if fresh_start:
			day.arrive()
			if Balance.TUTORIAL and progress.site == 0 and Settings.value(&"rundgang") == 0:
				day.tour.start()
		else:
			day.resume()
	quirk_watch = QuirkWatch.new(self)
	add_child(quirk_watch)
	_announce_variety()
	stower = Stower.new(self)
	add_child(stower)
	staff = Staffing.new()
	add_child(staff)
	# Erst jetzt: Vorher gibt es weder Belegschaft noch Stapler, an die sich die Einteilung hängt.
	if not fresh_start:
		staff.from_save(employed)
	summon = Summon.new(self)
	add_child(summon)
	summon.from_save(called)
	($Player as Player).crew = crew
	($Player as Player).staff = staff
	choose_quality(Settings.value(&"grafik"))
	_apply_upgrades()
	_started = true
	if DisplayServer.get_name() != "headless":
		var curtain := Curtain.new()
		curtained = true
		add_child(curtain)
		curtain.lifted.connect(_greet)
	else:
		_greet()
	add_child(Arrivals.new(self))
	add_child(weather)
	add_child(HallSounds.new(self))
	parcels = Parcels.new(self)
	add_child(parcels)
	player.packed.connect(_show_packed)
	player.packed.connect(func(_pallet: Pallet) -> void: player.stored_in_row = 0)
	player.crate_hint = crate_hint
	player.spare_hint = is_spare
	player.good_hint = good_hint
	player.drop_hint = drop_hint
	player.desk_hint = call_hint
	player.desk_used.connect(call_customer)
	var screens := DeskScreens.new(self)
	screens.transform = Hall.DOCKS * Transform3D(Basis.IDENTITY, Vector3(Hall.OFFICE_X, 0, Hall.FRONT))
	add_child(screens)
	progress.leveled.connect(_grow_listing)
	progress.leveled.connect(_celebrate)
	day.began.connect(func(_number: int) -> void:
		tell_new_goods()
		if _new_helmet:
			_new_helmet = false
			message.emit("Du trägst jetzt einen goldenen Helm."))
	# An der Ostwand, gleich links vom Eingang
	var wall := UpgradeWall.new(self)
	wall.position = Vector3(Hall.EAST - 0.01, 0, 33.8)
	wall.rotation.y = -PI / 2
	add_child(wall)
	player.upgrade_wall = wall
	var bin := Bin.new()
	bin.position = BIN
	bin.rotation.y = PI / 2
	add_child(bin)
	fittings = Fittings.new(self)
	add_child(fittings)
	add_child(Conveyor.new(self))
	add_child(WindowView.new(self))
	# Einmal unter dem Boden: So sind Staub und Regalteile übersetzt, bevor man sie braucht.
	Rack.steps()
	Pallet.warm_up()
	Dust.puff(self, Vector3(0, -30, 0), Vector2.ONE)
	Confetti.rain(self, Vector3(0, -30, 0), 1.0, 4).name = "WarmUp"
	# Bricht hier oben etwas ab, bleibt es dabei: Gesichert wird nur, was ganz geladen ist.
	OS.remove_logger(guard)
	may_save = _backed_up and (fresh_start or not guard.has_slipped() and SaveGuard.missing(before, to_save(), _given_back) == &"")
	if not may_save:
		_save_timer = 0.0


## Das Lager am ersten Tag.
func _set_up() -> void:
	money = START_MONEY + Balance.STAR_MONEY * progress.stars
	for i in mini(progress.site, Hall.ZONE_ORDER.size()):
		_give_zone(hall.next_zone())
	open_bought()
	var fruit := Goods.of(&"boden")
	# Drei Obstreihen mit zwei Gängen dazwischen, von Süden nach Norden wie der Weg hindurch.
	for i in FIRST_STOCK.size() if fruit else 0:
		for k in FIRST_STOCK[i].size():
			var row := i / FIRST_ROW
			var at := Vector3(FIRST_FLOOR.x + i % FIRST_ROW * Planner.ROW_STEP, 0, FIRST_FLOOR.z - row * (FloorBlock.DEPTH + Balance.FLOOR_AISLE))
			var block := add_store(&"boden", at, 0.0) if k == 0 else get_tree().get_nodes_in_group("floors")[-1] as Store
			if FIRST_STOCK[i][k] and FIRST_STOCK[i][k][0] in fruit:
				_store(block, k, FIRST_STOCK[i][k][0], FIRST_STOCK[i][k][1])
	add_vehicle(HandJack.new(), Vector3(4.4, 0, 21.8), 0.0)
	# Nicht neben die Deichsel: Von dort fährt man gleich nach Westen los.
	add_vehicle(Bicycle.new(), Vector3(2.6, 0, 25.4), 0.25)
	if progress.count(&"gang"):
		fit_out_aisle(true)
		lend_forklift()
	_add_scrubber()
	_spawn_inbound(fruit[1] if fruit.size() > 1 else Goods.listed()[1])
	for i in 2:
		_new_order()


func _enter_tree() -> void:
	RenderingServer.frame_pre_draw.connect(_skip_outside)
	get_tree().process_frame.connect(func() -> void: _frame_begun = Time.get_ticks_usec())
	# Vor der Halle, die gleich in den Farben des Standorts gebaut wird.
	if _keeps_save():
		_saved = read_save()
		loaded = not _saved.is_empty()
		_backed_up = _saved.is_empty() or SaveGuard.back_up(SAVE_PATH, _saved)
		Settings.open()
	Store.counters.clear()
	Hall.express = _saved.get("progress", {}).get("owned", {}).get("tor", 0) > 0
	Site.current = _saved.get("progress", {}).get("site", 0)


## Der erste Augenblick nach einem Umzug.
func _greet() -> void:
	curtained = false
	if arrived:
		moved_in.emit()
		player.rig.arrive()
		while player.rig.is_arriving():
			await get_tree().process_frame
			# Mitten im Flug kann das Spiel schon neu laden.
			if not is_inside_tree():
				return
		Confetti.rain(self, player.global_position + Vector3.UP * 4.5, 3.0, 70)


func _exit_tree() -> void:
	_ahead.finish()
	Guide.finish()
	Packs.finish()
	LodStore.save()
	_finish_saving()
	RenderingServer.frame_pre_draw.disconnect(_skip_outside)


func _process(delta: float) -> void:
	if day.is_working():
		_run_shift(delta)
	report.tick(delta, maxi(staff.pickers() - Report.packing(self), 0))
	_run_wing(delta)
	_fade_grips(delta)
	if tour > 0:
		tour_left = maxf(tour_left - delta, 0.0)
		if tour_left == 0.0:
			tour = 0
			_show_storing_pay()
	Packs.prepare_next(delta)
	jobs.watch(delta)
	_load_waiting()
	_show_emptied()
	_show_needs()
	_grow_wing()
	_worth_seeing = maxf(_worth_seeing - delta, 0.0)
	if _worth_seeing > 0.0 and player.rig.is_plan():
		# Zu Fuß gekauft: Der erste Blick von oben geht zu Halle 2.
		_worth_seeing = 0.0
		look_at_spot(Vector3(Wing.EAST - Wing.WIDTH / 2, 0, Wing._middle(_wing.built - 1) - 6.0))
	# Auf dem Weg nach oben ist das Dach ganz weg, bevor die Kamera hindurchfährt.
	var height := smoothstep(Hall.HEIGHT - 1.6, Hall.HEIGHT + 2.5, player.rig.global_position.y)
	hall.set_open(0.5 if warm_up else maxf(height, smoothstep(0.03, 0.5, player.rig.lift())) * (1.0 - player.rig.aerial()))
	_environment.fog_depth_begin = lerpf(_fog_begin, 240.0, player.rig.aerial())
	# Aus der Luft liegt alles weiter weg, als die Schatten am Boden reichen müssen. In der geschlossenen Halle genügen
	# INDOOR_SHADOWS: Weiter hinten verdeckt die Einrichtung, was unter ihr liegt.
	const INDOOR_SHADOWS := 50.0
	var eye := player.rig.camera.global_position
	var out := maxf(absf(eye.x - Hall.MIDDLE) - Hall.HALF, maxf(Hall.NORTH - eye.z, eye.z - Hall.MAX_SOUTH))
	($Sun as DirectionalLight3D).directional_shadow_max_distance = lerpf(lerpf(INDOOR_SHADOWS, 80.0,
			maxf(height, smoothstep(-3.0, 3.0, out))), 230.0, player.rig.aerial())
	($EveningSun as DirectionalLight3D).directional_shadow_max_distance = lerpf(70.0, 230.0, player.rig.aerial())
	var racks := get_tree().get_nodes_in_group("stores")
	# Der Balken sagt, wie voll ein Lagerplatz ist. Zahlen gibt es näher dran, unter der Maus und mit F1.
	var brief := player.rig.zoom > 0.76 and not marks.full
	_show_rack_tags(racks, 1.0 if warm_up else smoothstep(0.6, 1.0, height) * (1.0 - player.rig.aerial()), brief)
	marks.show_marks(1.0 if warm_up else smoothstep(0.6, 1.0, height) * (1.0 - player.rig.aerial()), delta)
	player.rig.room = Hall.room_rect()
	player.rig.used = Hall.room_rect()
	# Wer aus der Halle versetzt wird, etwa in den nächsten Morgen, plant nicht weiter.
	if player.rig.is_plan() and not player.rig.is_arriving() and not may_plan(player):
		player.toggle_plan()
	# Steil von oben gesehen spiegelt der Hallenboden sonst die hohe Sonne als weißen Fleck.
	# Unter dem Dach spiegelt sich die Sonne nicht im Boden, auf dem Hof schon.
	var at := player.rig.camera.global_position
	var outside := maxf(absf(at.x - Hall.MIDDLE) - Hall.HALF, maxf(Hall.NORTH - at.z, at.z - Hall.MAX_SOUTH))
	if Entrance.covers(at):
		outside = -1.0
	($Sun as Light3D).light_specular = lerpf(0.0, lerpf(1.0, 0.1, height), smoothstep(-0.5, 3.0, outside))
	# Drinnen spiegelt der glatte Boden die tiefe Sonne grell, im Hof lässt sie den Asphalt leuchten.
	($EveningSun as Light3D).light_specular = lerpf(0.3, 0.0,
			smoothstep(Hall.WEST - 6.0, Hall.WEST + 2.0, player.rig.camera.global_position.x))
	_display_timer -= delta
	if _display_timer <= 0.0 and not flow.just_scanned and _staff_time > 0.0:
		_display_timer = 0.25
		_sort_orders()
		get_tree().set_group("vehicles", "pause_note", pause_note())
		# Was das Personal packt, steht auf keinem Zettel am Fahrzeug.
		get_tree().call_group("vehicles", "show_orders", orders.filter(func(order: Order) -> bool: return order.helper < 0), reward_for.bind(true))
		if player.vehicle is Bicycle:
			player.vehicle.show_way(Guide.next_step(self) if guide_on else {})
	_clock += delta
	if DisplayServer.get_name() != "headless" and get_window().has_focus():
		watch_speed(delta, _own_work())
	progress.check_goal()
	progress.check_milestones()
	if player.vehicle != _seat:
		# Die Prämie an den Paletten hängt davon ab, womit man sie holt.
		_seat = player.vehicle
		_show_storing_pay()
	if player.vehicle:
		_driven += absf(player.vehicle.speed) * delta
		_ride(player.vehicle, delta)
		if _driven >= 1.0:
			progress.stats[&"driven"] += int(_driven)
			_driven = fmod(_driven, 1.0)
	_save_timer -= delta
	if _save_timer <= 0.0:
		_save_timer = SAVE_INTERVAL
		if _keeps_save():
			if may_save:
				_save_aside(to_save())


## Was nur in der Schicht läuft: Aufträge, Fristen, Personal. Vor dem Stempeln und danach ruht es, nichts verfällt.
func _run_shift(delta: float) -> void:
	quirk_watch.run_clocks(delta)
	progress.tick(delta)
	_staff_time += delta
	flow.tick(delta, not day.is_before_work())
	# Nicht im selben Bild wie der Blick des Materialflusses durch die Halle: Beides zusammen kostet bei voller Halle über 10 ms.
	if _staff_time >= 0.25 and not flow.just_scanned:
		_let_staff_work(_staff_time)
		_time_own_work()
		_staff_time = 0.0
	_run_rush(delta)
	_run_demand(delta)
	call_left = maxf(call_left - delta, 0.0)
	if not day.takes_orders():
		return
	_order_timer -= delta
	_think_ahead()
	# Fehlt noch die Mischung, kommt der Auftrag ein paar Bilder später.
	if _order_timer <= 0.0 and (_has_mix() or jobs.count_open() >= progress.max_orders()):
		var wave: int = Variety.place(&"wave", 1)
		# Nach einem großen Auftrag dauert es länger bis zum nächsten: Es kommen gleich viele Paletten wie bei kleinen.
		_order_timer = progress.order_interval() * progress.variety.effect(&"interval") * maxi(_new_wave(wave), wave)


## Eingestempelt: Der erste neue Auftrag des Tages lässt nicht lange auf sich warten.
func start_shift() -> void:
	_order_timer = minf(_order_timer, Balance.DAY_FIRST_ORDER)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_ask_screen()
		Keymap.forget_labels()
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready() and _keeps_save():
		save_game()


## Sichert sofort, etwa vor einer Pause.
func store_now() -> void:
	if _keeps_save():
		_save_timer = SAVE_INTERVAL
		save_game()


## Für Displays und Klemmbrett ohne eigenen Auftrag: wann der nächste kommt und was das Team packt.
func pause_note() -> Dictionary:
	var team := []
	for order in orders:
		if order.helper >= 0 and order.helper < crew.members().size():
			team.append("#%d WA %d, %s" % [order.number, order.lane + 1, crew.members()[order.helper].nickname])
	var page := {"head": "NÄCHSTER AUFTRAG", "big": "%d s" % ceili(maxf(_order_timer, 0.0)),
			"bar": 1.0 - ceilf(maxf(_order_timer, 0.0)) / progress.order_interval(),
			"rows": [[tr("Team packt %d") % team.size() if team else "Alles verladen", &""]]}
	if jobs.count_open() >= progress.max_orders():
		page = {"head": "LISTE VOLL", "big": "%d/%d" % [jobs.count_open(), progress.max_orders()], "rows": [["Das Team packt", &""], ["alle Aufträge", &""]]}
	return {"page": page, "team": team, "free": orders.all(func(order: Order) -> bool: return order.helper >= 0)}


## Nur das laufende Spiel hat einen Spielstand, nicht Tests und Werkzeuge, die die Szene einbauen.
func _keeps_save() -> bool:
	return get_tree().current_scene == self


func environment() -> Environment:
	return ($WorldEnvironment as WorldEnvironment).environment


func sun() -> Light3D:
	return $EveningSun


## Steht jemand an dieser Stelle im Lager? Zweite Halle und Ladehof zählen dazu, Eingang, Büro und Parkplatz nicht.
func in_warehouse(at: Vector3) -> bool:
	# Das Chefbüro steht in der Halle und überblickt sie: Dort darf geplant werden.
	if Entrance.covers(at) and not Office.covers(at) or at.y < Hall.YARD_Y - 0.5:
		return false
	var floor := Rect2(Hall.WEST - Balance.PLAN_YARD, Hall.NORTH, Hall.EAST - Hall.WEST + Balance.PLAN_YARD, Hall.MAX_SOUTH - Hall.NORTH).grow(Balance.PLAN_AROUND)
	var spot := Vector2(at.x, at.z)
	# Podest und Treppe zum Parkplatz liegen gleich hinter der Hallenwand, dort ist man noch nicht im Lager.
	if Entrance.PIT.has_point(spot):
		return false
	return floor.has_point(spot) or wing_rect().grow(Balance.PLAN_AROUND).has_point(spot)


## Die eine Stelle, die über die Planung von oben entscheidet, je Person.
func may_plan(who: Player) -> bool:
	return not Balance.PLAN_ONLY_IN_HALL or in_warehouse(who.global_position)


## Halle 2 von oben, leer, solange nichts steht.
func wing_rect() -> Rect2:
	return Rect2(Wing.EAST - Wing.WIDTH, Wing.SOUTH - Wing.SECTION * _wing.built, Wing.WIDTH, Wing.SECTION * _wing.built)


## Ein- und Ausblenden, Drehen und Zoomen ändern alle Schilder zugleich. Jedes neu zu setzen, kostet:
## Darum ist je Bild nur jedes vierte dran, bis alle so weit sind.
func _show_rack_tags(racks: Array[Node], amount: float, brief: bool) -> void:
	const PARTS := 4
	var yaw := player.rig.camera.global_rotation.y
	var now := [amount, brief, absf(sin(yaw)) > 0.7, racks.size()]
	if now != _tags_shown:
		_tags_shown = now
		_tags_left = PARTS
	var part := Engine.get_process_frames() % PARTS
	for i in racks.size():
		if _tags_left <= 0 or warm_up or i % PARTS == part:
			(racks[i] as Store).show_tag(amount, yaw, brief)
	_tags_left -= 1


## Unmittelbar vor dem Zeichnen, wenn die Kamera für dieses Bild schon steht und alle Skripte fertig sind.
func _skip_outside() -> void:
	_script_time = (Time.get_ticks_usec() - _frame_begun) / 1000.0
	var camera := player.rig.camera
	camera.cull_mask = EVERYTHING if hall.sees_outside(camera) else EVERYTHING & ~Layers.OUTSIDE
	if not hall.sees_evening_sun(camera, $EveningSun as Node3D):
		camera.cull_mask &= ~Layers.EVENING
	spare_inside(hall.hides_inside(camera))
	var lift := player.vehicle as Forklift
	var eye := lift.rear_eye() if lift else null
	if eye:
		var at := Vector2(eye.global_position.x, eye.global_position.z)
		eye.cull_mask = (EVERYTHING if hall.sees_outside(eye) else EVERYTHING & ~Layers.OUTSIDE) & (~Layers.EVENING if hall.room_rect().has_point(at) else EVERYTHING)


## Vom Hof aus: Was die Hallenwand verdeckt, wird nicht gezeichnet, und Einrichtung wirft im Grundlicht keinen Schatten.
func spare_inside(on: bool) -> void:
	if get_viewport().use_occlusion_culling == on:
		return
	get_viewport().use_occlusion_culling = on
	($Sun as Light3D).shadow_caster_mask = SUN_CASTERS & ~Layers.INDOOR if on else SUN_CASTERS


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("cycle_quality"):
		Settings.change(&"grafik", (_quality + 1) % Quality.size())
		Settings.save()
		choose_quality(Settings.value(&"grafik"))
		message.emit(tr("Grafik: %s") % tr(QUALITY_NAMES[_quality]))


## Eine feste Grafikstufe oder Settings.AUTO: hoch beginnen und bei Bedarf herunterschalten.
func choose_quality(choice: int) -> void:
	_auto_quality = choice == Settings.AUTO
	_fewer_pixels = false
	_quality_watch.reset()
	_ask_screen()
	if _auto_quality:
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	set_quality(Quality.HIGH if _auto_quality else choice as Quality)


## Windows lässt sich mit der Antwort manchmal über 20 ms Zeit, darum fragt das kein Bild, sondern nur ein Wechsel ins Fenster.
func _ask_screen() -> void:
	_screen_rate = DisplayServer.screen_get_refresh_rate()


## Schaltet die Grafikstufe herunter, wenn das Spiel selbst auf Dauer zu langsam ist, und wieder hinauf,
## wenn reichlich Luft ist. work: eigene Arbeit am letzten Bild in Sekunden, 0 = unbekannt.
func watch_speed(delta: float, work := 0.0) -> void:
	if not _auto_quality:
		return
	# Ein Bildschirm mit 30 Hz zeigt nie mehr, das ist kein Ruckeln.
	var goal := 1.0 / (minf(60.0, _screen_rate) if _screen_rate > 0.0 else 60.0)
	var change := _quality_watch.feed(delta, work, goal, _quality == Quality.MEDIUM)
	# Unter Niedrig gibt es noch eine Stufe: weniger Bildpunkte.
	var level := clampi(_quality + int(_fewer_pixels) + change, 0, Quality.LOW + 1)
	if level == _quality + int(_fewer_pixels):
		return
	_fewer_pixels = level > Quality.LOW
	set_quality(mini(level, Quality.LOW) as Quality)
	message.emit(tr("Grafik: %s (automatisch)") % tr(QUALITY_NAMES[_quality]))


## Wie lange Prozessor und Grafikkarte am letzten Bild gearbeitet haben, ohne Warten; die längere Zeit zählt.
func _own_work() -> float:
	var view := get_viewport().get_viewport_rid()
	var gpu := RenderingServer.viewport_get_measured_render_time_gpu(view)
	if gpu <= 0.0:
		return 0.0
	return maxf(gpu, _script_time + RenderingServer.get_frame_setup_time_cpu() + RenderingServer.viewport_get_measured_render_time_cpu(view)) / 1000.0


## Mittel spart indirektes Licht, Niedrig zusätzlich Spiegelungen, Kantenglättung und die
## Flächenlichter; dafür wird das Grundlicht heller.
func set_quality(quality: Quality) -> void:
	_quality = quality
	var environment := ($WorldEnvironment as WorldEnvironment).environment
	environment.ssil_enabled = quality == Quality.HIGH
	environment.ssr_enabled = quality != Quality.LOW
	environment.ssao_enabled = quality != Quality.LOW
	environment.ambient_light_energy = 1.0 if quality == Quality.LOW else 0.32
	for lamp: Light3D in get_tree().get_nodes_in_group("lamps"):
		lamp.visible = quality != Quality.LOW
		lamp.shadow_enabled = quality == Quality.HIGH
	var viewport := get_viewport()
	var rich := quality != Quality.LOW
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	if _uses_fsr2():
		viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		_lines_scale = [0.77, 0.67][quality]
	else:
		viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if rich else Viewport.SCREEN_SPACE_AA_FXAA
		_lines_scale = [0.77, 0.77, 0.67 if _fewer_pixels else 1.0][quality]
	_fit_lines()
	# Ohne Lampen gäbe es nur gleichmäßiges Licht; die Aufnahme der Halle macht die Decke dunkler.
	for probe: ReflectionProbe in get_tree().get_nodes_in_group("hall_probe"):
		probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED if rich else ReflectionProbe.AMBIENT_ENVIRONMENT


## FSR 2 braucht zu jedem Programm der Grafikkarte ein zweites, zusammen rund 2,4 GB. Sie entstehen
## erst, wenn man es einschaltet.
func _uses_fsr2() -> bool:
	return _quality != Quality.LOW and Settings.value(&"glaettung") == Settings.FSR2


## Ein kleines Fenster hat ohnehin wenig Bildpunkte: Dort bleiben Schilder und Klemmbrett lesbar.
func _fit_lines() -> void:
	var viewport := get_viewport()
	var least := FULL_LINES if _quality == Quality.HIGH and not _uses_fsr2() else LEAST_LINES
	var scale := clampf(least / maxf(get_window().size.y, 1.0), _lines_scale, 1.0)
	viewport.scaling_3d_scale = scale
	if _uses_fsr2():
		viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
	else:
		viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR


func add_rack(at: Vector3, yaw: float, use := RackWear.USED) -> Rack:
	return add_store(&"regal", at, yaw, use)


## Neuer Lagerplatz: &"regal" oder &"boden". use: wie viel ein Regal schon mitgemacht hat, 0 = fabrikneu.
func add_store(kind: StringName, at: Vector3, yaw: float, use := RackWear.USED) -> Store:
	var store: Store = Rack.new() if kind == &"regal" else FloorBlock.new()
	if store is Rack:
		(store as Rack).use = use
	store.position = at
	store.rotation.y = yaw
	add_child(store)
	return store


func add_vehicle(vehicle: Vehicle, at: Vector3, yaw: float) -> Vehicle:
	vehicle.position = at
	vehicle.rotation.y = yaw
	vehicle.pallet_dropped.connect(_on_pallet_dropped)
	vehicle.jolted.connect(_on_jolted.bind(vehicle))
	add_child(vehicle)
	progress.has_jack = progress.has_jack or vehicle is PalletJack and vehicle is not HandJack and vehicle is not LongJack
	_tune(vehicle)
	vehicle.rest_on_ground()
	return vehicle


## Sie gehört von Anfang an zur Halle. Steht in einem älteren Spielstand etwas auf ihrem Platz,
## kommt sie davor zu stehen.
func _add_scrubber() -> void:
	var at := Scrubber.HOME
	var things := get_tree().get_nodes_in_group("stores") + get_tree().get_nodes_in_group("pallets") + get_tree().get_nodes_in_group("vehicles")
	while at.x > 4.0 and things.any(func(thing: Node3D) -> bool: return is_ancestor_of(thing) and thing.global_position.distance_to(at) < 2.3):
		at.x -= 1.0
	add_vehicle(Scrubber.new(), at, Scrubber.HOME_YAW)


func _tune(vehicle: Vehicle) -> void:
	var kind := &"stapler" if vehicle is Forklift else &"bt" if vehicle is LongJack else &"rad" if vehicle is Bicycle else &"ameise"
	var curves := progress.count(StringName(kind + "_kurve"))
	vehicle.drive_factor = progress.drive_factor(kind)
	vehicle.fork_factor = progress.fork_factor(kind)
	vehicle.start_factor = 1.0 + Balance.START_STEP * progress.count(StringName(kind + "_antritt"))
	vehicle.brake_factor = 1.0 + Balance.BRAKE_STEP * progress.count(StringName(kind + "_antritt")) + Balance.BT_BRAKE_STEP * progress.count(StringName(kind + "_bremse"))
	vehicle.load_hold = 1.0 + Balance.HOLD_STEP * progress.count(&"sichern")
	vehicle.grip_factor = 1.0 + Balance.GRIP_STEP * curves
	vehicle.curve_loss = 1.0 - Balance.CURVE_STEP * curves
	vehicle.load_share = 1.0 - Balance.LOAD_EASE * (progress.count(StringName(kind + "_last")) + progress.count(StringName(kind + "_zug")))
	Tuning.fit(vehicle, progress.count(StringName(kind + "_tempo")), progress.count(StringName(kind + "_hub")))


func pay(amount: int) -> bool:
	if money < amount:
		message.emit("Zu teuer")
		return false
	money -= amount
	return true


## Wohin die Planungskamera darf: über die Halle, und sobald sie steht, bis zu Halle 2.
func plan_area() -> Rect2:
	var area := hall.room_rect()
	if _wing.built > 0:
		area = area.expand(Vector2(Wing.EAST - Wing.WIDTH / 2, Wing._middle(_wing.built - 1)))
	return area


## Führt die Planungskamera sanft zu einer Stelle im Lager.
func look_at_spot(at: Vector3) -> void:
	player.rig.zoom_target = minf(player.rig.zoom_target, 1.0)
	create_tween().tween_property(player.rig, "plan_focus", Vector3(at.x, 0, at.z + 2.0), 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Bestellt eine volle Palette. Sie kommt nach kurzer Zeit im Wareneingang an.
func order_goods(good: StringName, by_hand := true) -> bool:
	if good in Goods.locked() and not Goods.shelved:
		message.emit(tr("%s gibt es ab Gang 1") % Goods.title(good))
		return false
	if good in Goods.locked():
		message.emit(tr("%s gibt es ab morgen") % Goods.title(good) if Ui.is_due(Goods.level_of(good)) \
				else tr("%s gibt es ab Lagerstufe %d") % [Goods.title(good), Goods.level_of(good)])
		return false
	if _free_inbound_slot() < 0:
		message.emit("Wareneingang voll: einlagern")
		return false
	var price := delivery_price(good)
	if not pay(price):
		return false
	var slot := _free_inbound_slot()
	_reserved[slot] = good
	message.emit(tr("%s bestellt") % Goods.title(good))
	var timer := get_tree().create_timer(DELIVERY_TIME, false, true)
	var delivery := {"good": good, "slot": slot, "paid": price, "timer": timer, "by_hand": by_hand}
	_coming.append(delivery)
	timer.timeout.connect(_deliver.bind(delivery))
	return true


## Die jüngste eigene Bestellung dieser Ware, die noch nicht ausgeladen wird, oder leer.
func open_delivery(good: StringName) -> Dictionary:
	for i in range(_coming.size() - 1, -1, -1):
		if _coming[i].good == good and _coming[i].by_hand:
			return _coming[i]
	return {}


## Nimmt sie zurück und zahlt den vollen Preis aus.
func take_back(good: StringName) -> bool:
	var delivery := open_delivery(good)
	if delivery.is_empty():
		return false
	_coming.erase(delivery)
	_reserved.erase(delivery.slot)
	money += delivery.paid
	message.emit(tr("%s abbestellt: +%s") % [Goods.title(good), Ui.euro(delivery.paid)])
	return true


func extend_hall() -> bool:
	if hall.is_building:
		return false
	var id := next_area()
	if id == &"":
		message.emit("Halle voll ausgebaut")
		return false
	return buy_upgrade(id)


## Womit der nächste Bereich gekauft wird, oder &"". Was schon zu haben ist, geht vor.
func next_area() -> StringName:
	for zone in Hall.ZONE_ORDER:
		if zone not in hall.open_zones and progress.is_open(Areas.BOUGHT_AS[zone][0]):
			return Areas.BOUGHT_AS[zone][0]
	var zone := hall.next_zone()
	return Areas.BOUGHT_AS[zone][0] if zone else &""


## Schaltet jeden gekauften Bereich frei. party: mit Welle und Konfetti, sonst still.
func open_bought(party := false) -> void:
	for zone in Hall.ZONE_ORDER:
		var needs: Array = Areas.BOUGHT_AS[zone]
		if zone in hall.open_zones or progress.count(needs[0]) < needs[1]:
			continue
		if party:
			_grow_hall(zone)
		else:
			hall.open_zone(zone)


## Ein Bereich ohne Kauf, etwa aus einem älteren Spielstand: Er gilt als bezahlt.
func _give_zone(zone: StringName) -> void:
	if zone:
		var needs: Array = Areas.BOUGHT_AS[zone]
		progress.owned[needs[0]] = maxi(progress.count(needs[0]), needs[1])
		hall.open_zone(zone)


func _grow_hall(zone: StringName) -> void:
	const FLIGHT := 0.6
	var area: Rect2 = Areas.ZONES[zone]
	var middle := Vector3(area.get_center().x, 0, area.get_center().y)
	player.rig.zoom_target = minf(player.rig.zoom_target, 1.0)
	if player.rig.is_plan():
		create_tween().tween_property(player.rig, "plan_focus", middle, FLIGHT).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	hall.open_zone(zone)
	_sweep_floor(area)
	var party := create_tween()
	party.tween_interval(1.1)
	party.tween_callback(_open_part.bind(middle, "+%d m²" % roundi(area.get_area())))


## Ein neuer Hallenteil ist fertig: goldene Welle, Konfetti, und was er bringt, steigt darüber auf.
func _open_part(at: Vector3, gain: String) -> void:
	_run_wave(at, 0.0, Color(1.0, 0.72, 0.15), 30.0, 1.6)
	Confetti.rain(self, at + Vector3.UP * 6.0, 16.0, 320, 2.2)
	_rise_text(gain, at + Vector3.UP * 1.5, 1.7 if player.rig.is_plan() else 0.8, Color(1.0, 0.8, 0.25), 1.2, 0.0, 3.0)
	built.emit()
	get_tree().call_group("avatars", "cheer")


## Eine helle Kante läuft einmal über die neue Fläche.
func _sweep_floor(area: Rect2) -> void:
	const TIME := 1.2
	var edge := MeshInstance3D.new()
	var beam := BoxMesh.new()
	beam.size = Vector3(area.size.x, 0.05, 0.16)
	edge.mesh = beam
	edge.material_override = Geo.material(Color(1.0, 0.75, 0.2), 0.5, 0.0, 3.0)
	edge.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	edge.position = Vector3(area.get_center().x, 0.04, area.position.y)
	add_child(edge)
	var tween := edge.create_tween()
	tween.tween_property(edge, "position:z", area.end.y, TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(edge.queue_free)


func delivery_price(good: StringName) -> int:
	return roundi(Goods.buy(good) * Goods.per_pallet(good) * progress.buy_factor() * progress.variety.effect(&"buy"))


## Was die Stufen der Sorten auf den Grundlohn legen.
func _known_extra(order: Order) -> int:
	var sum := 0
	for good: StringName in order.lines:
		sum += order.extra_for(good, progress.good_factor(good))
	return sum


func _demand_extra(order: Order) -> int:
	return roundi(order.extra_for(demand, DEMAND_FACTOR) * progress.good_factor(demand) * (Balance.PROMO_PAY if progress.count(&"aktuell") else 1.0))


## Was auf jeden Auftrag gleich wirkt. Mit Serie, wenn man ihn selbst verlädt.
func reward_factor(by_hand := false) -> float:
	return progress.income_factor() * weather.factor() * (progress.variety.effect(&"own") * progress.streak_factor() if by_hand else 1.0)


## Was dieser Auftrag jetzt einbringt. factor: reward_factor(), wenn man es für viele Aufträge auf einmal braucht.
func reward_for(order: Order, by_hand := false, factor := 0.0) -> int:
	return roundi((order.reward + _known_extra(order) + _demand_extra(order)) * (factor if factor > 0.0 else reward_factor(by_hand)) * order.size_factor() * order.share * (order.special if by_hand else 1.0)
			* (RUSH_FACTOR if by_hand and order.rush > 0.0 else 1.0) * (order.haste * order.clean * order.practice * order.neat * order.bond * (1.0 - order.damage) if by_hand else 1.0))


func buy_upgrade(id: StringName) -> bool:
	if not progress.is_unlocked(id) or progress.is_maxed(id):
		return false
	if id == &"tor" and _is_lane_blocked(Hall.EXPRESS_LANE):
		message.emit("Vor WA 3 ist ein Lagerplatz")
		return false
	if not pay(progress.price(id)):
		return false
	var opened := hall.open_zones.size()
	progress.add(id)
	open_bought(true)
	var news := Tuning.news(id, progress.count(id))
	if news != "":
		message.emit(news)
	if id == &"bahn" and progress.count(id) == 1:
		_open_part(Vector3(0, 0, player.global_position.z), "Förderbahn läuft")
	if id == &"kuehle":
		_grow_listing(Goods.level)
	if id == &"gang" and progress.count(id) == 1:
		fit_out_aisle()
		lend_forklift()
		message.emit("Gang 1 ist offen, der Stapler gehört dazu")
	elif hall.open_zones.size() > opened:
		message.emit(tr("%s ist offen") % tr(Areas.TITLES[hall.open_zones[-1]]))
	return true


## Mit Gang 1 kommen seine ersten Regale samt Ware, und ab da bestellen Kunden Regalware. Steht auf einem
## Platz etwas, kommt der nächste dran; Regale aus älteren Spielständen zählen mit. empty: Die Halle ist noch leer.
func fit_out_aisle(empty := false) -> void:
	Goods.shelved = true
	var shelved := Goods.of(&"regal")
	if shelved.is_empty():
		return
	var there := get_tree().get_nodes_in_group("racks").filter(func(rack: Rack) -> bool:
		return is_ancestor_of(rack) and Areas.zone_at(Vector2(rack.global_position.x, rack.global_position.z)) == &"gang_1").size()
	var racks: Array[Rack] = []
	for at in Areas.rack_spots(&"gang_1"):
		if there + racks.size() < FIRST_RACKS and (empty or ($Planner as Planner).can_place(&"regal", at, 0.0)):
			racks.append(add_rack(at, 0.0))
	if racks.is_empty():
		return
	for i in mini(shelved.size(), racks.size() * 2):
		_store(racks[i / 2], i % 2 * 2, shelved[i], Goods.per_pallet(shelved[i]))
	# Die Reserve steht über ihrem Greifplatz.
	_store(racks[0], Store.PER_LEVEL, shelved[0], Goods.per_pallet(shelved[0]))


## Mit Gang 1 kommt der alte Stapler: Ab da füllt man selbst nach. Wer schon einen hat, bekommt keinen zweiten.
func lend_forklift() -> void:
	if not get_tree().get_nodes_in_group("vehicles").any(func(vehicle: Vehicle) -> bool: return vehicle is Forklift and is_ancestor_of(vehicle)):
		add_vehicle(Forklift.new(), Vector3(7.4, 0, 21.8), 0.0)


## Umzug: Das Lager bleibt zurück, am neuen Standort beginnt das Spiel mit den Sternen neu.
func move_on() -> bool:
	if not progress.can_move():
		return false
	progress.move()
	if _keeps_save():
		_write_save({"version": SAVE_VERSION, "edition": SaveGuard.edition(), "time": Time.get_unix_time_from_system(), "progress": progress.to_save(),
				"day": {"number": day.number + 1}})
		get_tree().reload_current_scene()
	return true


func _is_lane_blocked(lane: int) -> bool:
	var area := Hall.outbound_lane(lane).grow(1.4)
	return get_tree().get_nodes_in_group("stores").any(func(rack: Store) -> bool:
		return area.has_point(Vector2(rack.global_position.x, rack.global_position.z)))


## Bricht das dritte Tor in die Westwand; sein Lkw kommt über die Landstraße.
func _open_express_gate() -> void:
	if Hall.express or _opening or progress.count(&"tor") == 0:
		return
	_opening = true
	# Hinter dem Laden sähe es niemand.
	while hall.is_building or player.in_menu:
		await get_tree().process_frame
	Hall.express = true
	if player.rig.is_plan():
		look_at_spot(Hall.from_docks(Vector3(Hall.EXPRESS_GATE, 0, Hall.FRONT + 4.0)))
	Dust.puff(self, Hall.from_docks(Vector3(Hall.EXPRESS_GATE, 0, Hall.FRONT + 0.4)), Vector2(1.0, 3.4))
	await hall.rebuild(true)
	set_quality(_quality)
	_opening = false
	message.emit("Express-Tor WA 3 ist offen")
	_open_part(Hall.from_docks(Vector3(Hall.EXPRESS_GATE, 0, Hall.FRONT + 6.0)), "WA 3 offen")


## Die zweite Halle folgt dem Ausbau; ein neuer Abschnitt wächst vor den Augen des Spielers.
func _grow_wing() -> void:
	var sections := progress.count(&"fluegel")
	# Gekauft wird im Laden: Gebaut wird erst, wenn er den Blick wieder freigibt.
	if sections <= _wing.built or _started and player.in_menu:
		return
	_wing.grow(sections, _started)
	if _started:
		_worth_seeing = 0.0 if player.rig.is_plan() else 30.0
		if player.rig.is_plan():
			look_at_spot(Vector3(Wing.EAST - Wing.WIDTH / 2, 0, Wing._middle(_wing.built - 1) - 6.0))
		var party := create_tween()
		party.tween_interval(1.6)
		party.tween_callback(_open_part.bind(Vector3(Wing.EAST - Wing.WIDTH / 2, Wing.HEIGHT, Wing._middle(_wing.built - 1)), tr("+%s/min") % Ui.euro(roundi(progress.wing_income() * 60.0 / _wing.built))))
		message.emit(tr("Halle 2: Abschnitt %d von %d") % [_wing.built, Wing.SECTIONS])


func _run_wing(delta: float) -> void:
	if progress.passive_income() == 0.0:
		return
	_wing_time += delta
	if _wing_time < WING_PAYOUT:
		return
	var amount := roundi(progress.passive_income() * _wing_time)
	_wing_time = 0.0
	money += amount
	report.note(amount)
	progress.earn(amount)


func _apply_upgrades() -> void:
	_open_express_gate()
	_grow_wing()
	hall.show_solar(progress.count(&"solar"), _started)
	player.walk_factor = progress.walk_factor()
	player.sprint_factor = progress.sprint_factor()
	player.breath_time = progress.breath()
	player.slide_factor = progress.slide_factor()
	player.laden_factor = progress.laden_factor()
	player.longer_arm = progress.longer_arm()
	player.fruit_grip = progress.fruit_grip()
	player.equip(progress.count(&"schuhe"), progress.count(&"tragen"), progress.level)
	for vehicle: Vehicle in get_tree().get_nodes_in_group("vehicles"):
		_tune(vehicle)


## Jede Arbeitskraft bleibt an ihrem Auftrag, bis er fertig ist oder die Ware dafür fehlt.
## Freie nehmen den ältesten, für den alles da ist.
func _let_staff_work(delta: float) -> void:
	var heads := staff.pickers()
	if heads == 0:
		return
	var left := {}
	# Der Einkäufer zählt alles in der Halle, auch die Reserve; das Personal nur, woran es darf: den Greifplatz.
	var in_hall := {}
	# Was das Personal gerade fährt, liegt gleich im Regal.
	for pallet in _all_pallets() + staff_cargo():
		var there := pallet.contents()
		var open := flow.phase < 2 or (pallet.collision_layer != 0 and flow.is_pickable(pallet))
		for good: StringName in there:
			in_hall[good] = in_hall.get(good, 0) + there[good]
			# Gepackt wird nur von Greifplätzen: Was oben steht, muss erst jemand nachstellen.
			if open and not pallet.is_reserve():
				left[good] = left.get(good, 0) + there[good]
	if progress.count(&"einkaeufer"):
		_restock(in_hall)
	var free := range(heads)
	# Den eiligen packt man selbst; das Personal lässt seine Ware stehen.
	var hurried := rush_order()
	if hurried:
		_take(hurried, left)
	# Was man selbst angefangen hat, nimmt einem niemand weg, auch nicht die Ware, die dafür noch fehlt.
	var own := Guide.left_work(self)
	var begun: Order = own.get("order")
	if begun and begun != hurried:
		for good: StringName in begun.lines:
			left[good] = maxi(left.get(good, 0) - maxi(begun.lines[good] - int(own.have.get(good, 0)), 0), 0)
	for order in orders:
		if order == hurried:
			continue
		if order.helper >= 0 and _take(order, left):
			free.erase(order.helper)
		else:
			Flow.bays.erase(order.helper)
			order.helper = -1
	var taken: Array[Order] = []
	for order in orders:
		if day.takes_orders() and order != hurried and order != begun and not (order.job and order.job.own) and order.quirks.is_empty() and order.helper < 0 and not order.packed \
				and not free.is_empty() and flow.can_pack() and _take(order, left):
			order.helper = free.pop_front()
			if Flow.dispatch:
				flow.claim_bay(order.helper)
			taken.append(order)
	for order in taken:
		if order.job:
			jobs.refill(order.job)
	var finished: Array[Order] = []
	for order in orders:
		if order.helper >= 0:
			# Fertig ist, was wirklich auf der Palette liegt; Tempo und Schulung stecken im Gehen und Greifen.
			if delta < Balance.CREW_SKIPS and staff.bodies:
				order.work = crew.most_done(order)
			else:
				# So viel Zeit auf einmal geht niemand mit: Dann zählt, was in ihr zu schaffen ist.
				order.work += delta * crew.pace(order.helper) * staff.picker_pace(order.helper) * progress.variety.effect(&"staff") / progress.work_time()
			if order.work >= 1.0:
				finished.append(order)
	for order in finished:
		_ship_by_staff(order)


## Verplant die Ware für einen Auftrag, wenn genug davon übrig ist.
func _take(order: Order, left: Dictionary) -> bool:
	var there := crew.picked(order)
	for good: StringName in order.lines:
		if left.get(good, 0) < order.lines[good] - there.get(good, 0):
			return false
	for good: StringName in order.lines:
		left[good] = left.get(good, 0) - (order.lines[good] - there.get(good, 0))
	return true


## Woher das Personal eine Ware holt: zuerst von unten, angebrochene Paletten vor vollen.
func sources_of(good: StringName) -> Array[Pallet]:
	var found := _open_pallets().filter(func(pallet: Pallet) -> bool: return good in pallet.crates)
	# Zahlen statt eines Vergleichs in GDScript: Höhe, dann Kisten, dann die Stelle in found.
	var order := PackedInt64Array()
	for i in found.size():
		order.append((roundi(found[i].global_position.y) * 100 + found[i].crates.size()) * 100000 + i)
	order.sort()
	var result: Array[Pallet] = []
	for key in order:
		result.append(found[posmod(key, 100000)])
	return result


## Woher man einzelne Kisten nimmt: wie sources_of, aber ohne die Reserve oben im Regal.
func pick_sources(good: StringName) -> Array[Pallet]:
	return sources_of(good).filter(func(pallet: Pallet) -> bool: return not pallet.is_reserve())


## Ganze Paletten dieser Ware, die als Nachschub taugen: Reserve oben im Regal, dann frisch Geliefertes.
func reserve_of(good: StringName) -> Array[Pallet]:
	var result: Array[Pallet] = []
	var fresh: Array[Pallet] = []
	for pallet in _all_pallets():
		if pallet.crates.is_empty() or pallet.crates[0] != good or pallet.stack:
			continue
		if pallet.is_reserve():
			result.append(pallet)
		elif pallet.brings_bonus():
			fresh.append(pallet)
	return result + fresh


## Was an den Greifplätzen fehlt, das Dringendste zuerst: [{store, column, good, state, from}].
## state: &"leer" – nichts mehr zu greifen, Nachschub steht bereit (from, eine ganze Palette); &"fehlt" – leer, und nirgends
## ist Nachschub; &"knapp" – geht zur Neige (from, wenn es Reserve gibt). Höchstens zweimal je Sekunde neu gerechnet.
func refill_needs() -> Array[Dictionary]:
	var now := Engine.get_physics_frames()
	if _needs_at >= 0 and now - _needs_at < 30:
		return _needs
	_needs_at = now
	_needs = []
	var stores := get_tree().get_nodes_in_group("stores")
	var picked := {}
	for store: Store in stores:
		for column in Store.PER_LEVEL * store.pick_levels():
			var pallet := store.slots[column]
			if pallet and not pallet.crates.is_empty():
				picked[pallet.crates[0]] = picked.get(pallet.crates[0], 0) + pallet.crates.size()
	var supply := {}
	var asked := {}
	var rank := {&"leer": 0, &"fehlt": 1, &"knapp": 2}
	for store: Store in stores:
		for column in Store.PER_LEVEL:
			var state := store.pick_state(column)
			if state == &"":
				continue
			var good := store.wares[column]
			if not Goods.all().has(good):
				store.wares[column] = &""
				continue
			var above := store.reserve_above(column).filter(func(pallet: Pallet) -> bool: return pallet.crates and pallet.crates[0] == good)
			if state == &"leer" and above.is_empty():
				# Dieselbe Ware wird woanders gegriffen: kein Mangel. Ist die Spalte ganz leer, gehört sie wieder niemandem.
				if picked.get(good, 0) > 0 or asked.has(good):
					if store.slots[column] == null and store.reserve_above(column).is_empty() and picked.get(good, 0) > 0:
						store.wares[column] = &""
					continue
				asked[good] = true
			if not supply.has(good):
				supply[good] = reserve_of(good)
			var from: Pallet = above[0] if above else (supply[good][0] if supply[good] else null)
			if state == &"leer" and from == null:
				state = &"fehlt"
			_needs.append({"store": store, "column": column, "good": good, "state": state, "from": from})
	_needs.sort_custom(func(one: Dictionary, other: Dictionary) -> bool: return rank[one.state] < rank[other.state])
	return _needs


## Leere Greifplätze leuchten am Boden: gelb, wenn Reserve bereitsteht, rot, wenn Nachschub fehlt.
func _show_needs() -> void:
	if _needs_at >= 0 and Engine.get_physics_frames() - _needs_at < 30:
		return
	var tints := {}
	for need in refill_needs():
		if need.state == &"knapp":
			continue
		if not tints.has(need.store):
			tints[need.store] = [Color.TRANSPARENT, Color.TRANSPARENT, Color.TRANSPARENT]
		tints[need.store][need.column] = Balance.NEED_REFILL if need.state == &"leer" else Balance.NEED_MISSING
	const NONE := [Color.TRANSPARENT, Color.TRANSPARENT, Color.TRANSPARENT]
	for store: Store in get_tree().get_nodes_in_group("stores"):
		store.show_needs(tints.get(store, NONE))


## Alle Staplerfahrer des Personals; stower ist der erste.
func stowers() -> Array[Stower]:
	var result: Array[Stower] = []
	result.assign(get_tree().get_nodes_in_group("stowers"))
	return result


## Was das Personal gerade auf der Gabel hat: Es liegt gleich im Regal.
func staff_cargo() -> Array[Pallet]:
	var result: Array[Pallet] = []
	for he in stowers():
		result.append_array(he.cargo())
	return result


## Die Palette, die gerade jemand in dieses Fach bringt, sonst null.
func _brought(rack: Store, index: int) -> Pallet:
	for he in stowers():
		var pallet := he.brings(rack, index)
		if pallet:
			return pallet
	return null


## Paletten, an die das Personal darf: nicht auf Fahrzeugen, nicht auf dem Weg, ab Phase 2 nur am Greifplatz.
func _open_pallets() -> Array[Pallet]:
	return _all_pallets().filter(flow.is_pickable)


## Alles, was in der Halle steht und nicht schon bereitgestellt ist.
func _all_pallets() -> Array[Pallet]:
	var result: Array[Pallet] = []
	for pallet: Pallet in get_tree().get_nodes_in_group("pallets"):
		if pallet.collision_layer != 0 and pallet.staged == null:
			result.append(pallet)
	return result


## Räumt eine leere Palette weg.
func tidy(pallet: Pallet) -> void:
	pallet.remove_from_group("pallets")
	pallet.set_carried(true)
	pallet.queue_free()


## Gebucht wird alles sofort. Nur das Aussehen der Paletten folgt nach und nach, siehe _show_emptied().
func _ship_by_staff(order: Order) -> void:
	var there := crew.picked(order)
	for good: StringName in order.lines:
		var missing: int = order.lines[good] - there.get(good, 0)
		for pallet in pick_sources(good) + staff_cargo():
			while missing > 0 and good in pallet.crates:
				pallet.crates.remove_at(pallet.crates.rfind(good))
				missing -= 1
			if pallet not in _emptied:
				_emptied.append(pallet)
			if pallet.crates.is_empty() and not flow.keeps_empty(pallet):
				# Leere Paletten räumt das Personal weg, sonst wäre der Platz verloren. Ab Phase 2 bleiben sie im Fach
				# stehen, bis der Stapler sie holt.
				tidy(pallet)
			if missing == 0:
				break
	if Flow.dispatch:
		# Fertig gepackt steht sie am Versandstellplatz. Geld gibt es erst an der Warenabgabe, siehe hand_over().
		var helper := order.helper
		flow.pack(order, crew.hand_off(order))
		crew.learn(helper)
		return
	crew.hand_off(order)
	if order.job:
		jobs.stage_by_staff(order)
	else:
		_settle_order(order, Crew.bay(order.lane, order.helper), false)
	crew.learn(order.helper)


## Warenabgabe: Die Palette des Personals ist am Tor. Jetzt erst zählt sie, und ist der Auftrag damit vollständig,
## kommt das Geld.
func hand_over(order: Order, pallet: Pallet, lane: int) -> void:
	order.packed = false
	var at := pallet.global_position
	if order.job:
		jobs.stage_by_staff(order)
	else:
		_settle_order(order, at, false)
	pallet.remove_from_group("pallets")
	pallet.set_carried(true)
	send_off(pallet, lane)


## Zeigt je Bild auf einer Palette, was das Personal ihr entnommen hat: Alle in einem Zug hielten das Bild an.
func _show_emptied() -> void:
	while not _emptied.is_empty():
		var pallet: Variant = _emptied.pop_back()
		if is_instance_valid(pallet) and not pallet.is_queued_for_deletion():
			pallet._refresh()
			return


## Der Einkäufer bestellt, bis alle offenen Aufträge gedeckt sind und noch eine halbe Palette übrig bleibt.
func _restock(there: Dictionary) -> void:
	var short := {}
	var asked := 0
	var urgent: Array[StringName] = []
	var asked_for := {}
	for order in orders:
		for good: StringName in order.lines:
			asked_for[good] = asked_for.get(good, 0) + int(order.lines[good])
	var booked := {}
	for good: StringName in _reserved.values():
		booked[good] = booked.get(good, 0) + 1
	for good in Goods.listed():
		var wanted: int = asked_for.get(good, 0)
		# Regalware gibt es zu viel verschiedene, um alles vorzuhalten: nur, was schon da ist oder jemand will.
		if wanted == 0 and Goods.is_pack(good) and not there.has(good):
			continue
		asked += 1
		if wanted > there.get(good, 0) + crates_coming(good):
			urgent.append(good)
		wanted += Goods.per_pallet(good) / 2 - there.get(good, 0) - Goods.per_pallet(good) * booked.get(good, 0)
		if wanted > 0:
			short[good] = float(wanted) / Goods.per_pallet(good)
	# Jede Ware höchstens ihren Anteil am Wareneingang: Sonst stehen dort drei Sorten, und alle Aufträge warten auf die vierte.
	var most := maxi(Report.INBOUND_SLOTS / maxi(asked, 1), 1)
	var placed := _reserved.values()
	for pallet: Pallet in get_tree().get_nodes_in_group("pallets"):
		# Angebrochene unter der Hälfte zählen nicht: Sonst käme wegen vier letzter Kisten kein Nachschub.
		if pallet.brings_bonus() and not pallet.crates.is_empty() and pallet.crates.size() * 2 >= Goods.per_pallet(pallet.crates[0]):
			placed.append(pallet.crates[0])
	# Was am meisten fehlt, zuerst: Sonst nimmt die erste Ware im Katalog der letzten jeden freien Platz weg.
	var goods := short.keys()
	# Und davor, was auf der eigenen angefangenen Palette fehlt: Sonst räumt man Platz frei, und es kommt immer etwas für andere.
	var own := Guide.left_work(self)
	var mine: Array = own.order.lines.keys().filter(func(good: StringName) -> bool:
			return good in urgent and own.have.get(good, 0) < own.order.lines[good]) if own else []
	goods.sort_custom(func(one: StringName, other: StringName) -> bool:
			return short[one] > short[other] if (one in mine) == (other in mine) else one in mine)
	# Vorrat nur, solange für alles, was schon wartet oder kommt, ein Fach frei ist.
	var room := {&"regal": shelf_room(&"regal"), &"boden": shelf_room(&"boden")}
	for good: StringName in goods:
		var kind := Goods.store(good)
		if good not in urgent and room[kind] <= 0:
			continue
		if placed.count(good) < most and money >= delivery_price(good) and free_inbound_slots().size() > (0 if good in urgent else Balance.INBOUND_SPARE):
			order_goods(good, false)
			room[kind] -= 1


## Freie Fächer dieser Art, abzüglich der Paletten, die noch hineinsollen oder unterwegs sind.
func shelf_room(kind: StringName) -> int:
	var free := 0
	for store: Store in get_tree().get_nodes_in_group("stores"):
		if store.kind() == kind:
			free += store.slots.count(null)
	for pallet: Pallet in get_tree().get_nodes_in_group("pallets"):
		if pallet.brings_bonus() and not pallet.crates.is_empty() and Goods.store(pallet.crates[0]) == kind:
			free -= 1
	free -= staff_cargo().filter(func(pallet: Pallet) -> bool: return not pallet.crates.is_empty() and Goods.store(pallet.crates[0]) == kind).size()
	return free - _reserved.values().filter(func(good: StringName) -> bool: return Goods.all().has(good) and Goods.store(good) == kind).size()


func _settle_order(order: Order, at: Vector3, by_hand: bool) -> void:
	if by_hand:
		_count_streak(order)
	var amount := reward_for(order, by_hand)
	# Vor der Zahlung: Die kann eine Stufe bringen, und die hebt den Lohn schon wieder.
	var steps := receipt_steps(order, amount)
	if by_hand and order.rush > 0.0:
		Confetti.rain(self, at + Vector3.UP * 4.5, 6.0, 140)
	orders.erase(order)
	_book(order, amount, by_hand)
	paid.emit(amount, at, by_hand)
	if by_hand:
		_show_receipt(steps, at)
	else:
		show_amount(amount, at)
	if by_hand:
		message.emit((tr("Eilauftrag #%d verladen: +%s") if order.rush > 0.0 else tr("Auftrag #%d verladen: +%s")) % [order.number, Ui.euro(amount)])
	if orders.is_empty():
		_order_timer = minf(_order_timer, 3.0)


## Serie und Stapelübung: je Palette einmal, auch wenn man sie noch einmal zurückholt.
func _count_streak(order: Order) -> void:
	if order.counted:
		return
	order.counted = true
	progress.extend_streak()
	if order.is_stacked():
		progress.stats[&"stacked"] += 1
		Stack.easy = progress.stats[&"stacked"] < Stack.strict().first


## Bucht eine Palette: Geld, Zähler, verkaufte Ware.
func _book(order: Order, amount: int, by_hand: bool) -> void:
	money += amount
	_lane_pay[order.lane] += amount
	_lane_own[order.lane] = _lane_own[order.lane] or by_hand
	report.note(amount, order.lane)
	progress.ship(order.sold(), amount, by_hand)
	if by_hand:
		progress.stats[&"rushed"] += int(order.rush > 0.0)
		progress.stats[&"swift"] += int(order.haste > 1.0)
		progress.stats[&"clean"] += int(order.clean > 1.0)
	for good: StringName in order.lines:
		var sold: int = order.lines[good] if order.contents.is_empty() else mini(order.lines[good], order.contents.get(good, 0))
		progress.sell(good, roundi(Goods.in_crates(good, sold)))


## Was eine selbst gepackte Palette zählt, sobald sie dasteht. Unvollständige zählen erst, wenn sie nachgebessert sind.
func count_by_hand(order: Order, pallet: Pallet) -> void:
	if order.counted or order.flaws.has("missing") or order.flaws.has("wrong"):
		return
	_count_streak(order)
	var record: bool = progress.haste(order.effort(), order.seconds, order.is_stacked()) == Progress.HASTE[0]
	quirk_watch.settle(order, pallet)
	progress.note_time(order.effort(), order.seconds, order.is_stacked())
	if record:
		Confetti.rain(self, pallet.global_position + Vector3.UP * 4.5, 6.0, 140)
		message.emit(tr("Neue Bestzeit: %s") % Order.clock(order.seconds))


## Alle Paletten des Auftrags sind da: Es gibt das ganze Geld auf einmal, sie rollen in den Lkw, und der fährt ab.
func close_job(job: Job) -> void:
	var at := Crew.bay(job.lane, 0)
	var line := _waiting[job.lane]
	for order in job.staged:
		_book(order, order.earned, order.by_hand)
		if order.by_hand and is_instance_valid(order.place):
			at = order.place.global_position
			order.place.remove_from_group("pallets")
			line.append({"pallet": order.place, "tween": null})
	var amount := job.amount()
	if job.own:
		closing_job = true
		job_done.emit(job)
	paid.emit(amount, at, job.own)
	closing_job = false
	if job.own:
		_show_receipt(job_steps(job), at)
		message.emit(tr("Auftrag #%d komplett: +%s") % [job.number, Ui.euro(amount)])
	else:
		show_amount(amount, at)
	if job.size > 1:
		# Was das Personal gerade fertig hat, soll noch mit.
		_leave_at[job.lane] = _clock + (2.0 if job.staged[-1].by_hand else 8.0)
	if orders.is_empty():
		_order_timer = minf(_order_timer, 3.0)


## Die Abrechnung eines großen Auftrags: je Palette eine Zeile, dann die Summe.
func job_steps(job: Job) -> Array[String]:
	var steps: Array[String] = []
	for i in job.staged.size():
		var order := job.staged[i]
		var line := tr("Palette %d  +%s") % [i + 1, Ui.euro(order.earned)]
		steps.append(line + ("  (%s)" % order.flaw_text() if order.flaws else ""))
	steps.append("+" + Ui.euro(job.amount()))
	return steps


## Die Zeilen der Abrechnung: Grundlohn, dann alles, was ihn vervielfacht, zuletzt die Summe.
func receipt_steps(order: Order, amount: int) -> Array[String]:
	var steps: Array[String] = []
	var known := _known_extra(order)
	if known > 0:
		steps.append(tr("Warenkunde  +%s") % Ui.euro(roundi(known * progress.income_factor())))
	var extra := _demand_extra(order)
	if extra > 0:
		steps.append(tr("%s gefragt  +%s") % [Goods.title(demand), Ui.euro(roundi(extra * progress.income_factor()))])
	if progress.streak_factor() > 1.0:
		steps.append(tr("%d. in Serie  %s") % [progress.streak, Ui.times(progress.streak_factor())])
	if order.rush > 0.0:
		steps.append(tr("Eilauftrag  %s") % Ui.times(RUSH_FACTOR))
	if order.haste > 1.0:
		steps.append("%s  %s" % [tr(progress.haste(order.effort(), order.seconds, order.is_stacked()).get("name", "")), Ui.times(order.haste)])
	if order.clean > 1.0:
		steps.append(tr("Saubere Fahrt  %s") % Ui.times(order.clean))
	if order.neat > 1.0:
		steps.append(tr("Sauber gestapelt  %s") % Ui.times(order.neat))
	if order.bond > 1.0:
		steps.append(tr("Im Verband  %s") % Ui.times(order.bond))
	if order.damage > 0.0:
		steps.append(tr("Eingedrückt  −%d %%") % ceili(order.damage * 100.0))
	if order.practice > 1.0:
		steps.append(tr("Fahrpraxis  +%d %%") % roundi((order.practice - 1.0) * 100.0))
	steps.append_array(order.special_lines)
	if progress.variety.effect(&"own") > 1.0:
		steps.append("%s  %s" % [Variety.day_name(progress.variety.today), Ui.times(progress.variety.effect(&"own"))])
	if weather.factor() > 1.0:
		steps.append(tr("Regen  %s") % Ui.times(weather.factor()))
	if not steps.is_empty():
		steps.push_front(tr("Lohn  %s") % Ui.euro(roundi(order.reward * progress.income_factor())))
	steps.append("+" + Ui.euro(amount))
	return steps


## Selbst verladen: Die Abrechnung baut sich über der Palette auf, die Summe springt heraus,
## und eine grüne Welle läuft über die Ladebahn.
func _show_receipt(steps: Array[String], at: Vector3) -> void:
	var big := 1.6 if player.rig.is_plan() else 1.0
	var beat := 0.32
	var last := (steps.size() - 1) * beat
	var lane := _signed_lane(at)
	for i in steps.size():
		var total := i == steps.size() - 1
		var spot := at + Vector3.UP * (2.1 + (0.2 if not total else 0.0) + (steps.size() - 1 - i) * 0.4 * big)
		if lane >= 0:
			spot = _below_sign(lane, 2.0 + i * 0.7 + (0.3 if total else 0.0))
		var line := _rise_text(steps[i], spot, (0.62 if total else 0.3) * big,
				Color(1.0, 0.8, 0.25) if total else Color(0.94, 0.96, 1.0), 0.5 if lane < 0 else 0.2, i * beat, last + 2.6)
		line.name = "Receipt"
		var pop := line.create_tween()
		line.scale = Vector3.ONE * 0.01
		pop.tween_interval(i * beat)
		pop.tween_property(line, "scale", Vector3.ONE, 0.32 if total else 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_run_wave(at, last)
	if progress.streak % 5 == 0:
		Confetti.rain(self, at + Vector3.UP * 4.5, 6.0, 180)


func _run_wave(at: Vector3, wait: float, tint := Color(0.25, 1.0, 0.45), wide := 11.0, seconds := 1.1) -> void:
	var look := ShaderMaterial.new()
	look.shader = load("res://assets/shaders/beacon.gdshader")
	look.set_shader_parameter("tint", tint)
	look.set_shader_parameter("strength", 0.0)
	var wave := MeshInstance3D.new()
	wave.name = "Wave"
	wave.mesh = PlaneMesh.new()
	(wave.mesh as PlaneMesh).size = Vector2.ONE
	wave.material_override = look
	wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wave.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	wave.position = Vector3(at.x, 0.06, at.z)
	add_child(wave)
	var tween := wave.create_tween()
	tween.tween_interval(wait)
	tween.tween_property(wave, "scale", Vector3(wide, 1, wide), seconds).from(Vector3(1.5, 1, 1.5)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(look, "shader_parameter/strength", 0.0, seconds).from(1.0)
	tween.tween_callback(wave.queue_free)


func rush_order() -> Order:
	for order in orders:
		if order.rush > 0.0:
			return order
	return null


## Ab und zu hat es ein Kunde eilig. Läuft die Zeit ab, ist es wieder ein normaler Auftrag.
func _run_rush(delta: float) -> void:
	var order := rush_order()
	if order:
		order.rush = maxf(order.rush - delta, 0.0)
		if order.rush == 0.0:
			message.emit(tr("Auftrag #%d eilt nicht mehr") % order.number)
			order = null
	else:
		_rush_timer -= delta * progress.variety.effect(&"rush")
		if _rush_timer <= 0.0:
			_rush_timer = rng.randf_range(RUSH_PAUSE.x, RUSH_PAUSE.y)
			order = _rushable()
			if order == null:
				_rush_timer = 5.0
			else:
				order.rush = RUSH_TIME
				order.helper = -1
				order.work = 0.0
				rushed.emit(order)
	_rush_sign.show_order(order, delta)


## Ab und zu wollen alle dieselbe Ware: Sie zahlt mehr, und jeder neue Auftrag enthält sie.
func _run_demand(delta: float) -> void:
	if demand:
		demand_left -= delta
		if demand_left <= 0.0:
			message.emit(tr("%s: nicht mehr gefragt") % Goods.title(demand))
			demand = &""
		return
	_demand_timer -= delta * progress.variety.effect(&"demand")
	if _demand_timer > 0.0 or progress.stat(&"shipped") < 3:
		return
	var there := stock()
	var goods := Goods.listed().filter(func(good: StringName) -> bool: return good != _last_demand and (there.has(good) or not Goods.is_pack(good)))
	start_demand(goods[rng.randi_range(0, goods.size() - 1)])


func start_demand(good: StringName) -> void:
	_demand_timer = rng.randf_range(DEMAND_PAUSE.x, DEMAND_PAUSE.y)
	demand = good
	_last_demand = good
	demand_left = DEMAND_TIME
	demanded.emit(good)


## Der neueste Auftrag, für den alles da ist und an dem noch niemand richtig arbeitet.
func _rushable() -> Order:
	# Erst wenn man weiß, wie das Verladen geht.
	if progress.stat(&"shipped") < 2:
		return null
	var there := stock()
	for i in range(orders.size() - 1, -1, -1):
		var order := orders[i]
		if order.job == null and order.work < 0.15 and order.lines.keys().all(func(good: StringName) -> bool: return there.get(good, 0) >= order.lines[good]):
			return order
	# Eilig ist immer nur eine Palette. Liegt keine einzelne aus, kommt eine dazu, wenn die Ware reicht.
	if not _has_mix():
		return null
	_new_order(false, 1)
	var extra := orders[-1]
	if extra.lines.keys().all(func(good: StringName) -> bool: return there.get(good, 0) >= extra.lines[good]):
		return extra
	orders.erase(extra)
	return null


func stock() -> Dictionary:
	var result := {}
	for pallet: Pallet in get_tree().get_nodes_in_group("pallets"):
		if pallet.staged:
			continue
		var contents := pallet.contents()
		for good: StringName in contents:
			result[good] = result.get(good, 0) + contents[good]
	return result


## Was die Taste am Leitstand gerade bringt.
func call_hint() -> String:
	if progress.stat(&"shipped") < CALL_AFTER:
		return tr("Kunden anrufen   ·   erst %d Aufträge verladen") % CALL_AFTER
	if call_left > 0.0:
		return tr("Leitung besetzt   ·   frei in %s") % Order.clock(call_left)
	if jobs.count_open() > progress.max_orders():
		return "Kunden anrufen   ·   erst einen Auftrag verladen"
	return tr("E  Kunden anrufen   ·   Auftrag %s") % Ui.times(CALL_FACTOR)


func can_call() -> bool:
	return progress.stat(&"shipped") >= CALL_AFTER and call_left <= 0.0 and jobs.count_open() <= progress.max_orders()


## Ein Stammkunde bestellt sofort und zahlt mehr. Er nimmt möglichst nur, was auf Lager ist,
## und darf die Auftragsliste um einen Platz überziehen.
func call_customer() -> bool:
	if not can_call():
		called.emit(false)
		return false
	_new_order(false, 1)
	var there := stock()
	var in_stock := func(order: Order) -> bool:
		return order.lines.keys().all(func(good: StringName) -> bool: return there.get(good, 0) >= order.lines[good])
	for attempt in 40:
		if in_stock.call(orders[-1]):
			break
		# Neue Mischungen auszudenken hielte das Bild an: Es gilt, was bereitliegt.
		if mixes_ahead and _listed_packs() and not _ahead.has():
			break
		orders[-1] = _draw_order(demand if attempt < 20 and _has_mix() else &"", _packs_there(there))
	var order := orders[-1]
	order.reward = roundi(order.reward * CALL_FACTOR)
	call_left = CALL_PAUSE
	message.emit(tr("Stammkunde: Auftrag #%d zahlt %s") % [order.number, Ui.times(CALL_FACTOR)])
	called.emit(true)
	return true


## Neue Aufträge, soweit Platz ist. Mehrere auf einmal gehen alle zum selben Tor.
func _new_wave(count: int) -> int:
	var had := orders.size()
	for i in count:
		if jobs.count_open() >= progress.max_orders():
			break
		_new_order()
	var pallets := 0
	for order: Order in orders.slice(had):
		var lead := orders[had]
		if count > 1 and order.is_express() == lead.is_express():
			order.lane = lead.lane
			if order.job:
				order.job.lane = lead.lane
		pallets += order.job.size if order.job else 1
	return pallets


## quirky: vielleicht mit Besonderheit. size: so viele Paletten, 0 = was zur Lagerstufe passt.
func _new_order(quirky := true, size := 0) -> void:
	if size == 0:
		size = jobs.next_size()
	_order_count += 1
	var order := _draw_order(demand, _packs_there(stock()))
	orders.append(order)
	if quirky:
		_dress(order)
	jobs.begin(order, size)


## Eine weitere Palette für einen großen Auftrag.
func draw_part(job: Job) -> Order:
	_order_count += 1
	var order := _draw_order(demand, _packs_there(stock()))
	order.job = job
	order.move_to(job.lane)
	return order


## Sie ist jetzt dran und liegt oben: Man packt einen Auftrag Palette für Palette ab.
func lay_out(order: Order) -> void:
	order.move_to(order.job.lane)
	orders.push_front(order)
	_dress(order)
	order.lane = order.job.lane


## Vielleicht mit Besonderheit. Zu einer Doppelfuhre kommt der zweite Auftrag gleich mit.
func _dress(order: Order) -> void:
	var open := orders.filter(func(other: Order) -> bool: return not other.quirks.is_empty()).size()
	if progress.variety.dress_rare(order, progress.stat(&"own")):
		return
	if progress.variety.dress(order, progress.stat(&"own"), open):
		_order_count += 1
		var twin := _draw_order(demand, _packs_there(stock()))
		if order.job:
			order.lane = order.job.lane
			twin.move_to(order.lane)
		orders.append(twin)
		progress.variety.join(order, twin)


## Neues und Schwereres sagt sich einmal an, jeder Tag am Anfang.
func _announce_variety() -> void:
	var variety := progress.variety
	variety.appeared.connect(func(id: StringName) -> void:
		message.emit("%s: %s" % [tr(Variety.QUIRKS[id].name), tr(Variety.QUIRKS[id].hint)]))
	variety.grade_reached.connect(func(id: StringName, grade: int) -> void:
		message.emit(tr("%s, Stufe %d: zahlt %s") % [tr(Variety.QUIRKS[id].name), grade + 1, Ui.times(Variety.QUIRKS[id].pay[grade])]))
	variety.rare_came.connect(func(id: StringName) -> void:
		message.emit(tr("Seltener Kunde: %s") % tr(Rarities.name_of(id))))
	variety.rare_won.connect(func(id: StringName, tier: int) -> void:
		Confetti.rain(self, player.global_position + Vector3.UP * 4.5, 3.0, 70)
		message.emit(tr("%s: Stempel in %s") % [tr(Rarities.name_of(id)), tr(Rarities.MEDALS[tier].name)]))
	variety.day_began.connect(func(id: StringName) -> void:
		_show_storing_pay()
		# In der Besprechung hat man ihn gerade selbst gewählt.
		if id != &"normal" and not day.running:
			message.emit(Variety.day_name(id)))


func _draw_order(sure: StringName, there: Array[StringName]) -> Order:
	_note_unsold()
	var mix := _ahead.take(there, sure)
	var order := Order.random(_order_count, rng, sure, there, mix)
	if mix and order.lines != mix:
		_ahead.give_back(mix)
	return order


## Liegt eine Mischung für den nächsten Auftrag bereit, oder braucht er keine?
func _has_mix() -> bool:
	return not mixes_ahead or _listed_packs().is_empty() or demand and not Goods.is_pack(demand) or _ahead.has(demand)


func _listed_packs() -> Array[StringName]:
	return Goods.of(&"regal").filter(Goods.is_pack)


func _think_ahead() -> void:
	if not mixes_ahead:
		return
	Stack.warm()
	_ahead.collect()
	var sure := demand if Goods.is_pack(demand) else &""
	if _ahead.wants_more(sure):
		_note_unsold()
		var listed := _listed_packs()
		if listed:
			_ahead.start(_order_count + 1, listed, _packs_there(stock()), rng.randi(), sure)


## Regalware, von der genug für einen Auftrag da ist.
func _packs_there(there: Dictionary) -> Array[StringName]:
	var result: Array[StringName] = []
	for good: StringName in there:
		if Goods.is_pack(good) and there[good] >= Goods.grip(good) * 4:
			result.append(good)
	return result


## Je Ware die Stelle auf dem Weg durch die Reihen, an der man sie zuerst von Hand greifen kann.
func ways() -> Dictionary:
	var result := {}
	for pallet in _open_pallets():
		if pallet.global_position.y < Guide.HAND_HEIGHT:
			var way := Route.way(pallet)
			for good: StringName in pallet.contents():
				result[good] = minf(result.get(good, INF), way)
	return result


func _sort_orders() -> void:
	var there := ways()
	for order in orders:
		order.sort_lines(there)


func _store(rack: Store, index: int, good: StringName, count: int) -> void:
	var pallet := Pallet.create(good, count)
	add_child(pallet)
	pallet.global_transform = rack.slot_transform(index)
	rack.put(pallet, index)


func _deliver(delivery: Dictionary) -> void:
	if delivery not in _coming:
		return
	var good: StringName = delivery.good
	var slot: int = delivery.slot
	var truck := hall.trucks[Hall.INBOUND_GATES.find(_inbound_gate(slot))]
	if not truck.has_room():
		message.emit(tr("%s kommen mit dem nächsten Lkw") % Goods.title(good))
	# Und nie in die Reihe, aus der gerade jemand etwas holt: Er käme nicht mehr heraus.
	while not truck.has_room() or _is_row_busy(slot):
		await get_tree().physics_frame
		if delivery not in _coming:
			return
	_coming.erase(delivery)
	truck.unload()
	_roll_in(_spawn_inbound(good, slot), slot)
	message.emit(tr("%s sind da") % Goods.title(good))


## Ältere Spielstände wissen nicht, wer eine Palette gepackt hat. Fertige am Versandplatz sind vom Personal. Sortenreine hat
## nur dann sicher der Spieler begonnen, wenn es noch niemanden sonst gibt.
func _guess_owner(pallet: Pallet) -> void:
	pallet.by_crew = Flow.station_at(pallet.global_position) == Flow.VERSAND or orders.any(func(order: Order) -> bool: return order.packed and order.matches(pallet))
	# Das Personal selbst ist hier noch nicht geladen.
	if not pallet.by_crew and Staffing.PICKERS.all(func(post: StringName) -> bool: return progress.count(post) == 0):
		pallet.begun = _clock


func _is_row_busy(slot: int) -> bool:
	var at := Hall.inbound_slot(slot)
	return crew != null and crew.haulers().any(func(member: CrewMember) -> bool: return member.hauling != null and member.hauling.uses_row(at)) \
			or get_tree().get_nodes_in_group("vehicles").any(func(vehicle: Vehicle) -> bool: return Hauling.is_in_row(vehicle.global_position, at))


func _spawn_inbound(good: StringName, slot := 0) -> Pallet:
	var pallet := Pallet.create(good, Goods.per_pallet(good))
	pallet.transform = Hall.inbound_place(slot)
	pallet.fresh = true
	add_child(pallet)
	return pallet


func _inbound_gate(slot: int) -> float:
	var goal := Hall.to_docks(Hall.inbound_slot(slot)).x
	var gate := Hall.INBOUND_GATES[0]
	for x in Hall.INBOUND_GATES:
		if absf(x - goal) < absf(gate - goal):
			gate = x
	return gate


## Rollt eine Lieferung aus dem Lkw auf ihren Platz, durch die Lücken zwischen den Stellplätzen.
func _roll_in(pallet: Pallet, slot: int) -> void:
	const SPEED := 2.6
	var goal := Hall.inbound_slot(slot)
	var gate := _inbound_gate(slot)
	var along := Hall.to_docks(goal).x
	var track := gate + signf(along - gate)
	if is_equal_approx(along, gate) and slot >= 6:
		track = gate + 1.0
	pallet.set_carried(true)
	pallet.position = Hall.from_docks(Vector3(track, goal.y, Hall.FRONT - 6.0))
	pallet.reset_physics_interpolation()
	var tween := pallet.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(pallet, "position:x", goal.x, (goal.x - pallet.position.x) / SPEED).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if track != along:
		tween.tween_property(pallet, "position:z", goal.z, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func() -> void:
		pallet.set_carried(false)
		_reserved.erase(slot)
		# In der Planung zählt schon die Kachel hoch, dort stünde der Text nur im Weg.
		if not player.rig.is_plan():
			_rise_text("+%d %s" % [pallet.crates.size(), Goods.title(pallet.crates[0])], goal + Vector3.UP * (pallet.height() + 0.65),
					0.16, Goods.mark(pallet.crates[0]).lerp(Color.WHITE, 0.55), 0.4)
		Dust.puff(self, goal, Vector2(1.65, 1.25), 0.0, 0.7))


func _free_inbound_slot() -> int:
	var free := free_inbound_slots()
	# Lieber an ein Tor, an dem gerade ein Lkw mit Ware steht: Am anderen hielte die Bestellung den Platz nur besetzt.
	# Und erst den einen ganz ausladen, dann den anderen. Sonst sind beide zugleich unterwegs, und es kommt gar nichts.
	var best := -1
	var most := -1
	for slot in free:
		var truck := hall.trucks[Hall.INBOUND_GATES.find(_inbound_gate(slot))]
		if truck.has_room() and truck.loads > most:
			best = slot
			most = truck.loads
	return best if best >= 0 or free.is_empty() else free[0]


func is_on_the_way(good: StringName) -> bool:
	return good in _reserved.values()


## Bestellte Kisten, die noch nicht in der Halle sind.
func crates_coming(good: StringName) -> int:
	return Goods.per_pallet(good) * _coming.filter(func(delivery: Dictionary) -> bool: return delivery.good == good).size()


func reserved_slots() -> Array:
	return _reserved.keys()


func is_reserved(slot: int) -> bool:
	return _reserved.has(slot)


func reserved_good(slot: int) -> StringName:
	return _reserved[slot]


## Bis die Lieferung für diesen Platz am Tor ist; 0, sobald sie hereinrollt.
func seconds_until(slot: int) -> float:
	for delivery in _coming:
		if delivery.slot == slot:
			return (delivery.timer as SceneTreeTimer).time_left
	return 0.0


func free_inbound_slots() -> Array[int]:
	var area := AABB(Hall.inbound_slot(0), Vector3.ZERO)
	for slot in Report.INBOUND_SLOTS:
		area = area.expand(Hall.inbound_slot(slot))
	area = area.grow(SLOT_REACH)
	var near: Array[Vector3] = []
	for pallet in Pallet.near(get_tree(), area.get_center(), area.size.length() / 2):
		var at := pallet.global_position
		if area.has_point(at):
			near.append(at)
	var result: Array[int] = []
	for slot in Report.INBOUND_SLOTS:
		var spot := Hall.inbound_slot(slot)
		if not _reserved.has(slot) and near.all(func(at: Vector3) -> bool: return at.distance_to(spot) > SLOT_REACH):
			result.append(slot)
	return result


## Steht die Palette in einer WA-Bahn, wird sie gegen die offenen Aufträge geprüft.
## Kleine Prämien für eigene Arbeit, unabhängig vom Auftrag.
## Zuschlag für das erreichte Tagesziel.
## Was die Pappresse für den Karton einer leeren Palette bringt. Ohne Presse nichts.
func pay_cardboard() -> void:
	if progress.count(&"presse"):
		pay_goal(maxi(roundi(Progress.USUAL_PROFIT * progress.income_factor() * Balance.PRESS_PAY), 1))


func pay_goal(amount: int) -> void:
	money += amount
	report.note(amount)
	progress.earn(amount)


func _tip(base: float) -> int:
	var amount := tip_amount(base)
	money += amount
	report.note(amount)
	progress.earn(amount)
	return amount


func _fade_grips(delta: float) -> void:
	grip_left = maxf(grip_left - delta, 0.0)
	if grip_left == 0.0:
		grips = 0


func tip_amount(base: float) -> int:
	return maxi(roundi(base * progress.income_factor()), 1)


func show_cheer(member: CrewMember) -> void:
	# In der Planung steht das ×2 schon am Namensschild.
	if not player.rig.is_plan():
		_rise_text(["Auf geht's!", "Volle Kraft!", tr("Los, %s!") % member.nickname][rng.randi() % 3],
				member.global_position + Vector3.UP * 2.4, 0.16, CrewMember.GOLD)
	Confetti.rain(self, member.global_position + Vector3.UP * 2.6, 0.8, 24)
	Noises.play(self, &"wood", member.global_position + Vector3.UP, -4.0, 1.6)
	Pad.rumble(0.3, 0.1)


## Eine Arbeitskraft ist aufgestiegen.
func show_promotion(member: CrewMember, level: int) -> void:
	member.level = level
	var faster := roundi(Progress.SKILL_PACE * (level - 1) * 100.0)
	message.emit(tr("%s, Stufe %d: packt %d %% schneller") % [member.nickname, level, faster])
	var big := 2.4 if player.rig.is_plan() else 1.0
	_rise_text(tr("Stufe %d!") % level, member.global_position + Vector3.UP * 2.7, 0.24 * big, CrewMember.GOLD)
	Confetti.rain(self, member.global_position + Vector3.UP * 3.0, 1.2, 50)
	member.celebrate()


func pay_finder(base: float, title: String, at: Vector3) -> void:
	_rise_text("%s\n+%s" % [tr(title), Ui.euro(_tip(base))], at, 0.16, Color(1.0, 0.8, 0.25))


## Womit die Tour die nächste Einlager-Prämie malnimmt.
func tour_factor() -> float:
	return 1.0 + TOUR_STEP * mini(tour, TOUR_FULL - 1)


## Was eine frische Palette beim Einlagern bringt, factor 2 für eine Punktlandung.
func storing_pay(factor := 1.0) -> int:
	var skill := progress.practice_factor(player.vehicle.key) if player.vehicle else 1.0
	return maxi(roundi(STORE_PAY * factor * tour_factor() * skill * progress.variety.effect(&"store") * progress.income_factor()), 1)


func _show_storing_pay() -> void:
	var text := "+" + Ui.euro(storing_pay())
	Pallet.precise_bonus = "+" + Ui.euro(storing_pay(2.0))
	if text == Pallet.bonus:
		return
	Pallet.bonus = text
	for pallet: Pallet in get_tree().get_nodes_in_group("pallets"):
		pallet.show_bonus()


func _reward_storing(pallet: Pallet) -> void:
	pallet.fresh = false
	player.stored_in_row += 1
	var precise := Store.is_precise(pallet.missed, pallet.askew)
	var factor := tour_factor()
	var amount := _tip(STORE_PAY * factor * (2.0 if precise else 1.0) * progress.variety.effect(&"store") * progress.practice_factor(pallet.carrier))
	tour += 1
	tour_left = TOUR_TIME
	if tour % TOUR_FULL == 0:
		progress.stats[&"tours"] += 1
	_show_storing_pay()
	var title := tr("Punktlandung!" if precise else "Volle Tour!" if tour % TOUR_FULL == 0 else "Eingelagert")
	if factor > 1.0:
		title += "  " + Ui.times(factor)
	_rise_text("%s\n+%s" % [title, Ui.euro(amount)],
			pallet.global_position + Vector3.UP * (pallet.height() + 0.25), 0.12, Color(1.0, 0.8, 0.25) if precise else Color(0.98, 0.98, 0.95), 0.5)
	if precise:
		Pad.rumble.call_deferred(0.7, 0.16)
	progress.stats[&"stored"] += 1
	progress.stats[&"precise"] += int(precise)
	stored.emit(precise)
	storing_paid.emit("%s  +%s" % [title, Ui.euro(amount)])


## Zahlt für neue richtige Ware, mit jedem Griff in Folge mehr. 0, wenn sie schon zählte. Jede Obstkiste zählt als Griff,
## auch wenn vier auf einmal kommen: Sonst kostete der Vierergriff Geld.
func _reward_grip(order: Order, pallet: Pallet) -> int:
	var right := 0
	var there := pallet.contents()
	for good: StringName in order.lines:
		right += mini(order.lines[good], there.get(good, 0))
	if right <= order.gripped:
		return 0
	var steps := 1 if Goods.is_pack(pallet.crates.back()) else right - order.gripped
	progress.stats[&"gripped"] += right - order.gripped
	order.gripped = right
	var pay := 0
	for i in steps:
		grips = mini(grips + 1, MAX_GRIPS)
		pay += _tip(GRIP_PAY * grips)
	grip_span = GRIP_TIME * steps
	grip_left = grip_span
	gripped.emit(grips)
	return pay


## Zählt die Meter jeder Palette auf der Gabel. Wer weit genug kam, ohne anzustoßen, sieht den Zuschlag.
func _ride(vehicle: Vehicle, delta: float) -> void:
	var sway := 0.0
	# Mehrere Paletten auf einmal sind trotzdem nur eine Fahrt.
	if vehicle.has_fork and not vehicle.loads().is_empty():
		progress.drive(vehicle.key, absf(vehicle.speed) * delta)
	for pallet: Pallet in vehicle.loads():
		var before := pallet.rides_clean()
		pallet.driven += absf(vehicle.speed) * delta
		pallet.ride(vehicle, delta)
		sway = maxf(sway, pallet.ride_load.swing)
		pallet.carrier = vehicle.key
		if pallet.rides_clean() and not before and _is_wanted(pallet):
			_rise_text(tr("Saubere Fahrt  %s") % Ui.times(Progress.CLEAN_FACTOR * progress.variety.effect(&"clean")), pallet.global_position + Vector3.UP * 1.9, 0.2, CrewMember.GOLD)
	# Das Knarren dazu, sobald die Fahrzeugklänge es kennen.
	if vehicle.sounds and &"sway" in vehicle.sounds:
		vehicle.sounds.set(&"sway", minf(sway, 1.0))


## Passt sie zu einem offenen Auftrag?
func _is_wanted(pallet: Pallet) -> bool:
	return orders.any(func(order: Order) -> bool: return order.matches(pallet))


## Kisten rutschen in der Kurve von der Palette. push: Richtung nach außen.
func spill_crates(pallet: Pallet, goods: Array[StringName], from: Array[Transform3D], push: Vector3) -> void:
	PackNoises.collapse(self, pallet.global_position, goods)
	Pad.rumble(0.7, 0.3)
	var units := Goods.units(goods)
	for i in mini(units.size(), from.size()):
		LooseCrate.drop(self, units[i][0], from[i], push * rng.randf_range(1.2, 2.4), units[i][1])
	message.emit("Der Stapel ist gekippt: aufheben und neu setzen")


func _on_jolted(force: float, vehicle: Vehicle) -> void:
	Noises.play(self, &"impact", vehicle.global_position, clampf(-13.0 + force * 3.0, -11.0, 0.0), 0.78 if vehicle is LongJack else 1.0)
	Pad.rumble(clampf(force / 4.0, 0.2, 1.0), 0.18)
	day.upset(&"sanft")
	var lost := false
	for pallet: Pallet in vehicle.loads():
		lost = lost or (not pallet.jolted and _is_wanted(pallet))
		pallet.jolted = true
		pallet.shake(force * Balance.ROUGH_BUMP)
	if lost:
		message.emit("Angestoßen: keine saubere Fahrt")


func _on_pallet_dropped(pallet: Pallet) -> void:
	# Schwere Paletten wirbeln Staub auf und sind am Gamepad zu spüren.
	var weight := clampf(pallet.height() / Pallet.TALL, 0.0, 1.0)
	if pallet.rack == null:
		Dust.puff(self, pallet.global_position, Vector2(1.25, 1.65), pallet.global_rotation.y, 0.4 + 0.4 * weight)
	Pad.rumble(0.25 + 0.35 * weight, 0.1)
	if pallet.rack and pallet.fresh:
		_reward_storing(pallet)
	if flow.take_back(pallet):
		return
	# Der Hinweis „Verladen“ steht überall, wo sie zählt. Während die Gabel sinkt, rollt man oft noch ein Stück:
	# Stand er eben noch da, gibt es dafür etwas Spielraum dazu.
	var promised := pallet.promised >= 0.0 and _clock - pallet.promised < PROMISE
	var lane := lane_at(pallet.global_position, LANE_SLACK + (Balance.LANE_ROLL if promised else 0.0))
	if lane < 0:
		if promised:
			message.emit("Zu weit gerollt: Palette auf die Ladebahn stellen")
		return
	var packed := flow.packed_order(pallet)
	if packed:
		hand_over(packed, pallet, lane)
		return
	var here := _orders_at(lane)
	var order := order_for(here, pallet)
	if order:
		jobs.stage(order, pallet)
	elif here.is_empty():
		message.emit(tr("Kein Auftrag für WA %d") % (lane + 1))
	else:
		message.emit(tr("Auftrag #%d: %s") % [here[0].number, here[0].difference(pallet)])


## Die Werte stehen in Balance, Abschnitt Ladebahn.
const LANE_SLACK := Balance.LANE_SLACK
const STAGED_SLACK := Balance.STAGED_SLACK
const PROMISE := Balance.LANE_PROMISE


## Ladebahn, auf der dieser Punkt liegt, oder -1.
## slack: so weit (m) darf er daneben liegen. Kommen so zwei Bahnen in Frage, zählt keine.
static func lane_at(at: Vector3, slack := 0.0) -> int:
	var point := Vector2(at.x, at.z)
	var near := -1
	var many := false
	for lane in Hall.outbound_gates().size():
		var area := Hall.outbound_lane(lane)
		if area.has_point(point):
			return lane
		if slack > 0.0 and area.grow(slack).has_point(point):
			many = many or near >= 0
			near = lane
	return -1 if many else near


## Offene Aufträge für dieses Tor, eilige zuerst.
func _orders_at(lane: int) -> Array[Order]:
	var here := orders.filter(func(order: Order) -> bool: return order.lane == lane)
	here.sort_custom(func(a: Order, b: Order) -> bool: return a.rush > b.rush)
	return here


## Für welchen dieser Aufträge die Palette hier abgegeben wird: der genau passende, sonst der ähnlichste. null, wenn sie
## leer ist, nichts Bestelltes trägt, reine Lagerware ist oder fertig gepackt an ein anderes Tor gehört.
func order_for(here: Array[Order], pallet: Pallet) -> Order:
	for order in here:
		if order.matches(pallet):
			return order
	if pallet.crates.is_empty() or pallet.rack or finished_order(pallet):
		return null
	var best := Order.best_for(here.filter(func(order: Order) -> bool: return order.helper < 0), pallet)
	if best == null or Guide.is_stock(pallet, best):
		return null
	return best if best.lines.keys().any(func(good: StringName) -> bool: return good in pallet.crates) else null


## Der eigene Auftrag, für den diese Palette fertig gepackt ist, sonst null.
func finished_order(pallet: Pallet) -> Order:
	for order in orders:
		if order.helper < 0 and order.matches(pallet):
			return order
	return null


## Was das Absetzen der ganzen Ladung hier bringt, für den Hinweis am Bildrand.
func drop_hint(vehicle: Vehicle) -> String:
	var loads := vehicle.loads()
	var many := loads.size() > 1
	var what := tr("Alle %d Paletten absetzen") % loads.size() if many else Player.DROP
	var done: Array[Order] = []
	for pallet: Pallet in loads:
		# Dieselbe Grenze wie beim Absetzen: Was hier steht, gilt dann auch.
		var lane := lane_at(pallet.global_position, LANE_SLACK)
		if lane < 0:
			continue
		var here: Array[Order] = _orders_at(lane).filter(func(order: Order) -> bool: return order not in done)
		var fitting := order_for(here, pallet)
		if fitting:
			appraise(fitting, pallet)
			done.append(fitting)
			pallet.promised = _clock
		elif not many and finished_order(pallet):
			# Fertig gepackt, nur am falschen Tor: nicht mit dem Auftrag vergleichen, der hier gerade wartet.
			var right := finished_order(pallet)
			what = tr("Absetzen   ·   Auftrag #%d gehört an WA %d") % [right.number, right.lane + 1]
			player.unwanted = true
		elif not many:
			what = tr(Player.DROP) + "   ·   " + (tr("Auftrag #%d: %s") % [here[0].number, here[0].difference(pallet)] if here else tr("kein Auftrag für WA %d") % (lane + 1))
	if done.is_empty():
		return what
	# Bei mehreren steigt der Lohn mit der Serie von Palette zu Palette, also ohne Betrag.
	if many:
		return tr("%s   ·   %d davon verladen") % [what, done.size()]
	var order := done[0]
	var pay := Ui.euro(reward_for(order, true))
	if order.flaws:
		player.unwanted = true
		return tr("Abgeben   ·   nur +%s   ·   %s") % [pay, order.flaw_text()]
	if order.job and order.job.size > 1:
		return tr("Bereitstellen   ·   +%s") % pay
	return tr("Verladen   ·   +%s") % pay


func _ship(order: Order, pallet: Pallet) -> void:
	appraise(order, pallet)
	var again := order.counted
	var first := (progress.shelf_pace if order.is_stacked() else progress.pace) == 0.0 and order.seconds >= 0.0
	var record: bool = progress.haste(order.effort(), order.seconds, order.is_stacked()) == Progress.HASTE[0]
	_settle_order(order, pallet.global_position, true)
	if not again:
		quirk_watch.settle(order, pallet)
		progress.note_time(order.effort(), order.seconds, order.is_stacked())
	if record:
		Confetti.rain(self, pallet.global_position + Vector3.UP * 4.5, 6.0, 140)
		message.emit(tr("Neue Bestzeit: %s") % Order.clock(order.seconds))
	elif first:
		message.emit(tr("Verladen in %s: schneller zahlt mehr") % Order.clock(order.seconds))
	pallet.remove_from_group("pallets")
	pallet.set_carried(true)
	send_off(pallet, order.lane)


## Was diese Palette für diesen Auftrag jetzt wert ist, mit allen Zuschlägen und Mängeln.
func appraise(order: Order, pallet: Pallet) -> void:
	_time(order, pallet)
	order.check(pallet)


## Die Uhr des Auftrags läuft seit der ersten Kiste, die man selbst auf die Palette gestellt hat.
func _time(order: Order, pallet: Pallet) -> void:
	order.seconds = _clock - pallet.begun if pallet.begun >= 0.0 else -1.0
	order.haste = progress.haste(order.effort(), order.seconds, order.is_stacked()).get("factor", 1.0)
	if order.haste > 1.0:
		order.haste *= progress.variety.effect(&"haste")
	order.clean = Progress.CLEAN_FACTOR * progress.variety.effect(&"clean") if pallet.rides_clean() else 1.0
	order.special = QuirkWatch.factor(order, pallet)
	order.special_lines = QuirkWatch.lines(order, pallet)
	order.practice = progress.practice_factor(pallet.carrier)
	order.rate(pallet)
	if order.neat > 1.0 and get_tree().get_nodes_in_group("lying").any(func(heap: Node) -> bool: return heap is Fallen and heap.broken):
		# Solange Bruch in der Halle liegt, lobt niemand die Ordnung.
		order.neat = 1.0
		order.bond = 1.0


func _time_own_work() -> void:
	var work := Guide.own_work(self)
	for order in orders:
		order.share = 1.0
		order.flaws = {}
		if work.get("order") == order and work.pallet:
			_time(order, work.pallet)
		else:
			order.seconds = -1.0
			order.haste = 1.0
			order.clean = 1.0
			order.practice = 1.0
			order.special = 1.0
			order.neat = 1.0
			order.bond = 1.0
			order.damage = 0.0


## Verlädt eine bezahlte Palette. Ist der Lkw gerade unterwegs, wartet sie gestapelt direkt am Tor.
func send_off(pallet: Pallet, lane: int) -> void:
	var truck := truck_at(lane)
	var line := _waiting[lane]
	if truck.has_room() and line.is_empty():
		truck.load_up(pallet)
		_pay_full_truck(lane)
		return
	var piled := line.filter(func(entry: Dictionary) -> bool: return entry.tween != null)
	if piled.size() >= Truck.CAPACITY:
		# Mehr passt nicht ans Tor. Bezahlt ist sie längst.
		pallet.queue_free()
		return
	# Vier je Reihe: zwei nebeneinander, zwei übereinander, dann die nächste Reihe davor.
	var side := piled.size() % 2
	var row := piled.size() / 4
	var top := 0.0
	for i in range(row * 4 + side, piled.size(), 2):
		top += (piled[i].pallet as Pallet).height()
	var spot := Hall.from_docks(Vector3(Hall.outbound_gates()[lane] + (side - 0.5) * 1.26, top, Hall.FRONT + 0.45 + row * 0.84))
	var tween := pallet.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_trans(Tween.TRANS_SINE)
	tween.tween_property(pallet, "global_position", Vector3(spot.x, top + 0.1, spot.z), 1.2)
	tween.parallel().tween_property(pallet, "global_rotation", Vector3(0, PI / 2, 0), 1.2)
	tween.tween_property(pallet, "global_position:y", top, 0.2)
	line.append({"pallet": pallet, "tween": tween})


func _load_waiting() -> void:
	for lane in mini(_waiting.size(), served_lanes()):
		var truck := truck_at(lane)
		var line := _waiting[lane]
		while not line.is_empty() and truck.has_room():
			if line[0].tween == null:
				# Aus der Bahn rollen sie nacheinander hinein, nicht alle durcheinander hindurch.
				if _clock < _load_next.get(lane, 0.0):
					break
				_load_next[lane] = _clock + 0.9
			var next: Dictionary = line.pop_front()
			if next.tween:
				(next.tween as Tween).kill()
			(next.pallet as Pallet).set_carried(true)
			truck.load_up(next.pallet)
			_pay_full_truck(lane)
		if _leave_at.get(lane, 0.0) > 0.0 and _clock >= _leave_at[lane] and line.is_empty() and truck.is_docked():
			_leave_at[lane] = 0.0
			truck.leave_soon()
			_pay_full_truck(lane)


## So viel bringt der Lkw an diesem Tor nach jetzigem Stand, wenn er voll abfährt.
func full_truck_bonus(lane: int) -> int:
	return roundi(_lane_pay[lane] * FULL_TRUCK * progress.variety.effect(&"truck"))


## Prämie, sobald die letzte Palette in den Lkw rollt.
func _pay_full_truck(lane: int) -> void:
	var truck := truck_at(lane)
	if not truck.is_leaving():
		return
	# Fährt er nach einem fertigen Auftrag halb voll ab, gibt es den entsprechenden Teil.
	var bonus := roundi(full_truck_bonus(lane) * minf(float(truck.loads) / Truck.CAPACITY, 1.0))
	var own := _lane_own[lane]
	_lane_pay[lane] = 0
	_lane_own[lane] = false
	if bonus <= 0:
		return
	money += bonus
	report.note(bonus, lane)
	progress.earn(bonus)
	var gate := Hall.from_docks(Vector3(Hall.outbound_gates()[lane], 1.6, Hall.FRONT + 1.0))
	show_amount(bonus, gate)
	if own:
		_run_wave(gate, 0.0, Color(0.1, 1.0, 0.35), 5.0, 1.2)
		message.emit((tr("Lkw an WA %d voll: +%s") if truck.loads >= Truck.CAPACITY else tr("Lkw an WA %d fährt ab: +%s")) % [lane + 1, Ui.euro(bonus)])


## Ausgänge mit Lkw. Während das Express-Tor entsteht, ist seiner noch nicht da.
func served_lanes() -> int:
	return mini(Hall.outbound_gates().size(), hall.trucks.size() - Hall.INBOUND_GATES.size())


func truck_at(lane: int) -> Truck:
	return hall.trucks[Hall.INBOUND_GATES.size() + lane]


## Einnahmen und Ausgaben steigen dort auf, wo sie entstehen. In der Planung größer, sie ist weit weg.
func show_amount(amount: int, at: Vector3) -> void:
	var lane := _signed_lane(at)
	_rise_text(("+" if amount > 0 else "−") + Ui.euro(absi(amount)), at + Vector3.UP * 2.0 if lane < 0 else _below_sign(lane, 2.4),
			0.9 if player.rig.is_plan() else 0.55, Color(1.0, 0.8, 0.25) if amount > 0 else Color(1.0, 0.45, 0.35), 1.6 if lane < 0 else 0.3)


## Ladebahn an dieser Stelle, wenn darüber gerade ihr Schild steht, sonst -1.
func _signed_lane(at: Vector3) -> int:
	if player.rig.is_plan() and at.x < Hall.WEST + 9.0:
		for lane in Hall.outbound_gates().size():
			if absf(Hall.gate_z(Hall.outbound_gates()[lane]) - at.z) < 1.6:
				return lane
	return -1


## Im Bild unter dem Schild der Ladebahn, egal wie die Karte gedreht ist.
func _below_sign(lane: int, far: float) -> Vector3:
	return marks.lane_spot(lane) - player.rig.camera.global_basis.y * far


## Was in einem älteren Spielstand schon da oder bestellt ist, bleibt zu haben, auch wenn es heute erst später käme.
func _keep_goods() -> void:
	Goods.kept.clear()
	var there := stock()
	for order in orders + jobs.list.reduce(func(all: Array[Order], job: Job) -> Array[Order]: return all + job.ahead, [] as Array[Order]):
		there.merge(order.lines)
	for good: StringName in there:
		if Goods.is_pack(good) and (not Goods.shelved or Goods.level_of(good) > Goods.level) and not Goods.is_cool(good):
			Goods.kept.append(good)


## Neues verlangen Kunden beim ersten Mal nur in kleiner Menge. Am Anfang ist alles neu, dann gilt das nicht.
func _note_unsold() -> void:
	Goods.unsold.assign(Goods.listed().filter(func(good: StringName) -> bool:
		return Goods.is_pack(good) and Goods.level_of(good) > 1 and not progress.sold.has(good)))


## Mit der Lagerstufe wächst das Sortiment. Die neuen Umkartons entstehen nebenbei.
func _grow_listing(level: int) -> void:
	var before := Goods.listed()
	Goods.level = level
	Goods.cool = progress.count(&"kuehle")
	var fresh := Goods.listed().filter(func(good: StringName) -> bool: return good not in before)
	if fresh:
		# Am Feierabend liest das niemand: Dann steht es am Morgen da.
		_new_goods.append_array(fresh)
		if not progress.at_evening:
			tell_new_goods()
	Packs.fetch(fresh.filter(Goods.is_pack))


func tell_new_goods() -> void:
	if _new_goods:
		message.emit(tr("Neu im Sortiment: %s") % ", ".join(_new_goods.map(_with_trait)))
	_new_goods.clear()


## „Rotwein (zerbrechlich)“
func _with_trait(good: StringName) -> String:
	var kind := Goods.trait_of(good)
	return "%s (%s)" % [Goods.title(good), Words.of(TRAIT_NAMES[kind])] if kind else Goods.title(good)


## Ein Stapel hat nachgegeben: Die Packungen landen neben der Palette, einzelne sind eingedrückt.
func scatter(pallet: Pallet, pieces: Array[Stack.Piece], way := Vector3.ZERO) -> void:
	var from := pallet.global_transform * Transform3D(Basis.IDENTITY, Vector3.UP * Pallet.SIZE.y)
	var falling: Array[StringName] = []
	for piece in pieces:
		for n in piece.count:
			falling.append(piece.good)
	PackNoises.collapse(self, pallet.global_position, falling)
	day.upset(&"heil")
	Pad.rumble(0.8, 0.35)
	var out := way
	for piece in pieces if way == Vector3.ZERO else []:
		out += Vector3(piece.at.x, 0, piece.at.z)
	var angle := atan2(out.x, out.z) if out.length() > 0.05 else PI / 2
	var shards := false
	var wet := Balance.SPILL_FALL
	for i in pieces.size():
		var piece := pieces[i]
		for n in piece.count:
			if rng.randf() < Balance.CRUSH_CHANCE:
				piece.hurt = mini(piece.hurt + 1, piece.count)
		var places: Array[Transform3D] = []
		for n in piece.count:
			places.append(from * PackView.spot(piece))
		var broken := 0
		var chance := Breakage.chance(piece.good, Breakage.fall_speed(places[-1].origin.y + piece.size().y))
		for n in piece.count:
			broken += int(rng.randf() < chance)
		var at := _free_floor(pallet, angle, i)
		if broken < piece.count:
			Fallen.drop(self, piece.good, piece.count - broken, mini(piece.hurt, piece.count - broken), at, places.slice(broken))
		if broken > 0:
			# Ein Rest je Griff ist gut zu greifen, der Inhalt läuft aus.
			Fallen.drop(self, piece.good, 1, 1, at + Vector3(0.3, 0, 0.25), places.slice(0, 1), true)
			wet -= Breakage.pour(at, piece.good, broken, (at - pallet.global_position).normalized(), not shards and Breakage.is_glass(piece.good), wet)
			shards = shards or Breakage.is_glass(piece.good)
			_replace(piece.good)
	Dust.puff(self, pallet.global_position, Vector2(1.6, 2.0), pallet.global_rotation.y, 0.7)
	var lying := get_tree().get_nodes_in_group("lying").filter(func(node: Node) -> bool: return node is Fallen)
	# Bruch verschwindet zuerst. Muss Heiles weichen, darf es niemandem fehlen.
	lying.sort_custom(func(a: Fallen, b: Fallen) -> bool: return a.broken and not b.broken)
	for i in lying.size() - MOST_FALLEN:
		lying[i].remove_from_group("lying")
		lying[i].queue_free()
		if not lying[i].broken:
			_replace(lying[i].good)
	message.emit("Der Stapel ist gekippt: aufheben und neu setzen")


## Eine lose Packung prallt mit diesem Schwung auf, geworfen oder gefallen. Sie zerbricht, bleibt nach den normalen
## Stapelregeln auf einer Palette stehen oder liegt einfach da. Ein harter Treffer wirft den Stapel um.
func land(crate: LooseCrate, velocity: Vector3) -> void:
	if not is_instance_valid(crate) or crate.is_queued_for_deletion():
		return
	PackNoises.hit(self, crate.good, crate.global_position, velocity.length())
	if not Goods.is_pack(crate.good):
		Throwing.land(self, crate, velocity)
		return
	var good := crate.good
	var foot := crate.frame().origin
	var pallet := _pallet_below(foot)
	if pallet and pallet.stack:
		if velocity.length() >= Balance.HIT_STACK.y:
			pallet.collapse(null)
			pallet = null
		elif velocity.length() >= Balance.HIT_STACK.x:
			pallet.jolted = true
			pallet.shake(inverse_lerp(Balance.HIT_STACK.x, Balance.HIT_STACK.y, velocity.length()))
	var broken := 0
	for n in crate.count:
		broken += int(rng.randf() < Breakage.chance(good, velocity.length()))
	if broken > 0:
		# Was darin heil bleibt, liegt als kleinerer Umkarton daneben.
		crate.take()
		Fallen.drop(self, good, 1, 1, foot, [], true)
		if broken < crate.count:
			Fallen.drop(self, good, crate.count - broken, 0, foot + Vector3(0.45, 0, 0.3))
		Breakage.pour(foot * Vector3(1, 0, 1), good, broken, Vector3(velocity.x, 0, velocity.z).normalized())
		_replace(good)
		return
	crate.damage = maxi(crate.damage, Breakage.damage(velocity.length()))
	if pallet == null or not pallet.accepts(good):
		return
	var into := pallet.to_local(foot)
	var piece := Stack.Piece.new(good, crate.count)
	piece.turned = Stack.shape(good).turned
	var stack := pallet.stack if pallet.stack else Stack.new()
	piece.at = Stacker._snapped(stack, piece, Vector2(into.x, into.z))
	if stack.check(piece).state == Stack.BAD:
		return
	crate.take()
	pallet.put_piece(piece)
	player.packed.emit(pallet)


## Die Palette, auf deren Fläche oder Stapel diese Stelle liegt, oder null. In Regal und Bodenreihe wird nicht gepackt.
func _pallet_below(at: Vector3) -> Pallet:
	for pallet: Pallet in get_tree().get_nodes_in_group("pallets"):
		var into := pallet.to_local(at)
		var top := Pallet.SIZE.y + (pallet.stack.height() if pallet.stack else 0.0)
		if pallet.rack == null and absf(into.x) < Stack.DECK.x / 2 and absf(into.z) < Stack.DECK.y / 2 and into.y > -0.05 and into.y < top + 0.25:
			return pallet
	return null


## Nie eine Sackgasse: Reicht der Vorrat für die offenen Aufträge nicht mehr und das Geld auch nicht für
## Nachschub, liefert der Händler eine Palette auf Kulanz.
func _replace(good: StringName) -> void:
	var there: int = stock().get(good, 0) + crates_coming(good) + player.carried.count(good)
	for heap: Node3D in get_tree().get_nodes_in_group("lying"):
		if heap is Fallen and heap.good == good and not heap.broken:
			there += heap.count
		elif heap is LooseCrate and heap.good == good and not heap.broken:
			there += heap.count
	var wanted := 0
	for order in orders:
		wanted += order.lines.get(good, 0)
	if there >= wanted or money >= delivery_price(good):
		return
	if _free_inbound_slot() >= 0:
		money += delivery_price(good)
		order_goods(good, false)
	else:
		Fallen.drop(self, good, ceili(float(wanted - there) / Goods.grip(good)) * Goods.grip(good), 0, player.global_position + Vector3(0.8, 0, 0))
	message.emit(tr("Der Händler ersetzt %s auf Kulanz") % Goods.title(good))


## Wo neben der Palette etwas liegen kann: zuerst auf der Seite, zu der es fällt, dann reihum.
func _free_floor(pallet: Pallet, angle: float, i: int) -> Vector3:
	var space := get_world_3d().direct_space_state
	for step in 24:
		var turn := angle + (ceili(step / 2.0) * (1 if step % 2 else -1) + (i % 3 - 1)) * 0.6
		var at := pallet.global_transform * (Vector3(sin(turn), 0, cos(turn)) * (1.3 + 0.35 * (i / 3) + 0.02 * step))
		at.y = 0.0
		if not hall.room_rect().grow(-0.5).has_point(Vector2(at.x, at.z)):
			continue
		var query := PhysicsRayQueryParameters3D.create(pallet.global_position + Vector3.UP * 0.5, at + Vector3.UP * 0.3, Layers.SOLID)
		query.exclude = [player.get_rid(), pallet.get_rid()] + get_tree().get_nodes_in_group("vehicles").map(func(each: Vehicle) -> RID: return each.get_rid())
		if space.intersect_ray(query).is_empty():
			return at
	return pallet.global_position


## Neue Lagerstufe: Konfetti, eine Lichtwelle vom Spieler aus durch die Halle, und die Tafel blinkt.
func _celebrate(level: int) -> void:
	if progress.at_evening:
		# Gefeiert wird am Auto, siehe EveningView.
		_new_helmet = _new_helmet or level == Avatar.GOLD_HELMET
		return
	if level == Avatar.GOLD_HELMET:
		message.emit("Du trägst jetzt einen goldenen Helm.")
	# Mehrere Stufen auf einmal feiert man einmal.
	if Time.get_ticks_msec() - _celebrated < 1500:
		return
	_celebrated = Time.get_ticks_msec()
	var from := player.global_position
	if player.rig.is_plan():
		from = player.rig.plan_focus
		Confetti.rain(self, Vector3(from.x, 7.0, from.z), 26.0, 500, 3.5)
	elif hall.room_rect().has_point(Vector2(from.x, from.z)):
		Confetti.rain(self, Vector3(from.x, 5.2, from.z), 11.0)
	else:
		Confetti.rain(self, from + Vector3.UP * 5.2, 11.0)
	_run_wave(from, 0.0, Color(1.0, 0.72, 0.15), 44.0, 1.9)
	if not player.rig.is_plan():
		# Zwei Kanonen schräg vor dem Spieler, damit man sie auch in der Ich-Ansicht sieht.
		var ahead := Basis(Vector3.UP, player.rig.camera.global_rotation.y)
		for side: float in [-1.0, 1.0]:
			Confetti.shoot(self, from + ahead * Vector3(side * 2.3, 0.3, -3.4), ahead * Vector3(-side * 0.28, 1.0, 0.0))
	get_tree().call_group("avatars", "cheer")
	for lamp: Light3D in get_tree().get_nodes_in_group("lamps"):
		if not lamp.has_meta("energy"):
			lamp.set_meta("energy", lamp.light_energy)
		var normal: float = lamp.get_meta("energy")
		var tween := lamp.create_tween()
		tween.tween_interval(absf(lamp.global_position.x - from.x) * 0.02)
		for i in 2:
			tween.tween_property(lamp, "light_energy", normal * 1.55, 0.14)
			tween.tween_property(lamp, "light_energy", normal, 0.34)


## Was die nächste Kiste für den eigenen Auftrag bedeutet: {text, tone, back}.
## tone: 1 gebraucht, 0 egal, -1 falsch. left: so viele fehlen noch oder sind zu viel. back: Man nähme sie von der eigenen Palette zurück.
## seen: die angesehene Ware, wenn man genau die nähme.
func crate_hint(pallet: Pallet, puts: bool, seen := &"") -> Dictionary:
	var work := Guide.own_work(self)
	if work.is_empty():
		work = Guide.first_grip(self)
	if work.is_empty():
		return {"text": pallet.describe(), "tone": 0, "back": false}
	var order: Order = work.order
	var good: StringName = player.carried.back() if puts else seen if seen else pallet.crates.back()
	var wanted: int = order.lines.get(good, 0)
	var there: int = (work.pallet as Pallet).contents().get(good, 0)
	if pallet == work.pallet:
		if not puts and seen == &"":
			# Was zu viel ist, geht vor, auch wenn es unter Richtigem steckt.
			var contents := pallet.contents()
			for wrong: StringName in contents:
				var extra: int = contents[wrong] - order.lines.get(wrong, 0)
				if extra > 0 and wrong != good:
					return {"text": "zu viel" if order.lines.has(wrong) else "nicht bestellt", "tone": 1, "back": true, "good": wrong, "left": extra}
		# Ein Griff bringt oft mehrere auf einmal.
		var then := there + (player.put_count(pallet) if puts else 0)
		var over := then > wanted
		var text := Goods.share_text(good, then, wanted)
		if puts and wanted > 0 and not over and _comes_early(work, good):
			return {"text": "später", "tone": -1, "back": false, "own": true}
		if wanted == 0:
			text = "nicht bestellt"
		elif over:
			text = "zu viel"
		var hint_here := {"text": text, "tone": (-1 if puts else 1) if over else int(puts), "back": not puts, "own": true}
		if order.is_stacked():
			hint_here["lines"] = order.lines
		elif over and not puts:
			hint_here["left"] = then - wanted
		return hint_here
	if puts:
		# Fremde Ware auf einer Vorratspalette wäre ein Durcheinander.
		return {"text": pallet.describe(), "tone": 0 if pallet.crates.is_empty() or good in pallet.crates else -1, "back": false}
	return _fetch_hint(work, good)


## Dasselbe für eine Kiste, die irgendwo am Boden liegt.
func good_hint(good: StringName) -> Dictionary:
	var work := Guide.own_work(self)
	if work.is_empty():
		work = Guide.first_grip(self)
	return _fetch_hint(work, good) if work else {"text": "", "tone": 0, "back": false}


func _fetch_hint(work: Dictionary, good: StringName) -> Dictionary:
	var wanted: int = (work.order as Order).lines.get(good, 0)
	var missing: int = wanted - work.have.get(good, 0)
	if missing > 0 and _comes_early(work, good):
		return {"text": "später", "tone": -1, "back": false}
	if missing > 0:
		return {"text": tr("noch %d") % Goods.units_in(good, missing), "tone": 1, "back": false, "left": missing}
	for other in orders:
		# Mit leerer Palette ist noch alles offen.
		if work.has("fresh") and other.helper < 0 and other.lines.has(good):
			return {"text": tr("für Auftrag #%d") % other.number, "tone": 0, "back": false}
	return {"text": "genug" if wanted else "nicht bestellt", "tone": -1, "back": false}


## Stapelfolge: Müsste vorher noch anderes auf die Palette? Ist die Folge schon verspielt, ist es egal, und vor
## der ersten Kiste auch, wenn ein anderer Auftrag mit dieser Ware anfangen darf.
func _comes_early(work: Dictionary, good: StringName) -> bool:
	var order: Order = work.order
	var pallet: Pallet = work.pallet
	if not order.is_early(good, pallet.contents()) or not order.in_sequence(pallet):
		return false
	return not pallet.crates.is_empty() or not orders.any(func(other: Order) -> bool:
		return other != order and other.helper < 0 and other.lines.has(good) and not other.is_early(good, {}))


## Hat man von dieser Ware mehr gegriffen, als dem angefangenen Auftrag fehlt?
func is_spare(good: StringName) -> bool:
	var work := Guide.own_work(self)
	if not work.is_empty() and _comes_early(work, good):
		return true
	if work.is_empty() or (work.pallet as Pallet).crates.is_empty():
		return false
	return work.have.get(good, 0) > (work.order as Order).lines.get(good, 0)


## In älteren Ständen hatte man mehr in der Hand. Ein Umkarton oder ein Griff Kisten bleibt, der Rest kommt zurück zu seiner
## Ware; wo kein Platz ist, steht er neben einem am Boden.
func _carry_one(crates: Array, hurt: Dictionary) -> void:
	var rest: Array[StringName] = []
	rest.assign(crates)
	player.fruit_grip = progress.fruit_grip()
	var kept: Array[StringName] = []
	while rest and (kept.is_empty() or rest[-1] == kept[0] and kept.size() < player.unit_of(kept[0])):
		kept.append(rest.pop_back())
	player.carry(kept)
	if kept and hurt.get(kept[0], 0) > 0:
		player.hurt[kept[0]] = mini(hurt[kept[0]], kept.size())
	var homeless := {}
	for good in rest:
		# Eingedrücktes tauscht man am Lagerplatz gegen heile Ware.
		if not return_goods(good):
			homeless[good] = homeless.get(good, 0) + 1
	for good: StringName in homeless:
		if Goods.is_pack(good):
			Fallen.drop(self, good, homeless[good], 0, player.global_position + Vector3(0.8, 0, 0))
		else:
			for i in homeless[good]:
				Fallen.drop(self, good, 1, 0, player.global_position + Vector3(0.8, 0, 0))


## Legt eine Packung oder Kiste zurück auf eine Palette mit derselben Ware. false: Nirgends ist Platz.
func return_goods(good: StringName) -> bool:
	for pallet in Pallet.near(get_tree(), Vector3.ZERO, INF):
		if pallet.stack == null and pallet.crates and not pallet.is_full() and pallet.begun < 0.0 and pallet.contents().keys() == [good]:
			return pallet.add_crate(good)
	return false


## Eine geworfene Kiste ist zur Ruhe gekommen, siehe Throwing.
func settle(crate: LooseCrate) -> void:
	Throwing.settle(self, crate)


## Nach jedem Griff zeigt eine Zahl über der Palette, wie weit der eigene Auftrag ist.
func _show_packed(pallet: Pallet) -> void:
	if pallet.begun < 0.0 and (pallet.by_crew or pallet.was_empty):
		pallet.begun = _clock
	pallet.by_crew = false
	var work := Guide.own_work(self)
	if work.is_empty() or work.pallet != pallet:
		return
	var order: Order = work.order
	var good: StringName = pallet.crates.back()
	var have: int = pallet.contents()[good]
	var wanted: int = order.lines.get(good, 0)
	var text := "%s %s" % [Goods.share_text(good, have, wanted), Goods.title(good)]
	if pallet.stack and wanted > 0 and have <= wanted and pallet.stack.risk() < 0.5:
		var even := pallet.stack.even()
		if even > pallet.evened + 0.1:
			# Eine volle, ebene Lage: Das soll sich gut anfühlen.
			pallet.evened = even
			text = tr("Lage voll!  +%s\n%s") % [Ui.euro(_tip(Balance.LAYER_PAY)), text]
			_run_wave(pallet.global_position, 0.0, Color(0.35, 1.0, 0.5), 3.0, 0.5)
			Noises.play(self, &"layer_full", pallet.global_position)
	var color := Color(0.98, 0.98, 0.95)
	if order.matches(pallet):
		text = tr("Komplett! Ab zu WA %d") % (order.lane + 1)
		color = Color(0.45, 0.95, 0.55)
	elif wanted == 0:
		text = tr("%s: nicht bestellt") % Goods.title(good)
		color = Color(1.0, 0.45, 0.35)
	elif have > wanted:
		text += " " + tr("zu viel")
		color = Color(1.0, 0.45, 0.35)
	elif have == wanted:
		color = Color(0.45, 0.95, 0.55)
	var pay_now := _reward_grip(order, pallet) if wanted > 0 and have <= wanted else 0
	if pay_now > 0:
		text += "\n+" + Ui.euro(pay_now)
	if is_instance_valid(_packed_text):
		_packed_text.queue_free()
	_packed_text = _rise_text(text, pallet.global_position + Vector3.UP * (pallet.height() + 0.3), 0.14, color, 0.35)


func _rise_text(text: String, at: Vector3, size: float, color: Color, rise := 1.6, wait := 0.0, stay := 2.4) -> Label3D:
	var label := Geo.sign_text(self, text, at, size, color)
	label.name = "Reward"
	label.layers = Layers.FLOATING
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.outline_size = 30
	label.outline_modulate = Color(0.04, 0.05, 0.08)
	label.render_priority = 5
	label.outline_render_priority = 4
	label.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "position:y", at.y + rise, stay - wait).set_delay(wait).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "transparency", 1.0, 0.8).set_delay(stay - 0.8)
	tween.chain().tween_callback(label.queue_free)
	return label


## Was am Boden liegt: Regalware in Haufen oder einzelne Kisten.
func _lying(heaps: bool) -> Array:
	return get_tree().get_nodes_in_group("lying").filter(func(node: Node) -> bool: return node is Fallen == heaps)


func to_save() -> Dictionary:
	var pallets := []
	var places := {}
	for pallet: Pallet in get_tree().get_nodes_in_group("pallets"):
		if pallet.rack == null and pallet.collision_layer != 0:
			if pallet.staged:
				places[pallet] = pallets.size()
			pallets.append([pallet.global_transform, pallet.data(), pallet.fresh, pallet.begun >= 0.0, pallet.by_crew])
	for he in stowers():
		for pallet in he.strays():
			var there := he.truck.global_transform
			pallets.append([Transform3D(there.basis, Vector3(there.origin.x, 0, there.origin.z)), pallet.data(), pallet.fresh, pallet.begun >= 0.0, pallet.by_crew])
	# Bestellte Ware ist bezahlt: Sie steht beim nächsten Mal auf ihrem Platz.
	for slot: int in _reserved:
		var coming: Array[StringName] = []
		coming.resize(Goods.per_pallet(_reserved[slot]))
		coming.fill(_reserved[slot])
		pallets.append([Hall.inbound_place(slot), coming, true])
	var stores := {&"regal": [], &"boden": []}
	for rack: Store in get_tree().get_nodes_in_group("stores"):
		var inside := []
		for i in rack.slots.size():
			var pallet := rack.slots[i] if rack.slots[i] else _brought(rack, i)
			inside.append(pallet.data() if pallet else null)
		stores[rack.kind()].append([rack.global_transform, inside, rack.wear(), rack.wares.duplicate()])
	var vehicles := []
	for vehicle: Vehicle in get_tree().get_nodes_in_group("vehicles"):
		vehicles.append([vehicle.key, vehicle.global_transform, vehicle.load_pallet.data() if vehicle.load_pallet else null,
				vehicle.load_pallet != null and vehicle.load_pallet.fresh,
				# Nur der BT trägt mehr als eine.
				vehicle.loads().slice(0, -1).map(func(pallet: Pallet) -> Array: return [pallet.data(), pallet.fresh, pallet.by_crew, pallet.begun >= 0.0]), vehicle.worn, vehicle.to_save(),
				vehicle.load_pallet != null and vehicle.load_pallet.by_crew, vehicle.load_pallet != null and vehicle.load_pallet.begun >= 0.0])
	# Je Ausgang die Ladung samt angesammeltem Lohn. Ist der Lkw voll oder unterwegs, zählt,
	# was am Tor auf den nächsten wartet.
	var trucks := []
	for lane in served_lanes():
		var truck := truck_at(lane)
		var freight: Array = truck.freight() if truck.has_room() else _waiting[lane].map(func(entry: Dictionary) -> Pallet: return entry.pallet)
		trucks.append([freight.map(func(pallet: Pallet) -> Array: return pallet.data()), _lane_pay[lane], _lane_own[lane]])
	return {
		"version": SAVE_VERSION, "edition": SaveGuard.edition(), "pack": Repack.NOW, "cases": 1, "time": Time.get_unix_time_from_system(), "money": money,
		"progress": progress.to_save(), "zones": hall.open_zones.duplicate(), "layout": Hall.LAYOUT, "order_count": _order_count,
		"orders": orders.map(func(order: Order) -> Array: return order.to_save()),
		"jobs": jobs.to_save(func(pallet: Pallet) -> int: return places.get(pallet, -1)),
		"flow": flow.to_save(),
		"pallets": pallets, "racks": stores[&"regal"], "floors": stores[&"boden"], "vehicles": vehicles, "trucks": trucks, "carried": player.carried.duplicate(), "hurt": player.hurt.duplicate(), "scraps": player.tidy.scraps.duplicate(), "guide": guide_on,
		"lying": _lying(false).map(func(crate: Node3D) -> Array: return [crate.frame(), crate.good, Tidy.is_broken(crate), crate.damage if crate is LooseCrate else 0, crate.count if crate is LooseCrate else 1]),
		"fallen": _lying(true).map(func(heap: Fallen) -> Array: return [heap.good, heap.count, heap.hurt, heap.position, heap.broken, heap.neat]),
		"call": summon.to_save(),
		# Wo man steht oder sitzt und wohin man blickt.
		"player": [player.global_position, player.rig.yaw, player.rig.pitch, get_tree().get_nodes_in_group("vehicles").find(player.vehicle)],
		"demand": demand, "demand_left": demand_left, "call_left": call_left, "day": day.to_save(),
		"spills": spills.to_save(), "floor_care": FloorCare.to_save(), "staff": staff.to_save(),
	}


func from_save(data: Dictionary) -> void:
	var old := Repack.is_old(data)
	if old:
		data = Repack.renew(data, rng)
	data = Repack.box_up(data)
	money = data.money
	guide_on = data.get("guide", true)
	demand = data.get("demand", &"")
	_last_demand = demand
	demand_left = data.get("demand_left", 0.0)
	call_left = data.get("call_left", 0.0)
	progress.from_save(data.progress)
	_open_zones(data)
	if not data.has("flow") and progress.count(&"personal") > 0:
		# Alte Spielstände: Bisher hat das Personal alles allein geschafft. Damit ihr Lager weiterläuft, bringen sie
		# einen Staplerfahrer und einen BT-Fahrer mit.
		for role: StringName in [&"fahrer_stapler", &"fahrer_bt"]:
			progress.owned[role] = maxi(progress.count(role), 1)
	flow.from_save(data.get("flow", {}))
	Goods.level = progress.level
	Goods.cool = progress.count(&"kuehle")
	Goods.shelved = progress.count(&"gang") > 0
	day.from_save(data.get("day", {}))
	_order_count = data.order_count
	for entry: Array in data.orders:
		orders.append(Order.from_save(entry))
	var in_the_way := []
	for entry: Array in data.racks.map(func(rack: Array) -> Array: return [&"regal"] + rack) + data.get("floors", []).map(func(row: Array) -> Array: return [&"boden"] + row):
		if _is_built_over(entry[1], data.get("layout", 1)):
			in_the_way.append(entry)
		else:
			_load_store(entry, entry[1].origin)
	# Was in älteren Spielständen dort steht, wo jetzt Räume sind, rückt samt Ware auf den nächsten freien Platz.
	# Paletten und Fahrzeuge stehen noch nicht in der Halle, zählen aber schon.
	var taken: Array[Vector2] = []
	for place: Transform3D in (data.pallets as Array).map(func(entry: Array) -> Transform3D: return entry[0]) + data.get("vehicles", []).map(func(entry: Array) -> Transform3D: return entry[1]):
		taken.append(Vector2(place.origin.x, place.origin.z))
	var moved := false
	var back := 0
	# Der geladene Stand bleibt, wie er war: Daran prüft SaveGuard, ob etwas fehlt.
	data = data.duplicate()
	data.pallets = data.pallets.duplicate()
	for entry: Array in in_the_way:
		var from: Vector3 = entry[1].origin
		var spot := ($Planner as Planner).nearest_free(entry[0], from, entry[1].basis.get_euler().y, taken)
		if spot == from and ($Planner as Planner).problem(entry[0], from, entry[1].basis.get_euler().y) != "":
			back += _give_back(entry, data.pallets, taken)
			continue
		_load_store(entry, spot)
		if data.get("layout", 1) < Hall.LAYOUT and spot != from and Areas.TURNING.grow(0.6).has_point(Vector2(from.x, from.z)):
			moved = true
	hall.keep_aside(get_tree().get_nodes_in_group("stores").all(
			func(store: Store) -> bool: return not Planner.area_of(store).intersects(Hall.ASIDE_AREA)))
	_make_room(data)
	if _clear_turning(data) or moved:
		_tell_moved.call_deferred()
	if back > 0:
		money += back
		_tell_given_back.call_deferred(back)
	var placed: Array[Pallet] = []
	for entry: Array in data.pallets:
		# Draußen liegt der Boden tiefer als in älteren Spielständen.
		var place: Transform3D = entry[0]
		if not Hall.room_rect().has_point(Vector2(place.origin.x, place.origin.z)):
			place.origin.y = Hall.ground_at(place.origin)
		var pallet := _add_pallet(entry[1], place)
		# Ältere Spielstände kennen die Prämie noch nicht.
		pallet.fresh = entry.size() > 2 and entry[2]
		if entry.size() > 4:
			pallet.begun = _clock if entry[3] else -1.0
			pallet.by_crew = entry[4]
		elif not pallet.fresh:
			_guess_owner(pallet)
		placed.append(pallet)
	jobs.from_save(data.get("jobs", []), placed)
	_keep_goods()
	for entry: Array in data.get("fallen", []):
		Fallen.drop(self, entry[0], entry[1], entry[2], entry[3], [], entry[4], entry[5])
	for entry: Array in data.get("lying", []):
		var crate := LooseCrate.drop(self, entry[1], entry[0], Vector3.ZERO, entry[4] if entry.size() > 4 else 1)
		if entry.size() > 2 and entry[2]:
			crate.crush()
		if entry.size() > 3:
			crate.damage = entry[3]
	player.tidy.fill(data.get("scraps", []))
	var seats: Array[Vehicle] = []
	var has_scrubber := false
	for entry: Array in data.vehicles:
		var kinds := {"Hand-Ameise": HandJack, "Lange Ameise": TwinJack, "BT": PalletJack, "Großer BT": LongJack, "Gabelstapler": Forklift, "Fahrrad": Bicycle, "Scheuersaugmaschine": Scrubber}
		if not kinds.has(entry[0]):
			seats.append(null)
			continue
		var built: Vehicle = kinds[entry[0]].new()
		built.worn = entry[5] if entry.size() > 5 else -1
		var vehicle := add_vehicle(built, entry[1].origin, entry[1].basis.get_euler().y)
		vehicle.from_save(entry[6] if entry.size() > 6 else {})
		has_scrubber = has_scrubber or vehicle is Scrubber
		var loads: Array = entry[4] if entry.size() > 4 else []
		if entry[2] != null:
			loads.append([entry[2], entry.size() > 3 and entry[3], entry.size() > 7 and entry[7], entry.size() > 8 and entry[8]])
		for crates: Array in loads:
			var held := Pallet.create()
			held.fill(crates[0])
			held.fresh = crates[1]
			held.by_crew = crates.size() > 2 and crates[2]
			if crates.size() > 3 and crates[3]:
				held.begun = _clock
			vehicle.grab(held)
		seats.append(vehicle)
	if not has_scrubber:
		_add_scrubber()
	# Ältere Spielstände kennen die Ladung noch nicht: Dort sind die Lkw leer.
	var trucks: Array = data.get("trucks", [])
	for lane in mini(trucks.size(), Hall.outbound_gates().size()):
		_lane_pay[lane] = trucks[lane][1]
		_lane_own[lane] = trucks[lane][2]
		for crates: Array in trucks[lane][0]:
			var pallet := _add_pallet(crates, Transform3D.IDENTITY)
			pallet.remove_from_group("pallets")
			pallet.set_carried(true)
			truck_at(lane).stow(pallet)
		if not (trucks[lane][0] as Array).is_empty():
			_pay_full_truck(lane)
	_carry_one(data.carried, data.get("hurt", {}))
	spills.from_save(data.get("spills", {}))
	FloorCare.from_save(data.get("floor_care", PackedByteArray()))
	get_tree().call_group("litter", "tidy")
	# Ältere Spielstände beginnen am Tor.
	if data.has("player"):
		var seat: int = data.player[3]
		player.resume(data.player[0], data.player[1], data.player[2], seats[seat] if seat >= 0 and seat < seats.size() else null)
	get_tree().call_group("litter", "tidy")
	if old or not data.has("fallen"):
		_move_in(old, data.has("fallen"))


## Ältere Spielstände haben die Halle nach Süden ausgebaut: Jede Stufe zählt als ein Bereich, dazu alle, in denen
## schon ein Lagerplatz steht.
func _open_zones(data: Dictionary) -> void:
	open_bought()
	for zone: StringName in data.get("zones", []):
		_give_zone(zone)
	if data.get("layout", 1) >= Hall.LAYOUT_LARGE:
		return
	_give_zone(&"gang_1")
	_give_zone(&"obst")
	for i in roundi((data.get("south", OLD_SOUTH) - OLD_SOUTH) / OLD_EXTENSION):
		_give_zone(hall.next_zone())
	for entry: Array in data.racks + data.get("floors", []):
		_give_zone(Areas.zone_at(Vector2(entry[0].origin.x, entry[0].origin.z)))


func _is_built_over(place: Transform3D, layout: int) -> bool:
	var size := (place.basis * Vector3(Store.LENGTH, 0, 1.2)).abs()
	var area := Rect2(place.origin.x - size.x / 2, place.origin.z - size.z / 2, size.x, size.z)
	var lanes := range(Hall.EXPRESS_LANE + 1).map(Hall.outbound_lane)
	if layout < Hall.LAYOUT:
		lanes.append(Areas.TURNING)
	if layout < Hall.LAYOUT_LARGE:
		# Fahrwege und Plätze am Tor lagen früher woanders.
		lanes += Hall.WAYS + [Hall.INBOUND_AREA, Hall.ASIDE_AREA, Areas.STAGING, Areas.SHIPPING]
	for at in Hall.columns():
		lanes.append(Rect2(at, Vector2.ZERO).grow(Hall.COLUMN_FOOT / 2))
	return (Hall.KEPT_CLEAR + lanes).any(func(kept: Rect2) -> bool: return kept.intersects(area))


## Zwischen „Sonstige ab“ und Versand wendet jetzt der BT. Paletten von dort rücken auf den nächsten freien Stellplatz
## ihrer Fläche, sonst auf freien Boden.
func _clear_turning(data: Dictionary) -> bool:
	if data.get("layout", 1) >= Hall.LAYOUT:
		return false
	var spot_of := func(entry: Array) -> Vector2: return Vector2(entry[0].origin.x, entry[0].origin.z)
	var inside: Array = data.pallets.filter(func(entry: Array) -> bool: return Areas.TURNING.grow(0.3).has_point(spot_of.call(entry)))
	var taken: Array[Vector2] = []
	for entry: Array in data.pallets:
		if entry not in inside:
			taken.append(spot_of.call(entry))
	for entry: Array in inside:
		var area := Flow.BEREIT if entry[0].origin.z < Areas.TURNING.get_center().y else Flow.VERSAND
		var spots := range(Flow.room(area)).map(func(index: int) -> Vector3: return Flow.slot(area, index)).filter(func(at: Vector3) -> bool:
			return taken.all(func(other: Vector2) -> bool: return other.distance_to(Vector2(at.x, at.z)) > 1.2))
		entry[0].origin = spots[0] if spots else ($Planner as Planner).clear_spot(entry[0].origin, taken)
		taken.append(spot_of.call(entry))
	return not inside.is_empty()


## Für diesen Lagerplatz ist nirgends mehr Platz: Er und seine Ware werden zum vollen Preis erstattet, sonst stünde er in
## einem anderen. Gemischte Paletten gehören vielleicht zu einem Auftrag und kommen auf freien Boden (pallets). Gibt den Betrag zurück.
func _give_back(entry: Array, pallets: Array, taken: Array[Vector2]) -> int:
	var sum: float = Planner.ITEMS[entry[0]].price
	_given_back.x += 1
	for crates: Variant in entry[2]:
		if crates == null:
			continue
		if crates.is_empty():
			_given_back.y += 1
			continue
		if crates.any(func(good: StringName) -> bool: return good != crates[0]):
			var spot := ($Planner as Planner).clear_spot(entry[1].origin, taken)
			taken.append(Vector2(spot.x, spot.z))
			pallets.append([Transform3D(Basis.IDENTITY, spot), crates])
		else:
			sum += Goods.buy(crates[0]) * crates.size()
			_given_back.y += 1
	return roundi(sum)


func _tell_given_back(sum: int) -> void:
	message.emit(tr("Für einige Regale war kein Platz mehr. Regale und Ware sind erstattet: +%s") % Ui.euro(sum))


func _tell_moved() -> void:
	message.emit(tr("Zwischen „Sonstige ab“ und Versand wendet jetzt der BT. Was dort stand, ist umgezogen"))


## Spielstände von vor dem Umbau: Was jetzt in einer Wand oder im geschlossenen Lagerraum stünde, rückt
## auf den nächsten freien Platz in der Halle. Verloren geht nichts.
func _make_room(data: Dictionary) -> void:
	if data.get("layout", 1) >= Hall.LAYOUT_LARGE:
		return
	# [Eintrag, Stelle darin], dort steht eine Lage oder ein Ort.
	var things: Array[Array] = []
	for key: Array in [["pallets", 0], ["lying", 0], ["fallen", 3], ["vehicles", 1]]:
		for entry: Array in data.get(key[0], []):
			things.append([entry, key[1]])
	if data.has("player"):
		things.append([data.player, 0])
	var place := func(thing: Array) -> Vector3:
		var value: Variant = thing[0][thing[1]]
		return value.origin if value is Transform3D else value
	var blocked := func(thing: Array) -> bool:
		var at: Vector3 = place.call(thing)
		var spot := Vector2(at.x, at.z)
		return Hall.KEPT_CLEAR.any(func(kept: Rect2) -> bool: return kept.grow(1.0).has_point(spot)) \
				or at.x > Hall.EAST - 0.4 and at.z > OLD_NORTH + 4.0 and at.z < Hall.PUBLIC_EDGE \
				or at.z < OLD_NORTH and absf(at.x) < 60.0
	var taken: Array[Vector2] = []
	for thing in things:
		if not blocked.call(thing):
			var at: Vector3 = place.call(thing)
			taken.append(Vector2(at.x, at.z))
	for thing in things.filter(blocked):
		var spot := ($Planner as Planner).clear_spot(place.call(thing), taken)
		taken.append(Vector2(spot.x, spot.z))
		if thing[0][thing[1]] is Transform3D:
			thing[0][thing[1]].origin = spot
		else:
			thing[0][thing[1]] = spot


## entry: Art, Lage, Fächer, Abnutzung, Ware je Spalte. Ältere Spielstände kennen das Alter der Regale nicht, dort sind alle gebraucht.
func _load_store(entry: Array, at: Vector3) -> void:
	_fill_store(add_store(entry[0], at, entry[1].basis.get_euler().y, entry[3] if entry.size() > 3 else RackWear.USED), entry[2],
			entry[4] if entry.size() > 4 else [])


## wares: Ware je Spalte. Ältere Spielstände kennen sie nicht: Dort rückt je Spalte die unterste Palette auf den leeren
## Greifplatz, alles Übrige bleibt als Reserve darüber. Verloren geht nichts.
func _fill_store(store: Store, slots: Array, wares := []) -> void:
	for index in mini(slots.size(), store.slots.size()):
		if slots[index] != null:
			store.put(_add_pallet(slots[index], store.slot_transform(index)), index)
	if wares.size() == store.wares.size():
		store.wares.assign(wares)
		return
	for column in Store.PER_LEVEL:
		var above := store.reserve_above(column)
		if store.slots[column] == null and above:
			var pallet := above[0]
			store.slots[pallet.rack_slot] = null
			pallet.global_transform = store.slot_transform(column)
			store.put(pallet, column)


## Holt nach, was es zur Zeit dieses Spielstands noch nicht gab: erst die Bodenreihen, dann die Regalware.
func _move_in(old: bool, knows_packs: bool) -> void:
	if old:
		await _settle_fruit()
	if knows_packs or not is_inside_tree():
		return
	await get_tree().physics_frame
	if is_inside_tree():
		_welcome_packs()


## Der Händler schenkt von jeder Sorte der ersten Aufträge eine Palette: unten in freie Fächer der Regale, sonst in
## den Wareneingang.
func _welcome_packs() -> void:
	var there := stock()
	for good: StringName in Goods.of(&"regal").filter(Goods.is_pack).slice(0, Balance.SHELF_STAGES[0].kinds.y):
		if there.get(good, 0) > 0:
			continue
		var crates: Array[StringName] = []
		crates.resize(Goods.per_pallet(good))
		crates.fill(good)
		var racks := get_tree().get_nodes_in_group("racks").filter(func(rack: Rack) -> bool: return null in rack.slots.slice(0, Store.PER_LEVEL))
		if racks:
			var index: int = racks[0].slots.find(null)
			racks[0].put(_add_pallet(crates, racks[0].slot_transform(index)), index)
		elif _free_inbound_slot() >= 0:
			_add_pallet(crates, Hall.inbound_place(_free_inbound_slot()))
			# Sonst sähe die nächste Suche die Palette noch nicht.
			await get_tree().physics_frame


## Aus einem alten Spielstand: Obst zieht aus den Regalen in Bodenreihen um, so viele davon wie in die Halle
## passen und geschenkt. Was keinen Platz findet, bleibt im Regal und wird von dort verbraucht.
func _settle_fruit() -> void:
	# Erst dann weiß die Physik, was wo steht.
	for i in 2:
		await get_tree().physics_frame
		if not is_inside_tree():
			return
	var moving := get_tree().get_nodes_in_group("pallets").filter(func(pallet: Pallet) -> bool:
		return pallet.rack != null and not pallet.rack.takes(pallet))
	if moving.is_empty():
		return
	for at in Repack.free_spots(self, $Planner as Planner, ceili(moving.size() / float(Store.PER_LEVEL))):
		var block := add_store(&"boden", at, 0.0)
		for index in block.slots.size():
			var pallet: Pallet = moving.pop_front()
			if pallet == null:
				break
			pallet.rack.slots[pallet.rack_slot] = null
			pallet.global_transform = block.slot_transform(index)
			pallet.reset_physics_interpolation()
			block.put(pallet, index)
	crew.find_new_ways()
	message.emit("Obst steht jetzt in Bodenreihen")


func save_game() -> void:
	_write_save(to_save())


## Warum Fortschritt gerade verloren ginge, sonst "". Die Oberfläche zeigt es, solange es so ist, siehe SaveWarning.
func save_trouble() -> String:
	if not may_save:
		return "Speichern gesperrt: Der Spielstand wurde nicht vollständig geladen. Neuer Fortschritt geht beim Beenden verloren, dein alter Stand bleibt erhalten."
	if write_failed:
		return "Speichern fehlgeschlagen: Ist auf der Festplatte noch Platz? Neuer Fortschritt geht sonst beim Beenden verloren."
	return ""


## Sichert, ohne das Bild anzuhalten. Der Stand ist eine Kopie, das Spiel darf weiterlaufen.
func _save_aside(data: Dictionary, path := SAVE_PATH) -> void:
	if not may_save:
		return
	_finish_saving()
	_saving = WorkerThreadPool.add_task(_write_file.bind(data.duplicate(true), path), false, "Spielstand")


## Wartet, bis nichts mehr geschrieben wird. Vor allem, was die Datei anfasst, und vor dem Ende.
func _finish_saving() -> void:
	if _saving >= 0:
		WorkerThreadPool.wait_for_task_completion(_saving)
		_saving = -1


## Neu anfangen. Der alte Stand bleibt neben dem neuen liegen, falls es ein Versehen war.
func start_over() -> void:
	if not _keeps_save():
		return
	_finish_saving()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.rename_absolute(SAVE_PATH, SAVE_PATH + ".vorher")
	get_tree().paused = false
	get_tree().reload_current_scene()


func _write_save(data: Dictionary, path := SAVE_PATH) -> void:
	_finish_saving()
	if may_save:
		_write_file(data, path)


## Erst daneben schreiben, dann umbenennen: Bricht das Schreiben ab, bleibt der alte Stand heil.
static func _write_file(data: Dictionary, path: String) -> void:
	var fresh := path + ".neu"
	var file := FileAccess.open(fresh, FileAccess.WRITE)
	if file == null or not file.store_var(data):
		write_failed = true
		push_warning("Spielstand nicht geschrieben: %s" % error_string(FileAccess.get_open_error()))
		return
	file.close()
	write_failed = DirAccess.rename_absolute(fresh, path) != OK


## Der letzte Spielstand oder leer.
func read_save() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var data: Variant = file.get_var() if file else null
	if file:
		file.close()
	if not data is Dictionary or data.get("version") != SAVE_VERSION:
		# Unlesbar oder aus einer anderen Fassung: beiseitelegen statt überschreiben.
		DirAccess.rename_absolute(SAVE_PATH, SaveGuard.spare(SAVE_PATH, ".alt"))
		return {}
	return data


func _add_pallet(crates: Array, at: Transform3D) -> Pallet:
	var pallet := Pallet.create()
	pallet.fill(crates)
	pallet.transform = at
	add_child(pallet)
	return pallet
