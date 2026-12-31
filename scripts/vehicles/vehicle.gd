class_name Vehicle
extends CharacterBody3D
## Fahrzeug mit Einspur-Lenkmodell: Die starre Achse rollt immer geradeaus, die gelenkte
## Achse dreht das Fahrzeug um sie. Dadurch schwenkt beim Stapler das Heck aus und die Ameise
## zieht seine Gabel nach. Vorne ist -Z (Blickrichtung des Fahrers).

const FORK_SPEED := Balance.FORK_SPEED
## Kürzer gedrückt ist es ein Antippen: Dann fährt die Gabel von selbst bis zur passenden Höhe.
const TAP := 0.22
## Schief über ein Fach gehalten passt die Last bis zu diesem Winkel hinein.
const STORE_ANGLE := deg_to_rad(14.0)
## Tiefer klingt keine Palette: Mit über 130 Packungen wäre die Tonhöhe sonst unter null.
const DEEPEST := 0.6

var title := "Fahrzeug"
## Unter diesem Namen steht es in Spielständen und in der Übung. Er bleibt, auch wenn das Fahrzeug anders heißt.
var key := "":
	get: return key if key else title
## Früher hieß die Ameise BT und der BT Großer BT.
const SHOWN := {"BT": "Ameise", "Großer BT": "BT"}
var price := 0
var max_forward := 3.0
var max_reverse := 2.0
var acceleration := 1.8
var braking := 4.5
var coasting := 1.0
var wheelbase := 1.4
## Z-Lage der starren Achse.
var axle_z := 0.6
var max_steer := deg_to_rad(65.0)
var steer_speed := deg_to_rad(110.0)
## Höchste Querbeschleunigung (m/s²): begrenzt den Einschlag bei hohem Tempo.
var grip := 3.2
var seat := Vector3.ZERO
var eye_height := 1.65
## So weit liegen die Augen vor dem Sitz, wenn sich der Fahrer vorbeugt.
var eye_reach := 0.0
## Hüfte des Fahrers im Raum von body; INF = er steht.
var hip := Vector3.INF
var lean := 0.0
## Quersitz: So weit ist die Figur gegenüber der Fahrtrichtung gedreht (um Y).
var seat_turn := 0.0
## Geht man daneben her, statt aufzusteigen? seat ist dann die Stelle am Boden, walker_turn die Drehung des Körpers.
var walks := false
var walker_turn := 0.0
## Trittstufen zu einem hohen Sitz, die unterste zuerst; leer = man steht gleich darauf.
var steps: Array[Vector3] = []
## Griffe und Pedale [links, rechts], an denen Hände und Füße der Figur bleiben.
var hands: Array[Node3D] = []
var feet: Array[Node3D] = []
var has_fork := false
## Was Displays und Klemmbrett zeigen, wenn für einen selbst nichts zu packen ist (Game.pause_note).
var pause_note := {"page": {"head": "NORDHUB", "big": "Pause", "rows": [["Alles verladen", &""]]}, "team": [], "free": false}
var fork_max := 0.0
var _fork_pace := FORK_SPEED
var _fork_for := 0.0
## So schnell läuft die Gabel gerade (m/s), über 0 nach oben.
var _fork_go := 0.0
## Dieser Tastendruck hat die Fahrt zur Ebene abgebrochen und löst keine neue aus.
var _broke_off := false
## Zwischen diesen Höhen der Gabel sinkt das Tempo bis auf Balance.RAISED_PACE.
var raised := Vector2(0.6, 2.5)
## Z-Lage der Lastmitte auf der Gabel.
var load_z := 0.0
## Um so viel ist die Gabel länger als für eine Palette.
var reach := 0.0
var hum_pitch := 1.0
var has_motor := true
## Ausbauten: schnellerer Antrieb und schnellere Gabel.
var drive_factor := 1.0
## So viel mehr Querbeschleunigung hält die Ladung aus (Ausbau „Ladung sichern“), siehe RideLoad.
var load_hold := 1.0
var fork_factor := 1.0
## Weitere Ausbauten: Antritt, Bremse, Halt in Kurven, wie viel der volle Einschlag noch bremst und wie viel man von schwerer Ladung spürt.
var start_factor := 1.0
var brake_factor := 1.0
var grip_factor := 1.0
var curve_loss := 1.0
var load_share := 1.0
## Sichtbare Stufen von Motor und Hydraulik und ihre Teile, siehe Tuning.
var tuned := Vector2i.ZERO
var extras: Array[Node3D] = []
## Räder mit Felge, an die Radkappen passen.
var wheels: Array[Node3D] = []

var speed := 0.0
var steer := 0.0
## Fahrwunsch von −1 (zurück) bis 1 (vor): Stellung von Daumenschalter oder Pedal. Danach richten sich Antrieb und Figur.
var wish := 0.0
var _wheel_pace := 0.0
## Wie Tasten in Lenkung, Gas und Gabel übersetzt werden: Balance.FEEL, je Gerät angepasst.
var feel: Dictionary = Balance.FEEL
## Lenkwunsch aus den Tasten (-1 bis 1), und wie lange (s) sie schon gedrückt sind: x Lenken, y Gas.
var _keyed := 0.0
var _keys_for := Vector2.ZERO
## Was der Fahrer gerade drückt: x Gas, y Lenkung. Nur mit _fine gerechnet.
var _asks := Vector2.ZERO
var _fine := false
## Beschleunigung (m/s²), damit das Tempo weich beginnt und endet.
var _haul := 0.0
## Einschlag des Rads, -1 bis 1.
var _turned := 0.0
## Mittleres Tempo in diesem Schritt minus speed.
var _lead := 0.0
## So schnell (m/s) war es, als das Bremsen begann.
var _brakes_from := 0.0
## 1 = die Gabel hebt sich gerade, −1 = sie senkt sich.
var lifting := 0
var fork_height := 0.0
var load_pallet: Pallet
var driver: Player
## Wer vom Personal darauf sitzt, siehe StaffDrive.
var worker: Node3D
## So viel vom Höchsttempo bleibt bei vollem Einschlag, siehe Balance.
var curve := 1.0
var _bend := 0.0
var _heft := Vector2(-1, 0)
## Fährt gerade von selbst: steer(delta) nennt Gas, Lenkung und Bremse. Siehe Summon.
var pilot: Summon
var _beam: SpotLight3D
## Schein der Rückleuchten: rot, beim Bremsen heller, beim Zurücksetzen weiß.
var _tail: SpotLight3D
var _tail_look: StandardMaterial3D
var _brakes := false
## Wird beim Absetzen auf dem Boden oder im Regal gemeldet.
## Ab so viel verlorenem Tempo (m/s) gilt es als Anstoßen. Sanftes Andocken zählt nicht.
const JOLT := 1.0

signal pallet_dropped(pallet: Pallet)
## Angestoßen, mit so viel Tempo.
signal jolted(force: float)

## Beschleunigung, die gerade auf die Ladung wirkt, in m/s².
var force := 0.0

## Neigt sich beim Beschleunigen und in Kurven.
## Kontaktschatten auf dem Boden (x/z), weich auslaufend.
var shades: Array[Rect2] = []
## Räder, die Spuren hinterlassen: x, z und Reifenbreite. Gebremst wird mit allen.
var tracks: Array[Vector3] = []
var _last_tracks: Array[Vector3] = []
var body: Node3D
var fork: Node3D
## Zettel und Bildschirme für den Fahrer mit ihrer Größe; der Wegweiser verdeckt sie nicht.
var panels: Dictionary[Node3D, Vector2] = {}
## Klemmbrett und der Auftrag, der gerade darauf steht. Die Karte im Bild wiederholt ihn dann nicht.
var board: Node3D
var board_order: Order
var path: PathHint
## Zeigt es beim Zurücksetzen die blaue Spur auf dem Boden? Der Bildschirm nennt den Platz auch ohne sie.
var track_on_floor := true
## Bildschirm für den Fahrer und die Seite, die er sonst zeigt.
var screen: VehicleScreen
var page := {}
var _load_shape: CollisionShape3D
var _shapes: Array[CollisionShape3D] = []
## Gabel, Rumpf und Last gegen Paletten.
var contact := ForkContact.new(self)
## Z-Lage der Gabelspitze.
var fork_tip := 0.0
## So schnell (m/s) darf es noch sein, wenn man absteigt. Darüber bremst es zuerst.
var leave_speed := Assist.STEP_OFF
## Rollt ohne Fahrer aus: So stark bremst es dabei (m/s²), 0 = tut es nicht.
var rolling := 0.0
## So lange kippelt es nach einem zu frühen Hub nicht noch einmal.
var _slipping := 0.0
var _fork_target := -1.0
## Richtung und Dauer des laufenden Tastendrucks an der Gabel; 0, wenn er schon etwas bewirkt hat.
var _press := 0.0
var _pressed_for := 0.0
var _tilt := Vector2.ZERO
var _tilt_velocity := Vector2.ZERO
var sounds: VehicleSounds
## Wie stark die Reifen gerade rutschen, 0 bis 1.
var slip := 0.0
## Taste erst wieder wirksam, wenn sie losgelassen wurde (sonst nimmt man sofort wieder auf).
var _fork_latched := false
## Zu früh angetippt: So lange wartet die leere Gabel noch auf eine Palette.
var _pick_wait := 0.0
## Sitzt die leere Gabel richtig unter einer Palette?
var _seated := false
var _freeing := Freeing.new()


## Abnutzung: 0 leicht, 1 mittel, -1 noch nicht gewürfelt. Bleibt für immer.
var worn := -1


## So heißt das Fahrzeug mit diesem Schlüssel heute.
static func shown(of_key: String) -> String:
	return SHOWN.get(of_key, of_key)


const HALF_BASE := 0.8
var _pitch := 0.0


func _ready() -> void:
	add_to_group("vehicles")
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = Layers.VEHICLE
	collision_mask = Layers.SOLID | Layers.WALKERS_ONLY | Layers.STAFF
	body = Node3D.new()
	add_child(body)
	fork = Node3D.new()
	add_child(fork)
	if worn < 0:
		worn = int(Wear.is_medium(Vector2(position.x, position.z), hash(title)))
	Geo.sharing = true
	Wear.build(worn == 1, _build)
	Geo.sharing = false
	Geo.far_twins(self, FAR_LOOK)
	LoadRoom.trace(self, false)
	Geo.join_shadows(self)
	for shadow: MeshInstance3D in find_children("Shadow*", "MeshInstance3D", true, false):
		# Im Luftbild ist ein Fahrzeug nur noch ein Punkt.
		shadow.visibility_range_end = 100.0
	if not shades.is_empty():
		var spots := Geo.new()
		for i in shades.size():
			var spot := shades[i]
			spots.sheet(Geo.shade(), spot.size, Vector3(spot.get_center().x, 0.011 + i * 0.0004, spot.get_center().y), Vector3(-90, 0, 0))
		var under := spots.instance(self, "Shade")
		under.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		under.visibility_range_end = 45.0
	if has_fork:
		_load_shape = Geo.collider(self, Vector3(0.74, 1.0, 1.1), Vector3.ZERO, "LoadShape")
		_load_shape.disabled = true
		path = PathHint.new(self)
		add_child(path)
	for child in get_children():
		if child is CollisionShape3D:
			_shapes.append(child)
	sounds = VehicleSounds.new(self)
	add_child(sounds)


func _physics_process(delta: float) -> void:
	var throttle := 0.0
	var turn := 0.0
	var brake := false
	var lift := 0.0
	if driver and driver.can_move():
		# Von oben gehören die Schultertasten dem Zoom und R und F der Planung.
		var near := driver.has_control()
		throttle = clampf(Input.get_axis("move_back", "move_forward") + (Pad.triggers() if near else 0.0), -1.0, 1.0)
		turn = Input.get_axis("move_right", "move_left")
		brake = Input.is_action_pressed("jump") or driver.getting_off
		# Wer mit Gabel fährt, bekommt Tasten fein übersetzt. An der Deichsel geht man selbst.
		_fine = has_fork and not walks
		if not _fine:
			throttle = _press_wish(throttle, delta)
		if Assist.docks():
			turn = Docking.steer(self, throttle, turn)
		_asks = Vector2(throttle, turn)
		lift = Input.get_axis("fork_down", "fork_up") if near else 0.0
		if walks:
			throttle = push_or_pull()
			# Im Laufen heißt Umschalt rennen, pumpen kann man im Stehen und beim Schieben.
			if Input.is_action_pressed("sprint") and driver.walk_wish() != Vector3.ZERO and throttle > -0.5:
				lift = minf(lift, 0.0)
		_freeing.watch(self, throttle, delta)
	elif pilot:
		var will := pilot.steer(delta)
		throttle = will.x
		turn = will.y
		brake = will.z > 0.0
		wish = throttle
	else:
		_press_wish(0.0, delta)
	drive(throttle, turn, brake, delta)
	_fine = false
	if path:
		var steers := driver != null and driver.has_control()
		path.update(speed, throttle if steers else 1.0, delta)
	refresh_screen()
	if has_fork:
		var height := fork_height
		_move_fork(lift, delta)
		lifting = signi(roundi((fork_height - height) * 100000.0))
		_notice_tap(lift, delta)
		_feel_seat(delta)
	_animate(delta)


## Tasten kennen nur ganz oder gar nicht: Der Schalter läuft weich an und federt zurück. Stick und Trigger gelten direkt.
func _press_wish(wanted: float, delta: float) -> float:
	if wish * wanted < 0.0:
		wish = 0.0
	if absf(wanted) > 0.02 and absf(wanted) < 0.98 or Pad.active:
		wish = wanted
	else:
		wish = move_toward(wish, wanted, delta * (Balance.THUMB_BACK if is_zero_approx(wanted) else Balance.THUMB_PUSH))
	return wish


## Tasten als Gas: Antippen kriecht, Halten gibt immer mehr. Stick und Trigger gelten direkt.
func _press_gas(wanted: float, delta: float) -> float:
	if Pad.active or absf(wanted) > 0.02 and absf(wanted) < 0.98 or is_zero_approx(wanted) or wish * wanted < 0.0:
		_keys_for.y = 0.0
		return _press_wish(wanted, delta)
	wish = move_toward(wish, wanted, _ramp(_keys_for.y, feel.gas) * delta)
	_keys_for.y += delta
	# Der Schalter geht zügig mit dem Daumen mit, der Zug kommt erst sanft: So kriecht es beim Antippen.
	return wish * absf(wish)


## Tasten als Lenkung: Antippen gibt eine kleine Korrektur, Halten den vollen Einschlag, bei Tempo ruhiger. Losgelassen geht es
## gleichmäßig zurück, und Gegenlenken nimmt den alten Einschlag sofort weg.
func _press_turn(wanted: float, delta: float) -> float:
	if Pad.active or absf(wanted) > 0.02 and absf(wanted) < 0.98:
		_keys_for.x = 0.0
		_keyed = wanted
	elif is_zero_approx(wanted) or _keyed * wanted < 0.0:
		_keys_for.x = 0.0
		# Ab dort, wo das Rad wirklich steht. Sonst dreht es erst noch weiter.
		_keyed = clampf(_keyed, -absf(_turned), absf(_turned))
		_keyed = move_toward(_keyed, 0.0, (feel.turn_back if is_zero_approx(wanted) else feel.turn_over) * delta)
	else:
		var calm := lerpf(1.0, feel.turn_fast, clampf(absf(speed) / maxf(max_forward, 0.1), 0.0, 1.0))
		_keyed = move_toward(_keyed, wanted, _ramp(_keys_for.x, feel.turn) * calm * delta)
		_keys_for.x += delta
	return _keyed


## curve: x Wege von der Mitte zum Anschlag je Sekunde am Anfang, y nach z Sekunden.
func _ramp(held: float, curve: Vector3) -> float:
	return lerpf(curve.x, curve.y, clampf(held / curve.z, 0.0, 1.0))


## Bremst um so viel kräftiger, dass der Weg trotz weichem Beginn nicht länger wird. late: So viel (s) geht dabei verloren.
func _firm(rate: float, late: float) -> float:
	if not _fine:
		return rate
	return rate * minf(_brakes_from / maxf(_brakes_from - 2.0 * rate * late, 0.01), Balance.BRAKE_FIRM)


## Bringt das Tempo zum Ziel. Fein gerechnet beginnt und endet der Zug weich, ohne nachzulaufen.
func _pull(goal: float, rate: float, delta: float, soft: float) -> void:
	if not _fine:
		speed = move_toward(speed, goal, rate * delta)
		return
	var left := goal - speed
	if _haul * left < 0.0:
		_haul = 0.0
	var push := rate / soft
	_haul = move_toward(_haul, signf(left) * minf(rate, sqrt(2.0 * push * absf(left))), push * delta)
	speed = move_toward(speed, goal, maxf(absf(_haul), 0.05) * delta)


## Führt den Einschlag ans Ziel, mit weichem Anfang und Ende statt mit einem Ruck.
func _turn_wheel(goal: float, rate: float, delta: float) -> void:
	var push := rate / Balance.STEER_SOFT
	var left := goal - steer
	if _fine and _wheel_pace * left < 0.0:
		# Gegenlenken kehrt sofort um.
		_wheel_pace = 0.0
	_wheel_pace = move_toward(_wheel_pace, signf(left) * minf(rate, sqrt(2.0 * push * absf(left))), push * delta)
	if _wheel_pace * left >= 0.0 and absf(_wheel_pace) * delta >= absf(left):
		steer = goal
		_wheel_pace = 0.0
	else:
		steer += _wheel_pace * delta


## Beim Zurücksetzen zeigt der Bildschirm den Platz hinter dem Heck, sonst seine eigene Seite.
func refresh_screen() -> void:
	var next := path.page() if path and path.active else page
	if screen and next:
		screen.show_page(next)


## Übernimmt die Fahrwerte aus Balance.
func _set_drive(values: Dictionary) -> void:
	price = values.get("price", 0)
	max_forward = values.forward
	max_reverse = values.reverse
	acceleration = values.acceleration
	braking = values.braking
	coasting = values.coasting
	max_steer = deg_to_rad(values.steer)
	steer_speed = deg_to_rad(values.steer_speed)
	grip = values.grip
	curve = lerpf(1.0, values.curve, Balance.CURVE_SLOW)
	feel = Balance.FEEL.merged(values.get("feel", {}), true)


## Ein Fahrschritt. throttle und turn von -1 bis 1, turn > 0 lenkt nach links.
func drive(throttle: float, turn: float, brake: bool, delta: float) -> void:
	var old_speed := speed
	var slick := Spills.hold(global_position)
	_brakes = absf(speed) > 0.1 and (brake or speed * throttle < 0.0)
	# In kleinen Schritten gerechnet, fährt man mit jeder Schrittweite dieselbe Spur.
	var parts := ceili(delta * Balance.DRIVE_PARTS - 0.01) if _fine else 1
	var part := delta / parts
	var way := 0.0
	var yaw_step := 0.0
	for i in parts:
		if _fine:
			throttle = _press_gas(_asks.x, part)
			turn = _press_turn(_asks.y, part)
		_go(throttle, turn, brake, slick, part)
		way += speed * part
		yaw_step += speed * tan(steer) / wheelbase * part
	_lead = way / delta - speed if _fine else 0.0
	_roll(yaw_step, throttle, turn, brake, old_speed, delta)


## Tempo und Einschlag ein Stück weiter.
func _go(throttle: float, turn: float, brake: bool, slick: float, delta: float) -> void:
	# Schwere Ladung fährt langsamer an, bremst länger und rutscht in Kurven eher; Leichtes merkt man kaum.
	var heavy := heft() * load_share
	var loaded := lerpf(Balance.LOAD_SPEED.x, Balance.LOAD_SPEED.y, heavy) if heavy > 0.0 else 1.0
	var hold := slick * lerpf(1.0, Balance.LOAD_BRAKE, heavy) * brake_factor
	# Erst wer länger einschlägt, wird langsamer: Kurzes Gegenlenken und Rückwärtsfahren kosten kein Tempo.
	_bend = move_toward(_bend, absf(turn), delta / Balance.CURVE_TIME)
	# Mit hoher Gabel fährt man langsam.
	var lifted := remap(clampf(fork_height, raised.x, raised.y), raised.x, raised.y, 1.0, Balance.RAISED_PACE)
	var target := throttle * (max_forward if throttle > 0.0 else max_reverse) * loaded * lifted * drive_factor * (lerpf(1.0, curve, _bend * curve_loss) if throttle > 0.0 else 1.0)
	if not brake and speed * throttle >= 0.0:
		_brakes_from = absf(speed)
	if rolling > 0.0 and (driver or pilot or is_zero_approx(speed)):
		rolling = 0.0
	if rolling > 0.0:
		speed = move_toward(speed, 0.0, rolling * (1.0 if _way_is_clear() else 8.0) * delta)
		turn = steer / maxf(max_steer, 0.01)
	elif brake:
		# Die Notbremse packt sofort zu.
		speed = move_toward(speed, 0.0, _firm(braking * Balance.HARD_BRAKE * hold, feel.late.y) * delta)
	elif is_zero_approx(throttle):
		_pull(0.0, coasting, delta, feel.brakes)
	elif speed * throttle < 0.0:
		_pull(0.0, _firm(braking * hold, feel.late.x), delta, feel.brakes)
	elif absf(speed) > absf(target):
		_pull(target, coasting * 1.5, delta, feel.brakes)
	else:
		# Kräftiger Antritt, der zum Höchsttempo hin sanft ausläuft.
		var left := 1.0 - absf(speed / target)
		var zeal: float = feel.zeal if _fine and not Pad.active else 1.0
		_pull(target, zeal * acceleration * drive_factor * start_factor * lerpf(1.0, Balance.LOAD_START, heavy) * lerpf(0.35, 1.25, left), delta, feel.starts)

	var limit := minf(max_steer, atan(grip * grip_factor * slick * lerpf(1.0, Balance.LOAD_GRIP, heavy) * wheelbase / maxf(speed * speed, 0.01)))
	_turned = steer / maxf(limit, 0.01)
	var rate := steer_speed * (Balance.STEER_BACK if is_zero_approx(turn) or turn * steer < 0.0 else 1.0)
	# Bei Tasten steckt die Ruhe schon im Lenkwunsch, das Rad folgt ihm dicht.
	_turn_wheel(turn * limit, maxf(rate, deg_to_rad(feel.wheel)) if _fine and not Pad.active else rate, delta)


## Bewegt das Fahrzeug ein Bild weiter, so weit es geht. old_speed: Tempo davor.
func _roll(yaw_step: float, throttle: float, turn: float, brake: bool, old_speed: float, delta: float) -> void:
	if absf(speed) > 0.001 and not contact.step(_after(yaw_step, delta), delta):
		# Die Palette gibt nicht nach. Geradeaus geht es vielleicht trotzdem.
		if yaw_step == 0.0 or not contact.step(_after(0.0, delta), delta):
			if absf(speed) > JOLT:
				jolted.emit(absf(speed))
			_tilt_velocity.x += speed * 0.25
			var way := signf(speed)
			speed = 0.0
			_lead = 0.0
			if contact.stuck and throttle * way > 0.0:
				if not _veer(contact.stuck.at, turn, way, delta) and absf(turn) > Balance.VEER.steer:
					_veer(_far_corner(turn, way), turn, way, delta)
		yaw_step = 0.0
	if yaw_step != 0.0 and not _can_turn(yaw_step):
		yaw_step = 0.0
		speed = move_toward(speed, 0.0, braking * delta)
		# Nebenan steht etwas im Weg der Drehung: Wer fast steht und lenkt, schwenkt um die hintere Ecke.
		if driver and absf(speed) < Balance.VEER.held and absf(turn) > Balance.VEER.steer and throttle != 0.0:
			_veer(_far_corner(turn, signf(throttle)), turn, signf(throttle), delta)
	var motion := _after(yaw_step, delta).origin - global_position
	rotate_y(yaw_step)
	velocity = Vector3(motion.x, 0, motion.z) / delta
	if velocity.length_squared() > 0.000001:
		# Die Physik sieht eine geschobene Palette noch einen Schritt lang am alten Ort.
		var pushed := contact.pushes
		if pushed:
			add_collision_exception_with(pushed)
		move_and_slide()
		if pushed:
			remove_collision_exception_with(pushed)
		rest_on_ground()
		if get_slide_collision_count() > 0:
			# Beim Anfahren liegt der Weg eines Schritts unter dem Tempo an seinem Ende. Das ist kein Aufprall.
			var real := get_real_velocity().dot(-global_basis.z) - _lead
			if absf(real) < absf(speed):
				# Aufprall: Tempo ist weg, der Aufbau nickt.
				_tilt_velocity.x += (speed - real) * 0.25
				if absf(speed - real) > JOLT:
					jolted.emit(absf(speed - real))
					var rack := get_last_slide_collision().get_collider() as Rack
					if rack:
						rack.strain(roundi(absf(speed - real) * RackWear.BUMP))
				speed = real
	var lateral := speed * yaw_step / delta
	force = Vector2((speed - old_speed) / delta, lateral).length()
	_sway(Vector2((speed - old_speed) / delta, lateral), delta)
	var hard := brake or speed * throttle < 0.0
	# Erst ab Schritttempo; in Kurven nur, wenn die Reifen fast wegrutschen.
	var slide := clampf(absf(speed) / 3.0, 0.0, 1.0) if hard and absf(speed) > 0.8 else clampf(absf(lateral) / grip * 4.0 - 3.3, 0.0, 0.6)
	_leave_marks(slide)
	slip = slide


## Wie stark jemand zu Fuß zieht (über 0) oder schiebt.
func push_or_pull() -> float:
	return 0.0


## Ohne Fahrer rollt es aus, bei vollem Tempo höchstens Balance.ROLL_MOST weit, auch mit schnellerem Antrieb.
func roll_out() -> void:
	var full := max_forward if speed > 0.0 else max_reverse
	var most := Balance.ROLL_MOST * 0.97 * minf(absf(speed) / maxf(full, 0.1), 1.0)
	rolling = speed * speed / (2.0 * maxf(most * minf(absf(speed) / maxf(full, 0.1), 1.0), 0.05)) if absf(speed) > 0.05 else 0.0
	if rolling == 0.0:
		speed = 0.0


## Wohin der Fahrerplatz in der Kurve quer wandert: über 0 nach rechts.
func drifts_to() -> float:
	return speed * tan(steer) * (seat.z - axle_z)


## Rollt es gleich gegen jemanden, oder hört der Hallenboden auf?
func _way_is_clear() -> bool:
	var way := signf(speed)
	var tip := 0.0
	for shape in _shapes:
		if not shape.disabled:
			tip = maxf(tip, -shape.position.z * way + (shape.shape as BoxShape3D).size.z / 2.0)
	if fork_tip * -way > 0.0:
		tip = maxf(tip, absf(fork_tip))
	for group: StringName in [&"player", &"crew"]:
		for who: Node3D in get_tree().get_nodes_in_group(group):
			var at := to_local(who.global_position)
			var gap := -at.z * way - tip
			if absf(at.y) < 1.0 and absf(at.x) < 0.75 and gap > -1.0 and gap < 0.6:
				return false
	var edge := to_global(Vector3(0, 0, -(tip + 0.3) * way))
	return not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(edge + Vector3.UP * 0.3, edge + Vector3.DOWN * 0.3, Layers.WORLD)).is_empty()


## Wo das Fahrzeug nach diesem Schritt stünde.
func _after(yaw_step: float, delta: float) -> Transform3D:
	var axle := to_global(Vector3(0, 0, axle_z)) - global_basis.z.rotated(Vector3.UP, yaw_step / 2.0) * (speed + _lead) * delta
	var turned := global_basis.rotated(Vector3.UP, yaw_step)
	return Transform3D(turned, axle - turned * Vector3(0, 0, axle_z))


## Wie schwer die Ladung zieht, 0 = leer bis 1 = volle Palette Schweres.
func heft() -> float:
	if load_pallet == null or load_pallet.crates.is_empty():
		_heft.x = -1.0
		return 0.0
	if _heft.x != load_pallet.crates.size():
		var kilo := 0.0
		for good in load_pallet.crates:
			kilo += Goods.kilo(good)
		_heft = Vector2(load_pallet.crates.size(), clampf(kilo / Balance.LOAD_FULL, 0.05, 1.0))
	return _heft.y


## Zieht hinter sich gerade alles trocken und hinterlässt darum keine nassen Reifenspuren.
func wipes() -> bool:
	return false


## Tastenhinweis für den Fahrer, wenn es nichts zu laden gibt.
func hint() -> String:
	return ""


## Was ein Fahrzeug außer seiner Ladung noch zu speichern hat.
func to_save() -> Dictionary:
	return {}


func from_save(_data: Dictionary) -> void:
	pass


func _leave_marks(slide: float) -> void:
	if slide <= 0.0:
		_last_tracks.clear()
		return
	var marks := get_tree().get_first_node_in_group("skid_marks") as SkidMarks
	if marks == null:
		return
	if _last_tracks.is_empty():
		for track in tracks:
			_last_tracks.append(to_global(Vector3(track.x, 0, track.y)))
		return
	for i in tracks.size():
		var spot := to_global(Vector3(tracks[i].x, 0, tracks[i].y))
		if spot.distance_to(_last_tracks[i]) >= SkidMarks.STEP:
			marks.lay(_last_tracks[i], spot, tracks[i].z, slide)
			_last_tracks[i] = spot


func set_fork_level(index: int) -> void:
	if has_fork and index < Rack.LEVELS.size():
		_fork_target = clampf(Rack.LEVELS[index] + (0.2 if load_pallet else 0.03), 0.0, fork_max)


func _notice_tap(lift: float, delta: float) -> void:
	if not is_zero_approx(lift):
		if _pressed_for == 0.0 and not _fork_latched:
			_press = 0.0 if _broke_off else signf(lift)
		_pressed_for += delta
		if _fork_latched:
			_press = 0.0
		return
	var tapped := _press if _pressed_for > 0.0 and _pressed_for < TAP else 0.0
	_press = 0.0
	_pressed_for = 0.0
	_broke_off = false
	if tapped > 0.0:
		# Nur wer vor dem Fach steht, nicht im Vorbeifahren.
		var level := next_level() if absf(speed) < Balance.TAP_STANDS else -1
		if level >= 0:
			set_fork_level(level)
		elif _has_room() and Assist.docks():
			_pick_wait = Assist.PICK_WAIT
	elif tapped < 0.0 and can_sink():
		_fork_target = 0.0


## Sitzt die Gabel unter der Palette, ruckt es kurz, klackt und das Gamepad zittert: Jetzt R. Wer R schon angetippt hat, hat sie damit.
func _feel_seat(delta: float) -> void:
	_pick_wait = maxf(_pick_wait - delta, 0.0)
	var pallet := pallet_in_reach() if driver and driver.has_control() else null
	var now := pallet != null or driver != null and driver.has_control() and empty_stack_in_reach()
	if now and not _seated and Assist.docks():
		_tilt_velocity.x += 0.12
		Pad.rumble(0.55, 0.09)
		Noises.play(self, &"wood", load_point(), -13.0, 1.7)
	_seated = now
	if now and _pick_wait > 0.0:
		_pick_wait = 0.0
		grab(pallet if pallet else Pallet.create())


## Leere Gabel weit oben, unter der nichts zu greifen ist: Antippen senkt sie ganz.
func can_sink() -> bool:
	return has_fork and load_pallet == null and fork_height > 0.4 and pallet_in_reach() == null


## Was an der Gabel gerade dran ist. Hinweis (Player.prompt) und Zielhilfe (ForkAim) lesen beide hier, damit sie nie Verschiedenes sagen.
## do: store (slot), pick (pallet), pick_empty, lift (level), enter, sink oder idle.
func fork_task() -> Dictionary:
	var slot := slot_in_reach() if load_pallet else {}
	if not slot.is_empty():
		return {"do": &"store", "slot": slot}
	var pallet := pallet_in_reach()
	if pallet:
		return {"do": &"pick", "pallet": pallet}
	if empty_stack_in_reach():
		return {"do": &"pick_empty"}
	if load_pallet == null and contact.shallow():
		return {"do": &"deeper"}
	if not has_fork or fork_travels():
		return {"do": &"idle"}
	if level_suits():
		return {"do": &"enter" if fork_height > 1.0 else &"idle"}
	var level := next_level()
	if level >= 0:
		return {"do": &"lift", "level": level}
	return {"do": &"sink" if can_sink() else &"idle"}


## Fährt die Gabel gerade von selbst?
func fork_travels() -> bool:
	return _fork_target >= 0.0


## Nächste Ebene über der Gabel, die im Regal davor passt: mit Last ein freies Fach, ohne Last eine Palette.
## -1, wenn keine da ist.
func next_level() -> int:
	if fork_max < 1.0 or (load_pallet == null and not _has_room()):
		return -1
	var column := _column_ahead()
	if column.is_empty():
		return -1
	var gap := 0.2 if load_pallet else 0.03
	var levels := (column.rack as Store).levels()
	for level in levels.size():
		var height := levels[level] + gap
		if height > fork_height + 0.3 and height <= fork_max + 0.01 and _suits(column, level):
			return level
	return -1


## Steht die Gabel schon auf einer Ebene, an der es etwas zu tun gibt?
func level_suits() -> bool:
	var column := _column_ahead()
	if column.is_empty():
		return false
	var levels := (column.rack as Store).levels()
	for level in levels.size():
		if absf(fork_height - levels[level]) < 0.35 and _suits(column, level):
			return true
	return false


func _suits(column: Dictionary, level: int) -> bool:
	var store: Store = column.rack
	if load_pallet and not store.takes(load_pallet):
		return false
	return (store.slots[level * Store.PER_LEVEL + column.column] == null) == (load_pallet != null)


## Plätze übereinander, auf die die Gabel zeigt: {rack, column} oder leer.
func _column_ahead() -> Dictionary:
	var result := {}
	var nearest := 3.0
	for rack: Store in get_tree().get_nodes_in_group("stores"):
		if rack.global_position.distance_to(global_position) > 7.0 or not _aligned(rack.global_rotation.y):
			continue
		for column in Store.PER_LEVEL:
			var at := to_local(rack.slot_transform(column).origin)
			var ahead := at.z * signf(load_z) - absf(load_z)
			if absf(at.x) < 0.45 and ahead > -0.6 and ahead < nearest:
				nearest = ahead
				result = {"rack": rack, "column": column}
	return result


## Alle Paletten auf der Gabel, die äußerste zuletzt.
func loads() -> Array[Pallet]:
	var result: Array[Pallet] = []
	if load_pallet:
		result.append(load_pallet)
	return result


func _has_room() -> bool:
	return load_pallet == null


## Z-Lage, an der die zuletzt aufgenommene Palette liegt.
func _load_z() -> float:
	return load_z


## Palette, die die Gabel gerade aufnehmen könnte (oder null).
func pallet_in_reach() -> Pallet:
	if not has_fork or not _has_room():
		return null
	for pallet in Pallet.near(get_tree(), load_point(), 4.0):
		if pallet.collision_layer != 0 and holds_up(pallet.global_transform):
			return pallet
	return null


func empty_stack_in_reach() -> bool:
	return has_fork and _has_room() and empty_stacks().any(
			func(stack: Transform3D) -> bool: return holds_up(stack))


func empty_stacks() -> Array[Transform3D]:
	var hall := get_tree().get_first_node_in_group("hall") as Hall
	return hall.empty_stacks() if hall else [] as Array[Transform3D]


## Freier Lagerplatz unter der Last, der zur Ware passt: {rack, index} oder leer.
## Von mehreren zählt die äußerste, die über einem Platz steht. {rack, index, pallet}
func slot_in_reach() -> Dictionary:
	var on := loads()
	on.reverse()
	for pallet in on:
		var slot := _slot_under(pallet)
		if not slot.is_empty():
			return slot
	return {}


func _slot_under(pallet: Pallet) -> Dictionary:
	var at := load_point() if pallet == load_pallet else pallet.global_position
	for rack: Store in get_tree().get_nodes_in_group("stores"):
		if rack.global_position.distance_to(global_position) > 6.0 or not rack.takes(pallet):
			continue
		for index in rack.slots.size():
			if rack.slots[index]:
				continue
			var slot := rack.slot_transform(index)
			var offset := slot.affine_inverse() * at
			var above := offset.y > -0.05 and offset.y < 0.5
			if above and absf(offset.x) < 0.36 and absf(offset.z) < 0.45 and _aligned(slot.basis.get_euler().y):
				return {"rack": rack, "index": index, "pallet": pallet}
	return {}


## Steht die Palette, die gleich abgesetzt wird, genau auf ihrem Platz?
func fits_exactly(slot: Dictionary) -> bool:
	var off := Store.miss((slot.rack as Store).slot_transform(slot.index), (slot.pallet as Pallet).global_transform)
	return Store.is_precise(off.x, off.y)


## Wohin die Palette bis zur Mitte des Fachs noch muss, aus Sicht des Fahrzeugs.
func offset_to(slot: Dictionary) -> Vector3:
	var way: Vector3 = global_basis.inverse() * ((slot.rack as Store).slot_transform(slot.index).origin - (slot.pallet as Pallet).global_position)
	return Vector3(way.x, 0, way.z)


func grab(pallet: Pallet) -> void:
	load_pallet = pallet
	if pallet.is_inside_tree():
		fork_height = maxf(fork_height, pallet.global_position.y)
	fork.position.y = fork_height
	# Sie bleibt liegen, wie die Gabel sie trifft. Nur eine neue oder von weit her gegebene kommt an ihren Platz.
	var stays := pallet.is_inside_tree() and holds_up(pallet.global_transform)
	pallet.set_carried(true)
	if pallet.is_inside_tree():
		pallet.reparent(fork)
	else:
		fork.add_child(pallet)
	if stays:
		pallet.position.y = 0.0
	else:
		pallet.position = Vector3(0, 0, _load_z())
		pallet.rotation = Vector3.ZERO
	pallet.reset_physics_interpolation()
	if is_inside_tree():
		PalletNoises.lift(pallet)
	_place_load_shape()
	_load_shape.set_deferred("disabled", false)


## Stellung einer Lenkkurbel: Bis zum Anschlag sind es mehrere Umdrehungen.
func _crank() -> float:
	return steer / max_steer * Balance.CRANK_TURNS * TAU


func _grip(parent: Node3D, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = at
	parent.add_child(node)
	return node


## Ab so vielen Metern ist ein Fahrzeug nur noch ein Netz je bewegtem Teil.
const FAR_LOOK := 24.0
## So weit führen die Hände ein Lenkrad mit, dann greifen sie nach und bleiben dort (Bogenmaß).
const WHEEL_FOLLOW := 0.35


## Beide Hände auf den Kranz: tilt ist die Neigung des Lenkrads in Grad, up die Höhe über dem Kranz,
## ahead wie weit vor der Mitte sie greifen (Bogenmaß).
func _hold_wheel(wheel: Node3D, tilt: float, turned: float, radius: float, up: float, ahead: float) -> void:
	turned = clampf(turned, -WHEEL_FOLLOW, WHEEL_FOLLOW)
	for i in 2:
		var angle := turned + (ahead if i else PI - ahead)
		hands[i].position = wheel.position + Basis(Vector3.RIGHT, deg_to_rad(tilt)) * Vector3(cos(angle) * radius, up, -sin(angle) * radius)


## Vom Fahrzeug-Typ gebaut: Maße, Modell und Kollision.
func _build() -> void:
	pass


## Bewegte Teile (Räder, Lenkrad).
## Zeile für Zeile lesbarer Text, dessen linke obere Ecke bei at liegt.
func _text(at: Vector3, tilt: float, height: float, color: Color) -> Label3D:
	var label := Geo.sign_text(body, "", at, height, color)
	label.rotation_degrees.x = tilt
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	label.visibility_range_end = 8.0
	return label


## Offene Aufträge für Displays am Fahrzeug. pay nennt den Lohn eines Auftrags.
func show_orders(_orders: Array[Order], _pay := Callable()) -> void:
	pass


func _animate(_delta: float) -> void:
	pass


## Wo Zettel und Bildschirme gerade im Bild stehen.
func panel_rects(camera: Camera3D) -> Array[Rect2]:
	var result: Array[Rect2] = []
	for panel in panels:
		var half := panels[panel] / 2
		var corners: Array[Vector3] = []
		for corner: Vector2 in [-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)]:
			corners.append(panel.global_transform * Vector3(corner.x, corner.y, 0))
		if corners.any(camera.is_position_behind):
			continue
		var box := Rect2(camera.unproject_position(corners[0]), Vector2.ZERO)
		for corner in corners:
			box = box.expand(camera.unproject_position(corner))
		result.append(box.grow(8))
	return result


## Der nächste Schritt des Wegweisers, für Fahrzeuge mit Halterung am Lenker.
func show_way(_step: Dictionary) -> void:
	pass


## Fahrlicht nach vorn. Es brennt, solange jemand fährt, nachts deutlich kräftiger.
func _add_beam(parent: Node3D, at: Vector3, tilt: float) -> void:
	_beam = SpotLight3D.new()
	_beam.name = "Beam"
	_beam.position = at
	_beam.rotation_degrees.x = tilt
	_beam.light_color = Color(1.0, 0.95, 0.85)
	_beam.light_energy = 12.0 if Site.value("night") else 0.5
	_beam.light_specular = 0.4
	_beam.spot_range = 17.0
	_beam.spot_angle = 30.0
	_beam.spot_attenuation = 0.35
	_beam.visible = false
	parent.add_child(_beam)


## Rückleuchten am Heck. Der Werkstoff ist für die Gläser und gehört nur diesem Fahrzeug.
func _add_tail(at: Vector3) -> void:
	_tail_look = Geo.material(Color(0.9, 0.05, 0.03), 0.3, 0.0, 0.8).duplicate()
	_tail = SpotLight3D.new()
	_tail.name = "Tail"
	_tail.position = at
	# Nach hinten unten, damit es den Boden trifft und nicht das eigene Heck.
	_tail.rotation_degrees = Vector3(-32, 180, 0)
	_tail.spot_range = 5.0
	_tail.spot_angle = 58.0
	_tail.spot_attenuation = 0.6
	_tail.light_specular = 0.0
	_tail.visible = false
	_tail.distance_fade_enabled = true
	_tail.distance_fade_begin = 30.0
	_tail.distance_fade_length = 8.0
	add_child(_tail)


func _is_on() -> bool:
	return driver != null or pilot != null


func _light_tail() -> void:
	_tail.visible = _is_on()
	_tail_look.emission_energy_multiplier = 0.8 if not _is_on() else 5.0 if _brakes else 1.6
	var back := speed < -0.1 and not _brakes
	_tail.light_color = Color(1.0, 0.97, 0.9) if back else Color(1.0, 0.06, 0.03)
	_tail.light_energy = (5.0 if back or _brakes else 1.2) * (1.0 if Site.value("night") else 0.4)


func _process(_delta: float) -> void:
	if _beam:
		_beam.visible = _is_on()
	if _tail:
		_light_tail()


func _move_fork(lift: float, delta: float) -> void:
	if is_zero_approx(lift):
		_fork_latched = false
		if _fork_target < 0.0:
			_fork_pace = FORK_SPEED
			_fork_for = 0.0
			_run_out(delta)
			return
		lift = signf(_fork_target - fork_height)
	else:
		if _fork_target >= 0.0:
			_broke_off = true
			_fork_for = 0.0
			_fork_go = 0.0
		_fork_target = -1.0
		if lift < 0.0:
			_pick_wait = 0.0
	if _fork_latched:
		return
	if lift > 0.0 and _has_room() and _fork_target < 0.0:
		var pallet := pallet_in_reach()
		if pallet == null and empty_stack_in_reach():
			pallet = Pallet.create()
		if pallet:
			grab(pallet)
			_press = 0.0
			_pressed_for = TAP
		else:
			_slip_off(delta)
	if lift < 0.0 and load_pallet and _fork_target < 0.0:
		var slot := slot_in_reach()
		if not slot.is_empty():
			_drop(slot.rack.slot_transform(slot.index), slot)
			return
	_hasten(delta)
	var goal := _fork_target if _fork_target >= 0.0 else fork_max if lift > 0.0 else 0.0
	var pace := _fork_pace * fork_factor * absf(lift)
	var push := pace / float(feel.fork_soft)
	# Vor Ebene, Boden und Anschlag wird sie weich langsamer.
	pace = minf(pace, sqrt(2.0 * push * absf(goal - fork_height)) + 0.02)
	if _fork_go * lift < 0.0:
		_fork_go = 0.0
	var before := _fork_go
	_fork_go = move_toward(_fork_go, signf(lift) * pace, push * delta)
	var next := move_toward(fork_height, goal, absf(before + _fork_go) / 2.0 * delta)
	if not _set_fork(next, lift):
		_fork_go = 0.0
		_fork_target = -1.0
	elif is_equal_approx(next, goal):
		_fork_go = 0.0
		if _fork_target >= 0.0:
			_fork_target = -1.0
			_fork_for = 0.0


## Losgelassen steht die Gabel nicht mit einem Schlag, sondern läuft wenige Millimeter aus.
func _run_out(delta: float) -> void:
	if _fork_go == 0.0:
		return
	var before := _fork_go
	_fork_go = move_toward(_fork_go, 0.0, FORK_SPEED * fork_factor / float(feel.fork_stop) * delta)
	if not _set_fork(clampf(fork_height + (before + _fork_go) / 2.0 * delta, 0.0, fork_max), signf(before)):
		_fork_go = 0.0


## Stellt die Gabel auf diese Höhe, wenn nichts im Weg ist. lift: Richtung.
func _set_fork(next: float, lift: float) -> bool:
	if next != fork_height and not contact.fork_free(next):
		return false
	if next < fork_height and load_pallet and _load_blocked(next):
		return false
	fork_height = next
	fork.position.y = fork_height
	_place_load_shape()
	if load_pallet and lift < 0.0 and fork_height <= 0.0:
		_drop(Transform3D(Basis(Vector3.UP, load_pallet.global_rotation.y), load_point()), {})
	return true


## Kurze Hübe bleiben fein, auf langen holt die hohe Gabel auf.
func _hasten(delta: float) -> void:
	_fork_for += delta
	if _fork_target < 0.0 and (fork_max <= 1.0 or _fork_for < Balance.FORK_FINE):
		# Antippen hebt wenige Zentimeter, Halten fährt durch.
		_fork_pace = lerpf(feel.fork_first, FORK_SPEED, clampf((_fork_for - delta / 2.0) / float(feel.fork_ramp), 0.0, 1.0))
		return
	var most := Balance.FORK_FAST
	# Von selbst bremst sie vor der Ebene, und von Hand vor dem Boden und dem Anschlag.
	var left := absf(_fork_target - fork_height) if _fork_target >= 0.0 else minf(fork_height, fork_max - fork_height) + 0.4
	most = clampf(left * Balance.FORK_EASE, FORK_SPEED, most)
	_fork_pace = minf(_fork_pace + Balance.FORK_GAIN * delta, most)


## Zu wenig weit drin: Die Palette kippelt auf den Gabelspitzen und bleibt stehen.
func _slip_off(delta: float) -> void:
	_slipping -= delta
	var pallet := contact.shallow()
	if pallet == null or _slipping > 0.0:
		return
	_slipping = 0.8
	_tilt_velocity.x += 0.3
	pallet.shake(0.2)
	pallet.rock(signf(to_local(pallet.global_position).z) * signf(pallet.global_basis.z.dot(global_basis.z)))
	Pad.rumble(0.3, 0.12)
	PalletNoises.bump(pallet, to_global(Vector3(0, fork_height, fork_tip)), 0.4)


func _drop(at: Transform3D, slot: Dictionary) -> void:
	var pallet: Pallet = slot.get("pallet", load_pallet)
	load_pallet = null
	_load_shape.disabled = true
	_fork_latched = true
	pallet.reparent(get_parent())
	var turned := absf(wrapf(pallet.global_rotation.y - at.basis.get_euler().y, -PI, PI)) > PI / 2
	var start := pallet.global_transform
	if slot.is_empty():
		pallet.global_transform = at
	else:
		var off := Store.miss(at, start)
		pallet.missed = off.x
		pallet.askew = off.y
		pallet.global_transform = _settled(at.rotated_local(Vector3.UP, PI) if turned else at, start)
	pallet.reset_physics_interpolation()
	pallet.set_carried(false)
	if slot.is_empty():
		pallet.global_position.y = Hall.ground_at(pallet.global_position)
	else:
		(slot.rack as Store).put(pallet, slot.index)
		if slot.rack is Rack:
			(slot.rack as Rack).strain(RackWear.STORE)
	if slot.is_empty() or slot.rack is FloorBlock:
		PalletNoises.set_down(pallet)
	else:
		Noises.play(get_parent(), &"pallet_rack", pallet.global_position, pallet.crates.size() * 0.15 - 3.0,
				maxf(1.06 - pallet.crates.size() * 0.008, DEEPEST))
	pallet_dropped.emit(pallet)
	if not slot.is_empty() and is_instance_valid(pallet) and pallet.is_inside_tree():
		_slide_in(pallet, start)


## Wo eine Palette im Fach zum Stehen kommt: ein kleines Stück zur Mitte gerückt, siehe Balance.SNAP_*.
static func _settled(slot: Transform3D, now: Transform3D) -> Transform3D:
	var way := slot.basis.inverse() * (now.origin - slot.origin)
	var rest := Vector3(way.x, 0, way.z)
	rest -= rest.limit_length(Balance.SNAP_MOST)
	rest.x = clampf(rest.x, -Balance.SNAP_ASIDE, Balance.SNAP_ASIDE)
	var askew := wrapf(now.basis.get_euler().y - slot.basis.get_euler().y, -PI, PI)
	askew -= clampf(askew, -Balance.SNAP_TURN, Balance.SNAP_TURN)
	return Transform3D(slot.basis * Basis(Vector3.UP, askew), slot * rest)


## Das letzte Stück rutscht sie sichtbar, statt zu springen.
func _slide_in(pallet: Pallet, start: Transform3D) -> void:
	var goal := pallet.global_transform
	start.origin.y = maxf(start.origin.y, goal.origin.y)
	pallet.global_transform = start
	pallet.reset_physics_interpolation()
	pallet.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS) \
			.tween_property(pallet, "global_transform", goal, Balance.SNAP_TIME).set_trans(Tween.TRANS_SINE)


## Wo die Last liegt, ohne Last die Mitte der Gabel.
func load_point() -> Vector3:
	if load_pallet and load_pallet.get_parent() == fork:
		return to_global(Vector3(load_pallet.position.x, fork_height, load_pallet.position.z))
	return to_global(Vector3(0, fork_height, load_z))


## Hebt die Gabel eine Palette, die so steht? Sie muss gerade, auf passender Höhe und weit genug darunter sein.
func holds_up(at: Transform3D) -> bool:
	var offset := to_local(at.origin)
	var along := offset.z * signf(load_z) - absf(load_z)
	# Ein Haar mehr als beim Einfahren, damit sich jede hebt, in der die Gabel steckt.
	return absf(offset.x) < Balance.FORK_SIDE + 0.02 and along > -0.16 and along < reach + Balance.FORK_DEEP \
			and ForkContact.opens(fork_height - offset.y) and _aligned(at.basis.get_euler().y, Balance.FORK_ANGLE + 0.02)


func _aligned(yaw: float, most := STORE_ANGLE) -> bool:
	var angle := absf(wrapf(yaw - global_rotation.y, -PI, PI))
	return minf(angle, PI - angle) < most


func _place_load_shape() -> void:
	var size := Vector3(0.74, (load_pallet.height() if load_pallet else 0.2) - 0.04, 1.1)
	(_load_shape.shape as BoxShape3D).size = size
	_load_shape.position = Vector3(0, fork_height + size.y / 2.0 + 0.04, load_pallet.position.z if load_pallet else load_z)


func _load_blocked(height: float) -> bool:
	var at := _load_shape.global_transform
	at.origin.y += height - fork_height
	return _overlaps(_load_shape.shape, at)


## Stünde das Fahrzeug irgendwo an, wenn die starre Achse um shift (eigener Raum) weiter und es um turn gedreht wäre?
func would_hit(turn: float, shift: Vector3) -> bool:
	var axle := Vector3(0, 0, axle_z)
	var there := global_transform * Transform3D(Basis(Vector3.UP, turn), axle + shift - axle.rotated(Vector3.UP, turn))
	for shape in _shapes:
		if not shape.disabled and _overlaps(shape.shape, there * shape.transform):
			return true
	return false


## Dreht nur, wenn dabei nichts gestreift wird. Wer schon feststeckt, kommt frei.
## Hängt an der Stelle at fest: dreht sich dort weg, wohin man lenkt, und ohne Lenken sacht von der Berührung fort.
func _veer(at: Vector3, turn: float, way: float, delta: float) -> bool:
	const Veer := Balance.VEER
	if contact.inside:
		return false
	var side := to_local(at).x
	var pace := 0.0
	if absf(turn) > Veer.steer:
		pace = Veer.turn * turn * way
	elif absf(side) > Veer.outside * _half_wide():
		pace = Veer.turn * Veer.ease * signf(side) * way
	if pace == 0.0:
		return false
	var turned := Basis(Vector3.UP, pace * delta)
	# Erst auf der Stelle, sonst ein wenig zurück.
	for part in 4:
		var back := global_basis.z * way * Veer.give * part / 3.0
		var next: Variant = contact.ease_out(Transform3D(turned * global_basis, at + turned * (global_position - at) + back), Veer.give)
		if next != null and _is_free_at(next):
			global_transform = next
			return true
	return false


## Die Ecke am nachlaufenden Ende, auf der Seite, von der man weglenkt.
func _far_corner(turn: float, way: float) -> Vector3:
	var end := 0.0
	for shape in _shapes:
		if not shape.disabled:
			end = maxf(end, shape.position.z * way + (shape.shape as BoxShape3D).size.z / 2.0)
	return to_global(Vector3(signf(turn) * _half_wide(), 0, end * way))


func _half_wide() -> float:
	var result := 0.0
	for shape in _shapes:
		if not shape.disabled:
			result = maxf(result, (shape.shape as BoxShape3D).size.x / 2.0)
	return result


## Stößt dort nichts an, was jetzt noch frei ist?
func _is_free_at(there: Transform3D) -> bool:
	for shape in _shapes:
		if not shape.disabled and _overlaps(shape.shape, there * shape.transform) and not _overlaps(shape.shape, shape.global_transform):
			return false
	return true


func _can_turn(yaw_step: float) -> bool:
	var axle := to_global(Vector3(0, 0, axle_z))
	for shape in _shapes:
		if shape.disabled:
			continue
		var now := shape.global_transform
		var turned := Transform3D(now.basis.rotated(Vector3.UP, yaw_step),
				axle + (now.origin - axle).rotated(Vector3.UP, yaw_step))
		if _overlaps(shape.shape, turned) and not _overlaps(shape.shape, now):
			return false
	return true


func _overlaps(shape: Shape3D, at: Transform3D) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = at
	query.collision_mask = Layers.SOLID | Layers.WALKERS_ONLY
	query.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Auf den Boden, auch auf der Auffahrt. Der Körper bleibt über dem höheren Ende, sonst eckt er an der Kante an;
## gezeigt wird das Fahrzeug so geneigt wie die Schräge.
func rest_on_ground() -> void:
	var forward := -global_basis.z * HALF_BASE
	var front := Hall.ground_at(global_position + forward)
	var rear := Hall.ground_at(global_position - forward)
	global_position.y = maxf(front, rear)
	_pitch = atan2(front - rear, HALF_BASE * 2.0)
	body.position.y = (front + rear) / 2.0 - global_position.y


## Feder-Dämpfer für Nicken (x) und Wanken (y).
func _sway(force: Vector2, delta: float) -> void:
	var target := Vector2(clampf(force.x, -6, 6) * 0.006, clampf(force.y, -6, 6) * 0.009)
	_tilt_velocity += ((target - _tilt) * 140.0 - _tilt_velocity * 13.0) * delta
	_tilt += _tilt_velocity * delta
	_tilt = _tilt.clampf(-0.12, 0.12)
	body.rotation.x = _tilt.x + _pitch
	body.rotation.z = -_tilt.y
