class_name PlanSigns
extends Node3D
## In der Planung: Vorschläge der Gäste als Umriss in ihrer Farbe, mit Name und Preis. Zeigt der Host darauf, stehen die Tasten dabei.

const LIFT := 2.3

var _game: Game
## Nummer -> Umriss
var _shown := {}
## Bis zu dieser Nummer hat der Host alles schon einmal im Bild gehabt.
var _seen := 0


func _init(game: Game) -> void:
	_game = game
	name = "PlanSigns"


func _process(_delta: float) -> void:
	var planning := _game.player.rig.is_plan()
	visible = planning
	var plans: Dictionary = NetSession.current.plans.plans if NetSession.current else {}
	for nr: int in _shown.keys():
		if not plans.has(nr):
			_shown[nr].queue_free()
			_shown.erase(nr)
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
		var note: Label3D = _shown[nr].get_node("Note")
		var text := _text(plans[nr], nr == pointed)
		if note.text != text:
			note.text = text
		note.global_position = _shown[nr].global_position - _game.player.rig.camera.global_basis.y * LIFT


func _text(plan: Array, pointed: bool) -> String:
	var net := NetSession.current
	var text := "%s · %s" % [net.people.get(plan[0], ""), net.plans.title(plan)]
	if plan[1] == PlansTogether.BUILD:
		text += " · " + Ui.euro(Planner.ITEMS[plan[2]].price)
	if pointed and net.hosts:
		text += "\n" + tr("A: ja · B: nein" if Pad.active else "Klick: ja · Rechtsklick: nein")
	elif pointed and plan[0] == net.me:
		text += "\n" + tr("B: zurücknehmen" if Pad.active else "Rechtsklick: zurücknehmen")
	return text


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
	var note := Geo.sign_text(made, "", Vector3.ZERO, 0.85, color.lerp(Color.WHITE, 0.55))
	note.name = "Note"
	note.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	note.no_depth_test = true
	note.outline_size = 30
	note.outline_modulate = Color(0.04, 0.05, 0.08)
	note.render_priority = 9
	note.outline_render_priority = 8
	note.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return made
