class_name CrewMember
extends Node3D
## Eine Arbeitskraft: geht mit eigenem Körper, siehe Gait, und führt aus, was ihr Auftrag sagt, siehe Duty und Errand. Was sie
## packt, entscheidet Picking.

## Ein Auftrag ist zu Ende; reason siehe Duty.
signal duty_ended(duty: Duty, reason: StringName)
## Ware, die sie nicht zurückstellen konnte und jetzt hinlegt.
signal lost_goods(goods: Array[StringName], at: Vector3)

const BAR_LOOK := preload("res://assets/shaders/work_bar.gdshader")
## Bis hierhin ist das Namensschild voll zu sehen, ab dort gar nicht mehr (Meter).
const BADGE_NEAR := 7.0
const BADGE_FAR := 11.0
## Ab hier heran bleibt das Schild im Bild gleich groß, statt weiter zu wachsen.
const BADGE_FULL := 4.0
const BADGE_SIZE := 0.13

const BOOST_REST := Balance.BOOST_REST
const BOOST_PACE := Balance.BOOST_PACE
## So lange steht ein Satz über dem Kopf, und so lange bewegt sich dabei der Mund (Sekunden).
const SPEECH_TIME := 1.8
const TALK_TIME := 0.9
const GOLD := Color(1.0, 0.8, 0.25)

## Tempo auf eigenen Wegen (m/s).
var stroll := 0.0
var _spurred := false
var order: Order
var nickname := ""
## Steigt mit jedem Auftrag, siehe Progress.train.
var level := 1
var outfit := {}
## Die Palette, die gerade an der Rampe gepackt wird, und was am Ende darauf stehen soll.
var pallet: Pallet
## Wie sie den laufenden Auftrag packt.
var picking: Picking
## Nur BT-Fahrer: was sie fahren.
var hauling: Hauling
## Das eigene Gerät und wo es steht, wenn es niemand braucht.
var jack: Vehicle
var home := Vector3.ZERO
## Erfahrung und Schulung: So viel flotter als am ersten Tag.
var skill := 1.0

var gait: Gait
## Der laufende Auftrag und wie sie ihn ausführt.
var duty: Duty
var errand: Errand
var _next_duty: Duty
## Setzt Crew: was im Weg ist, und wo man gehen kann.
var around := Surroundings.new()
var grid: WalkGrid
## Das Wegenetz für Fahrzeuge.
var lanes: WalkGrid
## Was sie in den Händen hat.
var grip: Grip
## Wohin sie will und noch keinen Weg hat; unendlich heißt nichts. Crew sucht je Bild einen Weg.
var wants := Vector3.INF
var _walked := 0.0
var _speed := 0.0
## Eigenes Tempo, damit niemand im Gleichschritt geht.
var _own_pace := 1.0
var _size := 1.0
var _avatar := Avatar.new()
var _far_shadow := FarShadow.new(self)
## Wohin man in der Pause schaut.
var rest_look := Vector3.INF
## Dorthin wendet sich in der Besprechung der Kopf. Unendlich heißt geradeaus.
var heeds := Vector3.INF
var _in_meeting := false
var _goal := Vector3.INF
var _head := 0.0
var tag: Label3D
## Zu Fuß: kleines Namensschild mit Balken, nur in der Nähe und nicht durch Regale hindurch.
var badge: Label3D
## Hierher schaut, wer gerade angehupt wurde, und wie lange noch.
var _alarm := Vector3.ZERO
var _alarmed := 0.0
var _bar := MeshInstance3D.new()
static var _bar_material: ShaderMaterial
## Restzeit des Ansporns und bis zum nächsten.
var boost := 0.0
## So lange hält das Anspornen, Crew setzt es nach dem Ausbau Teamgeist.
var boost_time := Balance.BOOST
var _boost_rest := 0.0
## Über dem Kopf: angespornt, oder in der Planung unter der Maus.
var _spur: Label3D
var pointed := false
var _speech: Speech
var _wait := 0.0
## Die Besprechung hat angefangen, während man noch unterwegs ist.
var _late := false


## Stuhl für die Pause. _seated: 0 steht daneben, 1 sitzt. _stood: dort stand sie und steht sie wieder auf.
var _seat := Transform3D.IDENTITY
var _next_seat := Transform3D.IDENTITY
var _has_seat := false
var _seated := 0.0
var _stood := Transform3D.IDENTITY
var _sit_feet: Array[Node3D] = []
## Mittagessen: null heißt, es gibt keins. Der Platz ist auf dem Tisch.
var _tray: LunchTray
var _tray_place := Transform3D.IDENTITY
## Helm und Handschuhe beim Essen: 0 an, 1 ab
var _bared := 0.0
var _baring: Bared


func _init() -> void:
	gait = Gait.new(self)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_to_group("crew")
	_size = scale.x
	_own_pace = 1.0 + Balance.CREW_OWN_PACE * (hash(nickname) % 100 / 50.0 - 1.0)
	gait.yaw = rotation.y
	_avatar.outfit = outfit
	add_child(_avatar)
	grip = Grip.new(self, _avatar)
	errand = Errand.new(self)
	tag = make_tag(self, Vector3(0, 2.35, 0))
	_spur = make_tag(self, Vector3(0, 2.12, 0))
	badge = make_tag(self, Vector3(0, 2.14, 0))
	badge.pixel_size = BADGE_SIZE / badge.font_size
	badge.outline_size = 22
	badge.no_depth_test = false
	var quad := QuadMesh.new()
	quad.size = Vector2(0.6, 0.06)
	if _bar_material == null:
		_bar_material = ShaderMaterial.new()
		_bar_material.shader = BAR_LOOK
	quad.material = _bar_material
	_bar.mesh = quad
	_bar.position.y = 2.01
	_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_bar)
	_spur.pixel_size *= 0.42
	_spur.modulate = GOLD
	_spur.no_depth_test = false
	_spur.hide()


## Gibt ihr einen Auftrag. Der laufende endet als abgelöst; der neue beginnt, sobald sie die Hände frei hat.
func give(task: Duty) -> void:
	_has_seat = false
	drop_duty()
	if duty:
		_next_duty = task
		return
	_wait = 0.0
	_late = false
	_in_meeting = false
	wants = Vector3.INF
	gait.stop()
	duty = task
	errand.begin(task)


## Legt den Auftrag nieder. Was sie in den Händen hat, bringt sie noch weg, vom Fahrzeug steigt sie ab. Solange bleibt
## duty stehen.
func drop_duty() -> void:
	if duty:
		errand.cancel()


func end_duty(reason: StringName) -> void:
	var over := duty
	duty = null
	over.reason = reason
	var next := _next_duty
	_next_duty = null
	if next:
		give(next)
	duty_ended.emit(over, reason)


## Hände an einen freien Handgriff legen.
func reach_for(arms: Array[Dictionary], stoop: float) -> void:
	_avatar.hold(arms)
	_avatar.stoop = stoop


## Blickrichtung um die Hochachse.
func heading() -> float:
	return gait.yaw


## Geht dorthin. wait: Sekunden bis zum ersten Schritt, damit nicht alle zugleich loslaufen.
func rest(to: Vector3, wait := 0.0) -> void:
	if errand.is_busy():
		return
	if errand.rides():
		give(Duty.new().dismount())
		return
	order = null
	_has_seat = false
	_wait = wait
	_late = false
	gait.stop()
	_goal = to
	wants = to
	_in_meeting = false
	heeds = Vector3.INF


## Nach rest(): Dort angekommen, setzt sie sich auf diesen Stuhl. −Z der Lage zeigt zum Tisch.
func take_seat(chair: Transform3D) -> void:
	_has_seat = true
	# Wer noch auf einem anderen Stuhl sitzt, steht erst dort auf.
	if _seated == 0.0:
		_seat = chair
	_next_seat = chair


## Nach take_seat(): bringt sich etwas zu essen mit an diesen Platz.
func take_tray(place: Transform3D, kind: int) -> void:
	# Sitzt sie schon davor, isst sie einfach weiter.
	if _tray and _tray_place.is_equal_approx(place):
		return
	_drop_tray()
	_tray_place = place
	_tray = LunchTray.new(kind)
	# Der Nachbar an derselben Tischseite: Stuhl 0 und 3 haben ihn rechts, 1 und 2 links.
	_tray.neighbour = 1.0 if kind % 4 in [1, 2] else -1.0
	_tray.hide()
	add_child(_tray)
	# Außen ist da, wo kein Nachbar sitzt.
	_baring = Bared.new(_avatar, _tray, _next_seat, _tray.neighbour)
	add_child(_baring)


func _drop_tray() -> void:
	if _tray:
		_baring.queue_free()
		_tray.queue_free()
	_tray = null
	_baring = null
	_bared = 0.0
	_avatar.at_table = null


func is_seated() -> bool:
	return _seated > 0.0


## Am Morgen in den Kreis, nach so vielen Sekunden. centre: wohin man dort schaut.
func gather(to: Vector3, centre: Vector3, wait: float) -> void:
	rest(to, wait)
	rest_look = centre
	_in_meeting = true


## Die anderen warten schon: gleich los und zügig.
func hurry() -> void:
	_wait = 0.0
	_late = true


## Steht sofort am Ende seines Wegs. Nur, wenn das niemand sehen kann, siehe Crew.is_seen.
func arrive_now() -> void:
	_wait = 0.0
	if order == null and _goal.is_finite():
		_seated = 0.0
		_avatar.at_table = null
		if _tray:
			_tray.hide()
			_bared = 0.0
			_baring.step(0.0)
		_avatar.sit(Vector3.INF, [])
		position = _goal
		wants = Vector3.INF
		gait.stop()


func destination() -> Vector3:
	return _goal if order == null and _goal.is_finite() else position


## Kurzer Satz über dem Kopf.
func say(text: String, wait := 0.0) -> void:
	if _speech == null:
		_speech = Speech.new()
		_speech.position.y = 2.12
		add_child(_speech)
	_speech.show_text(text)
	var tween := create_tween()
	tween.tween_interval(maxf(wait, 0.01))
	tween.tween_callback(_avatar.talk.bind(true))
	tween.tween_method(_speech.fade, 0.0, 1.0, 0.15)
	tween.tween_interval(TALK_TIME)
	tween.tween_callback(_avatar.talk.bind(false))
	tween.tween_interval(SPEECH_TIME - TALK_TIME)
	tween.tween_method(_speech.fade, 1.0, 0.0, 0.3)
	tween.tween_callback(_speech.hide)


func show_rank(rank: int) -> void:
	tag.modulate = Color(1.0, 0.8, 0.3) if rank >= Crew.RANK_NEWS.size() - 1 else Color.WHITE
	_avatar.show_rank(rank)


## Wer steht, dreht sich kurz nach der Hupe um.
func hear_horn(at: Vector3) -> void:
	_alarm = at
	_alarmed = 1.6


## Hat gerade ein Stück Weg vor sich, sollte also vorankommen.
func is_on_the_way() -> bool:
	return not errand.rides() and _wait <= 0.0 and (not gait.is_there() or wants.is_finite())


## Was man in den Händen trägt, sonst leer.
func held_good() -> StringName:
	return grip.goods[0] if grip.goods else &""


func is_resting() -> bool:
	return order == null and not errand.is_busy() and gait.is_there() and not wants.is_finite()


## Den Weg, den Crew gefunden hat. Führt keiner näher heran, bleibt man, wo man ist.
func take_way(path: PackedVector3Array) -> void:
	wants = Vector3.INF
	if gait.wants_way:
		gait.reroute(path)
	else:
		gait.go(path)


## Sucht gerade einen anderen Weg, weil es hier nicht weitergeht?
func needs_way() -> bool:
	return _seated == 0.0 and (wants.is_finite() and _wait <= 0.0 or gait.wants_way)


## Wohin der nächste Weg führen soll.
func aim() -> Vector3:
	if wants.is_finite():
		return wants
	return gait.way[-1] if gait.way else position


func can_be_cheered() -> bool:
	return order != null and order.work < 0.97 and boost <= 0.0 and _boost_rest <= 0.0


## Aufgestiegen: Arme hoch.
func agree() -> void:
	_avatar.agree()


func celebrate() -> void:
	_avatar.cheer()


func cheer() -> void:
	boost = boost_time
	_boost_rest = boost_time + BOOST_REST


## Name, ab Stufe 2 mit Stufe.
func title() -> String:
	return tr("%s · Stufe %d") % [nickname, level] if level > 1 else nickname


func pace() -> float:
	return BOOST_PACE if boost > 0.0 else 1.0


func work(delta: float) -> void:
	boost = maxf(boost - delta, 0.0)
	_boost_rest = maxf(_boost_rest - delta, 0.0)
	_alarmed = maxf(_alarmed - delta, 0.0)
	_wait -= delta
	if (_has_seat or _seated > 0.0) and _sits(delta):
		return
	var before := position
	errand.step(delta)
	if errand.rides():
		_ride(delta)
		return
	gait.brisk = errand.brisk()
	gait.step(delta, _pace_now() if _wait <= 0.0 else 0.0, _looks_at(), around, grid)
	_give_up_if_stuck()
	rotation.y = gait.yaw
	_speed = gait.speed
	_walked += minf(before.distance_to(position), 0.5)
	if _walked > 0.75:
		_walked = 0.0
		Noises.play(self, Noises.step_at(global_position), global_position, -6.0, 0.96)
	if errand.reaches():
		pass
	else:
		grip.step(delta, errand.haste())
	_far_shadow.update()
	# In der Besprechung steht jeder in seiner Haltung da, ohne Becher vor dem Gesicht.
	_avatar.has_break = is_resting() and not _in_meeting
	_avatar.steps_in_place = true
	_avatar.update(null, minf(_speed / scale.x, 5.0), grip.uses_hands() or errand.reaches(), _head_turn(delta) if _in_meeting else 0.0, false)


## So lange dauern Hinsetzen und Aufstehen. In der ersten Hälfte tritt sie neben den Stuhl vor, in der zweiten sinkt sie.
const SIT_TIME := 1.5
## Hüfte über der Sitzfläche, Füße unter dem Tisch, beides wie bei Keni.
const SIT_HIP := 0.105
## So weit vorn auf dem Stuhl, dass die Lehne hinter dem Rücken bleibt
const SIT_AHEAD := -0.02
## So weit kippt das Becken nach vorn. Ohne das lehnt der Rücken durch die Lehne oder das Gesäß rutscht auf die Vorderkante.
const SIT_TIP := 0.35
## Mund über der Hüfte und vor der Mitte
const MOUTH := Vector3(0, 0.62, -0.38)
const SIT_FEET: Array[Vector3] = [Vector3(-0.13, 0.01, -0.46), Vector3(0.12, 0.01, -0.36)]

## Ein Bild auf dem Weg zum Stuhl, darauf oder zurück. false: Sie steht und macht weiter wie sonst.
func _sits(delta: float) -> bool:
	var stays := _has_seat and is_resting() and duty == null and _wait <= 0.0
	if _seated == 0.0:
		if not stays or Surroundings.flat(position - _goal).length() > 0.45:
			return false
		_seat = _next_seat
		_stood = Transform3D(Basis(Vector3.UP, rotation.y), position)
	var goal := 1.0 if stays and _seat == _next_seat else 0.0
	var eats := goal == 1.0
	# Erst den Helm auf, dann aufstehen.
	if _bared > 0.0:
		goal = _seated
	var moves := _seated != goal
	_seated = move_toward(_seated, goal, delta / SIT_TIME)
	if _seated == 0.0:
		position = _stood.origin
		_avatar.sit(Vector3.INF, [])
		_drop_tray()
		return false
	var step := smoothstep(0.0, 0.55, _seated)
	var sink := smoothstep(0.5, 1.0, _seated)
	if moves:
		position = _stood.origin.lerp(_seat.origin, step)
		gait.yaw = lerp_angle(_stood.basis.get_euler().y, _seat.basis.get_euler().y, step)
		rotation.y = gait.yaw
		if sink > 0.0:
			_place_feet()
			var low := (Entrance.CHAIR.y + SIT_HIP) / _size
			_avatar.sit(Vector3(0, lerpf(0.94, low, sink), SIT_AHEAD * sink), _sit_feet, 0.0, Vector3.INF, SIT_TIP * sink)
		else:
			_avatar.sit(Vector3.INF, [])
	if _tray:
		_tray.show()
		_avatar.at_table = _tray
		if moves:
			_tray.carry(global_transform, _tray_place, sink)
		elif not eats or _bared < 1.0:
			_bared = move_toward(_bared, 1.0 if eats else 0.0, delta / Bared.TIME)
			_baring.step(_bared)
			_tray.look = 0.0
		else:
			_tray.eat(delta, global_transform * Vector3(0, (Entrance.CHAIR.y + SIT_HIP) / _size + MOUTH.y, MOUTH.z))
	_far_shadow.update()
	_avatar.has_break = true
	_avatar.update(null, Entrance.BESIDE_CHAIR.x / SIT_TIME if moves and sink == 0.0 else 0.0, false, _tray.look if _tray else 0.0, false)
	return true


func _place_feet() -> void:
	if _sit_feet.is_empty():
		for at in SIT_FEET:
			var foot := Node3D.new()
			foot.position = at
			_avatar.add_child(foot)
			_sit_feet.append(foot)


## Auf dem Fahrzeug: Sie sitzt oder steht, wo es sie hinträgt.
func _ride(_delta: float) -> void:
	var vehicle := errand.drive.vehicle
	if vehicle is HandJack:
		global_position = vehicle.to_global(vehicle.seat)
		rotation.y = vehicle.global_rotation.y + vehicle.walker_turn
		gait.yaw = rotation.y
		_far_shadow.update()
		_avatar.has_break = false
		_avatar.stoop = 0.0
		_avatar.update(vehicle, 0.0, false, 0.0, false)
		return
	var seat := vehicle.body.global_transform * Transform3D(Basis(Vector3.UP, vehicle.seat_turn), vehicle.seat)
	global_transform = Transform3D(seat.basis.orthonormalized() * Basis.from_scale(Vector3.ONE * _size), seat.origin)
	gait.yaw = vehicle.rotation.y
	_speed = 0.0
	_far_shadow.update()
	_avatar.has_break = false
	_avatar.stoop = 0.0
	_avatar.update(vehicle, 0.0, false, 0.0, false)


func _pace_now() -> float:
	if stroll > 0.0:
		return stroll
	var usual := Balance.CREW_WALK * _own_pace * (Balance.CREW_LADEN if grip.goods else 1.0)
	if errand.is_busy():
		return usual * minf(errand.haste(), Balance.CREW_BRISK)
	return Balance.CREW_HURRY if _late else usual


func _looks_at() -> Vector3:
	if _alarmed > 0.0:
		return _alarm
	if errand.is_busy():
		return errand.look
	return rest_look


## So lange wartet, wer auf dem Weg in die Pause oder zurück im Gedränge aufgegeben hat.
const PATIENCE := 2.0

## Führt nach mehreren Versuchen kein Weg hin: Nah genug zählt als da, sonst drängelt er sich kurz durch die Kollegen.
func _give_up_if_stuck() -> void:
	if gait.blocked < Balance.CREW_TRIES or gait.is_there():
		return
	var far := position.distance_to(gait.way[-1])
	if far < 1.3 or gait.blocked > Balance.CREW_TRIES * 2:
		gait.stop()
		# In der Pause nicht irgendwo stehen bleiben, nur weil vor der Tür Gedränge war: kurz warten, neuer Weg.
		if far >= 1.3 and order == null and duty == null and not errand.is_busy() and _goal.is_finite():
			wants = _goal
			_wait = PATIENCE


## Kopfdrehung zu dem, dem man zuhört.
func _head_turn(delta: float) -> float:
	var goal := 0.0
	if heeds.is_finite() and gait.is_there():
		goal = clampf(angle_difference(rotation.y, atan2(position.x - heeds.x, position.z - heeds.z)), -1.0, 1.0)
	_head = lerpf(_head, goal, 1.0 - exp(-5.0 * delta))
	return _head


static func make_tag(parent: Node, at: Vector3) -> Label3D:
	var label := Geo.sign_text(parent, "", at, 0.42, Color.WHITE)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.outline_size = 30
	label.outline_modulate = Color(0.01, 0.05, 0.03)
	label.render_priority = 4
	label.outline_render_priority = 3
	return label


## Wer hier woran packt und wie weit er ist.
func _show_badge(from_above: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var near := smoothstep(BADGE_FAR, BADGE_NEAR, camera.global_position.distance_to(global_position)) if camera and order else 0.0
	near *= 1.0 - smoothstep(0.0, 0.5, from_above)
	# Schilder, die niemand sieht, muss auch niemand neu bauen.
	if camera and (near > 0.01 or _spur.visible):
		_size_badge(camera.global_position.distance_to(to_global(Vector3(0, 2.0, 0))))
	_bar.visible = near > 0.01
	# Angespornt steht dort schon die Restzeit.
	badge.visible = _bar.visible and boost <= 0.0
	if not _bar.visible:
		return
	badge.transparency = 1.0 - near
	badge.text = "%s  #%d" % [nickname, order.number]
	_bar.set_instance_shader_parameter("share", order.work)
	_bar.set_instance_shader_parameter("strength", near)
	_bar.set_instance_shader_parameter("tint", Ui.ACCENT if boost > 0.0 else Ui.MONEY)


func _size_badge(distance: float) -> void:
	var zoom := clampf(distance / BADGE_FULL, 0.15, 1.0)
	if absf(badge.pixel_size * badge.font_size / BADGE_SIZE - zoom) > 0.004:
		badge.pixel_size = BADGE_SIZE * zoom / badge.font_size
		_spur.pixel_size = 0.42 * 0.42 * zoom / _spur.font_size
	_bar.position.y = 1.98 + 0.03 * zoom
	badge.position.y = _bar.position.y + BADGE_SIZE * zoom
	_spur.position.y = _bar.position.y + 0.11 * zoom
	_bar.set_instance_shader_parameter("zoom", zoom)


## Name und Tätigkeit, nur von oben zu sehen: 0 = aus.
func show_tag(amount: float) -> void:
	# Schilder blenden weich, da genügt jedes dritte Bild. Nur der Ansporn zeigt sich sofort.
	if (Engine.get_process_frames() + get_index()) % 3 and _spurred == (boost > 0.0):
		return
	_spurred = boost > 0.0
	tag.visible = amount > 0.01 and not is_resting()
	if tag.visible:
		tag.transparency = 1.0 - amount
		# Wie weit die Arbeit ist, zeigt der Balken der Karte.
		tag.text = nickname if order else tr("%s: Pause") % nickname
		if boost > 0.0:
			tag.text += "  ×2"
		elif pointed and can_be_cheered():
			tag.text = tr("%s anspornen") % title()
	_spur.visible = boost > 0.0 and amount < 0.5
	_show_badge(amount)
	_spur.text = "×2  %d s" % ceili(boost)
