class_name Rack
extends Store
## Regalabteil: 5 Ebenen mit je 3 Plätzen für eine einzige Ware, unten zum Packen, darüber ihr Nachschub. Siehe Homes.

const DEPTH := 1.1
const LEVELS := Balance.RACK_LEVELS
const PRICE := Balance.RACK_PRICE
const TAG_HEIGHT := 11.0
## Höhe der Ständer.
const POST := 10.2
## Mitte des Nummernschilds am unteren Holm.
const PLATE_Y := LEVELS[1] - 0.118

## Breite des Schilds, links die Nummer, rechts die Ware.
const PLATE := 1.66
const NUMBER_X := -0.52
const NAME_X := 0.28
const NAME_WIDTH := 1.0
const INK := Color(0.08, 0.1, 0.16)

static var _strips: ArrayMesh
static var _paints := {}
static var _mesh: ArrayMesh
static var _mesh_site := -1
static var _steps: Array[ArrayMesh] = []
static var _plate: ArrayMesh

## Wie viel das Regal schon mitgemacht hat, siehe RackWear. Gekaufte fangen bei 0 an.
var use := RackWear.USED
var _visual := MeshInstance3D.new()
## Name der Ware auf dem Schild, je Seite.
var _names: Array[Label3D] = []
## Das fertige Regal mit Schild, verborgen solange es auf- oder abgebaut wird.
var _finished: Array[VisualInstance3D] = []


func wear() -> int:
	return use


func kind() -> StringName:
	return &"regal"


func levels() -> Array[float]:
	return LEVELS


func depth() -> float:
	return DEPTH


## Unten wird gegriffen, darüber steht nur Reserve.
func pick_levels() -> int:
	return 1


## Die Ware, der das Abteil gehört, oder &"".
func ware() -> StringName:
	return wares[0]


func claim(good: StringName) -> void:
	wares.fill(good)
	show_name()


## Schreibt die Ware aufs Schild, auch nach einem Wechsel der Sprache.
func show_name() -> void:
	var title := Goods.title(ware()) if ware() else ""
	for label in _names:
		if label.text == title:
			continue
		label.text = title
		var wide := label.font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x
		# Lange Namen werden kleiner statt über das Schild zu laufen.
		label.pixel_size = minf(Lettering.RACK / label.font_size, NAME_WIDTH / maxf(wide, 1.0))


## Gemischte Reserve: Hier darf oben alles stehen.
func is_mixed() -> bool:
	return false


## Ein freies Abteil gehört der ersten Ware, die noch keines hat. Falsch Abgestelltes ändert nichts.
func _learn(_index: int, good: StringName) -> void:
	if ware() == &"" and not is_mixed() and not is_instance_valid(Goods.homes.get(good)):
		claim(good)
		Goods.homes[good] = self


## Reserve derselben Spalte zuerst, dann die übrige im Abteil.
func reserve_for(column: int) -> Array[Pallet]:
	var result := reserve_above(column)
	for other in PER_LEVEL:
		if other != column:
			result.append_array(reserve_above(other))
	return result


## Gezählt wird das ganze Abteil. Gemeldet wird nur eine Spalte: die erste, in die Nachschub passt.
func pick_state(column: int) -> StringName:
	if ware() == &"":
		return &""
	var there := 0
	var open := -1
	for i in PER_LEVEL:
		if slots[i] == null or slots[i].crates.is_empty():
			open = i if open < 0 else open
		else:
			there += slots[i].crates.count(ware())
	if there == 0:
		return &"leer" if column == open else &""
	return &"knapp" if column == maxi(open, 0) and there <= Balance.REFILL_AT * Goods.per_pallet(ware()) else &""


func tag_height() -> float:
	return TAG_HEIGHT


static func model() -> ArrayMesh:
	if _mesh_site != Site.current:
		_mesh_site = Site.current
		_steps.clear()
		var geo := Geo.new()
		add_all(geo)
		_mesh = geo.mesh_with_lods()
	return _mesh


static func add_all(geo: Geo) -> void:
	_add_frames(geo)
	for level in LEVELS.slice(1):
		_add_level(geo, level)


## Dasselbe Regal in Teilen, in der Reihenfolge des Aufbaus: Ständer, dann je Ebene die Holme.
static func steps() -> Array[ArrayMesh]:
	model()
	if _steps.is_empty():
		var frames := Geo.new()
		_add_frames(frames)
		Wear.grade(frames, 0.0)
		_steps.append(frames.mesh())
		for level in LEVELS.slice(1):
			var beams := Geo.new()
			_add_level(beams, level)
			Wear.grade(beams, 0.0)
			_steps.append(beams.mesh())
	return _steps


## Lack mit Schrammen. beams = 0 für Teile, an denen keine Paletten schleifen.
static func _worn(color: Color, beams := 1.0) -> ShaderMaterial:
	var key := [color, beams]
	if not _paints.has(key):
		var result := ShaderMaterial.new()
		result.shader = load("res://assets/shaders/rack_paint.gdshader")
		result.set_shader_parameter("chips", load("res://assets/textures/floor_stains.jpg"))
		result.set_shader_parameter("color", color)
		result.set_shader_parameter("beams", beams)
		_paints[key] = result
	return _paints[key]


static func _add_frames(geo: Geo) -> void:
	var blue := _worn(Site.color("rack"))
	var steel := Geo.textured("paint", Color(0.62, 0.65, 0.68), 1.2, 0.8, 0.7)
	var yellow := _worn(Color(1.0, 0.72, 0.03), 0.0)
	var slot := Geo.material(Color(0.015, 0.02, 0.04), 0.9)
	for x: float in [-LENGTH / 2, LENGTH / 2]:
		for z: float in [-0.5, 0.5]:
			geo.box(blue, Vector3(0.08, POST, 0.08), Vector3(x, POST / 2, z), Vector3.ZERO, 0.01)
			geo.box(yellow, Vector3(0.11, 0.45, 0.11), Vector3(x, 0.225, z), Vector3.ZERO, 0.015)
			# Fußplatte mit Ankern und Lochreihe der Ständer
			geo.box(steel, Vector3(0.16, 0.012, 0.14), Vector3(x, 0.006, z))
			for hole in 50:
				geo.sheet(slot, Vector2(0.022, 0.045), Vector3(x, 0.6 + hole * 0.19, z + signf(z) * 0.0415), Vector3(0, 0 if z > 0 else 180, 0))
		for i in 9:
			var y := 0.5 + i * 1.0
			var flip := 0.5 if i % 2 == 0 else -0.5
			geo.rod(steel, 0.016, Vector3(x, y, -flip), Vector3(x, y + 1.0, flip))
	# Traglastschild und Rammschutz an beiden Stirnseiten
	var black := Geo.paint(Color(0.05, 0.05, 0.055))
	for side: float in [-1.0, 1.0]:
		for y: float in [0.17, 0.37]:
			geo.box(yellow, Vector3(0.05, 0.13, 0.9), Vector3(side * LENGTH / 2, y, 0), Vector3.ZERO, 0.012)
			for z: float in [-0.3, 0.0, 0.3]:
				geo.box(black, Vector3(0.053, 0.131, 0.1), Vector3(side * LENGTH / 2, y, z))
		geo.box(yellow, Vector3(0.012, 0.5, 0.36), Vector3(side * 1.45, 1.75, 0), Vector3.ZERO, 0.004)
		geo.sheet(Geo.paper(false), Vector2(0.3, 0.42), Vector3(side * 1.458, 1.75, 0), Vector3(0, side * 90, 0))


static func _add_level(geo: Geo, level: float) -> void:
	var blue := _worn(Site.color("rack"))
	var steel := Geo.textured("paint", Color(0.62, 0.65, 0.68), 1.2, 0.8, 0.7)
	var orange := Geo.paint(Color(0.95, 0.35, 0.04))
	for z: float in [-0.5, 0.5]:
		geo.box(blue, Vector3(LENGTH, 0.11, 0.05), Vector3(0, level - 0.055, z), Vector3.ZERO, 0.008)
		for end: float in [-1.0, 1.0]:
			geo.box(orange, Vector3(0.05, 0.2, 0.07), Vector3(end * (LENGTH / 2 - 0.06), level - 0.07, z), Vector3.ZERO, 0.006)
	# Platzetiketten auf dem Holm; das mittlere weicht unten dem Regalschild aus.
	for side: float in [-1.0, 1.0]:
		for x: float in [-0.9, 0.46, 0.9]:
			geo.sheet(Geo.paper(true), Vector2(0.11, 0.075), Vector3(x, level - 0.055, side * 0.527),
					Vector3(0, 0 if side > 0 else 180, 0))
	for i in 6:
		geo.box(steel, Vector3(0.05, 0.03, 1.0), Vector3(-1.2 + i * 0.48, level - 0.016, 0))
	# Gitterboden auf den Trägern
	for i in 23:
		geo.box(steel, Vector3(0.008, 0.008, 0.96), Vector3(-1.32 + i * 0.12, level - 0.004, 0))
	for i in 7:
		geo.box(steel, Vector3(LENGTH - 0.1, 0.008, 0.008), Vector3(0, level - 0.01, -0.42 + i * 0.14))


## Nummernschilder ohne Nummer und Gangmarkierung. Ein Netz für alle, damit der Renderer sie zusammenfasst.
static func _plate_mesh() -> ArrayMesh:
	if _plate == null:
		var geo := Geo.new()
		for side: float in [-1.0, 1.0]:
			# Unter der Auflage: Höher stünden die Füße der Paletten davor.
			geo.box(Geo.material(Color(0.95, 0.95, 0.93)), Vector3(PLATE, 0.22, 0.008), Vector3(0, PLATE_Y, side * 0.534), Vector3.ZERO, 0.003)
			geo.box(Geo.material(Color(1.0, 0.72, 0.03)), Vector3(0.05, 0.22, 0.002), Vector3(side * (0.025 - PLATE / 2), PLATE_Y, side * 0.539))
			# Stehen Regale nebeneinander, wird daraus eine durchgehende Linie.
			geo.box(Geo.paint(Color(1.0, 0.72, 0.03)), Vector3(LENGTH + 0.1, 0.004, 0.07), Vector3(0, 0.004, side * 0.74))
		_plate = geo.mesh()
	return _plate


func strips() -> ArrayMesh:
	return _strip_mesh()


## Leuchtstreifen unter den Holmen, zu beiden Gassen hin.
static func _strip_mesh() -> ArrayMesh:
	if _strips == null:
		var geo := Geo.new()
		var glow := Geo.material(Color(1.0, 0.9, 0.72), 0.4, 0.0, 2.4)
		for level in LEVELS.slice(1):
			for side: float in [-1.0, 1.0]:
				geo.box(glow, Vector3(LENGTH - 0.24, 0.018, 0.03), Vector3(0, level - 0.12, side * 0.505))
		_strips = geo.mesh()
	return _strips


## Aufbau vor den Augen des Spielers: Die Ständer wachsen, dann setzen die Holme Ebene für Ebene auf.
func assemble() -> void:
	var parts := _show_parts()
	var tween := create_tween().set_parallel()
	for i in parts.size():
		parts[i].position.y = -POST if i == 0 else 2.2
		parts[i].visible = i == 0
		var start := 0.0 if i == 0 else 0.12 + 0.1 * i
		tween.tween_callback(parts[i].show).set_delay(start)
		tween.tween_property(parts[i], "position:y", 0.0, 0.32).set_delay(start) \
				.set_trans(Tween.TRANS_CUBIC if i == 0 else Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tween.tween_callback(Noises.play.bind(self, &"clank", global_position + Vector3.UP * i * 2.0, 6.0, 0.85 + 0.1 * i)) \
				.set_delay(start + 0.12)
	await tween.finished
	for part in parts:
		part.queue_free()
	for node in _finished:
		node.show()
	_in_parts = false
	if _lamps:
		_lamps.show()


## Abbau in umgekehrter Reihenfolge.
func dismantle() -> void:
	_sign_off()
	var parts := _show_parts()
	var tween := create_tween().set_parallel()
	for i in parts.size():
		var target := -POST - 0.1 if i == 0 else 2.2
		var start := 0.12 * (parts.size() - 1 - i)
		tween.tween_property(parts[i], "position:y", target, 0.3).set_delay(start).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tween.tween_callback(parts[i].hide).set_delay(start + 0.3)
	tween.chain().tween_callback(queue_free)


func _show_parts() -> Array[MeshInstance3D]:
	var parts: Array[MeshInstance3D] = []
	for mesh in steps():
		var part := MeshInstance3D.new()
		part.mesh = mesh
		part.layers = Layers.INDOOR
		part.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(part)
		parts.append(part)
	for node in _finished:
		node.hide()
	_in_parts = true
	if _lamps:
		_lamps.hide()
	return parts


func _ready() -> void:
	_sign_on("09")
	add_to_group("racks")
	RackWear.dress(self, _visual)
	_visual.layers = Layers.INDOOR
	add_child(_visual)
	for x: float in [-LENGTH / 2, LENGTH / 2]:
		Geo.collider(self, Vector3(0.09, POST, DEPTH), Vector3(x, POST / 2, 0))
	for level in LEVELS.slice(1):
		Geo.collider(self, Vector3(LENGTH, 0.11, DEPTH), Vector3(0, level - 0.055, 0))
	for side: float in [-1.0, 1.0]:
		Geo.sign_text(self, _place, Vector3(side * NUMBER_X, PLATE_Y, side * 0.5405), Lettering.RACK, INK, 0.0 if side > 0 else 180.0)
		_names.append(Geo.sign_text(self, "", Vector3(side * NAME_X, PLATE_Y, side * 0.5405), Lettering.RACK, INK, 0.0 if side > 0 else 180.0))
	show_name()
	var plate := MeshInstance3D.new()
	plate.mesh = _plate_mesh()
	plate.layers = Layers.INDOOR
	add_child(plate)
	for part: Node in get_children():
		if part is VisualInstance3D:
			_finished.append(part)
	show_light()
	_build_tag()


## Benutzung oder Rempler hinterlassen mit der Zeit Spuren.
func strain(amount: int) -> void:
	if use < RackWear.USED:
		use = mini(use + amount, RackWear.USED - 1)
		RackWear.dress(self, _visual)
