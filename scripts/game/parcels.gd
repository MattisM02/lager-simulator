class_name Parcels
extends Node3D
## Paketrunde: Ab und zu liegen verlorene Päckchen in der Halle. Wer sie einsammelt, bekommt Finderlohn,
## auf dem Fahrrad das Doppelte, und für alle zusammen eine Prämie.

const COUNT := Balance.PARCEL_COUNT
const TIME := Balance.PARCEL_TIME
const PAUSE := Balance.PARCEL_PAUSE
const PAY := Balance.PARCEL_PAY
const YARD_EVERY := Balance.PARCEL_YARD_EVERY
const YARD_TIME := Balance.PARCEL_YARD_TIME
const YARD_PAY := Balance.PARCEL_YARD_PAY
const YARD := Rect2(-24.0, Hall.NORTH - 30.0, 48.0, 25.0)
const BIKE := Balance.PARCEL_BIKE
const FULL := Balance.PARCEL_FULL
const REACH := 1.5
## Mindestabstand voneinander und vom Spieler.
const APART := 6.0
## Ab hier blinken sie: gleich sind sie weg.
const HURRY := 12.0
const GLOW := Color(1.0, 0.72, 0.2)

var left := 0.0
var found := 0
var outside := false

var _game: Game
var _rng := RandomNumberGenerator.new()
var _pause := PAUSE.x
var _rounds := 0
var _parcels: Array[Node3D] = []
var _time := 0.0


func _init(game: Game) -> void:
	_game = game
	name = "Parcels"


func is_running() -> bool:
	return not _parcels.is_empty()


func _process(delta: float) -> void:
	_time += delta
	var planning := _game.player.rig.is_plan()
	_show(planning)
	if NetSession.is_guest():
		# Der Host sagt jede Sekunde, wie viel Zeit bleibt; dazwischen läuft sie hier weiter.
		left = maxf(left - delta, 0.0)
		return
	# Von oben kann man nichts aufheben, also wartet die Uhr.
	if planning and not NetSession.shares_day() or _game.warm_up or not _game.day.is_working():
		return
	if not is_running():
		# Kurz vor Feierabend beginnt keine Runde mehr.
		if not _game.day.takes_orders():
			return
		# Erst wenn man weiß, wie das Verladen geht.
		_pause -= delta if _game.progress.stat(&"shipped") >= 2 else 0.0
		if _pause <= 0.0:
			start()
		return
	left -= delta
	if left <= 0.0:
		_game.message.emit("Die übrigen Päckchen sind weg")
		_finish()
		return
	for person: Player in get_tree().get_nodes_in_group("player"):
		var by: Node3D = person.vehicle if person.vehicle else person
		var at := by.global_position
		for parcel in _parcels.duplicate():
			if parcel in _parcels and Vector2(parcel.position.x - at.x, parcel.position.z - at.z).length() < REACH and absf(at.y) < 1.0:
				_collect(parcel, by)


func start() -> void:
	_pause = _rng.randf_range(PAUSE.x, PAUSE.y)
	found = 0
	outside = _rounds % YARD_EVERY == YARD_EVERY - 1
	for at in _free_places():
		_parcels.append(_create(at))
	if _parcels.size() < COUNT:
		# So voll steht die Halle selten: später noch einmal.
		_finish()
		return
	_rounds += 1
	left = YARD_TIME if outside else TIME
	_show_in_basket()
	_game.message.emit((tr("Hofrunde: %d Päckchen draußen, ab aufs Fahrrad") if outside
			else tr("%d Päckchen in der Halle, mit dem Fahrrad doppelt")) % COUNT)


## Weg zum nächsten Päckchen, sonst leer.
func way() -> Dictionary:
	if not is_running():
		return {}
	var at := _collector().global_position
	var nearest := _parcels[0]
	for parcel in _parcels:
		if parcel.position.distance_squared_to(at) < nearest.position.distance_squared_to(at):
			nearest = parcel
	var count := "%d/%d · %d s" % [found + 1, COUNT, ceili(left)]
	return Guide._step(tr("Päckchen %s") % count, nearest.position, 0.9, &"", &"kiste", count)


func _collector() -> Node3D:
	return _game.player.vehicle if _game.player.vehicle else _game.player


func _factor(by := _collector()) -> float:
	return (BIKE if by is Bicycle else 1.0) * (YARD_PAY if outside else 1.0)


func _collect(parcel: Node3D, by: Node3D) -> void:
	_parcels.erase(parcel)
	found += 1
	_game.progress.stats[&"parcels"] += 1
	_game.pay_finder(PAY * _factor(by), tr("Päckchen %d/%d") % [found, COUNT], parcel.position + Vector3.UP * 0.9)
	# Jedes klingt etwas höher als das vorige.
	Noises.play(self, &"crate", parcel.position, -2.0, 0.9 + 0.12 * found)
	Pad.rumble.call_deferred(0.4, 0.1)
	_show_in_basket()
	parcel.queue_free()
	if found == COUNT:
		Confetti.rain(self, parcel.position + Vector3.UP * 3.5, 3.0, 120)
		_game.pay_finder(PAY * FULL * _factor(by), "Alle gefunden!", parcel.position + Vector3.UP * 1.5)
		_finish()


## Für die Gäste: Sie sehen dieselben Päckchen, eingesammelt wird beim Host.
func shared() -> Array:
	return [ceilf(left), found, outside, _parcels.map(func(parcel: Node3D) -> Vector3: return parcel.position)]


func follow(state: Array) -> void:
	var places: Array = state[3]
	for parcel in _parcels.duplicate():
		if not places.any(func(at: Vector3) -> bool: return at.is_equal_approx(parcel.position)):
			if state[1] > found:
				Noises.play(self, &"crate", parcel.position, -2.0, 0.9 + 0.12 * state[1])
			_parcels.erase(parcel)
			parcel.queue_free()
	for at: Vector3 in places:
		if not _parcels.any(func(parcel: Node3D) -> bool: return at.is_equal_approx(parcel.position)):
			_parcels.append(_create(at))
	left = state[0]
	found = state[1]
	outside = state[2]
	_show_in_basket()


func _finish() -> void:
	left = 0.0
	for parcel in _parcels:
		parcel.queue_free()
	_parcels.clear()


func _show_in_basket() -> void:
	for vehicle in get_tree().get_nodes_in_group("vehicles"):
		if vehicle is Bicycle:
			vehicle.show_parcels(found)


func _free_places() -> Array[Vector3]:
	var result: Array[Vector3] = []
	var floor_area := YARD if outside else _game.hall.floor_rect().grow(-2.0)
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.6, 1.6, 1.6)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = Layers.SOLID
	var space := get_world_3d().direct_space_state
	var player := _collector().global_position
	for i in 200:
		if result.size() == COUNT:
			break
		var at := Vector3(_rng.randf_range(floor_area.position.x, floor_area.end.x), 0,
				_rng.randf_range(floor_area.position.y, floor_area.end.y))
		if at.distance_to(player) < APART or result.any(func(other: Vector3) -> bool: return other.distance_to(at) < APART):
			continue
		query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.9)
		if space.intersect_shape(query, 1).is_empty():
			result.append(at)
	return result


func _show(planning: bool) -> void:
	# Kurz vor Schluss blinken sie immer schneller.
	var there := not is_running() or left > HURRY or fmod(left * remap(left, HURRY, 0.0, 1.5, 5.0), 1.0) > 0.35
	for parcel in _parcels:
		var turning: Node3D = parcel.get_node("Box")
		turning.visible = there
		turning.rotation.y = _time * 1.2
		turning.position.y = 0.42 + 0.06 * sin(_time * 2.6 + parcel.position.x)
		var label: Label3D = parcel.get_node("Pay")
		label.text = "+" + Ui.euro(_game.tip_amount(PAY * _factor()))
		label.scale = Vector3.ONE * (3.0 if planning else 1.0)


func _create(at: Vector3) -> Node3D:
	var parcel := Node3D.new()
	parcel.position = at
	add_child(parcel)
	var box := box_of(0.4)
	box.name = "Box"
	parcel.add_child(box)
	var ring := Geo.new()
	ring.ring(Geo.material(GLOW, 0.4, 0.0, 1.6), 0.55, 0.018, Vector3(0, 0.02, 0), Vector3.ZERO)
	ring.instance(parcel, "Ring").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parcel.add_child(_beam())
	var label := Geo.sign_text(parcel, "", Vector3(0, 1.05, 0), 0.2, Color(1.0, 0.86, 0.45))
	label.name = "Pay"
	label.layers = Layers.FLOATING
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.render_priority = 3
	label.outline_render_priority = 2
	label.outline_size = 30
	label.outline_modulate = Color(0.04, 0.05, 0.08)
	return parcel


## Karton mit Klebeband, Kantenlänge size.
static func box_of(size: float) -> MeshInstance3D:
	var geo := Geo.new()
	var tall := size * 0.72
	geo.box(Geo.material(Color(0.62, 0.42, 0.24), 0.85), Vector3(size, tall, size * 0.86), Vector3.ZERO, Vector3.ZERO, size * 0.02)
	geo.box(Geo.material(Color(1.0, 0.7, 0.12), 0.35), Vector3(size * 0.16, tall * 1.01, size * 0.875), Vector3.ZERO, Vector3.ZERO, size * 0.01)
	geo.box(Geo.material(Color(0.93, 0.93, 0.9), 0.6), Vector3(size * 0.28, 0.004, size * 0.24), Vector3(size * 0.27, tall / 2, size * 0.1))
	var result := MeshInstance3D.new()
	var made := geo.instance(result)
	made.name = "Shape"
	return result


## Lichtsäule, damit man sie zwischen den Regalen findet.
func _beam() -> MeshInstance3D:
	var fade := Gradient.new()
	fade.set_color(0, Color(GLOW, 0.0))
	fade.set_color(1, Color(GLOW, 0.2))
	var texture := GradientTexture2D.new()
	texture.gradient = fade
	texture.width = 4
	texture.height = 64
	texture.fill_from = Vector2(0, 0)
	texture.fill_to = Vector2(0, 0.5)
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.albedo_texture = texture
	look.texture_repeat = false
	look.render_priority = -1
	var tube := CylinderMesh.new()
	tube.top_radius = 0.12
	tube.bottom_radius = 0.3
	tube.height = 3.2
	tube.cap_top = false
	tube.cap_bottom = false
	tube.material = look
	var result := MeshInstance3D.new()
	result.mesh = tube
	result.position.y = 1.6
	result.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return result
