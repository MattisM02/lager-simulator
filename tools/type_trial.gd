extends "res://tools/ui_scenes.gd"
## Zeigt echte Spielbilder mit probeweise getauschter Schrift. Am Spiel ändert sich nichts.
##   godot --path . --audio-driver Dummy --screen 1 -s res://tools/type_trial.gd -- <Ordner> <heute|a|b|c> [en]
## Die Schriften liegen in entwuerfe/typografie/schriften, nicht im Spiel.

const FOLDER := "res://entwuerfe/typografie/schriften/"
## Je Rolle: Datei, Strichstärke (nur bei Schriften mit Regler) und Versalhöhe.
## text und strong: Oberfläche. number: Beträge und Zahlen. title: Überschriften ab 26.
## sign: Wände, Böden, Regale. screen: Bildschirme an Fahrzeugen.
const LOOKS := {
	"a": {
		"text": ["Asap[wdth,wght].ttf", 500, 0.7], "strong": ["Asap[wdth,wght].ttf", 700, 0.7],
		"title": ["Barlow-Black.ttf", 0, 0.7], "sign": ["BarlowSemiCondensed-Bold.ttf", 0, 0.7],
		"screen": ["Asap[wdth,wght].ttf", 600, 0.7],
	},
	"b": {
		"text": ["AtkinsonHyperlegibleNext[wght].ttf", 500, 0.67], "strong": ["AtkinsonHyperlegibleNext[wght].ttf", 800, 0.67],
		"title": ["Bungee-Regular.ttf", 0, 0.72], "sign": ["Bungee-Regular.ttf", 0, 0.72],
		"screen": ["AtkinsonHyperlegibleNext[wght].ttf", 700, 0.67],
	},
	"c": {
		"text": ["Chivo[wght].ttf", 500, 0.69], "strong": ["ChivoMono[wght].ttf", 700, 0.69],
		"title": ["SairaStencilOne-Regular.ttf", 0, 0.69], "sign": ["SairaStencilOne-Regular.ttf", 0, 0.69],
		"screen": ["ChivoMono[wght].ttf", 600, 0.69],
	},
}
## Titelbild ohne das Vorwärmen, es bleibt stehen.
class Front extends Curtain:
	var title: Font

	func _warm_up(back: Control) -> void:
		_loading.hide()
		if title:
			_place.add_theme_font_override("font", title)
		back.add_child(TitleMenu.new(_game, true))


var _look := {}
var _plain: Font
var _shrunk := {}


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	_plain = ThemeDB.fallback_font
	if LOOKS.has(args[1]):
		_dress(LOOKS[args[1]])
	create_timer(200.0).timeout.connect(quit.bind(1))
	_folder = args[0]
	Settings.change(&"sprache", 1 if "en" in args else 0)
	DirAccess.make_dir_recursive_absolute(_folder)
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_player = _game.get_node("Player")
	_player.capture_mouse = false
	root.add_child(_game)
	_hud = _game.get_node("Hud")
	_game.choose_quality(0)
	await _wait(3.0)
	_sizes()
	# Gleiche Aufträge in jedem Lauf, sonst vergleicht man Inhalte statt Schriften.
	_game.rng.seed = 7
	var orders: Array[Order] = [Order.random(1, _game.rng), Order.random(2, _game.rng)]
	_game.orders.assign(orders)
	_player.global_position = Vector3(-14, 0, -2.5)
	_player.rig.yaw = 0.0
	_player.rig.pitch = 0.1
	await _wait(2.0)
	await _shot("hud")
	_game.money = 5000
	_game.progress.level = 5
	await _plan("plan")
	await _shop("b_laden_neu")
	_player.rig.toggle_plan()
	await _wait(2.0)
	await _pause()
	await _vehicles()
	_hud.visible = false
	var front := Front.new()
	front.title = _look.get("title")
	_game.add_child(front)
	await _wait(1.0)
	await _shot("titel")
	front.free()
	var lift: Vehicle = get_nodes_in_group("vehicles")[1]
	lift.grab(Pallet.create(&"gurken", 20))
	await _wait(0.5)
	var eye := Camera3D.new()
	root.add_child(eye)
	eye.make_current()
	for label: Label3D in root.find_children("*", "Label3D", true, false):
		if label.text == "HALLE 09" and label.is_inside_tree():
			eye.global_transform = label.global_transform * Transform3D(Basis.IDENTITY, Vector3(2.5, -0.2, 5.0))
	await _wait(1.0)
	await _shot("schild")
	for spot: Array in [["stellplatz", Vector3(-14, 2.4, -5.5), Vector3(-8, 0, 0)],
			["regal", Vector3(-9.5, 1.8, 0.0), Vector3(0, 90, 0)]]:
		eye.position = spot[1]
		eye.rotation_degrees = spot[2]
		await _wait(1.0)
		await _shot(spot[0])
	var number := 0
	for screen: VehicleScreen in root.find_children("*", "VehicleScreen", true, false):
		if number < 3 and screen.is_visible_in_tree() and screen.text().strip_edges() != "":
			eye.near = 0.02
			eye.fov = 40.0
			eye.global_transform = screen.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.42))
			await _wait(1.0)
			await _shot("bildschirm_%d" % number)
			number += 1
	quit()


func _shot(file: String) -> void:
	if file.begins_with("f_") and file not in ["f_pause", "f_einstellungen"]:
		return
	await super(file)
	if file == "e_bt_packen":
		var jack: Vehicle = get_nodes_in_group("vehicles")[0]
		for screen: VehicleScreen in jack.find_children("*", "VehicleScreen", true, false):
			await _near(screen, "bt_bildschirm")
		for list: PickList in jack.find_children("*", "PickList", true, false):
			await _near(list, "klemmbrett")


func _near(screen: Node3D, file: String) -> void:
	var before := root.get_camera_3d()
	var eye := Camera3D.new()
	root.add_child(eye)
	eye.near = 0.02
	eye.fov = 40.0
	eye.global_transform = screen.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.42 if screen is VehicleScreen else 0.5))
	eye.make_current()
	_hud.visible = false
	await _wait(0.6)
	await super._shot(file)
	_hud.visible = true
	before.make_current()
	eye.free()


## Tauscht die Schriften nur in diesem Lauf: Oberfläche im Vorrat von Ui, die Welt über die Ersatzschrift.
func _dress(look: Dictionary) -> void:
	for role: String in look:
		_look[role] = _face(look[role], role in ["text", "strong", "title"])
	for weight in [400, 500, 600]:
		Ui._fonts[weight] = _look.text
	for weight in [700, 800, 900]:
		Ui._fonts[weight] = _look.strong
	Ui._fonts[&"sign"] = _face(look.strong, true, 0, false)
	Ui._fonts[&"caption"] = _face(look.strong, true, 1)
	_look.sign.fallbacks = [_plain] as Array[Font]
	_look.screen.fallbacks = [_plain] as Array[Font]
	node_added.connect(_change)


func _face(from: Array, middle: bool, spacing := 0, even := true) -> FontVariation:
	var file := FontFile.new()
	file.load_dynamic_font(FOLDER + from[0])
	file.generate_mipmaps = true
	var server := TextServerManager.get_primary_interface()
	var face := FontVariation.new()
	face.base_font = file
	if from[1] > 0:
		face.variation_opentype = {server.name_to_tag("wght"): from[1]}
	if even:
		face.opentype_features = {server.name_to_tag("tnum"): 1}
	face.spacing_glyph = spacing
	if middle:
		var up := file.get_ascent(1000)
		var down := file.get_descent(1000)
		face.baseline_offset = ((up + down) / 2 - (up - 1000 * float(from[2]) / 2)) / (up + down)
	return face


func _change(node: Node) -> void:
	if node is Label3D:
		if node.get_parent() is VehicleScreen:
			node.font = _look.screen
		elif node.font == null:
			node.font = _look.sign
			_fit(node)
	elif node is Label and node.get_theme_font_size("font_size") >= Ui.HEADLINE:
		_head.call_deferred(node)


## Überschriften mit Buchstaben bekommen die Titelschrift, reine Beträge bleiben in Zahlenschrift.
func _head(label: Label) -> void:
	if is_instance_valid(label) and label.text.to_upper() != label.text.to_lower():
		label.add_theme_font_override("font", _look.title)


## Breitere Schriften werden kleiner, damit auf dem Schild nichts übersteht.
func _fit(label: Label3D) -> void:
	var was := _plain.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_CENTER, -1, label.font_size).x
	var now: float = _look.sign.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_CENTER, -1, label.font_size).x
	if now > was:
		label.pixel_size *= was / now
		_shrunk[label.text] = was / now


## Bestand: welche Höhen und Größen gerade im Spiel stehen.
func _sizes() -> void:
	var world := {}
	for label: Label3D in root.find_children("*", "Label3D", true, false):
		var high := snappedf(label.font_size * label.pixel_size * 1000.0, 1.0)
		world[high] = world.get(high, 0) + 1
	var flat := {}
	for item: Control in root.find_children("*", "Control", true, false):
		if item is Label or item is Button:
			var size := item.get_theme_font_size("font_size")
			flat[size] = flat.get(size, 0) + 1
	world.sort()
	flat.sort()
	print("Welt mm ", world.size(), " ", world)
	print("Oberfläche ", flat)
	print("Verkleinert ", _shrunk)
