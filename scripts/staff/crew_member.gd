class_name CrewMember
extends Node3D
## Eine Arbeitskraft: geht mit eigenem Körper zu jedem Halt ihres Auftrags, siehe Gait, und packt dort. Der Auftrag kommt
## nur so weit voran, wie sie wirklich ist, siehe most_done().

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

var order: Order
var nickname := ""
## Steigt mit jedem Auftrag, siehe Progress.train.
var level := 1
var outfit := {}
## Die Palette, die gerade an der Rampe gepackt wird, und was am Ende darauf stehen soll.
var pallet: Pallet
var goods: Array[StringName] = []

## Halte des Auftrags: [Ort, Blickpunkt, Kisten danach in der Hand, Ware, Kisten danach auf der Palette]
var _stops := []
var _stop := 0
## Hält hier noch so lange, und so lange insgesamt.
var _busy := 0.0
var _busy_for := 0.0
## Sekunden am Auftrag, und wie viele dafür da waren.
var _spent := 0.0
var _given := 1.0
var _held := 0
var _good := &""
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
## So viele Kisten trägt man vom Personal zu sehen.
const HANDFUL := Balance.GRIP_CRATES
var _far_shadow := FarShadow.new(self)
var _hands: Array[MeshInstance3D] = []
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
	for i in HANDFUL:
		var crate := MeshInstance3D.new()
		crate.visible = false
		add_child(crate)
		_hands.append(crate)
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


## stops: siehe _stops. seconds: so lange dauert der ganze Auftrag.
func start(task: Order, stops: Array, seconds: float) -> void:
	order = task
	_stops = stops
	_stop = 0
	_busy = 0.0
	_held = 0
	_spent = 0.0
	_given = maxf(seconds * (1.0 - task.work), 1.0)
	_late = false
	_in_meeting = false
	wants = _stops[0][0]


## Gibt ihr einen Auftrag. Der laufende endet als abgelöst; der neue beginnt, sobald sie die Hände frei hat.
func give(task: Duty) -> void:
	drop_duty()
	if duty:
		_next_duty = task
		return
	_stops = []
	_held = 0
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


## Weiter als bis hier darf der Auftrag noch nicht sein: Er richtet sich nach dem, was wirklich getan ist. Wer lange
## festhängt, hält niemanden auf.
func most_done() -> float:
	if _stop >= _stops.size() or _spent > _given * Balance.CREW_LATE:
		return 1.0
	return 0.97


## Blickrichtung um die Hochachse.
func heading() -> float:
	return gait.yaw


## Geht dorthin. wait: Sekunden bis zum ersten Schritt, damit nicht alle zugleich loslaufen.
func rest(to: Vector3, wait := 0.0) -> void:
	if errand.is_busy():
		return
	order = null
	_wait = wait
	_late = false
	_stops = []
	_held = 0
	gait.stop()
	_goal = to
	wants = to
	_in_meeting = false
	heeds = Vector3.INF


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
	return grip.goods[0] if grip.goods else _good if _held else &""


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
	return wants.is_finite() and _wait <= 0.0 or gait.wants_way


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


var _whole: Stack
var _whole_of: Order
var _reached := 0


## Füllt die eigene Palette bis zu so vielen Kisten auf.
func pack(count: int) -> void:
	if order and order.is_stacked():
		# Regalware steht am Ende so da, wie ein ordentlicher Packer sie stapelt; hier wächst sie Griff für Griff.
		if _whole_of != order:
			_whole_of = order
			_whole = Stack.pack(order.lines)
			_reached = 0
		if count > _reached:
			_reached = count
			pallet.show_part(_whole, count)
		return
	while pallet.crates.size() < count - 1:
		pallet.crates.append(goods[pallet.crates.size()])
	if pallet.crates.size() < count:
		pallet.add_crate(goods[pallet.crates.size()])


func work(delta: float) -> void:
	boost = maxf(boost - delta, 0.0)
	_boost_rest = maxf(_boost_rest - delta, 0.0)
	_alarmed = maxf(_alarmed - delta, 0.0)
	_wait -= delta
	if order:
		_spent += delta * pace()
		_do_stop(delta)
	var before := position
	errand.step(delta)
	if errand.rides():
		_ride(delta)
		return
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
	elif errand.is_busy() or grip.uses_hands():
		grip.step(delta, errand.haste())
	else:
		_show_hands()
	_far_shadow.update()
	# In der Besprechung steht jeder in seiner Haltung da, ohne Becher vor dem Gesicht.
	_avatar.has_break = is_resting() and not _in_meeting
	# Wer sich auf der Stelle dreht, setzt dabei die Füße um.
	var strides := maxf(_speed, absf(gait.spin()) * 0.22)
	_avatar.update(null, minf(strides / scale.x, 5.0), _held > 0 or grip.uses_hands() or errand.reaches(), _head_turn(delta) if _in_meeting else 0.0, false)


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


## Am Halt angekommen: hinstellen, in der Mitte der Zeit greifen oder ablegen, dann weiter.
func _do_stop(delta: float) -> void:
	if _stop >= _stops.size() or wants.is_finite() or not gait.is_there():
		return
	var stop: Array = _stops[_stop]
	if _busy <= 0.0:
		_busy_for = _time_here()
		_busy = _busy_for
	var before := _busy
	_busy -= delta
	if before > _busy_for / 2 and _busy <= _busy_for / 2:
		_held = stop[2]
		_good = stop[3]
		if pallet and stop[4] > pallet.crates.size():
			pack(stop[4])
			Noises.play(self, &"crate_put", pallet.global_position + Vector3.UP * 0.6, -3.0)
	if _busy <= 0.0:
		_busy = 0.0
		_stop += 1
		if _stop < _stops.size():
			wants = _stops[_stop][0]


## Was neben dem Gehen an Zeit bleibt, verteilt sich auf die Halte.
func _time_here() -> float:
	var left := _stops.size() - _stop
	var length := 0.0
	for i in range(_stop + 1, _stops.size()):
		length += (_stops[i - 1][0] as Vector3).distance_to(_stops[i][0]) * Balance.CREW_DETOUR
	return clampf((_time_left() - length / Balance.CREW_WALK) / left, Balance.CREW_HANDLES.x, Balance.CREW_HANDLES.y)


## Gemütlich, wenn Zeit ist, sonst so zügig, wie es sein muss.
## Sekunden, die für den Rest des Auftrags bleiben.
func _time_left() -> float:
	return (_given - _spent) / pace()


func _pace_now() -> float:
	var usual := Balance.CREW_WALK * _own_pace * (Balance.CREW_LADEN if _held else 1.0)
	if errand.is_busy():
		return usual * (0.94 if grip.goods else 1.0) * errand.haste()
	if order == null:
		return Balance.CREW_HURRY if _late else usual
	if _stop >= _stops.size():
		return usual
	var length := gait.left_to_go()
	for i in range(_stop + 1, _stops.size()):
		length += (_stops[i - 1][0] as Vector3).distance_to(_stops[i][0]) * Balance.CREW_DETOUR
	var time := _time_left() - Balance.CREW_HANDLES.x * (_stops.size() - _stop)
	return clampf(length / maxf(time, 0.1), usual, maxf(usual, Balance.CREW_HURRY * (Balance.CREW_LADEN if _held else 1.0)))


func _looks_at() -> Vector3:
	if _alarmed > 0.0:
		return _alarm
	if errand.is_busy():
		return errand.look
	if order and _stop < _stops.size():
		return _stops[_stop][1]
	if order and pallet:
		return pallet.position
	return rest_look


## Führt nach mehreren Versuchen kein Weg hin: Nah genug zählt als da, sonst drängelt er sich kurz durch die Kollegen.
func _give_up_if_stuck() -> void:
	if gait.blocked < Balance.CREW_TRIES or gait.is_there():
		return
	var far := position.distance_to(gait.way[-1])
	if far < 1.3 or gait.blocked > Balance.CREW_TRIES * 2:
		gait.stop()


func _show_hands() -> void:
	var carried: Array[StringName] = []
	for i in mini(_held, _hands.size()):
		carried.append(_good)
	var pose := HoldPose.of(carried)
	_avatar.hugs = carried and Goods.is_pack(_good)
	_avatar.strain = move_toward(_avatar.strain, pose.lean if carried else 0.0, get_physics_process_delta_time() * 0.4)
	for i in _hands.size():
		_hands[i].visible = i < _held
	if carried.is_empty():
		return
	var places := HoldPose.places(carried, pose)
	for i in carried.size():
		_hands[i].mesh = Goods.crate_mesh(_good)
		_hands[i].transform = places[i].translated(Vector3.UP * pose.height)
	var rests := HoldPose.hands(pose, HoldPose.box(carried, pose))
	for rest in rests:
		if rest:
			rest.at = (rest.at as Transform3D).translated(Vector3.UP * pose.height)
	_avatar.hold(rests)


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
