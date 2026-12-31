class_name Planner
extends Node3D
## Planung von oben: Lagerplätze (Regale und Bodenreihen) und Fahrzeuge platzieren, Lagerplätze versetzen und abreißen.

const GRID := 0.5
const ITEMS := {
	&"boden": {"name": "Bodenreihe", "price": FloorBlock.PRICE, "size": Vector3(2.86, 2.0, 1.2)},
	&"regal": {"name": "Palettenregal", "price": Rack.PRICE, "size": Vector3(2.86, 5.4, 1.2)},
	&"bt": {"name": "Ameise", "price": Balance.PALLET_JACK.price, "size": Vector3(0.9, 1.6, 2.6)},
	# middle: So weit liegt die Mitte hinter dem Ursprung des Fahrzeugs.
	&"langer_bt": {"name": "BT", "price": Balance.LONG_JACK.price, "size": Vector3(BtModel.HALF * 2.0 + 0.08, LongJack.HULL_TOP, 5.1), "middle": 1.4},
	&"lange_ameise": {"name": "Lange Ameise", "price": Balance.TWIN_JACK.price, "size": Vector3(0.94, 1.72, 4.4), "middle": 0.6},
	&"stapler": {"name": "Gabelstapler", "price": Balance.FORKLIFT.price, "size": Vector3(1.2, 2.0, 3.2)},
	# given: Das hat jeder von Anfang an, eine Kachel gibt es nicht.
	&"hand": {"given": true, "name": "Hand-Ameise", "price": Balance.HAND_JACK.price, "size": Vector3(0.8, 1.5, 2.1)},
}
## Wie die Lagerplätze in den Hinweisen heißen: einer, mit Artikel, und was im Weg steht.
const STORES := {
	&"boden": {"one": "Bodenreihe", "the": "die Bodenreihe", "there": "Hier ist eine Bodenreihe"},
	&"regal": {"one": "Regal", "the": "das Regal", "there": "Hier steht ein Regal"},
}
const GOOD := Color(0.2, 0.9, 0.4)
const BAD := Color(0.95, 0.16, 0.1)
## Abstand der Regale in einer Reihe und die Pause, in der beim Ziehen das nächste entsteht.
const ROW_STEP := Store.LENGTH + 0.08
const ROW_PAUSE := 0.07

## Name aus ITEMS, &"abriss" oder leer.
var tool := &""
## Wer vom Personal gerade unter der Maus ist und sich anspornen lässt.
var _helper: CrewMember
## Was sich noch zurücknehmen lässt, das Neueste zuletzt: {item, at, yaw, node, crate} für Gekauftes,
## {item = "abriss", at, yaw, number} für Abgerissenes, {item = "versetzt", node, from} für Umgestelltes. Gilt, bis man die Planung verlässt.
var _steps: Array[Dictionary] = []
## Die Reihe, die gerade mit gehaltener Maustaste entsteht: ihre Schritte, das erste Regal voran.
var _row: Array[Dictionary] = []
## Auf welcher Seite des ersten Regals sie wächst.
var _row_side := 1.0
var _row_wait := 0.0
## Das Regal, das ohne Werkzeug mit der Maus gepackt ist, und wo es gepackt wurde.
var _held: Store
var _held_at := Vector3.ZERO
## Erst wenn die Maus damit ein Stück gezogen hat, ist es ein Versetzen und kein Klick.
var _moving := false

var _yaw := 0.0
var _shown_yaw := 0.0
var _ghost := Node3D.new()
var _patterns := Node3D.new()
var _floor := MeshInstance3D.new()
var _hologram := ShaderMaterial.new()
var _marking := ShaderMaterial.new()
var _doom := ShaderMaterial.new()
## Regal unter der Maus, ohne Werkzeug.
var _glow := ShaderMaterial.new()
## Mauszeiger im Bild, INF = noch nichts gehört.
var _pointer := Vector2.INF
var _hovered: Store
var _look: Material
## Regal, das gerade eingefärbt ist: ein Klick risse es ab, oder die Maus zeigt darauf.
var _doomed: Store
## Neben der Vorschau: was der Kauf bringt, oder warum es hier nicht geht.
var _note: Label3D
var _note_card: ShaderMaterial
## Wo keine Regale stehen dürfen.
var _zones: Array[MeshInstance3D] = []
var _zones_shown := 0.0

@onready var _game: Game = get_parent()


func _ready() -> void:
	_ghost.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_ghost.visible = false
	add_child(_ghost)
	_patterns.visible = false
	add_child(_patterns)
	_hologram.shader = load("res://assets/shaders/hologram.gdshader")
	_hologram.set_shader_parameter("strength", 0.42)
	_doom.shader = _hologram.shader
	_doom.set_shader_parameter("tint", BAD)
	_glow.shader = _hologram.shader
	_glow.set_shader_parameter("tint", Color(0.3, 0.65, 1.0))
	_marking.shader = load("res://assets/shaders/placement.gdshader")
	_marking.set_shader_parameter("grid", GRID)
	var plane := PlaneMesh.new()
	plane.size = Vector2(10, 10)
	_floor.mesh = plane
	_floor.material_override = _marking
	_floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_floor.top_level = true
	_ghost.add_child(_floor)
	_note = Geo.sign_text(self, "", Vector3.ZERO, 0.85, Color.WHITE)
	_note.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_note.no_depth_test = true
	_note.outline_size = 30
	_note.outline_modulate = Color(0.04, 0.05, 0.08)
	_note.render_priority = 9
	_note.outline_render_priority = 8
	_note.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_note.visible = false
	_note_card = PlanMarks.card_behind(_note)
	_note_card.render_priority = 7
	_note_card.set_shader_parameter("dense", 0.93)
	for i in _kept_free().size():
		var zone := MeshInstance3D.new()
		zone.name = "Zone%d" % i
		zone.mesh = PlaneMesh.new()
		var look := ShaderMaterial.new()
		look.shader = load("res://assets/shaders/blocked.gdshader")
		zone.material_override = look
		zone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		zone.visible = false
		add_child(zone)
		_zones.append(zone)


func is_active() -> bool:
	return _game.player.rig.is_plan()


## Wen man gerade anspornen könnte, oder null.
func helper() -> CrewMember:
	return _helper if is_active() and is_instance_valid(_helper) else null


func select(item: StringName) -> void:
	tool = &"" if tool == item else item
	# Im Luftbild ist das Dach zu: zum Bauen wieder heran.
	var rig := _game.player.rig
	rig.zoom_target = minf(rig.zoom_target, 1.0)
	if ITEMS.has(tool):
		_dress_ghost(tool)


func _dress_ghost(item: StringName) -> void:
	for old in _ghost.get_children():
		if old != _floor:
			old.free()
	for part in model(item):
		part.material_overlay = _hologram
		part.position.z -= ITEMS[item].get("middle", 0.0)
		_ghost.add_child(part)
	var size: Vector3 = ITEMS[item].size
	_marking.set_shader_parameter("footprint", Vector2(size.x, size.z))
	_marking.set_shader_parameter("arrow", not STORES.has(item))


## Die Netze eines Dings aus ITEMS ohne alles, was daran lebt: für die Bauvorschau und die Knöpfe.
func model(item: StringName) -> Array[MeshInstance3D]:
	# Ein Fahrzeug zu bauen dauert rund 30 ms. Das Muster bleibt unsichtbar stehen und wird kopiert.
	var pattern := _patterns.get_node_or_null(NodePath(item))
	if pattern == null:
		pattern = Node3D.new()
		pattern.name = item
		_patterns.add_child(pattern)
		for part in _take_apart(item):
			pattern.add_child(part)
	var parts: Array[MeshInstance3D] = []
	for part: MeshInstance3D in pattern.get_children():
		parts.append(part.duplicate())
	return parts


func _take_apart(item: StringName) -> Array[MeshInstance3D]:
	var parts: Array[MeshInstance3D] = []
	if STORES.has(item):
		parts.append(_part(Rack.model() if item == &"regal" else FloorBlock.model(), Transform3D.IDENTITY))
		return parts
	# Fahrzeug nur kurz bauen und seine Netze übernehmen, damit nichts davon mitfährt.
	var vehicle := _new_vehicle(item)
	vehicle.process_mode = Node.PROCESS_MODE_DISABLED
	_ghost.add_child(vehicle)
	var back := vehicle.global_transform.affine_inverse()
	var shown := _ghost.visible
	_ghost.visible = true
	for source: MeshInstance3D in vehicle.find_children("*", "MeshInstance3D", true, false):
		if source.is_visible_in_tree() and source.name != &"Shade":
			var part := _part(source.mesh, back * source.global_transform)
			for i in source.mesh.get_surface_count():
				part.set_surface_override_material(i, source.get_active_material(i))
			parts.append(part)
	_ghost.visible = shown
	vehicle.free()
	return parts


## Alles, was die Planung einblendet, nebeneinander: damit es schon beim Start einmal gezeichnet wird.
func samples() -> Node3D:
	var result := Node3D.new()
	var x := -4.0
	for item: StringName in ITEMS:
		for overlay: Material in ([_hologram, _doom] if STORES.has(item) else [_hologram]):
			var holder := Node3D.new()
			holder.position.x = x
			x += 2.6
			result.add_child(holder)
			for part in model(item):
				part.material_overlay = overlay
				holder.add_child(part)
	var ground := MeshInstance3D.new()
	ground.mesh = _floor.mesh
	ground.material_override = _marking
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	result.add_child(ground)
	return result


func _part(mesh: Mesh, at: Transform3D) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.transform = at
	part.layers = Layers.INDOOR
	return part


func _new_vehicle(item: StringName) -> Vehicle:
	match item:
		&"hand":
			return HandJack.new()
		&"bt":
			return PalletJack.new()
		&"lange_ameise":
			return TwinJack.new()
		&"langer_bt":
			return LongJack.new()
	return Forklift.new()


func _process(delta: float) -> void:
	_show_zones(delta)
	_note.visible = false
	if not is_active():
		# Bis zum nächsten Mal steht die Maus womöglich woanders.
		_pointer = Vector2.INF
		tool = &""
		_steps.clear()
		_row.clear()
		_let_go()
		_ghost.visible = false
		_mark_doomed(null)
		return
	# Im Laden gehören die Tasten dem Laden; das gewählte Werkzeug bleibt.
	if _game.player.in_menu:
		_row.clear()
		_let_go()
		_ghost.visible = false
		_mark_doomed(null)
		return
	var rig := _game.player.rig
	if not Pad.active:
		rig.plan_yaw += Input.get_axis("rotate_right", "rotate_left") * 1.8 * delta
	var was_visible := _ghost.visible
	_ghost.visible = ITEMS.has(tool)
	if _ghost.visible:
		var at := snapped_position(mouse_on_floor())
		# Gleitet von Rasterpunkt zu Rasterpunkt; frisch gewählt oder weit weg springt sie hin.
		var glide := 1.0 - exp(-22.0 * delta)
		if not was_visible or _ghost.global_position.distance_to(at) > 6.0:
			glide = 1.0
		_shown_yaw = lerp_angle(_shown_yaw, _yaw, glide)
		_ghost.global_transform = Transform3D(Basis(Vector3.UP, _shown_yaw), _ghost.global_position.lerp(at, glide))
		_floor.global_transform = Transform3D(Basis.IDENTITY, _ghost.global_position + Vector3.UP * 0.03)
		var price: int = ITEMS[tool].price
		var trouble := problem(tool, at, _yaw)
		if trouble == "" and _game.money < price:
			trouble = tr("Es fehlen %s") % Ui.euro(price - _game.money)
		var tint := GOOD if trouble == "" else BAD
		# Auf dem eben Gebauten stört die Vorschau, bis die Maus weiterzieht.
		if trouble and _steps and _steps[-1].item == tool and at.distance_to(_steps[-1].at) < 0.6:
			_ghost.visible = false
		_note.visible = _ghost.visible
		_note.text = tr(trouble) if trouble else (tr("+%d Plätze") % places(tool) if STORES.has(tool) else Ui.euro(price))
		_note.modulate = Color(0.45, 0.95, 0.55) if trouble == "" else Color(1.0, 0.86, 0.82)
		if trouble == "" and STORES.has(tool):
			_advise(_note.text, tool, at, _yaw)
		_seat_note(_ghost.global_position)
		_hologram.set_shader_parameter("tint", tint)
		_marking.set_shader_parameter("tint", tint)
		_marking.set_shader_parameter("turn", _shown_yaw)
	if _row:
		_pull_row(mouse_on_floor(), delta)
	if _held:
		_show_move(delta)
		return
	var free := tool == &"" and get_viewport().gui_get_hovered_control() == null
	_helper = _game.crew.under(_mouse() if free else Vector2(-999, -999), rig.camera)
	if tool == &"" and rig.aerial() < 0.1:
		# In Augenhöhe der Regale gemessen, sonst träfe man von schräg oben das Regal dahinter.
		hover(rack_at(mouse_on_floor(2.0)) if free and _helper == null else null)
		if _hovered and not _game.progress.learned.has(&"versetzen"):
			_note.visible = true
			_note.text = tr("Ziehen versetzt %s") % tr(STORES[_hovered.kind()].the)
			_note.modulate = Color.WHITE
			_seat_note(_hovered.global_position)
	else:
		_mark_doomed(rack_at(mouse_on_floor()) if tool == &"abriss" else null)


## Höchstens zwei Zeilen, das Wichtigste zuerst: Eine Warnung steht über head, sonst folgt der eine Hinweis, der gerade am meisten zählt.
func _advise(head: String, item: StringName, at: Vector3, yaw: float, moved: Store = null) -> void:
	var tight := tight_for(item, at, yaw, moved)
	if tight != &"":
		# Nur ein Hinweis, gebaut werden darf trotzdem.
		_note.text = tr("Zu eng für den Gabelstapler" if tight == &"regal" else "Zu eng für die Ameise") + "\n" + head
		_note.modulate = Color(1.0, 0.85, 0.5)
		return
	var hint := _row_note(at, yaw, moved)
	_note.text = head + ("\n" + hint if hint else "")


## Was die Stelle für den Bonus der Regalreihen bedeutet. Ein einzelnes Regal ist noch keine Reihe.
func _row_note(at: Vector3, yaw: float, without: Store = null) -> String:
	var length := _game.rack_rows.length_with(at, yaw, without)
	if length % RackRows.GROUP == 0:
		return tr("Reihe voll: +%s Erlös") % RackRows.percent(1)
	if without == null and not _game.progress.learned.has(&"reihe"):
		return tr("Ziehen baut eine Reihe")
	return tr("Reihe %d von %d") % [length % RackRows.GROUP, RackRows.GROUP] if length % RackRows.GROUP > 1 else ""


## Zieht die Reihe bis unter die Maus: Regal für Regal hinzu oder wieder weg.
func _pull_row(to: Vector3, delta: float) -> void:
	if not STORES.has(tool) or not is_instance_valid(_row[0].node):
		_row.clear()
		return
	var first: Store = _row[0].node
	var along := first.to_local(to).x / ROW_STEP
	var wanted := absi(roundi(along)) if _row.size() == 1 or signf(along) == _row_side else 0
	_row_wait -= delta
	var trouble := ""
	if wanted > _row.size() - 1:
		if _row.size() == 1:
			_row_side = signf(along)
		var spot := first.to_global(Vector3(_row_side * _row.size() * ROW_STEP, 0, 0))
		trouble = problem(tool, spot, _row[0].yaw)
		if trouble == "" and _game.money < ITEMS[tool].price:
			trouble = "Das Geld ist alle"
		if trouble == "" and _row_wait <= 0.0 and place(tool, spot, _row[0].yaw, true):
			_row_wait = ROW_PAUSE
			_row.append(_steps[-1])
			# Alle Schritte einer Reihe tragen dasselbe Kennzeichen.
			for step in _row:
				step.row = first.get_instance_id()
			_game.progress.learned[&"reihe"] = 0.0
	elif wanted < _row.size() - 1 and _row_wait <= 0.0:
		_row_wait = ROW_PAUSE
		if (_row[-1].node as Store).is_empty() and _take_back(_row[-1], true):
			_steps.erase(_row.pop_back())
	if _row.size() == 1 and wanted == 0:
		return
	_ghost.visible = false
	_note.visible = true
	_note.text = "%s  ·  %s" % [Planner.count_of(tool, _row.size()), Ui.euro(_row.size() * ITEMS[tool].price)]
	if trouble:
		_note.text += "\n" + tr(trouble)
	_note.modulate = Color(1.0, 0.86, 0.82) if trouble else Color(0.45, 0.95, 0.55)
	_seat_note(first.to_global(Vector3(_row_side * (_row.size() - 1) * ROW_STEP, 0, 0)))


## Packt ein Regal mit allem, was darin liegt. at: Punkt unter der Maus in Greifhöhe.
func grab(rack: Store, at: Vector3) -> void:
	_held = rack
	_held_at = at
	_moving = false
	_yaw = rack.global_rotation.y
	_shown_yaw = _yaw


## Hängt gerade ein Regal am Zeiger?
func holds() -> bool:
	return _held != null


## Legt weg, was am Zeiger hängt. Gibt zurück, ob da etwas war.
func put_away() -> bool:
	var had := tool != &"" or holds()
	tool = &""
	_row.clear()
	_let_go()
	return had


func _let_go() -> void:
	_held = null
	_moving = false


## Wohin das gepackte Regal käme, wenn die Maus bei to ist.
func _move_target(to: Vector3) -> Vector3:
	return snapped_position(_held.global_position + to - _held_at)


func _show_move(delta: float) -> void:
	if not _held.is_in_group("stores"):
		_let_go()
		return
	var to := mouse_on_floor(2.0)
	if not _moving:
		if to.distance_to(_held_at) < 0.5:
			return
		_moving = true
		_dress_ghost(_held.kind())
		_ghost.global_position = _held.global_position
	var at := _move_target(to)
	var trouble := problem(_held.kind(), at, _yaw, _held)
	var glide := 1.0 - exp(-22.0 * delta)
	_shown_yaw = lerp_angle(_shown_yaw, _yaw, glide)
	_ghost.global_transform = Transform3D(Basis(Vector3.UP, _shown_yaw), _ghost.global_position.lerp(at, glide))
	_ghost.visible = true
	_floor.global_transform = Transform3D(Basis.IDENTITY, _ghost.global_position + Vector3.UP * 0.03)
	var tint := GOOD if trouble == "" else BAD
	_hologram.set_shader_parameter("tint", tint)
	_marking.set_shader_parameter("tint", tint)
	_marking.set_shader_parameter("turn", _shown_yaw)
	_note.visible = true
	_note.text = tr(trouble if trouble else "Hierher versetzen")
	_note.modulate = Color(0.45, 0.95, 0.55) if trouble == "" else Color(1.0, 0.86, 0.82)
	if trouble == "":
		_advise(_note.text, _held.kind(), at, _yaw, _held)
	_seat_note(_ghost.global_position)


## Setzt ein Regal samt Ware um. Das kostet nichts.
func move_rack(rack: Store, at: Vector3, yaw: float) -> bool:
	var trouble := problem(rack.kind(), at, yaw, rack)
	if trouble != "":
		_game.message.emit(trouble)
		return false
	var from := rack.global_transform
	_put_rack(rack, Transform3D(Basis(Vector3.UP, yaw), at))
	_steps.append({"item": &"versetzt", "node": rack, "from": from})
	_game.progress.learned[&"versetzen"] = 0.0
	return true


func _put_rack(rack: Store, to: Transform3D) -> void:
	var shift := to * rack.global_transform.affine_inverse()
	Dust.puff(_game, rack.global_position, Vector2(Store.LENGTH, rack.depth()), rack.global_rotation.y)
	rack.global_transform = to
	rack.reset_physics_interpolation()
	for pallet in rack.slots:
		if pallet:
			pallet.global_transform = shift * pallet.global_transform
			pallet.reset_physics_interpolation()
	_game.crew.find_new_ways()
	_mark_doomed(null)
	_settle(rack)
	Dust.puff(_game, to.origin, Vector2(Store.LENGTH, rack.depth()), to.basis.get_euler().y)
	Noises.play(_game, &"wood", to.origin, 2.0, 0.7)


## Ohne Werkzeug zeigt das Regal unter der Maus, was darin liegt.
func hover(rack: Store) -> void:
	_set_hovered(rack)
	_mark(rack, _glow)


func _set_hovered(rack: Store) -> void:
	if is_instance_valid(_hovered):
		_hovered.hovered = false
	_hovered = rack
	if rack:
		rack.hovered = true


func _mark_doomed(rack: Store) -> void:
	_set_hovered(null)
	_mark(rack, _doom)


func _mark(rack: Store, look: Material) -> void:
	if rack == _doomed and look == _look:
		return
	_look = look
	for each: Variant in [_doomed, rack]:
		if is_instance_valid(each):
			for part: MeshInstance3D in (each as Store).find_children("*", "MeshInstance3D", true, false):
				part.material_overlay = look if each == rack else null
	_doomed = rack


## Wo die Maus steht. Nachfragen bei Windows hält das Bild gelegentlich mehrere Millisekunden auf,
## darum merkt sich die Planung, was die Mausereignisse sagen.
func _mouse() -> Vector2:
	if not _pointer.is_finite():
		_pointer = get_viewport().get_mouse_position()
	return _pointer


func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_pointer = event.position
	# Hier und nicht unten: Losgelassen wird auch über einer Tafel.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_row.clear()
		if _held and _moving and get_viewport().gui_get_hovered_control() == null:
			var at := _move_target(mouse_on_floor(2.0))
			if at.distance_to(_held.global_position) > 0.05 or absf(angle_difference(_yaw, _held.global_rotation.y)) > 0.01:
				move_rack(_held, at, _yaw)
		_let_go()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_row.clear()
		_let_go()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_pointer = Vector2.INF


func _unhandled_input(event: InputEvent) -> void:
	if not is_active() or _game.player.in_menu:
		return
	if (event is InputEventKey and event.keycode == KEY_Z and event.is_command_or_control_pressed() and event.is_pressed() and not event.is_echo()) \
			or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_X and event.is_pressed()):
		undo()
		get_viewport().set_input_as_handled()
		return
	if tool == &"":
		# Rechtsklick auf jemanden vom Personal: nächste Aufgabe.
		if event is InputEventMouseButton and event.is_pressed() and event.button_index == MOUSE_BUTTON_RIGHT \
				and _game.staff.choose_next(_game.staff.person_under(_mouse(), _game.player.rig.camera)):
			get_viewport().set_input_as_handled()
			return
		if _helper and event is InputEventMouseButton and event.is_pressed() and event.button_index == MOUSE_BUTTON_LEFT:
			_game.crew.cheer(_helper)
			get_viewport().set_input_as_handled()
		elif _held:
			if event.is_action_pressed("turn_object"):
				_yaw = wrapf(_yaw + PI / 2, -PI, PI)
			elif event is InputEventMouseButton and event.is_pressed() and event.button_index == MOUSE_BUTTON_RIGHT:
				_let_go()
		elif is_instance_valid(_hovered) and event is InputEventMouseButton and event.is_pressed() and event.button_index == MOUSE_BUTTON_LEFT:
			grab(_hovered, mouse_on_floor(2.0))
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("turn_object"):
		_yaw = wrapf(_yaw + PI / 2, -PI, PI)
	elif event is InputEventMouseButton and event.is_pressed():
		if event.button_index == MOUSE_BUTTON_LEFT:
			if tool == &"abriss":
				demolish(mouse_on_floor())
			else:
				if place(tool, snapped_position(mouse_on_floor()), _yaw) and STORES.has(tool):
					_row = [_steps[-1]]
					_row_wait = ROW_PAUSE
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			tool = &""
			_row.clear()


func mouse_on_floor(height := 0.0) -> Vector3:
	var camera := get_viewport().get_camera_3d()
	var mouse := _mouse()
	var hit: Variant = Plane(Vector3.UP, height).intersects_ray(camera.project_ray_origin(mouse), camera.project_ray_normal(mouse))
	return hit if hit != null else Vector3(1000, 0, 0)


## Rastet ein; Lagerplätze docken bündig an ihre Nachbarn an.
func snapped_position(at: Vector3) -> Vector3:
	if STORES.has(tool) or _held:
		for rack: Store in get_tree().get_nodes_in_group("stores"):
			if rack == _held or absf(angle_difference(rack.global_rotation.y, _yaw)) > 0.01:
				continue
			for side: float in [-1.0, 1.0]:
				var spot := rack.to_global(Vector3(side * ROW_STEP, 0, 0))
				if spot.distance_to(at) < 0.8:
					return spot
	return Vector3(snappedf(at.x, GRID), 0, snappedf(at.z, GRID))


func can_place(item: StringName, at: Vector3, yaw: float) -> bool:
	return problem(item, at, yaw) == ""


## [Fläche, was sie frei hält]: Hier stehen keine Regale.
func _kept_free() -> Array[Array]:
	var stack := Rect2(Hall.EMPTY_STACK.x - 1.0, Hall.EMPTY_STACK.z - 0.9, 2.0, 1.8)
	var result: Array[Array] = [[Hall.INBOUND_AREA, "Wareneingang freihalten"], [stack, "Leere Paletten freihalten"], [Hall.CLEANING_AREA, "Reinigungsplatz freihalten"],
			[Hall.WAYS[0], "Fahrweg freihalten"], [Hall.WAYS[1], "Fahrweg freihalten"], [Areas.STAGING, "Bereitstellplatz freihalten"], [Areas.SHIPPING, "Versandplatz freihalten"], [Areas.TURNING, "Wendeplatz freihalten"],
			[Areas.CHARGING, "Ladestation freihalten"], [Areas.WASTE, "Müllplatz freihalten"],
			[Rect2(Hall.EAST - 2.0, Hall.EAST_DOOR - Hall.EAST_OPENING.x / 2 - 2.0, 2.0, Hall.EAST_OPENING.x + 4.0), "Eingang freihalten"],
			[Hall.BOSS_OFFICE, "Platz für das Chefbüro"]]
	for hold in Areas.HOLDS:
		result.append([Areas.hold_area(hold), "Halteplatz freihalten"])
	if _game.hall and _game.hall.has_aside:
		result.append([Hall.ASIDE_AREA, "Leere Paletten freihalten"])
	if _game.hall and _game.hall.cool_room:
		result.append([Rect2(CoolRoom.DOOR.x - 2.5, CoolRoom.DOOR.z - 3.0, 5.0, 6.0), "Rolltor freihalten"])
		for wall in CoolRoom.walls():
			result.append([wall, "Hier steht die Wand der Kühle"])
	for lane in Hall.EXPRESS_LANE + 1:
		result.append([Hall.outbound_lane(lane), "Ladebahn freihalten"])
	return result


func _show_zones(delta: float) -> void:
	var wanted := is_active() and (STORES.has(tool) or _moving) and not _game.player.in_menu
	_zones_shown = move_toward(_zones_shown, float(wanted), delta * 5.0)
	var areas := _kept_free()
	for i in _zones.size():
		var zone := _zones[i]
		zone.visible = _zones_shown > 0.0
		if not zone.visible:
			continue
		var area: Rect2 = (areas[i][0] as Rect2).intersection(Hall.room_rect())
		(zone.mesh as PlaneMesh).size = area.size
		zone.global_position = Vector3(area.get_center().x, 0.035, area.get_center().y)
		var look := zone.material_override as ShaderMaterial
		look.set_shader_parameter("size", area.size)
		look.set_shader_parameter("strength", _zones_shown)


## Der nächste freie Platz, möglichst mit Gang davor. Ist alles voll, bleibt es bei at.
func nearest_free(item: StringName, at: Vector3, yaw: float, taken: Array[Vector2] = []) -> Vector3:
	var area := Hall.room_rect()
	var size := (Basis(Vector3.UP, yaw) * Vector3(Store.LENGTH, 0, 1.2)).abs() + Vector3(1.6, 0, 1.6)
	var spots: Array[Vector3] = []
	for x in range(ceili(area.position.x), floori(area.end.x) + 1):
		for z in range(ceili(area.position.y), floori(area.end.y) + 1):
			spots.append(Vector3(x, at.y, z))
	spots.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(at) < b.distance_squared_to(at))
	var tight := at
	for spot in spots:
		var needs := Rect2(spot.x - size.x / 2, spot.z - size.z / 2, size.x, size.z)
		if problem(item, spot, yaw) != "" or taken.any(func(other: Vector2) -> bool: return needs.has_point(other)):
			continue
		if tight_for(item, spot, yaw) == &"":
			return spot
		if tight == at:
			tight = spot
	return tight


## Der nächste Ort in der Halle, an dem weder ein Lagerplatz noch etwas aus taken steht.
func clear_spot(at: Vector3, taken: Array[Vector2]) -> Vector3:
	const GAP := 1.7
	var area := Hall.room_rect().grow(-1.2)
	var walls: Array[Rect2] = Hall.KEPT_CLEAR.duplicate()
	walls.append(Areas.TURNING)
	for store: Store in get_tree().get_nodes_in_group("stores"):
		walls.append(area_of(store))
	var best := Vector3(Hall.MIDDLE, 0, 16.0)
	var nearest := INF
	for x in range(ceili(area.position.x), floori(area.end.x) + 1):
		for z in range(ceili(area.position.y), floori(area.end.y) + 1):
			var spot := Vector2(x, z)
			var way := spot.distance_squared_to(Vector2(at.x, at.z))
			if way >= nearest or Hall.WAYS.any(func(free: Rect2) -> bool: return free.has_point(spot)) or walls.any(func(wall: Rect2) -> bool: return wall.grow(1.0).has_point(spot)) \
					or Hall.at_column(x, z, 1.3) \
					or taken.any(func(other: Vector2) -> bool: return other.distance_to(spot) < GAP):
				continue
			best = Vector3(x, 0, z)
			nearest = way
	return best


## Warum hier nichts stehen kann, oder leer. moved: Regal, das hierher soll und sich nicht selbst im Weg ist.
func problem(item: StringName, at: Vector3, yaw: float, moved: Store = null) -> String:
	var size: Vector3 = ITEMS[item].size
	var sideways := absf(sin(yaw)) > 0.5
	var flat := Vector2(size.z, size.x) if sideways else Vector2(size.x, size.z)
	var footprint := Rect2(Vector2(at.x, at.z) - flat / 2, flat)
	if not Hall.room_rect().encloses(footprint):
		return "Nur in der Halle"
	if not _game.hall.is_open(footprint):
		return "Noch nicht freigeschaltet"
	if STORES.has(item):
		for kept in _kept_free():
			if (kept[0] as Rect2).intersects(footprint):
				return kept[1]
	# Eine leere Bodenreihe ist kein Hindernis zum Anstoßen, hier zählt ihre Fläche.
	for store: Store in get_tree().get_nodes_in_group("stores"):
		if store != moved and area_of(store).grow(-0.05).intersects(footprint):
			return STORES[store.kind()].there
	var shape := BoxShape3D.new()
	shape.size = size - Vector3(0.0, 0.2, 0.0)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis(Vector3.UP, yaw), at + Vector3.UP * (size.y / 2 + 0.1))
	query.collision_mask = Layers.SOLID | Layers.PLAYER
	if moved:
		var own: Array[RID] = [moved.get_rid()]
		for pallet in moved.slots:
			if pallet:
				own.append(pallet.get_rid())
		query.exclude = own
	var hits := get_world_3d().direct_space_state.intersect_shape(query, 1)
	if hits.is_empty():
		return ""
	var there: Object = hits[0].collider
	if there is Vehicle:
		return "Hier steht ein Fahrzeug"
	if there is Pallet:
		return "Hier steht Ware"
	if there is Player:
		return "Hier stehst du"
	return "Hier steht etwas im Weg"


## Lagerart, an deren Fächer man danach nicht mehr mit Palette kommt, hier oder beim Nachbarn. Sonst leer.
func tight_for(item: StringName, at: Vector3, yaw: float, moved: Store = null) -> StringName:
	var size: Vector3 = ITEMS[item].size
	var sideways := absf(sin(yaw)) > 0.5
	var flat := Vector2(size.z, size.x) if sideways else Vector2(size.x, size.z)
	var area := Rect2(Vector2(at.x, at.z) - flat / 2, flat)
	var others: Array[Rect2] = []
	var stores := get_tree().get_nodes_in_group("stores").filter(func(store: Store) -> bool: return store != moved)
	for store: Store in stores:
		others.append(area_of(store))
	if _aisle(area, sideways, others) < _needs(item):
		return item
	for i in stores.size():
		var store: Store = stores[i]
		var across := absf(sin(store.global_rotation.y)) > 0.5
		var rest := others.duplicate()
		rest.remove_at(i)
		# Was vorher schon zu eng war, liegt nicht an diesem Bau.
		if _aisle(others[i], across, rest) >= _needs(store.kind()) and _aisle(others[i], across, rest + ([area] as Array[Rect2])) < _needs(store.kind()):
			return store.kind()
	return &""


static func _needs(kind: StringName) -> float:
	# Die Gassen sind genau so breit, ein Hauch Rechenungenauigkeit zählt nicht.
	return Areas.AISLE_GAP - 0.01 if kind == &"regal" else Balance.JACK_AISLE


## Freie Breite vor der besseren der beiden Längsseiten: Eine reicht, Fächer gehen von vorn und hinten.
func _aisle(area: Rect2, sideways: bool, others: Array[Rect2]) -> float:
	var hall := Hall.room_rect()
	var before := area.position.x - hall.position.x if sideways else area.position.y - hall.position.y
	var behind := hall.end.x - area.end.x if sideways else hall.end.y - area.end.y
	for other in others:
		var shared := minf(area.end.y, other.end.y) - maxf(area.position.y, other.position.y) if sideways \
				else minf(area.end.x, other.end.x) - maxf(area.position.x, other.position.x)
		if shared < 0.3:
			continue
		var ahead := area.position.x - other.end.x if sideways else area.position.y - other.end.y
		var back := other.position.x - area.end.x if sideways else other.position.y - area.end.y
		if ahead > -0.1:
			before = minf(before, ahead)
		elif back > -0.1:
			behind = minf(behind, back)
	return maxf(before, behind)


## Bleibt vor und hinter einer liegenden Bodenreihe an dieser Stelle ein Gang zu jedem Regal?
func has_aisle(at: Vector3) -> bool:
	var reach := Vector2(Store.LENGTH, FloorBlock.DEPTH + 2.0 * (Balance.FLOOR_AISLE - 1.4))
	var area := Rect2(Vector2(at.x, at.z) - reach / 2, reach)
	return get_tree().get_nodes_in_group("racks").all(func(rack: Rack) -> bool: return not area_of(rack).intersects(area))


static func area_of(store: Store) -> Rect2:
	var flat := Vector2(Store.LENGTH, store.depth())
	if absf(sin(store.global_rotation.y)) > 0.5:
		flat = Vector2(flat.y, flat.x)
	return Rect2(Vector2(store.global_position.x, store.global_position.z) - flat / 2, flat)


## „3 Regale“, „1 Bodenreihe“
static func count_of(kind: StringName, count: int) -> String:
	return Words.many("%d Regal", "%d Regale", count) % count if kind == &"regal" else Words.many("%d Bodenreihe", "%d Bodenreihen", count) % count


## So viele Palettenplätze bringt ein Lagerplatz dieser Art.
static func places(item: StringName) -> int:
	return (Rack.LEVELS.size() if item == &"regal" else 1) * Store.PER_LEVEL


## quiet: ohne schwebenden Betrag, weil ein Schild schon die Summe nennt.
func place(item: StringName, at: Vector3, yaw: float, quiet := false) -> bool:
	var trouble := problem(item, at, yaw)
	if trouble != "":
		_game.message.emit(trouble)
		return false
	if not _game.pay(ITEMS[item].price):
		return false
	var step := {"item": item, "at": at, "yaw": yaw}
	match item:
		&"regal", &"boden":
			var rack := _game.add_store(item, at, yaw, 0)
			step.node = rack
			_settle(rack)
			rack.assemble()
			Dust.puff(_game, at, Vector2(Store.LENGTH, rack.depth()), yaw)
		_:
			step.node = _game.add_vehicle(_new_vehicle(item), at - Vector3(0, 0, ITEMS[item].get("middle", 0.0)).rotated(Vector3.UP, yaw), yaw)
			var crate := ShippingCrate.new(step.node, ITEMS[item].size)
			step.crate = crate
			crate.position = at
			crate.rotation.y = yaw
			_game.add_child(crate)
	_steps.append(step)
	if not quiet:
		_game.show_amount(-ITEMS[item].price, at)
	return true


func can_undo() -> bool:
	return not _steps.is_empty()


## Nimmt den letzten Kauf zum vollen Preis zurück, eine gezogene Reihe auf einmal, oder stellt das zuletzt
## abgerissene Regal wieder hin.
func undo() -> bool:
	_row.clear()
	_let_go()
	if _steps.is_empty():
		_game.message.emit("Nichts rückgängig zu machen")
		return false
	var step: Dictionary = _steps.back()
	if step.item == &"abriss":
		if not _rebuild(step):
			return false
	elif step.item == &"versetzt" and is_instance_valid(step.node):
		var from: Transform3D = step.from
		if problem((step.node as Store).kind(), from.origin, from.basis.get_euler().y, step.node) != "":
			_game.message.emit("Dort steht jetzt etwas anderes")
			return false
		_put_rack(step.node, from)
		_game.message.emit(tr("%s steht wieder am alten Platz") % tr(STORES[(step.node as Store).kind()].one))
	elif not is_instance_valid(step.node):
		_steps.pop_back()
		return undo()
	elif step.has("row"):
		return _undo_row(step.row)
	elif not _take_back(step):
		return false
	_steps.pop_back()
	return true


func _undo_row(row: int) -> bool:
	var count := 0
	var at := Vector3.ZERO
	var blocked := false
	var kind: StringName = _steps.back().item
	var price: int = ITEMS[kind].price
	while _steps and _steps.back().get("row", 0) == row and not blocked:
		blocked = not _take_back(_steps.back(), true)
		if not blocked:
			at += _steps.pop_back().at
			count += 1
	if count == 0:
		return false
	_game.show_amount(count * price, at / count)
	if blocked:
		# Warum der Rest bleibt, steht schon da.
		return true
	_game.message.emit(tr("%s zurückgenommen: +%s") % [tr(STORES[kind].one) if count == 1 else Planner.count_of(kind, count), Ui.euro(count * price)])
	return true


func _take_back(step: Dictionary, quiet := false) -> bool:
	var price: int = ITEMS[step.item].price
	var size: Vector3 = ITEMS[step.item].size
	if STORES.has(step.item):
		var rack: Store = step.node
		if not rack.is_empty():
			_game.message.emit(tr("Hier liegt schon Ware, %s bleibt") % tr(STORES[step.item].the))
			return false
		if rack.number() == Store.counters[step.item]:
			Store.counters[step.item] -= 1
		rack.dismantle()
	else:
		var vehicle: Vehicle = step.node
		if vehicle.load_pallet:
			_game.message.emit("Das Fahrzeug ist beladen, es bleibt hier")
			return false
		if is_instance_valid(step.crate):
			step.crate.queue_free()
		vehicle.remove_from_group("vehicles")
		vehicle.queue_free()
	Dust.puff(_game, step.at, Vector2(size.x, size.z), step.yaw)
	_game.money += price
	if not quiet:
		_game.show_amount(price, step.at)
		_game.message.emit(tr("%s zurückgenommen: +%s") % [tr(ITEMS[step.item].name), Ui.euro(price)])
	return true


func _rebuild(step: Dictionary) -> bool:
	if not can_place(step.kind, step.at, step.yaw):
		_game.message.emit("Dort steht jetzt etwas anderes")
		return false
	var back: int = ITEMS[step.kind].price / 2
	if not _game.pay(back):
		return false
	# Der Lagerplatz bekommt seine alte Nummer wieder.
	var last: int = Store.counters[step.kind]
	Store.counters[step.kind] = step.number - 1
	var rack := _game.add_store(step.kind, step.at, step.yaw, step.use)
	Store.counters[step.kind] = last
	_settle(rack)
	rack.assemble()
	_game.show_amount(-back, step.at)
	_game.message.emit(tr("%s steht wieder") % tr(STORES[step.kind].one))
	return true


## Frisch Gebautes leuchtet kurz auf.
func _settle(built: Node3D) -> void:
	var glow := ShaderMaterial.new()
	glow.shader = _hologram.shader
	glow.set_shader_parameter("tint", GOOD)
	var tween := built.create_tween().set_parallel()
	tween.tween_method(func(fade: float) -> void: glow.set_shader_parameter("fade", fade), 1.0, 0.0, 0.55)
	for part: MeshInstance3D in built.find_children("*", "MeshInstance3D", true, false):
		if part.name != &"Shade":
			part.material_overlay = glow
	# Erst am Ende nachsehen, was noch da ist: Eine Palette kann inzwischen weg sein.
	tween.tween_callback(func() -> void:
		for part: MeshInstance3D in built.find_children("*", "MeshInstance3D", true, false):
			if part.material_overlay == glow:
				part.material_overlay = null).set_delay(0.56)


func rack_at(at: Vector3) -> Store:
	for rack: Store in get_tree().get_nodes_in_group("stores"):
		var local := rack.to_local(at)
		if absf(local.x) <= Store.LENGTH / 2 and absf(local.z) <= 0.7:
			return rack
	return null


## Merkt sich ein Regal, das gleich abgerissen wird. War es eben erst gekauft, gilt der Kauf
## damit als erledigt: Sonst gäbe es den vollen Preis nach dem halben noch einmal.
func _forget(rack: Store) -> void:
	_steps = _steps.filter(func(step: Dictionary) -> bool: return step.get("node") != rack)
	_steps.append({"item": &"abriss", "kind": rack.kind(), "at": rack.position, "yaw": rack.rotation.y, "number": rack.number(), "use": rack.wear()})


func demolish(at: Vector3) -> bool:
	var rack := rack_at(at)
	if rack == null:
		return false
	if not rack.is_empty():
		_game.message.emit(tr("Erst %s leer räumen") % tr(STORES[rack.kind()].the))
		return false
	_forget(rack)
	rack.dismantle()
	Dust.puff(_game, rack.position, Vector2(Store.LENGTH, rack.depth()), rack.rotation.y)
	var back: int = ITEMS[rack.kind()].price / 2
	_game.show_amount(back, rack.position)
	_game.money += back
	_game.message.emit(tr("%s verkauft: +%s") % [tr(STORES[rack.kind()].one), Ui.euro(back)])
	return true


## Karte hinter dem Hinweis, sonst läuft er in die Schilder der Regale darunter.
## Im Bild unter at, egal wie die Karte gedreht ist. Läge das hinter der Leiste, steht es darüber.
func _seat_note(at: Vector3) -> void:
	var camera := _game.player.rig.camera
	_note.global_position = at - camera.global_basis.y * 2.3
	var bar := get_tree().get_first_node_in_group("plan_bar") as PlanBar
	if bar and Crew.tag_rect(_note, camera).end.y > bar.get_global_rect().position.y - Ui.GAP - bar.strip.size.y:
		_note.global_position = at + camera.global_basis.y * 5.8
	_fit_note()


func _fit_note() -> void:
	_note_card.set_shader_parameter("size", Crew.tag_size(_note) + Vector2(0.8, 0.4))
	_note_card.set_shader_parameter("tint", _note.modulate)
