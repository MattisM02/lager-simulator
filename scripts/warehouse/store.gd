class_name Store
extends StaticBody3D
## Ein Lagerplatz für Paletten, von beiden Seiten (lokal ±Z) bedienbar: das Regal (Rack) oder ein Stück
## Bodenreihe (FloorBlock). Beide sind gleich lang, stehen in Reihen und zeigen in der Planung dasselbe Schild.

const LENGTH := 2.8
const PER_LEVEL := 3
## Abstand der Plätze nebeneinander.
const PLACE_STEP := 0.9
## Höhe des Farbbalkens unter dem Schild, mit Abstand.
const BAR := 0.4
## Breite des Balkens, wenn er ohne Text allein steht.
const BARE := 2.4
const FREE := Color(0.42, 0.52, 0.72, 0.35)
const FULL := Color(1.0, 0.76, 0.3)
const FOUND := Color(0.55, 1.0, 0.65)

## Letzte vergebene Nummer je Art. Jedes Lager zählt von vorn.
static var counters := {}
## Ware, auf die man in der Planung gerade zeigt: Nur Lagerplätze, in denen sie liegt, leuchten auf.
static var sought := &""

## Pro Platz die Palette oder null.
var slots: Array[Pallet] = []
var _first_reserve := -1
var _spots := PackedVector3Array()
var _spots_for := Transform3D()
## Je Spalte die Ware, die dort ihren Greifplatz hat; leer = noch keine. Sie bleibt, wenn der Platz leer wird:
## So sieht man am Regal, was fehlt.
var wares: Array[StringName] = []
## Zeichen am Greifplatz je Spalte, siehe show_needs(); gibt es erst, wenn dort etwas fehlt.
var _need_marks: Array[MeshInstance3D] = []
var _needs_shown := []
static var _need_look: Shader
## Ab der passenden Lagerstufe leuchten alle Regale, auch neu gebaute.
static var lit := false
var _lamps: Node3D
var _in_parts := false
var tag: Label3D
## In der Planung unter dem Mauszeiger: Das Schild zeigt dann den Inhalt.
var hovered := false

var _place := ""
var _bar := MeshInstance3D.new()
var _view := []
## Was beim letzten Mal hier lag, siehe _contents().
var _seen := 0
var _bar_look := ShaderMaterial.new()
var _bar_shown := []
## Dunkle Karte unter dem Schild des gezeigten Lagerplatzes; gibt es erst, wenn jemand darauf zeigt.
var _card: ShaderMaterial
## Um so viele Meter wächst das gezeigte Schild nach oben, damit es seinen Lagerplatz nicht verdeckt.
var _lift := 0.0


## Wie im Warenkatalog unter "store" und in Planner.ITEMS.
func kind() -> StringName:
	return &""


## Höhen der Ebenen, von unten nach oben.
func levels() -> Array[float]:
	return [0.0]


## Wie viel der Lagerplatz schon mitgemacht hat; nur Regale altern, siehe RackWear.
func wear() -> int:
	return 0


## Tiefe der Grundfläche.
func depth() -> float:
	return 1.1


func tag_height() -> float:
	return 1.0


## Gehört diese Palette hierher? Leere Paletten stehen überall richtig.
func takes(pallet: Pallet) -> bool:
	var own := kind()
	for good: StringName in pallet.contents():
		if Goods.store(good) != own:
			return false
	return true


## Aufbau vor den Augen des Spielers.
func assemble() -> void:
	pass


## Abbau. Der Lagerplatz zählt sofort nicht mehr mit.
func dismantle() -> void:
	_sign_off()
	queue_free()


func _sign_off() -> void:
	for group: StringName in [&"stores", &"racks", &"floors"]:
		remove_from_group(group)
	collision_layer = 0
	tag.hide()


func number() -> int:
	return _place.right(3).to_int()


## Meldet den Lagerplatz an und gibt ihm Nummer und Schild; ruft die Unterklasse in _ready auf.
func _sign_on(area: String) -> void:
	add_to_group("stores")
	collision_layer = Layers.WORLD
	collision_mask = 0
	slots.resize(levels().size() * PER_LEVEL)
	wares.resize(PER_LEVEL)
	_need_marks.resize(PER_LEVEL)
	counters[kind()] = counters.get(kind(), 0) + 1
	_place = "%s-%03d" % [area, counters[kind()]]


func _build_tag() -> void:
	# Schwebt nur in der Planung darüber und schaut immer zur Kamera.
	tag = Geo.sign_text(self, "", Vector3(0, tag_height(), 0), Lettering.HALL, Color.WHITE)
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


## Platznummer und Belegung über dem Lagerplatz: 0 = aus, 1 = voll zu sehen.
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


## Leuchtstreifen, sobald es Licht in den Gassen gibt.
func strips() -> ArrayMesh:
	return null


func lamp_height() -> float:
	return 1.75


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
	var bar := MeshInstance3D.new()
	bar.mesh = strips()
	bar.layers = Layers.INDOOR
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamps.add_child(bar)
	for side: float in [-1.0, 1.0]:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0, lamp_height(), side * 1.35)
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
	Noises.play(self, &"brake", global_position + Vector3.UP * lamp_height())


## Kennzahl für das, was hier liegt: ändert sich mit jeder Palette und jeder Kiste.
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
	_bar_look.set_shader_parameter("count", colors.size())
	_bar_look.set_shader_parameter("size", Vector2(maxf(size.x, BARE if tag.text == "" else 1.5), BAR - 0.06))
	_bar_look.set_shader_parameter("drop", size.y / 2 + BAR / 2 - 0.06 - _lift)


func bar_colors() -> PackedColorArray:
	var goods := Goods.all().keys()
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


## Was hier liegt, eine Zeile je Ware.
func summary() -> String:
	var there := {}
	for pallet: Pallet in slots:
		if pallet:
			var contents := pallet.contents()
			for good: StringName in contents:
				there[good] = there.get(good, 0) + contents[good]
	var lines: PackedStringArray = []
	for good: StringName in Goods.all():
		if there.has(good):
			lines.append("%d× %s" % [there[good], Goods.title(good)])
	return "\n".join(lines) if lines else tr("leer")


## Wie weit eine Palette neben ihrem Platz steht: x = Meter von Mitte zu Mitte, y = Winkel. Zählt allein, wo sie selbst steht, nicht
## Gabel oder Fahrzeug. Mit dem Rücken nach vorn ist so gut wie richtig herum.
static func miss(slot: Transform3D, pallet: Transform3D) -> Vector2:
	var way := pallet.origin - slot.origin
	var angle := absf(wrapf(pallet.basis.get_euler().y - slot.basis.get_euler().y, -PI, PI))
	return Vector2(Vector2(way.x, way.z).length(), minf(angle, PI - angle))


static func is_precise(missed: float, askew: float) -> bool:
	return missed <= Balance.PRECISE and askew <= Balance.PRECISE_ANGLE


func slot_transform(index: int) -> Transform3D:
	var column := index % PER_LEVEL
	var local := Vector3((column - 1) * PLACE_STEP, levels()[index / PER_LEVEL], 0)
	return global_transform * Transform3D(Basis.IDENTITY, local)


## Nur die Stelle, gemerkt: Wege und freie Fächer fragen sie für jedes Fach der Halle.
func slot_spot(index: int) -> Vector3:
	if _spots.is_empty() or _spots_for != global_transform:
		_spots_for = global_transform
		_spots.clear()
		for i in PER_LEVEL * levels().size():
			_spots.append(slot_transform(i).origin)
	return _spots[index]


func put(pallet: Pallet, index: int) -> void:
	slots[index] = pallet
	pallet.rack = self
	pallet.rack_slot = index
	# Der Greifplatz bestimmt die Ware der Spalte; Reserve nur, solange dort noch keine feststeht.
	if not pallet.crates.is_empty() and (is_pick(index) or wares[index % PER_LEVEL] == &""):
		wares[index % PER_LEVEL] = pallet.crates[0]


# --- Greifplatz unten, Reserve oben -----------------------------------------------------------------


## So viele Ebenen von unten sind Greifplätze: Von dort nimmt man einzelne Kisten. Alles darüber ist Reserve
## und kommt nur als ganze Palette mit dem Stapler herunter.
func pick_levels() -> int:
	return levels().size()


## Alle Fächer davor sind Greifplätze, alle ab hier Reserve.
func first_reserve() -> int:
	if _first_reserve < 0:
		_first_reserve = pick_levels() * PER_LEVEL
	return _first_reserve


func is_pick(index: int) -> bool:
	return index < first_reserve()


func is_reserve(index: int) -> bool:
	return not is_pick(index)


## Reservepaletten über dem Greifplatz dieser Spalte, die unterste zuerst.
func reserve_above(column: int) -> Array[Pallet]:
	var result: Array[Pallet] = []
	for level in range(pick_levels(), levels().size()):
		if slots[level * PER_LEVEL + column]:
			result.append(slots[level * PER_LEVEL + column])
	return result


## Wie es um den Greifplatz dieser Spalte steht: &"" in Ordnung oder ohne Ware, &"knapp" unter Balance.REFILL_AT,
## &"leer" nichts mehr zu greifen.
func pick_state(column: int) -> StringName:
	var good := wares[column]
	if good == &"":
		return &""
	var pallet := slots[column]
	var there := pallet.crates.count(good) if pallet else 0
	if there == 0:
		# Steht inzwischen andere Ware dort, gilt deren Greifplatz.
		return &"leer" if pallet == null or pallet.crates.is_empty() else &""
	return &"knapp" if there <= Balance.REFILL_AT * Goods.per_pallet(good) else &""


## Zeigt am Boden des Greifplatzes, was fehlt: tints je Spalte, durchsichtig = nichts. Der Rahmen pulsiert.
func show_needs(tints: Array) -> void:
	if tints == _needs_shown:
		return
	_needs_shown = tints.duplicate()
	for column in PER_LEVEL:
		var tint: Color = tints[column]
		var mark := _need_marks[column]
		if tint.a <= 0.0:
			if mark:
				mark.hide()
			continue
		if mark == null:
			mark = MeshInstance3D.new()
			var quad := PlaneMesh.new()
			quad.size = Vector2(PLACE_STEP - 0.06, depth() - 0.06)
			mark.mesh = quad
			if _need_look == null:
				_need_look = load("res://assets/shaders/need_mark.gdshader")
			var look := ShaderMaterial.new()
			look.shader = _need_look
			mark.material_override = look
			mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mark.layers = Layers.INDOOR
			mark.position = Vector3((column - 1) * PLACE_STEP, 0.02, 0)
			mark.name = "Need%d" % column
			add_child(mark)
			_need_marks[column] = mark
		mark.show()
		(mark.material_override as ShaderMaterial).set_shader_parameter("tint", tint)


func is_empty() -> bool:
	return slots.all(func(pallet: Pallet) -> bool: return pallet == null)
