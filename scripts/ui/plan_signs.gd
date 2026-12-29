class_name PlanSigns
extends Node3D
## In der Planung: Vorschläge der Gäste als Umriss in ihrer Farbe, dazu ein Schild mit Name und Preis. Das Schild bleibt immer im
## freien Teil des Bildes, ein Strich führt zur Stelle. Zeigt der Host auf eins von beiden, stehen die Tasten dabei.

## So weit (Pixel) steht das Schild über der Stelle.
const LIFT := 96.0
## Hier drin bleibt es, neben den Tafeln: Abstand links, oben, rechts, unten.
const FREE := [330.0, 74.0, 330.0, 236.0]
const FLOOR := 0.35

var _game: Game
## Nummer -> Umriss
var _shown := {}
## Nummer -> Schild
var _signs := {}
## Unter den Tafeln des Hud.
var _layer := CanvasLayer.new()
var _root := Control.new()
## Bis zu dieser Nummer hat der Host alles schon einmal im Bild gehabt.
var _seen := 0


class Sign extends PanelContainer:
	var tint := Color.WHITE
	var spot := Vector2.ZERO
	var who: Label
	var what: Label
	var keys: Label

	func _init(peer: int) -> void:
		tint = PlayerLook.of(peer).vest
		mouse_filter = MOUSE_FILTER_IGNORE
		add_theme_stylebox_override("panel", Ui.box(tint.darkened(0.55), Ui.RADIUS_SMALL, 9, tint.lerp(Color.WHITE, 0.45), 2))
		var lines := VBoxContainer.new()
		lines.mouse_filter = MOUSE_FILTER_IGNORE
		lines.add_theme_constant_override("separation", 1)
		add_child(lines)
		who = _line(lines, Ui.SMALL)
		what = _line(lines, Ui.BODY)
		keys = _line(lines, Ui.SMALL)

	func _line(lines: Control, size: int) -> Label:
		var label := Ui.label(lines, size, Color.WHITE, Ui.BOLD)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		return label


func _init(game: Game) -> void:
	_game = game
	name = "PlanSigns"
	_layer.layer = 0
	add_child(_layer)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = Ui.theme()
	_root.draw.connect(_draw_lines)
	_layer.add_child(_root)


## Der Vorschlag, auf dessen Schild die Maus steht, sonst 0.
func under(mouse: Vector2) -> int:
	for nr: int in _signs:
		if _layer.visible and _signs[nr].visible and (_signs[nr] as Sign).get_global_rect().has_point(mouse):
			return nr
	return 0


func _process(_delta: float) -> void:
	var planning := _game.player.rig.is_plan()
	visible = planning
	_layer.visible = planning
	var plans: Dictionary = NetSession.current.plans.plans if NetSession.current else {}
	for nr: int in _shown.keys():
		if not plans.has(nr):
			_shown[nr].queue_free()
			_shown.erase(nr)
			_signs[nr].queue_free()
			_signs.erase(nr)
	_root.queue_redraw()
	if not planning or plans.is_empty():
		return
	var planner: Planner = _game.get_node("Planner")
	var pointed := planner.pointed_plan()
	var newest: int = plans.keys().max()
	if newest > _seen and NetSession.current.hosts and not planner.holds():
		# Ein neuer Vorschlag liegt oft außerhalb des Bildes.
		_seen = newest
		_game.look_at_spot(plans[newest][3])
	for nr: int in plans:
		if not _shown.has(nr):
			_shown[nr] = _build(planner, plans[nr])
			_signs[nr] = Sign.new(plans[nr][0])
			_root.add_child(_signs[nr])
		_write(_signs[nr], plans[nr], nr == pointed)
		_place(_signs[nr], plans[nr][3])


func _write(it: Sign, plan: Array, pointed: bool) -> void:
	var net := NetSession.current
	it.who.text = net.people.get(plan[0], "")
	it.what.text = net.plans.title(plan)
	if plan[1] == PlansTogether.BUILD:
		it.what.text += "  " + Ui.euro(Planner.ITEMS[plan[2]].price)
	it.keys.text = ""
	if pointed and net.hosts:
		it.keys.text = tr("A: ja · B: nein" if Pad.active else "Klick: ja · Rechtsklick: nein")
	elif pointed and plan[0] == net.me:
		it.keys.text = tr("B: zurücknehmen" if Pad.active else "Rechtsklick: zurücknehmen")
	it.keys.visible = it.keys.text != ""
	it.z_index = int(pointed)


func _place(it: Sign, at: Vector3) -> void:
	var camera := _game.player.rig.camera
	it.visible = not camera.is_position_behind(at)
	if not it.visible:
		return
	it.reset_size()
	var space := _root.size
	it.spot = camera.unproject_position(at) * space / _game.get_viewport().get_visible_rect().size
	var free := Rect2(FREE[0], FREE[1], space.x - FREE[0] - FREE[2], space.y - FREE[1] - FREE[3])
	var to := it.spot - Vector2(it.size.x / 2, it.size.y + LIFT)
	it.position = to.clamp(free.position, (free.end - it.size).max(free.position)).round()


func _draw_lines() -> void:
	for it: Sign in _signs.values():
		if not it.visible or it.is_queued_for_deletion():
			continue
		var from := Vector2(it.position.x + it.size.x / 2, it.position.y + it.size.y / 2)
		_root.draw_line(from, it.spot, Color(0.03, 0.04, 0.07, 0.8), 6.0, true)
		_root.draw_line(from, it.spot, it.tint.lerp(Color.WHITE, 0.45), 2.5, true)
		_root.draw_circle(it.spot, 5.0, it.tint.lerp(Color.WHITE, 0.45), true, -1.0, true)


func _build(planner: Planner, plan: Array) -> Node3D:
	var made := Node3D.new()
	add_child(made)
	made.position = plan[3]
	made.rotation.y = plan[4]
	var color: Color = PlayerLook.of(plan[0]).vest
	var look := ShaderMaterial.new()
	look.shader = load("res://assets/shaders/hologram.gdshader")
	look.set_shader_parameter("strength", 0.42)
	look.set_shader_parameter("tint", Planner.BAD if plan[1] == PlansTogether.DEMOLISH else color)
	for part in planner.model(plan[2]):
		part.material_overlay = look
		part.position.z -= Planner.ITEMS[plan[2]].get("middle", 0.0)
		made.add_child(part)
	# Eine Fläche darunter hebt ihn von Regalen und Bodenlinien ab.
	var size: Vector3 = Planner.ITEMS[plan[2]].size
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(size.x, size.z) + Vector2.ONE * FLOOR
	ground.mesh = plane
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_color = Color((Planner.BAD if plan[1] == PlansTogether.DEMOLISH else color).lerp(Color.WHITE, 0.25), 0.75)
	ground.material_override = paint
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground.position.y = 0.03
	made.add_child(ground)
	return made
