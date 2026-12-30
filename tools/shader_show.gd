extends "res://tools/benchmark.gd"
## Feste Ansichten in der vollen Halle, jede mit altem und neuem Shader aus demselben Augenblick, dazu die Zeit der Grafikkarte:
##   godot --path . --audio-driver Dummy --screen 1 -s res://tools/shader_show.gd -- ordner=<Ordner> [alt=<Ordner>] [blick=halle,gasse] [mittel] [1080p] [ohne_zeit]
## alt: Ordner mit den früheren Dateien aus assets/shaders, etwa aus git show. Ohne ihn gibt es nur den jetzigen Stand.
## werte_alt.cfg darin (Abschnitt environment) stellt für das alte Bild auch Werte der Umgebung zurück.
## teile: statt der Bilder, wie viel jeder Teil des Bildes kostet (Zeit ohne ihn, jeweils einzeln abgeschaltet).
## sonden: wie viel länger die Bilder dauern, während eine Spiegelungs-Sonde neu aufgenommen wird. standort=3: anderer Standort.
## uhr=18: andere Tageszeit statt Mittag.
## einzeln: misst zusätzlich den neuen Stand mit je einer alten Gruppe, das zeigt, was der Schritt kostet.
## Bilder heißen <Blick>_alt.jpg und <Blick>_neu.jpg.

## Ort und Ziel. Mittags, ohne Wolken: Da stehen die Lichtstrahlen am hellsten.
const VIEWS := {
	"halle": [Vector3(0, 1.7, 47), Vector3(-2, 1.4, 0)],
	"gasse": [Vector3(14, 1.7, 5), Vector3(13, 1.2, -25)],
	"tore": [Vector3(-34, 1.7, 14), Vector3(5, 1.0, 12)],
	"boden": [Vector3(-6, 1.6, 20), Vector3(-9, 0.0, 15)],
	"wand": [Vector3(-10, 1.7, -30), Vector3(-14, 2.6, -42)],
	"decke": [Vector3(0, 1.7, 30), Vector3(-10, 9.0, 5)],
	"ware": [Vector3(11.8, 1.6, 7.5), Vector3(13.1, 0.8, 5.0)],
	"hof": [Vector3(-62, 1.8, 16), Vector3(-40, 2.0, 10)],
	"front": [Vector3(-62, 0.9, 3.5), Vector3(-56, 0.7, 3.5)],
	"laster": [Vector3(-55, 1.7, 14), Vector3(-51.5, 1.5, 9)],
	"kuehl": [Vector3(-8, 1.7, -21), Vector3(-30, 1.6, -36)],
}
## Nah heran an das nächste Ding einer Gruppe: Abstand des Auges und Ziel, beides vom Ding aus, dann die Klasse.
const CLOSE := {
	"palette": ["pallets", Vector3(1.3, 1.5, 1.9), Vector3(0, 0.75, 0)],
	"regal": ["racks", Vector3(2.2, 1.6, 2.8), Vector3(0, 1.2, 0)],
	"stapler": ["vehicles", Vector3(2.0, 1.6, 2.6), Vector3(0, 0.8, 0), &"Forklift"],
	"ameise": ["vehicles", Vector3(1.4, 1.3, 1.8), Vector3(0, 0.6, 0), &"TwinJack"],
	"auto": ["cars", Vector3(3.0, 1.6, 3.4), Vector3(0, 0.6, 0)],
}
const NOON := 720.0
const DENSE := 2.0
## Für einzeln: welche Shader zusammen zurückgestellt werden.
const GROUPS := {"umgebung": [], "strahlen": ["shaft", "shaft_spot"], "boden": ["floor"], "wand": ["wall"], "folie": ["film"]}

var _folder := ""
var _old := {}
var _new := {}
var _old_values := ConfigFile.new()
var _views: Array = VIEWS.keys()
var _time := true
var _parts := false
var _mirrors := false
var _clock := NOON
var _single := false
var _eye := Camera3D.new()


func _is_wanted(_title: String) -> bool:
	return false


func _scenes() -> void:
	for word in _wanted:
		var value := word.get_slice("=", 1)
		match word.get_slice("=", 0):
			"ordner": _folder = value
			"blick": _views = Array(value.split(","))
			"uhr": _clock = float(value) * 60.0
			"sonden": _mirrors = true
			"teile": _parts = true
			"einzeln": _single = true
			"ohne_zeit": _time = false
			"alt":
				_old_values.load(value.path_join("werte_alt.cfg"))
				for file in DirAccess.get_files_at(value):
					if file.ends_with(".gdshader"):
						_read_old(value, file)
	DirAccess.make_dir_recursive_absolute(_folder)
	_game.weather.daylight.minutes = _clock
	(_game.get_node("Hud") as Hud).hide()
	_player.hide()
	root.add_child(_eye)
	_eye.fov = 70.0
	_eye.make_current()
	# Bis die Sonden den neuen Himmel eingefangen haben, sonst sind draußen alle Scheiben schwarz.
	await _wait(6.0)
	# Angehalten, sonst fährt mal ein Stapler durchs Bild und mal nicht. Dann misst man den Stapler.
	paused = true
	for probe: ReflectionProbe in _game.find_children("*", "ReflectionProbe", true, false):
		print("Sonde %s um %s, Größe %s, %s" % [probe.name, probe.global_transform * Vector3.ZERO, probe.size, probe.is_visible_in_tree()])
	# Die Einstellungen des Spiels könnten den Bildtakt wieder eingeschaltet haben.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	if _time:
		await _probe()
	if _mirrors:
		await _capture()
		return
	if _parts:
		await _split()
		return
	for title: String in _views:
		_look(title)
		var costs := {"alt": [], "neu": []}
		if _single:
			for group: String in GROUPS:
				costs[group] = []
		for turn in 4 if _time and _old else 1:
			for state: String in costs.keys() if _old else ["neu"]:
				_use(state)
				# Erst nach dem Übersetzen zählen.
				await _wait(1.0 if turn == 0 else 0.15)
				if turn == 0 and state in ["alt", "neu"]:
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_jpg(_folder.path_join("%s_%s.jpg" % [title, state]), 0.92)
				# Viermal so viele Bildpunkte: Sonst langweilt sich die Karte, taktet herunter, und die Zeiten springen.
				if _time:
					root.scaling_3d_scale = DENSE
					await _frames_pass(8)
				for frame in 20 if _time else 0:
					await process_frame
					costs[state].append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
				root.scaling_3d_scale = 1.0
		for state: String in costs:
			if costs[state]:
				print("GPU %-8s %s %6.2f ms, schnellstes %6.2f (vierfache Bildpunkte)" % [title, state, _quick(costs[state]), costs[state][0]])
	_use("neu")


func _read_old(from: String, file: String) -> void:
	var path := "res://assets/shaders".path_join(file)
	if not ResourceLoader.exists(path):
		return
	var code := FileAccess.get_file_as_string(from.path_join(file))
	# Eingebundene Dateien gehören zum alten Stand, wenn es sie dort gibt.
	for part in DirAccess.get_files_at(from):
		if part.ends_with(".gdshaderinc"):
			for style: String in ["#include \"%s\"" % part, "#include \"res://assets/shaders/%s\"" % part]:
				code = code.replace(style, FileAccess.get_file_as_string(from.path_join(part)))
	_old[path] = code
	_new[path] = (load(path) as Shader).code


## state: alt, neu oder neu mit einer einzigen alten Gruppe (deren Name).
func _use(state: String) -> void:
	for path: String in _new:
		var old: bool = state == "alt" or path.get_file().get_basename() in GROUPS.get(state, [])
		var code: String = (_old if old else _new)[path]
		if (load(path) as Shader).code != code:
			(load(path) as Shader).code = code
	if not _old_values.has_section("environment"):
		return
	var environment := (_game.get_node("WorldEnvironment") as WorldEnvironment).environment
	for key in _old_values.get_section_keys("environment"):
		if not environment.has_meta("neu_" + key):
			environment.set_meta("neu_" + key, environment.get(key))
		environment.set(key, _old_values.get_value("environment", key) if state in ["alt", "umgebung"] else environment.get_meta("neu_" + key))


## Was kostet was? Grundbild und jeder Teil abwechselnd, damit fremde Last beide gleich trifft.
func _split() -> void:
	var environment := (_game.get_node("WorldEnvironment") as WorldEnvironment).environment
	var lamps := get_nodes_in_group("lamps")
	var plain := StandardMaterial3D.new()
	plain.albedo_color = Color(0.3, 0.3, 0.3)
	var by_shader := func(names: Array, off: bool) -> void:
		for node: GeometryInstance3D in _game.find_children("*", "GeometryInstance3D", true, false):
			var look: Material = node.material_override
			if node is MeshInstance3D and look == null and (node as MeshInstance3D).mesh and (node as MeshInstance3D).mesh.get_surface_count() > 0:
				look = (node as MeshInstance3D).get_active_material(0)
			if look is ShaderMaterial and (look as ShaderMaterial).shader and (look as ShaderMaterial).shader.resource_path.get_file().get_basename() in names:
				node.material_overlay = null
				if off:
					node.set_meta("look", node.material_override)
					node.material_override = plain
			elif not off and node.has_meta("look"):
				node.material_override = node.get_meta("look")
				node.remove_meta("look")
	var parts := {
		"Spiegelung SSR": func(off: bool) -> void: environment.ssr_enabled = not off,
		"SSAO": func(off: bool) -> void: environment.ssao_enabled = not off,
		"Glühen": func(off: bool) -> void: environment.glow_enabled = not off,
		"Flächenlichter": func(off: bool) -> void:
			for lamp: Light3D in lamps:
				lamp.visible = not off,
		"Sonnenschatten": func(off: bool) -> void:
			for sun: DirectionalLight3D in _game.find_children("*", "DirectionalLight3D", true, false):
				sun.shadow_enabled = not off,
		"andere Lichter": func(off: bool) -> void:
			for kind: String in ["OmniLight3D", "SpotLight3D"]:
				for light: Light3D in _game.find_children("*", kind, true, false):
					light.light_cull_mask = 0 if off else 0xffffffff,
		"Boden-Shader": func(off: bool) -> void: by_shader.call(["floor"], off),
		"Wand und Dach": func(off: bool) -> void: by_shader.call(["wall", "roof", "facade"], off),
		"Folie": func(off: bool) -> void: by_shader.call(["film"], off),
		"Paletten": func(off: bool) -> void:
			for pallet: Node3D in get_nodes_in_group("pallets"):
				pallet.visible = not off,
		"Lichtstrahlen": func(off: bool) -> void:
			for node: Node3D in _game.find_children("Shaft*", "MeshInstance3D", true, false):
				node.visible = not off,
		"halbe Punkte": func(off: bool) -> void: root.scaling_3d_scale = 0.7 * DENSE if off else DENSE,
	}
	for title: String in _views:
		_look(title)
		root.scaling_3d_scale = DENSE
		await _wait(1.0)
		print("GPU %s, alles: %.2f ms, %d Zeichenaufrufe" % [title, _quick(await _gpu(60)), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
		# Reihum statt nacheinander, und das schnellste Zehntel zählt: Andere Programme bremsen die Karte schubweise.
		var full := []
		var less := {}
		for turn in 3:
			for name: String in parts:
				full.append_array(await _gpu(5))
				parts[name].call(true)
				await _frames_pass(4)
				less.get_or_add(name, []).append_array(await _gpu(10))
				parts[name].call(false)
				await _frames_pass(4)
		for name: String in parts:
			print("GPU %-8s ohne %-16s %6.2f statt %6.2f ms: %+.2f" % [title, name, _quick(less[name]), _quick(full), _quick(full) - _quick(less[name])])


## Gegenprobe: Mit mehr Bildpunkten muss die Zeit wachsen. Bleibt sie stehen, misst man den Bildtakt statt der Karte.
func _probe() -> void:
	_eye.look_at_from_position(VIEWS["tore"][0], VIEWS["tore"][1])
	for dense: float in [1.0, 2.0, 1.5, 2.0, 1.0]:
		root.scaling_3d_scale = dense
		await _frames_pass(40)
		var start := Time.get_ticks_usec()
		var values := await _gpu(40)
		var frame := (Time.get_ticks_usec() - start) / 40000.0
		print("GPU Probe %.1f: %6.2f ms, Bild %6.2f ms, Takt %d" % [dense, _quick(values), frame, DisplayServer.window_get_vsync_mode()])
	root.scaling_3d_scale = 1.0


func _frames_pass(count: int) -> void:
	for frame in count:
		await process_frame


func _quick(values: Array) -> float:
	values.sort()
	return values[values.size() / 10]


func _gpu(frames: int) -> Array:
	var values := []
	for frame in frames:
		await process_frame
		values.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	return values


func _look(title: String) -> void:
	if title in VIEWS:
		_eye.look_at_from_position(VIEWS[title][0], VIEWS[title][1])
		return
	var view: Array = CLOSE[title]
	var things := get_nodes_in_group(view[0])
	if view.size() > 3:
		things = things.filter(func(thing: Node) -> bool: return thing.get_script() and thing.get_script().get_global_name() == view[3])
	if things.is_empty():
		print("Nichts in der Gruppe " + view[0])
		return
	things.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.length_squared() < b.global_position.length_squared())
	var at: Vector3 = things[0].global_position
	print("%s: %s bei %s" % [title, things[0].name, at])
	_eye.look_at_from_position(at + view[1], at + view[2])


## Eine Sonde nach der anderen wird angestoßen wie im Spiel. Godot zeichnet ihre sechs Seiten in einem Bild; welches
## der nächsten drei das ist, schwankt. Darum zählt je Durchgang das längste und über alle Durchgänge der kürzeste Wert
## (fremde Last macht nur langsamer) und der mittlere.
func _capture() -> void:
	const ROUNDS := 40
	_look("hof")
	var probes := get_nodes_in_group("sky_probes") + get_nodes_in_group("hall_probe")
	for probe: ReflectionProbe in [null] + probes:
		var worst: Array[float] = []
		for turn in ROUNDS:
			await _frames_pass(8)
			if probe:
				probe.position.y += 0.01 if turn % 2 == 0 else -0.01
			var longest := 0.0
			for i in 3:
				var start := Time.get_ticks_usec()
				await process_frame
				longest = maxf(longest, (Time.get_ticks_usec() - start) / 1000.0)
			worst.append(longest)
		worst.sort()
		print("GPU Sonde %s: %.1f ms, mittel %.1f" % [probe.global_position.round() if probe else "keine", worst[0], worst[ROUNDS / 2]])
