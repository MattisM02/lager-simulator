class_name Rack
extends StaticBody3D
## Palettenregal: 3 Ebenen mit je 3 Plätzen. Von beiden Seiten (lokal ±Z) bedienbar.

const LENGTH := 2.8
const DEPTH := 1.1
const LEVELS: Array[float] = [0.0, 2.0, 4.0]
const PER_LEVEL := 3
const PRICE := Balance.RACK_PRICE
## Höhe des Farbbalkens unter dem Schild, mit Abstand.
const BAR := 0.4
## Breite des Balkens, wenn er ohne Text allein steht.
const BARE := 2.4
const FREE := Color(0.42, 0.52, 0.72, 0.35)

## Ab der passenden Lagerstufe leuchten alle Regale, auch neu gebaute.
static var lit := false
static var _strips: ArrayMesh
static var _paints := {}
static var _mesh: ArrayMesh
static var _mesh_site := -1
static var _steps: Array[ArrayMesh] = []
static var _plate: ArrayMesh
## Letzte vergebene Regalnummer. Jedes Lager zählt von vorn.
static var counter := 0

## Wie viel das Regal schon mitgemacht hat, siehe RackWear. Gekaufte fangen bei 0 an.
var use := RackWear.USED
var _visual := MeshInstance3D.new()

## Pro Platz die Palette oder null.
var slots: Array[Pallet] = []

var _place := ""
## Ware, auf die man in der Planung gerade zeigt: Nur Regale, in denen sie liegt, leuchten auf.
static var sought := &""
const FULL := Color(1.0, 0.76, 0.3)
const FOUND := Color(0.55, 1.0, 0.65)
const TAG_HEIGHT := 6.1
## Mitte des Nummernschilds am unteren Holm.
const PLATE_Y := 1.882

var tag: Label3D
var _bar := MeshInstance3D.new()
var _view := []
## Was beim letzten Mal im Regal lag, siehe _contents().
var _seen := 0
var _bar_look := ShaderMaterial.new()
var _bar_shown := []
## Dunkle Karte unter dem Schild des gezeigten Regals; gibt es erst, wenn jemand darauf zeigt.
var _card: ShaderMaterial
## Um so viele Meter wächst das gezeigte Schild nach oben, damit es sein Regal nicht verdeckt.
var _lift := 0.0
## In der Planung unter dem Mauszeiger: Das Schild zeigt dann den Inhalt.
var hovered := false
## Das fertige Regal mit Schild, verborgen solange es auf- oder abgebaut wird.
var _finished: Array[VisualInstance3D] = []
var _lamps: Node3D
var _in_parts := false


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
			geo.box(blue, Vector3(0.08, 5.6, 0.08), Vector3(x, 2.8, z), Vector3.ZERO, 0.01)
			geo.box(yellow, Vector3(0.11, 0.45, 0.11), Vector3(x, 0.225, z), Vector3.ZERO, 0.015)
			# Fußplatte mit Ankern und Lochreihe der Ständer
			geo.box(steel, Vector3(0.16, 0.012, 0.14), Vector3(x, 0.006, z))
			for hole in 26:
				geo.box(slot, Vector3(0.022, 0.045, 0.002), Vector3(x, 0.6 + hole * 0.19, z + signf(z) * 0.0405))
		for i in 5:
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
			geo.box(Geo.material(Color(0.95, 0.95, 0.93)), Vector3(0.74, 0.22, 0.008), Vector3(0, PLATE_Y, side * 0.534), Vector3.ZERO, 0.003)
			geo.box(Geo.material(Color(1.0, 0.72, 0.03)), Vector3(0.05, 0.22, 0.002), Vector3(side * -0.345, PLATE_Y, side * 0.539))
			geo.sheet(Geo.paper(true), Vector2(0.15, 0.17), Vector3(side * 0.275, PLATE_Y, side * 0.5395), Vector3(0, 0 if side > 0 else 180, 0))
			# Stehen Regale nebeneinander, wird daraus eine durchgehende Linie.
			geo.box(Geo.paint(Color(1.0, 0.72, 0.03)), Vector3(LENGTH + 0.1, 0.004, 0.07), Vector3(0, 0.004, side * 0.74))
		_plate = geo.mesh()
	return _plate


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


## Schaltet das Licht nach dem Stand von lit, beim Einbau mit Verzögerung.
func show_light(delay := 0.0) -> void:
	if not lit:
		if _lamps:
			_lamps.queue_free()
			_lamps = null
		return
	if _lamps:
		return
	_lamps = Node3D.new()
	_lamps.name = "Lamps"
	_lamps.visible = false
	add_child(_lamps)
	var strips := MeshInstance3D.new()
	strips.mesh = _strip_mesh()
	strips.layers = Layers.INDOOR
	strips.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamps.add_child(strips)
	for side: float in [-1.0, 1.0]:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0, 1.75, side * 1.35)
		lamp.light_color = Color(1.0, 0.86, 0.66)
		lamp.light_energy = Site.value("rack_light")
		lamp.light_specular = 0.0
		lamp.omni_range = 3.2
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 26.0
		lamp.distance_fade_length = 8.0
		_lamps.add_child(lamp)
	if delay > 0.0:
		_lamps.create_tween().tween_callback(_switch_on).set_delay(delay)
	else:
		_lamps.visible = not _in_parts


func _switch_on() -> void:
	# Umzug oder Umbau mitten im Einschalten: Die Lampen sind schon weg.
	if _lamps == null:
		return
	_lamps.visible = not _in_parts
	Noises.play(self, &"wood", global_position + Vector3.UP * 2.0, -10.0, 2.2)


## Aufbau vor den Augen des Spielers: Die Ständer wachsen, dann setzen die Holme Ebene für Ebene auf.
func assemble() -> void:
	var parts := _show_parts()
	var tween := create_tween().set_parallel()
	for i in parts.size():
		parts[i].position.y = -5.6 if i == 0 else 2.2
		parts[i].visible = i == 0
		var start := 0.0 if i == 0 else 0.12 + 0.18 * i
		tween.tween_callback(parts[i].show).set_delay(start)
		tween.tween_property(parts[i], "position:y", 0.0, 0.32).set_delay(start) \
				.set_trans(Tween.TRANS_CUBIC if i == 0 else Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tween.tween_callback(Noises.play.bind(self, &"crate", global_position + Vector3.UP * i * 2.0, 2.0, 0.7 + 0.12 * i)) \
				.set_delay(start + 0.12)
	await tween.finished
	for part in parts:
		part.queue_free()
	for node in _finished:
		node.show()
	_in_parts = false
	if _lamps:
		_lamps.show()


## Abbau in umgekehrter Reihenfolge. Das Regal zählt sofort nicht mehr mit.
func number() -> int:
	return _place.right(3).to_int()


func dismantle() -> void:
	remove_from_group("racks")
	collision_layer = 0
	var parts := _show_parts()
	tag.hide()
	var tween := create_tween().set_parallel()
	for i in parts.size():
		var target := -5.7 if i == 0 else 2.2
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
	add_to_group("racks")
	collision_layer = Layers.WORLD
	collision_mask = 0
	slots.resize(LEVELS.size() * PER_LEVEL)
	RackWear.dress(self, _visual)
	_visual.layers = Layers.INDOOR
	add_child(_visual)
	for x: float in [-LENGTH / 2, LENGTH / 2]:
		Geo.collider(self, Vector3(0.09, 5.6, DEPTH), Vector3(x, 2.8, 0))
	for level in LEVELS.slice(1):
		Geo.collider(self, Vector3(LENGTH, 0.11, DEPTH), Vector3(0, level - 0.055, 0))
	counter += 1
	_place = "09-%03d" % counter
	for side: float in [-1.0, 1.0]:
		Geo.sign_text(self, _place, Vector3(side * -0.06, PLATE_Y, side * 0.5405), Lettering.RACK, Color(0.08, 0.1, 0.16), 0.0 if side > 0 else 180.0)
	var plate := MeshInstance3D.new()
	plate.mesh = _plate_mesh()
	plate.layers = Layers.INDOOR
	add_child(plate)
	for part: Node in get_children():
		if part is VisualInstance3D:
			_finished.append(part)
	show_light()
	# Schwebt nur in der Planung über dem Regal und schaut immer zur Kamera.
	tag = Geo.sign_text(self, "", Vector3(0, TAG_HEIGHT, 0), Lettering.HALL, Color.WHITE)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.name = "Tag"
	tag.outline_size = 30
	tag.outline_modulate = Color(0.03, 0.12, 0.34)
	tag.render_priority = 3
	tag.outline_render_priority = 2
	tag.visible = false
	# Weicht in der Planung den Karten aus und darf dabei nicht nachziehen.
	tag.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_bar_look.shader = load("res://assets/shaders/slot_bar.gdshader")
	var quad := QuadMesh.new()
	_bar.mesh = quad
	_bar.material_override = _bar_look
	_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Der Shader dreht und verschiebt das Feld, die Sichtprüfung weiß davon nichts.
	_bar.custom_aabb = AABB(Vector3(-3, -3, -3), Vector3(6, 6, 6))
	# Unter dem Schild: verschwindet mit ihm, auch beim Abreißen.
	tag.add_child(_bar)


## Platznummer und Belegung über dem Regal: 0 = aus, 1 = voll zu sehen.
## Von der schmalen Seite gesehen zweizeilig, sonst liefen Regale Rücken an Rücken ineinander.
## brief: nur der Balken, sonst wird eine volle Halle unleserlich. Gesuchtes und Gezeigtes behält seinen Text.
func show_tag(amount: float, view_yaw: float, brief := false) -> void:
	tag.visible = amount > 0.01
	if not tag.visible:
		return
	# Der Inhalt darf ein paar Bilder nachhängen, sonst rechnet eine volle Halle ständig alle Schilder neu.
	var view := [amount, absf(sin(view_yaw - global_rotation.y)) > 0.7, brief, hovered, sought]
	if view == _view:
		if (Engine.get_process_frames() + get_index()) % 6 != 0:
			return
		var now := _contents()
		if now == _seen:
			return
		_seen = now
	_view = view
	var found := amount_of(sought) if sought else 0
	if sought and found == 0:
		amount *= 0.2
	tag.transparency = 1.0 - amount
	var free := slots.count(null)
	var sideways: bool = view[1]
	# Den Text nur einmal setzen: Jede Änderung baut das Schild neu, auch wenn am Ende dasselbe dasteht.
	var text := "" if brief and not hovered else "%s%s%d/%d" % [_place.right(3), "\n" if sideways else "  ", slots.size() - free, slots.size()]
	tag.modulate = FULL if free == 0 else Color.WHITE
	if found > 0:
		# Nur die Menge, sonst laufen die Schilder nebeneinander stehender Regale ineinander.
		text = "%d×" % found
		tag.modulate = FOUND
	if hovered:
		text += "\n" + summary()
	tag.text = text
	_lift = _lift_now()
	tag.offset.y = _lift / tag.pixel_size
	_show_card(amount)
	tag.render_priority = 6 if hovered else 3
	tag.outline_render_priority = 5 if hovered else 2
	_show_bar(amount)


## Kennzahl für das, was im Regal liegt: ändert sich mit jeder Palette und jeder Kiste.
func _contents() -> int:
	var result := 0
	for pallet in slots:
		result = result * 31 + (pallet.get_instance_id() + pallet.crates.size() if pallet else 0)
	return result


## Das gezeigte Schild liegt auf einer Karte über denen der Nachbarn, sonst liefen die Texte ineinander.
func _show_card(amount: float) -> void:
	if not hovered:
		if _card:
			(tag.get_node("Card") as Node3D).hide()
		return
	if not _card:
		_card = PlanMarks.card_behind(tag)
		_card.render_priority = 4
		_card.set_shader_parameter("dense", 0.97)
		_card.set_shader_parameter("tint", Color(0.55, 0.75, 1.0))
	(tag.get_node("Card") as Node3D).show()
	_card.set_shader_parameter("size", Crew.tag_size(tag) + Vector2(0.5, BAR + 0.4))
	_card.set_shader_parameter("drop", BAR / 2 - _lift)
	_card.set_shader_parameter("amount", amount)


func _lift_now() -> float:
	if not hovered:
		return 0.0
	return Crew.tag_size(tag).y * 0.5 * (1.0 - 1.0 / (tag.text.count("\n") + 1))


## Wo Text und Balken im Bild stehen.
func tag_rect(camera: Camera3D) -> Rect2:
	if tag.text != "":
		var rect := Crew.tag_rect(tag, camera)
		rect.position.y -= _lift * rect.size.y / Crew.tag_size(tag).y
		rect.size.y *= 1.0 + BAR / Crew.tag_size(tag).y
		return rect
	var size := Vector2(BARE, BAR) * Crew.scale_at(tag.global_position, camera)
	return Rect2(camera.unproject_position(tag.global_position) - Vector2(size.x / 2, 0), size)


## Je Platz ein Feld in der Farbe der Ware, gleiche nebeneinander, freie dunkel.
func _show_bar(amount: float) -> void:
	_bar_look.set_shader_parameter("amount", amount)
	var colors := bar_colors()
	var now := [colors, tag.text, _lift]
	if now == _bar_shown:
		return
	_bar_shown = now
	var size := Crew.tag_size(tag)
	_bar_look.render_priority = tag.render_priority
	_bar_look.set_shader_parameter("fields", colors)
	_bar_look.set_shader_parameter("size", Vector2(maxf(size.x, BARE if tag.text == "" else 1.5), BAR - 0.06))
	_bar_look.set_shader_parameter("drop", size.y / 2 + BAR / 2 - 0.06 - _lift)


func bar_colors() -> PackedColorArray:
	var goods := Goods.CATALOG.keys()
	var there := []
	for pallet: Pallet in slots:
		if pallet:
			there.append(goods.find(pallet.crates.back()) if pallet.crates else goods.size())
	there.sort()
	var result := PackedColorArray()
	for index: int in there:
		var color := Goods.mark(goods[index]) if index < goods.size() else Color(0.6, 0.6, 0.6)
		if sought and (index >= goods.size() or goods[index] != sought):
			color.a = 0.15
		result.append(color)
	while result.size() < slots.size():
		result.append(FREE)
	return result


func amount_of(good: StringName) -> int:
	var result := 0
	for pallet: Pallet in slots:
		if pallet:
			result += pallet.crates.count(good)
	return result


## Was im Regal liegt, eine Zeile je Ware.
func summary() -> String:
	var there := {}
	for pallet: Pallet in slots:
		if pallet:
			var contents := pallet.contents()
			for good: StringName in contents:
				there[good] = there.get(good, 0) + contents[good]
	var lines: PackedStringArray = []
	for good: StringName in Goods.CATALOG:
		if there.has(good):
			lines.append("%d× %s" % [there[good], Goods.title(good)])
	return "\n".join(lines) if lines else tr("leer")


func slot_transform(index: int) -> Transform3D:
	var column := index % PER_LEVEL
	var local := Vector3((column - 1) * 0.9, LEVELS[index / PER_LEVEL], 0)
	return global_transform * Transform3D(Basis.IDENTITY, local)


func put(pallet: Pallet, index: int) -> void:
	slots[index] = pallet
	pallet.rack = self
	pallet.rack_slot = index


## Benutzung oder Rempler hinterlassen mit der Zeit Spuren.
func strain(amount: int) -> void:
	if use < RackWear.USED:
		use = mini(use + amount, RackWear.USED - 1)
		RackWear.dress(self, _visual)


func is_empty() -> bool:
	return slots.all(func(pallet: Pallet) -> bool: return pallet == null)
