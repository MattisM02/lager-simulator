extends SceneTree
## Bilder vom Eingang, seinen Räumen und dem Arbeitstag (braucht ein Fenster):
##   godot --path . --audio-driver Dummy --screen 1 -s res://tools/day_pictures.gd -- <Ordner> [Bild ...]
## Mit "freie Sicht" (top) blendet das Dach aus wie in der Planung.

## Name: Ort des Auges, Neigung und Drehung in Grad, Bildwinkel, Dach offen?
const VIEWS := {
	"oben": [Vector3(31, 47, 11.0), -90.0, -90.0, 50.0, true],
	"schraeg": [Vector3(20, 26, 40), -42.0, -28.0, 55.0, true],
	"aussen": [Vector3(26.5, 5.0, 33.0), -10.0, -22.0, 70.0, false],
	"auto": [Vector3(31.0, 1.65, 20.6), 2.0, 14.0, 75.0, false],
	"treppe": [Vector3(29.0, 2.0, 19.0), 3.0, -22.0, 75.0, false],
	"flur": [Vector3(32.7, 2.65, 15.2), -4.0, 0.0, 75.0, false],
	"flur_sued": [Vector3(32.7, 2.65, 8.5), -2.0, 180.0, 75.0, false],
	"herren": [Vector3(31.0, 2.65, 10.7), -8.0, 78.0, 80.0, false],
	"spind": [Vector3(29.6, 2.65, 10.6), -12.0, 180.0, 75.0, false],
	"damen": [Vector3(34.4, 2.65, -0.8), -8.0, -55.0, 80.0, false],
	"wc": [Vector3(34.3, 2.65, 1.2), -8.0, -90.0, 80.0, false],
	"vorrat": [Vector3(34.4, 2.65, 4.4), -8.0, -80.0, 80.0, false],
	"kueche": [Vector3(34.3, 2.65, 8.4), -8.0, -65.0, 80.0, false],
	"kantine": [Vector3(34.4, 2.65, 15.2), -8.0, -45.0, 80.0, false],
	"kantine2": [Vector3(39.4, 2.65, 15.8), -8.0, 40.0, 80.0, false],
	"stempeluhr": [Vector3(32.7, 2.65, -2.6), -5.0, 0.0, 75.0, false],
	"abgang": [Vector3(32.3, 2.65, -3.8), -10.0, 90.0, 75.0, false],
	"lagerraum": [Vector3(31.0, 2.65, 2.9), -8.0, 60.0, 80.0, false],
	"buerohaus": [Vector3(32.7, 2.65, 15.4), -2.0, 200.0, 75.0, false],
	"tuer_innen": [Vector3(19.5, 1.65, -3.0), 0.0, -100.0, 75.0, false],
	"luft": [Vector3(-10, 45, 75), -30.0, -30.0, 60.0, false],
	"zufahrt": [Vector3(27.4, 3.0, 58.0), -5.0, 0.0, 60.0, false],
}


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var main: Node = (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	(main.get_node("Player") as Player).capture_mouse = false
	root.add_child(main)
	var game := main as Game
	for i in 200:
		await process_frame
		if not game.curtained:
			break
	main.find_children("*", "CanvasLayer", true, false).map(func(layer: CanvasLayer) -> void: layer.hide())
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	for name: String in VIEWS:
		if args.size() > 1 and name not in args.slice(1):
			continue
		var view: Array = VIEWS[name]
		camera.position = view[0]
		camera.rotation_degrees = Vector3(view[1], view[2], 0)
		camera.fov = view[3]
		var lift := func() -> void:
			game.hall.set_open(1.0)
			game.entrance._process(0.0)
		if view[4]:
			RenderingServer.frame_pre_draw.connect(lift)
		for i in 45:
			await process_frame
		var start := Time.get_ticks_usec()
		for i in 30:
			await process_frame
		var spent := (Time.get_ticks_usec() - start) / 30000.0
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(args[0].path_join(name + ".png"))
		print("%s  %.1f ms" % [name, spent])
		if view[4]:
			RenderingServer.frame_pre_draw.disconnect(lift)
	quit()
