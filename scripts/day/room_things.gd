class_name RoomThings
## Was man in WC und Umkleiden benutzen kann. Ursprung ist je Ding derselbe wie beim Teil aus RoomParts, das still danebensteht.

static var _waters := {}


## circle: rund, sonst ein Strahl oder Film nach unten.
static func _wet(parent: Node3D, mesh: PrimitiveMesh, at: Vector3, circle := false, swirl := 0.0) -> MeshInstance3D:
	var key := [circle, swirl]
	if not _waters.has(key):
		var look := ShaderMaterial.new()
		look.shader = preload("res://assets/shaders/tap_water.gdshader")
		look.set_shader_parameter("circle", circle)
		look.set_shader_parameter("swirl", swirl)
		_waters[key] = look
	mesh.material = _waters[key]
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.layers = Layers.INDOOR
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.position = at
	part.visible = false
	part.set_instance_shader_parameter(&"strength", 0.0)
	parent.add_child(part)
	return part


static func _disc(size: Vector2) -> PlaneMesh:
	var mesh := PlaneMesh.new()
	mesh.size = size
	return mesh


static func _film(size: Vector2) -> QuadMesh:
	var mesh := QuadMesh.new()
	mesh.size = size
	return mesh


## Wasserhahn: Hebel hoch, Strahl und Wellen im Becken. Geht von selbst wieder zu.
class Tap extends Usable:
	var _handle := Node3D.new()
	var _stream: MeshInstance3D
	var _pool: MeshInstance3D
	var _noise: AudioStreamPlayer3D
	var _move: Tween

	func _init() -> void:
		super()
		spot = Vector3(0, 0.95, 0.12)
		radius = 0.2
		lasts = 14.0

	func _ready() -> void:
		add_child(_handle)
		_handle.position = Vector3(0, 0.978, 0.06)
		_show(Geo.new().box(RoomParts.steel(), Vector3(0.016, 0.01, 0.075), Vector3(0, 0.012, 0.025), Vector3(-18, 0, 0), 0.004), _handle)
		var jet := CylinderMesh.new()
		jet.top_radius = 0.0075
		jet.bottom_radius = 0.0055
		jet.height = 0.145
		jet.radial_segments = 10
		jet.cap_top = false
		jet.cap_bottom = false
		_stream = RoomThings._wet(self, jet, Vector3(0, 0.85, 0.19))
		_pool = RoomThings._wet(self, RoomThings._disc(Vector2(0.24, 0.15)), Vector3(0, 0.793, 0.225), true)
		_noise = Noises.loop(self, &"tap")
		_noise.position = Vector3(0, 0.8, 0.2)

	func _changed() -> void:
		_sound(&"tap_turn")
		if _move:
			_move.kill()
		_move = create_tween().set_parallel()
		_move.tween_property(_handle, "rotation:x", -0.45 if is_on() else 0.0, 0.18)
		for part: MeshInstance3D in [_stream, _pool]:
			part.visible = true
			_move.tween_property(part, "instance_shader_parameters/strength", 1.0 if is_on() else 0.0, 0.2)
		if not is_on():
			_move.chain().tween_callback(_stream.hide)
			_move.tween_callback(_pool.hide)
		Noises.set_level(_noise, 1.0 if is_on() else 0.0)


## Spülung: Taste drücken, Wasser strudelt hoch und läuft ab. Beim Urinal läuft ein Film an der Rückwand.
class Flush extends Usable:
	const LEVEL := 0.27
	var _wall: bool
	var _button: MeshInstance3D
	var _water: MeshInstance3D
	var _move: Tween

	func _init(urinal: bool) -> void:
		super()
		_wall = urinal
		spot = Vector3(0, 1.38, 0.04) if urinal else Vector3(0.0, 0.98, 0.02)
		radius = 0.16 if urinal else 0.24

	func _ready() -> void:
		var geo := Geo.new()
		if _wall:
			geo.cylinder(RoomParts.steel(), 0.024, 0.02, Vector3(0, 1.38, 0.042), Vector3(90, 0, 0), -1.0, 18)
			_water = RoomThings._wet(self, RoomThings._film(Vector2(0.2, 0.34)), Vector3(0, 0.9, 0.09))
		else:
			geo.box(RoomParts.steel(), Vector3(0.07, 0.11, 0.008), Vector3(0.065, 0.98, 0.016), Vector3.ZERO, 0.003)
			_water = RoomThings._wet(self, RoomThings._disc(Vector2(0.2, 0.28)), Vector3(0, LEVEL, 0.29), true, 3.0)
		_button = _show(geo)

	func _changed() -> void:
		_sound(&"flush", -4.0 if _wall else 0.0, 1.15 if _wall else 1.0)
		if _move:
			_move.kill()
		_move = create_tween()
		_move.tween_property(_button, "position:z", -0.006, 0.08)
		_move.tween_property(_button, "position:z", 0.0, 0.25)
		_water.visible = true
		_move.parallel().tween_property(_water, "instance_shader_parameters/strength", 1.0, 0.3).from(0.0)
		if not _wall:
			_move.parallel().tween_property(_water, "position:y", LEVEL + 0.06, 0.6).from(LEVEL)
		_move.tween_interval(1.4)
		_move.tween_property(_water, "instance_shader_parameters/strength", 0.0, 1.1)
		if not _wall:
			_move.parallel().tween_property(_water, "position:y", LEVEL, 1.0)
		_move.tween_callback(_water.hide)


## Seifenspender: Hebel drücken, ein Klecks fällt.
class Soap extends Usable:
	var _lever := Node3D.new()
	var _drop: MeshInstance3D
	var _move: Tween

	func _init() -> void:
		super()
		spot = Vector3(0, 1.18, 0.08)
		radius = 0.13

	func _ready() -> void:
		add_child(_lever)
		_lever.position = Vector3(0, 1.17, 0.085)
		_show(Geo.new().box(Geo.material(Color(0.55, 0.57, 0.58), 0.4), Vector3(0.075, 0.045, 0.02), Vector3(0, -0.02, 0.007), Vector3(-10, 0, 0), 0.006), _lever)
		_drop = _show(Geo.new().sphere(Geo.material(Color(0.92, 0.95, 0.93), 0.15), 0.011, Vector3.ZERO))
		_drop.visible = false

	func _changed() -> void:
		_sound(&"soap")
		if _move:
			_move.kill()
		_move = create_tween()
		_move.tween_property(_lever, "rotation:x", 0.4, 0.12)
		_move.tween_callback(_drop.show)
		_move.tween_property(_drop, "position", Vector3(0, 0.72, 0.09), 0.3).from(Vector3(0, 1.11, 0.085)).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		_move.parallel().tween_property(_lever, "rotation:x", 0.0, 0.25)
		_move.tween_callback(_drop.hide)


## Papierhandtuch: Das Blatt wird herausgezogen, zerknüllt und landet im Eimer darunter. Das nächste rutscht nach.
class Towel extends Usable:
	const HANGS := Vector3(0.004, 1.175, 0.06)
	## Der Eimer steht unter dem Spender, etwas vor der Wand.
	const BIN := Vector3(0.0, 0.52, 0.25)
	var _sheet: MeshInstance3D
	var _move: Tween

	func _init() -> void:
		super()
		spot = Vector3(0, 1.3, 0.08)
		radius = 0.22

	func _ready() -> void:
		_sheet = _show(Geo.new().box(Geo.material(Color(0.78, 0.76, 0.68), 0.95), Vector3(0.17, 0.1, 0.003), Vector3.ZERO))
		_rest(0.0)

	func _rest(drawn_in: float) -> void:
		_sheet.transform = RoomParts.at(HANGS.x, HANGS.y + drawn_in, HANGS.z, Vector3(12, 0, 2))

	func _changed() -> void:
		_sound(&"paper_towel")
		if _move:
			_move.kill()
		_rest(0.0)
		_move = create_tween()
		_move.tween_property(_sheet, "position", HANGS + Vector3(0, -0.12, 0.06), 0.22)
		_move.tween_property(_sheet, "scale", Vector3(0.45, 0.6, 12.0), 0.3)
		_move.parallel().tween_property(_sheet, "position", HANGS + Vector3(0, -0.1, 0.19), 0.3)
		_move.tween_property(_sheet, "position", BIN, 0.32).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		_move.tween_callback(_rest.bind(0.07))
		_move.tween_property(_sheet, "position", HANGS, 0.2)


## Händetrockner oder Föhn: läuft eine Weile, Lampe leuchtet, Luft flimmert.
class Dryer extends Usable:
	var _hair: bool
	var _lamp: MeshInstance3D
	var _air: MeshInstance3D
	var _noise: AudioStreamPlayer3D

	func _init(hair: bool) -> void:
		super()
		_hair = hair
		spot = Vector3(0, 1.5, 0.09) if hair else Vector3(0, 1.2, 0.09)
		radius = 0.17 if hair else 0.22
		lasts = 9.0 if hair else 7.0

	func _ready() -> void:
		_lamp = _show(Geo.new().box(Geo.material(Color(0.2, 0.75, 1.0), 0.4, 0.0, 3.0), Vector3(0.02, 0.008, 0.004),
				Vector3(0.045, 1.52, 0.081) if _hair else Vector3(0.09, 1.28, 0.151)))
		_lamp.visible = false
		_air = RoomThings._wet(self, RoomThings._film(Vector2(0.06, 0.16) if _hair else Vector2(0.16, 0.26)), Vector3(0, 1.54, 0.29) if _hair else Vector3(0, 0.94, 0.09))
		if _hair:
			_air.rotation.x = -PI / 2
		_air.set_instance_shader_parameter(&"strength", 0.22)
		_noise = Noises.loop(self, &"hand_dryer")
		_noise.position = spot
		_noise.pitch_scale = 1.3 if _hair else 1.0

	func _changed() -> void:
		_lamp.visible = is_on()
		_air.visible = is_on()
		Noises.set_level(_noise, (0.45 if _hair else 1.0) if is_on() else 0.0)
		if not is_on():
			_sound(&"hand_dryer_stop", -7.0 if _hair else 0.0, 1.3 if _hair else 1.0)


## Kabinentür, schwingt nach innen. Zu heißt noch nicht besetzt: Rot wird der Riegel erst, wenn jemand drin ist.
## Von innen geht sie immer auf, und solange jemand in der Öffnung steht, ist sie durchlässig.
class Stall extends Usable:
	const OPEN := 1.36
	const DEEP := 1.4
	## Hier sitzt schon jemand.
	var taken := false
	var _wide: float
	var _leaf := Node3D.new()
	var _latch := Node3D.new()
	var _red: MeshInstance3D
	var _green: MeshInstance3D
	var _shape: CollisionShape3D
	var _move: Tween

	func _init(wide: float, closed: bool, someone: bool) -> void:
		super()
		_wide = wide
		taken = someone
		count = 1 if closed else 0
		radius = 0.42
		both_sides = true

	func _ready() -> void:
		add_child(_leaf)
		var geo := Geo.new()
		RoomParts.pour(geo, RoomParts.stall_door(_wide), Transform3D.IDENTITY)
		_show(geo, _leaf)
		_latch.position = Vector3(_wide - 0.06, 1.05, 0)
		_leaf.add_child(_latch)
		var knob := Geo.new()
		for side: float in [-1.0, 1.0]:
			knob.box(RoomParts.steel(), Vector3(0.012, 0.045, 0.02), Vector3(0, 0, side * 0.034), Vector3.ZERO, 0.004)
		_show(knob, _latch)
		_red = _sign("besetzt")
		_green = _sign("frei")
		var body := StaticBody3D.new()
		body.collision_layer = Layers.WORLD
		body.collision_mask = 0
		add_child(body)
		_shape = Geo.collider(body, Vector3(_wide, 2.0, 0.05), Vector3(_wide / 2, 1.0, 0))
		_shape.disabled = not is_on()
		_leaf.rotation.y = 0.0 if is_on() else OPEN
		_look()

	func _sign(item: String) -> MeshInstance3D:
		var geo := Geo.new()
		for side: float in [0.0, 180.0]:
			RoomPrint.put(geo, item, 0.03, RoomParts.at(_wide - 0.06, 1.1, 0.0162 if side == 0.0 else -0.0162, Vector3(0, side, 0)))
		return _show(geo, _leaf)

	func _people() -> Array[Node]:
		return get_tree().get_nodes_in_group("player") + get_tree().get_nodes_in_group("avatars")

	func _is_inside(who: Node3D) -> bool:
		var here := to_local(who.global_position)
		return absf(here.y) < 1.0 and here.x > -0.15 and here.x < _wide + 0.15 and here.z < 0.0 and here.z > -DEEP

	func _stands_in_way(who: Node3D) -> bool:
		var here := to_local(who.global_position)
		return absf(here.y) < 1.0 and here.x > -0.4 and here.x < _wide + 0.4 and absf(here.z) < 0.42

	func is_busy() -> bool:
		return is_on() and (taken or _people().any(_is_inside))

	func _look() -> void:
		# Das Ziel des Blicks wandert mit dem Blatt.
		spot = Vector3(_wide / 2, 1.2, 0).rotated(Vector3.UP, _leaf.rotation.y)
		var busy := is_busy()
		_red.visible = busy
		_green.visible = not busy
		_latch.rotation.z = PI / 2 if busy else 0.0

	func _physics_process(_delta: float) -> void:
		if is_visible_in_tree():
			_look()
		# Zu wird sie erst fest, wenn niemand mehr in der Öffnung steht.
		if not is_on():
			_shape.disabled = true
		elif _shape.disabled and _leaf.rotation.y == 0.0 and not _people().any(_stands_in_way):
			_shape.disabled = false

	func _allows(by: Node3D) -> bool:
		if not is_busy() or _is_inside(by):
			return true
		# Besetzt: Es rappelt nur.
		_sound(&"handle_steel", -6.0, 1.3)
		if _move:
			_move.kill()
		_move = create_tween()
		for angle: float in [0.03, 0.0, 0.02, 0.0]:
			_move.tween_property(_leaf, "rotation:y", angle, 0.06)
		return false

	func _changed() -> void:
		_sound(&"cubicle_bolt", 0.0, 1.0 if is_on() else 1.08)
		if is_on():
			_sound(&"shut_wood", -6.0, 1.25)
		if _move:
			_move.kill()
		_move = create_tween()
		_move.tween_property(_leaf, "rotation:y", 0.0 if is_on() else OPEN, 0.35).set_trans(Tween.TRANS_SINE)


## Lichtschalter neben der Tür. Benutzt heißt: dunkel.
class Switch extends Usable:
	var lamps: Array[OmniLight3D] = []
	var _rocker: MeshInstance3D
	## Was nur im Dunkeln zu sehen ist: Abdeckung der Leuchten und Schatten im ganzen Raum.
	var _covers: Array[MeshInstance3D] = []

	var _home: Entrance
	var _area: Rect2
	var _floor: float
	var _high: float
	var _tile: Vector2

	## floor: Höhe des Fußbodens, tile: Größe der Leuchtfelder an der Decke
	func _init(home: Entrance, area: Rect2, floor := Entrance.FLOOR, high := Entrance.CEILING, tile := Vector2(0.6, 1.2)) -> void:
		super()
		_home = home
		_area = area
		_floor = floor
		_high = high
		_tile = tile
		spot = Vector3(0, 1.1, 0.01)
		radius = 0.13

	func _ready() -> void:
		var plate := Geo.new()
		plate.box(RoomParts.white(), Vector3(0.082, 0.082, 0.009), Vector3(0, 1.1, 0.0045), Vector3.ZERO, 0.003)
		plate.sheet(Rooms.stain(Color(0.1, 0.08, 0.06), 0.4), Vector2(0.24, 0.26), Vector3(0.01, 1.07, 0.0012))
		_show(plate)
		_rocker = _show(Geo.new().box(RoomParts.white(), Vector3(0.056, 0.056, 0.008), Vector3.ZERO, Vector3.ZERO, 0.003))
		_rocker.position = Vector3(0, 1.1, 0.011)
		_rocker.rotation.x = 0.09

	## Die Lampen des Raums. Sie hängen erst nach der Einrichtung, deshalb sucht er sie beim ersten Drücken.
	func _find_lamps() -> void:
		for lamp in _home._lamps:
			if not _area.has_point(Vector2(lamp.position.x, lamp.position.z)) or lamp.position.y < _floor or lamp.position.y > _floor + _high:
				continue
			lamps.append(lamp)
			lamp.set_meta(&"energy", lamp.light_energy)
			# Die Leuchtfelder aller Räume stecken in einem Netz, deshalb deckt eine matte Scheibe sie ab.
			var cover := _show(Geo.new().box(Geo.material(Color(0.5, 0.52, 0.52), 0.6), Vector3(_tile.x, 0.012, _tile.y), Vector3.ZERO))
			cover.top_level = true
			cover.global_transform = Transform3D(Basis.IDENTITY, Vector3(lamp.global_position.x, _floor + _high - 0.035, lamp.global_position.z))
			_covers.append(cover)
		var middle := _area.get_center()
		var shade := MeshInstance3D.new()
		var room := BoxMesh.new()
		room.size = Vector3(_area.size.x, _high + 0.1, _area.size.y)
		var look := ShaderMaterial.new()
		look.shader = preload("res://assets/shaders/dark_room.gdshader")
		look.set_shader_parameter("low", Vector3(_area.position.x, _floor - 0.05, _area.position.y))
		look.set_shader_parameter("high", Vector3(_area.end.x, _floor + _high + 0.05, _area.end.y))
		room.material = look
		shade.mesh = room
		shade.layers = Layers.INDOOR
		add_child(shade)
		shade.global_transform = Transform3D(Basis.IDENTITY, Vector3(middle.x, _floor + _high / 2, middle.y))
		_covers.append(shade)

	func _changed() -> void:
		if lamps.is_empty():
			_find_lamps()
		_sound(&"light_switch", 0.0, 0.94 if is_on() else 1.0)
		_rocker.rotation.x = -0.09 if is_on() else 0.09
		for lamp in lamps:
			lamp.light_energy = 0.0 if is_on() else lamp.get_meta(&"energy")
		for cover in _covers:
			cover.visible = is_on()
