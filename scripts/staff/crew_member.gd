class_name CrewMember
extends Node3D
## Eine Arbeitskraft. Wo sie gerade ist, folgt allein aus dem Fortschritt ihres Auftrags:
## So passt der Weg immer zur Rechnung, auch wenn das Bild stockt.

const BAR_LOOK := preload("res://assets/shaders/work_bar.gdshader")
## Bis hierhin ist das Namensschild voll zu sehen, ab dort gar nicht mehr (Meter).
const BADGE_NEAR := 7.0
const BADGE_FAR := 11.0
## Ab hier heran bleibt das Schild im Bild gleich groß, statt weiter zu wachsen.
const BADGE_FULL := 4.0
const BADGE_SIZE := 0.13
const STROLL := 1.4
## Schneller geht niemand, auch nicht, wer spät dran ist (m/s), und so schnell kommt man in Gang (m/s²).
const HURRY := Balance.CREW_HURRY
const START := 5.0
## So viel Abstand halten zwei Leute, Mitte zu Mitte.
const ROOM := 0.85
## Schnellster Seitschritt in m/s.
const SIDESTEP := 1.6

const BOOST := Balance.BOOST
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

## Abschnitte des Wegs: [Ende als Anteil am Auftrag, von, nach, Kisten in der Hand, Ware, Blickpunkt,
## Kisten auf der Palette]
var _legs := []
var _shown := 0.0
## Anteil am Auftrag, bei dem der erste Abschnitt beginnt.
var _first := 0.0
var _home := PackedVector3Array()
var _turn := 0.0
var _walked := 0.0
## So weit weicht sie anderen gerade aus, schon in position enthalten.
var _aside := Vector3.ZERO
var _avatar := Avatar.new()
## So viele Kisten trägt man vom Personal zu sehen.
const HANDFUL := Balance.GRIP_CRATES
## In diesem Bild hat schon jemand anders Kisten abgelegt.
var hands_off := false
var _far_shadow := FarShadow.new(self)
var _hands: Array[MeshInstance3D] = []
## Wohin man in der Pause schaut.
var rest_look := Vector3.INF
## Dorthin wendet sich in der Besprechung der Kopf. Unendlich heißt geradeaus.
var heeds := Vector3.INF
var _in_meeting := false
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
var _boost_rest := 0.0
## Über dem Kopf: angespornt, oder in der Planung unter der Maus.
var _spur: Label3D
var pointed := false
var _speech: Speech
var _wait := 0.0
var _speed := 0.0
## Die Besprechung hat angefangen, während man noch unterwegs ist.
var _late := false


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_to_group("crew")
	_avatar.outfit = outfit
	add_child(_avatar)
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


## stops: [[Ort, Blickpunkt, Kisten danach in der Hand, Ware, Kisten danach auf der Palette], …]
## trips: der Weg zu jedem davon.
func start(task: Order, stops: Array, trips: Array, seconds: float) -> void:
	order = task
	_aside = Vector3.ZERO
	# Angefangenes geht da weiter, wo man gerade steht: Der Weg verteilt sich auf den Rest der Arbeit.
	_shown = minf(task.work, 0.95)
	var left := 1.0 - _shown
	seconds *= left
	_late = false
	_home.clear()
	var length := 0.0
	trips[0][0] = position
	for way: PackedVector3Array in trips:
		for i in way.size() - 1:
			length += way[i].distance_to(way[i + 1])
	# Gehen in natürlichem Tempo, den Rest der Zeit wird gepackt. Reicht sie nicht, geht es schneller.
	var walking := minf(length / 1.6 / seconds, 0.8) * left if length > 0.0 else 0.0
	var packing := (left - walking) / trips.size()
	_legs.clear()
	var share := _shown
	_first = share
	var held := 0
	var packed := 0
	var good := &""
	for i in trips.size():
		var way: PackedVector3Array = trips[i]
		for k in way.size() - 1:
			share += way[k].distance_to(way[k + 1]) / maxf(length, 0.01) * walking
			_legs.append([share, way[k], way[k + 1], held, good, null, packed])
		# Erst hinstellen, in der Mitte der Zeit greifen oder ablegen, dann weiter.
		_legs.append([share + packing * 0.5, way[-1], way[-1], held, good, stops[i][1], packed])
		share += packing
		held = stops[i][2]
		good = stops[i][3]
		packed = stops[i][4]
		_legs.append([share, way[-1], way[-1], held, good, stops[i][1], packed])


## Blickrichtung um die Hochachse.
func heading() -> float:
	return _turn


## Geht den Weg. wait: Sekunden bis zum ersten Schritt, damit nicht alle zugleich loslaufen.
func rest(way: PackedVector3Array, wait := 0.0) -> void:
	order = null
	_aside = Vector3.ZERO
	_wait = wait
	_late = false
	_legs.clear()
	_home = way
	_in_meeting = false
	heeds = Vector3.INF


## Am Morgen in den Kreis, nach so vielen Sekunden. centre: wohin man dort schaut.
func gather(path: PackedVector3Array, centre: Vector3, wait: float) -> void:
	rest(path)
	rest_look = centre
	_wait = wait
	_in_meeting = true


## Die anderen warten schon: gleich los und zügig.
func hurry() -> void:
	_wait = 0.0
	_late = true


## Steht sofort am Ende seines Wegs. Nur, wenn das niemand sehen kann, siehe Crew.is_seen.
func arrive_now() -> void:
	_wait = 0.0
	if order == null and _home.size() > 1:
		position = _home[-1]
		_home = PackedVector3Array([position])


func destination() -> Vector3:
	return _home[-1] if _home else position


## Wie weit es in diesem Bild geht: aus dem Stand langsam los, und wer in die andere Richtung schaut, dreht sich erst um.
func _stride(to: Vector3, limit: float, delta: float) -> float:
	var way := to - position
	if Vector2(way.x, way.z).length() < 0.001:
		return limit * delta
	_turn = atan2(-way.x, -way.z)
	var off := absf(angle_difference(rotation.y, _turn))
	_speed = minf(minf(_speed + START * delta, limit), limit * clampf(1.3 - off / (PI * 0.6), 0.1, 1.0))
	return _speed * delta


## Rückt auf dem Weg des Auftrags vor, höchstens so weit, wie man in diesem Bild gehen kann.
func _advance(to: float, delta: float) -> void:
	var from := _first
	var left := -1.0
	for leg: Array in _legs:
		var share: float = leg[0] - from
		if _shown < leg[0] and share > 0.0:
			var length: float = leg[1].distance_to(leg[2])
			var end := minf(to, leg[0])
			var walk := length * (end - _shown) / share
			if walk > 0.0001:
				if left < 0.0:
					left = _stride(leg[2], HURRY * pace(), delta)
				if walk > left:
					_shown += left / length * share
					return
				left -= walk
			_shown = end
			if end >= to:
				return
		from = leg[0]
	_shown = to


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
	if order == null:
		return _home.size() > 1 and _wait <= 0.0
	var from := _first
	for leg: Array in _legs:
		if _shown <= leg[0]:
			return leg[1] != leg[2]
		from = leg[0]
	return false


## Was man in den Händen trägt, sonst leer.
func held_good() -> StringName:
	for leg: Array in _legs:
		if _shown <= leg[0]:
			return leg[4]
	return &""


func is_resting() -> bool:
	return order == null and _home.size() <= 1


## Der Platz auf dem Weg, ohne Ausweichen.
func track() -> Vector3:
	return position - _aside


## Tritt zur Seite, statt durch andere hindurchzugehen: Wer zu nah ist, schiebt weg, danach geht es
## zurück auf den Weg. others: [Ort, Blickrichtung, eigene Nummer kleiner?]
func dodge(others: Array, grid: WalkGrid, delta: float) -> void:
	var at := track()
	var right := Vector3.RIGHT.rotated(Vector3.UP, _turn)
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, _turn)
	var push := Vector3.ZERO
	for other: Array in others:
		var gap: Vector3 = position - other[0]
		gap.y = 0.0
		var oncoming := cos(angle_difference(_turn, other[1])) < -0.3
		var lateral := gap.dot(right)
		if oncoming:
			# Entgegenkommende sieht man früh, und beide gehen rechts vorbei.
			var close := ROOM - Vector2(lateral, gap.dot(ahead) * 0.35).length()
			if close > 0.0:
				push += right * close * (1.0 if lateral > -0.25 else -1.0)
		elif gap.length() < ROOM:
			var away := gap.normalized() if gap.length() > 0.05 else right * (1.0 if other[2] else -1.0)
			push += away * (ROOM - gap.length())
	var goal := (_aside + push * minf(10.0 * delta, 0.5)).limit_length(ROOM) * exp(-1.5 * delta)
	# In Regale und Wände weicht niemand aus.
	if grid.is_free(at) and not grid.is_free(at + goal):
		goal = Vector3.ZERO
	_aside = _aside.move_toward(goal, SIDESTEP * delta)
	position = at + _aside


func can_be_cheered() -> bool:
	return order != null and order.work < 0.97 and boost <= 0.0 and _boost_rest <= 0.0


## Aufgestiegen: Arme hoch.
func agree() -> void:
	_avatar.agree()


func celebrate() -> void:
	_avatar.cheer()


func cheer() -> void:
	boost = BOOST
	_boost_rest = BOOST + BOOST_REST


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


func work(delta: float, seconds: float) -> void:
	seconds /= pace()
	boost = maxf(boost - delta, 0.0)
	_boost_rest = maxf(_boost_rest - delta, 0.0)
	_alarmed = maxf(_alarmed - delta, 0.0)
	position = track()
	var before := position
	var held := 0
	var good := &""
	var target: Variant = null
	if order:
		if _wait > 0.0:
			_wait -= delta
		else:
			var goal := _shown + delta / seconds
			if absf(goal - order.work) > 0.03:
				goal = maxf(_shown, lerpf(goal, order.work, 1.0 - exp(-4.0 * delta)))
			_advance(minf(goal, 1.0), delta)
		var from := _first
		for leg: Array in _legs:
			if _shown <= leg[0] or leg == _legs[-1]:
				var part := clampf((_shown - from) / maxf(leg[0] - from, 0.0001), 0.0, 1.0)
				position = (leg[1] as Vector3).lerp(leg[2], part)
				held = leg[3]
				good = leg[4]
				target = leg[5]
				# Im ganzen Team höchstens eine Palette je Bild, denn jedes Mal entsteht ihr Aussehen neu.
				if pallet and pallet.crates.size() < leg[6] and not hands_off:
					pack(leg[6])
					Noises.play(self, &"crate_put", pallet.global_position + Vector3.UP * 0.6, -3.0)
				break
			from = leg[0]
	elif _wait > 0.0:
		_wait -= delta
	elif _home.size() > 1:
		position = position.move_toward(_home[1], _stride(_home[1], HURRY if _late else STROLL, delta))
		if position.is_equal_approx(_home[1]):
			_home.remove_at(0)
	var step := position - before
	# Der Seitschritt gehört wieder dazu, siehe track().
	position += _aside
	var speed := step.length() / maxf(delta, 0.001)
	if step.is_zero_approx():
		_speed = 0.0
	_walked += minf(step.length(), 0.5)
	if _walked > 0.75:
		_walked = 0.0
		Noises.play(self, Noises.step_at(global_position), global_position, -6.0, 0.96)
	if speed > 0.2:
		_turn = atan2(-step.x, -step.z)
	elif _alarmed > 0.0:
		_turn = atan2(position.x - _alarm.x, position.z - _alarm.z)
	elif is_resting() and rest_look.is_finite():
		_turn = atan2(position.x - rest_look.x, position.z - rest_look.z)
	elif target != null:
		_turn = atan2(position.x - target.x, position.z - target.z)
	rotation.y = lerp_angle(rotation.y, _turn, 1.0 - exp(-9.0 * delta))
	for i in _hands.size():
		_hands[i].visible = i < held
		if i < held:
			_hands[i].mesh = Goods.crate_mesh(good)
			_hands[i].transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.95, -0.52)) * Transform3D(Basis.IDENTITY, Stack.cell(good, i)) if Goods.is_pack(good) \
					else _crate_in_hand(i)
	_far_shadow.update()
	# In der Besprechung steht jeder in seiner Haltung da, ohne Becher vor dem Gesicht.
	_avatar.has_break = is_resting() and not _in_meeting
	_avatar.update(null, minf(speed, 5.0), held > 0, _head_turn(delta) if _in_meeting else 0.0, false)


## Kopfdrehung zu dem, dem man zuhört.
func _head_turn(delta: float) -> float:
	var goal := 0.0
	if heeds.is_finite() and _home.size() <= 1:
		goal = clampf(angle_difference(rotation.y, atan2(position.x - heeds.x, position.z - heeds.z)), -1.0, 1.0)
	_head = lerpf(_head, goal, 1.0 - exp(-5.0 * delta))
	return _head


static func _crate_in_hand(i: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, 0.95 + i / 2 * Goods.CRATE_SIZE.y, -0.52 - i % 2 * (Goods.CRATE_SIZE.x + 0.01)))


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
