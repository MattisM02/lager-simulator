class_name StaffThings
## Was man in Kantine, Küche, Flur und Chefbüro benutzen kann. Ursprung wie beim Teil aus KitchenParts, das still danebensteht.


## Läuft einmal durch und ist dann wieder bereit. Solange es läuft, tut die Taste nichts.
class Once extends Usable:
	var _move: Tween

	func _allows(_by: Node3D) -> bool:
		return not is_on()

	func _again() -> Tween:
		if _move:
			_move.kill()
		_move = create_tween()
		return _move

	## Tween gibt den Wert zuerst, dann Gebundenes.
	static func _strength(value: float, part: MeshInstance3D) -> void:
		part.visible = value > 0.01
		part.set_instance_shader_parameter(&"strength", value)


## Kaffee: Tasse erscheint, zwei Strahlen, die Tasse füllt sich. Sie bleibt stehen, bis sich jemand die nächste holt.
class Coffee extends Once:
	const POUR := 3.6
	var _cup := Node3D.new()
	var _coffee: MeshInstance3D
	var _streams: Array[MeshInstance3D] = []
	var _steam: MeshInstance3D

	func _init() -> void:
		super()
		spot = Vector3(0, 0.33, 0.42)
		radius = 0.2
		lasts = 7.0

	func _ready() -> void:
		add_child(_cup)
		_cup.position = Vector3(0, 0.055, 0.39)
		_cup.visible = false
		var cup := Geo.new()
		OfficeParts.mug(cup, Vector3.ZERO, Color(0.86, 0.86, 0.83), false)
		_show(cup, _cup)
		var brown := Geo.material(Color(0.13, 0.06, 0.025), 0.2)
		_coffee = _show(Geo.new().cylinder(brown, 0.0352, 0.002, Vector3.ZERO, Vector3.ZERO, -1.0, 18), _cup)
		for x: float in [-0.018, 0.018]:
			var jet := _show(Geo.new().cylinder(brown, 0.0016, 0.12, Vector3(x, 0.147, 0.39), Vector3.ZERO, 0.0022, 6))
			jet.visible = false
			_streams.append(jet)
		_steam = RoomThings._wet(self, RoomThings._film(Vector2(0.05, 0.14)), Vector3(0, 0.22, 0.395))
		_steam.rotation.z = PI

	func _changed() -> void:
		if not is_on():
			return
		_sound(&"coffee")
		_cup.visible = true
		_coffee.position.y = 0.01
		var run := _again()
		run.tween_interval(1.2)
		run.tween_callback(_pour.bind(true))
		run.tween_property(_coffee, "position:y", 0.076, POUR)
		run.tween_callback(_pour.bind(false))
		run.tween_method(_strength.bind(_steam), 0.0, 0.16, 0.4)
		run.tween_interval(4.0)
		run.tween_method(_strength.bind(_steam), 0.16, 0.0, 2.5)

	func _pour(on: bool) -> void:
		for jet in _streams:
			jet.visible = on


## Wasserspender: Hebel runter, Becher läuft voll, in der Flasche steigen Blasen.
class Cooler extends Once:
	var _lever := Node3D.new()
	var _cup: MeshInstance3D
	var _water: MeshInstance3D
	var _stream: MeshInstance3D
	var _bubbles: Array[MeshInstance3D] = []

	func _init() -> void:
		super()
		spot = Vector3(0, 0.9, 0.28)
		radius = 0.22
		lasts = 5.0

	func _ready() -> void:
		add_child(_lever)
		_lever.position = Vector3(-0.06, 0.945, 0.225)
		_show(Geo.new().box(Geo.paint(Color(0.1, 0.35, 0.7)), Vector3(0.026, 0.012, 0.05), Vector3(0, 0, 0.02), Vector3.ZERO, 0.004), _lever)
		_show(Geo.new().box(Geo.paint(Color(0.75, 0.1, 0.08)), Vector3(0.026, 0.012, 0.05), Vector3(0.06, 0.945, 0.245), Vector3.ZERO, 0.004))
		var cup := Geo.new()
		RoomParts.loft(cup, KitchenParts.clear(Color(0.9, 0.93, 0.95, 0.45), 0.2), [[0.0, 0.001, 0.001], [0.001, 0.024, 0.024], [0.088, 0.035, 0.035], [0.09, 0.036, 0.036]], RoomParts.at(-0.06, 0.751, 0.215), 16)
		_cup = _show(cup)
		_cup.visible = false
		_water = _show(Geo.new().cylinder(KitchenParts.clear(Color(0.55, 0.75, 0.85, 0.6)), 0.029, 0.002, Vector3.ZERO, Vector3.ZERO, -1.0, 16))
		_water.visible = false
		var jet := CylinderMesh.new()
		jet.top_radius = 0.004
		jet.bottom_radius = 0.003
		jet.height = 0.14
		jet.radial_segments = 8
		jet.cap_top = false
		jet.cap_bottom = false
		_stream = RoomThings._wet(self, jet, Vector3(-0.06, 0.83, 0.215))
		for i in 5:
			var bubble := _show(Geo.new().sphere(KitchenParts.clear(Color(0.9, 0.97, 1.0, 0.7)), 0.012 + 0.004 * i, Vector3.ZERO, Vector3(1, 0.8, 1), 10))
			bubble.visible = false
			_bubbles.append(bubble)

	func _changed() -> void:
		if not is_on():
			return
		_sound(&"water_cooler")
		_cup.visible = true
		_water.visible = true
		_water.position = Vector3(-0.06, 0.757, 0.215)
		var run := _again()
		run.tween_property(_lever, "rotation:x", 0.4, 0.15)
		run.tween_callback(_strength.bind(1.0, _stream))
		run.tween_property(_water, "position:y", 0.828, 2.4)
		run.tween_callback(_strength.bind(0.0, _stream))
		run.tween_property(_lever, "rotation:x", 0.0, 0.12)
		for i in _bubbles.size():
			var bubble := _bubbles[i]
			bubble.position = Vector3(sin(i * 2.4) * 0.05, 1.12, 0.17 + cos(i * 2.4) * 0.05)
			run.parallel().tween_callback(bubble.show).set_delay(i * 0.09)
			run.parallel().tween_property(bubble, "position:y", 1.335, 0.55).set_delay(i * 0.09)
			run.parallel().tween_callback(bubble.hide).set_delay(i * 0.09 + 0.56)


## Automat: Die vorderste Ware einer Reihe kippt und fällt ins Fach, die Klappe schwingt. Leer wird er nie ganz:
## Nach einer Runde durch alle Reihen steht wieder alles da.
class Vending extends Once:
	var _snacks: bool
	var _wares: Array[MeshInstance3D] = []
	var _flap := Node3D.new()
	var _sold: MeshInstance3D

	func _init(snacks: bool) -> void:
		super()
		_snacks = snacks
		spot = Vector3(0.315, 1.3, KitchenParts.MACHINE.z)
		radius = 0.3
		lasts = 3.0

	func _ready() -> void:
		var kinds: Array[ArrayMesh] = []
		for kind in 5:
			kinds.append(KitchenParts.ware(_snacks, kind).mesh())
		# Hinten steht die Ware fest, vorn je Spalte eine zum Verkaufen.
		var behind := Geo.new()
		for i in 5 * KitchenParts.COLUMNS:
			var at := _home_of(i)
			for row in 2:
				RoomParts.pour(behind, KitchenParts.ware(_snacks, _kind(i)), RoomParts.at(at.x, at.y, at.z - 0.08 * (row + 1)))
			var part := MeshInstance3D.new()
			part.mesh = kinds[_kind(i)]
			part.layers = Layers.INDOOR
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			part.position = at
			add_child(part)
			_wares.append(part)
		_show(behind)
		add_child(_flap)
		_flap.position = Vector3(-0.09, 0.42, KitchenParts.MACHINE.z - 0.02)
		_show(Geo.new().box(RoomParts.dark(), Vector3(0.55, 0.19, 0.012), Vector3(0, -0.095, 0), Vector3.ZERO, 0.004), _flap)

	func _kind(i: int) -> int:
		return (i / KitchenParts.COLUMNS * 2 + i % KitchenParts.COLUMNS / 2) % 5

	func _home_of(i: int) -> Vector3:
		return Vector3(KitchenParts.column(i % KitchenParts.COLUMNS), KitchenParts.SHELVES.x + 0.006 + i / KitchenParts.COLUMNS * KitchenParts.SHELVES.y, 0.685)

	## 7 und 30 sind teilerfremd: So kommt jede Spalte einmal dran, aber nicht der Reihe nach.
	func _number(turn: int) -> int:
		return turn * 7 % _wares.size()

	func _changed() -> void:
		if not is_on():
			return
		_sound(&"vending")
		var turn := (count - 1) / 2
		if _sold:
			_sold.visible = false
		if turn % _wares.size() == 0:
			for i in _wares.size():
				_wares[i].visible = true
				_wares[i].transform = Transform3D(Basis.IDENTITY, _home_of(i))
		_sold = _wares[_number(turn)]
		var run := _again()
		run.tween_interval(1.1)
		run.tween_property(_sold, "position:z", 0.735, 0.5)
		run.parallel().tween_property(_sold, "rotation:x", 0.5, 0.5).set_ease(Tween.EASE_IN)
		run.tween_property(_sold, "position:y", 0.25, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		run.parallel().tween_property(_sold, "rotation:z", PI / 2, 0.32)
		run.parallel().tween_property(_sold, "position:z", 0.66, 0.32)
		run.tween_property(_flap, "rotation:x", -0.5, 0.12)
		run.tween_property(_flap, "rotation:x", 0.0, 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## Mikrowelle: Licht an, der Teller dreht sich, am Ende piept sie.
class Microwave extends Once:
	var _plate := Node3D.new()
	var _ping: SoundMix.Loop
	var _light: MeshInstance3D

	func _init() -> void:
		super()
		spot = Vector3(0.06, 0.16, 0.36)
		radius = 0.24
		lasts = 6.0

	func _ready() -> void:
		_light = _show(Geo.new().box(Geo.material(Color(0.9, 0.7, 0.4), 0.6, 0.0, 0.9), Vector3(0.26, 0.17, 0.002), Vector3(-0.08, 0.16, 0.3715)))
		_light.visible = false
		# Vor der hellen Scheibe nur ein flacher Umriss, der sich dreht
		add_child(_plate)
		_plate.position = Vector3(-0.08, 0.1, 0.374)
		_plate.visible = false
		_ping = Noises.loop(self, &"beep")
		_ping.position = spot
		_ping.pitch_scale = 1.6
		var shape := Geo.new()
		shape.box(RoomParts.dark(), Vector3(0.09, 0.05, 0.001), Vector3(0.02, 0.03, 0))
		shape.box(RoomParts.dark(), Vector3(0.2, 0.008, 0.001), Vector3.ZERO)
		_show(shape, _plate)

	func _changed() -> void:
		_light.visible = is_on()
		_plate.visible = is_on()
		if is_on():
			_sound(&"tap_turn", -2.0, 1.5)
			_again().tween_method(_turn, 0.0, TAU * 1.5, lasts)
		else:
			var call := _again()
			for i in 3:
				call.tween_callback(Noises.set_level.bind(_ping, 1.0))
				call.tween_interval(0.22)
				call.tween_callback(Noises.set_level.bind(_ping, 0.0))
				call.tween_interval(0.3)

	func _turn(angle: float) -> void:
		_plate.scale.x = 0.55 + 0.45 * absf(cos(angle))


## Schreibtischleuchte: Knopf am Schirm.
class DeskLamp extends Usable:
	var _light := OmniLight3D.new()
	var _bulb: MeshInstance3D

	func _init() -> void:
		super()
		spot = Vector3(0.8, 1.15, -0.2)
		radius = 0.24
		both_sides = true

	func _ready() -> void:
		_bulb = _show(Geo.new().cylinder(Geo.material(Color(1.0, 0.85, 0.6), 0.5, 0.0, 4.0), 0.052, 0.004, Vector3(0.747, 1.203, -0.114), Vector3(24, 0, 20), -1.0, 18))
		_bulb.visible = false
		add_child(_light)
		_light.position = Vector3(0.72, 1.15, -0.08)
		_light.light_color = Color(1.0, 0.86, 0.65)
		_light.light_energy = 0.7
		_light.omni_range = 1.6
		_light.light_cull_mask = Layers.INDOOR
		_light.visible = false

	func _changed() -> void:
		_sound(&"light_switch", -6.0, 1.2)
		_bulb.visible = is_on()
		_light.visible = is_on()


## Ballenpresse: Der Stempel fährt einmal herunter und wieder hoch.
class Baler extends Once:
	const UP := 1.75
	const DOWN := 1.06
	var _ram := Node3D.new()
	var _motor: SoundMix.Loop
	var _lamp: MeshInstance3D

	func _init() -> void:
		super()
		spot = Vector3(0.82, 1.4, 0.86)
		radius = 0.2
		lasts = 9.0

	func _ready() -> void:
		add_child(_ram)
		_ram.position.y = UP
		var geo := Geo.new()
		geo.box(Wear.lacquer(Color(0.2, 0.48, 0.34), 0.5), Vector3(1.12, 0.12, 0.76), Vector3(0, 0.06, 0.5), Vector3.ZERO, 0.006)
		geo.cylinder(RoomParts.steel(), 0.055, 0.86, Vector3(0, 0.5, 0.5), Vector3.ZERO, -1.0, 20)
		_show(geo, _ram).layers = 1
		_lamp = _show(Geo.new().cylinder(Geo.material(Color(0.2, 0.9, 0.4), 0.4, 0.0, 2.0), 0.013, 0.008, Vector3(0.82, 1.51, 0.784), Vector3(90, 0, 0), -1.0, 14))
		_lamp.layers = 1
		_lamp.visible = false
		_motor = Noises.loop(self, &"jack_drive")
		_motor.position = Vector3(0, 1.6, 0.4)
		_motor.pitch_scale = 0.7

	func _changed() -> void:
		_lamp.visible = is_on()
		Noises.set_level(_motor, 1.0 if is_on() else 0.0)
		if not is_on():
			_sound(&"clank", -10.0, 0.8)
			return
		_sound(&"light_switch", 0.0, 0.8)
		var run := _again()
		run.tween_property(_ram, "position:y", DOWN, 3.4).set_trans(Tween.TRANS_SINE)
		run.tween_callback(_sound.bind(&"drop_carton", -4.0, 0.7))
		run.tween_interval(0.9)
		run.tween_property(_ram, "position:y", UP, 3.6).set_trans(Tween.TRANS_SINE)
