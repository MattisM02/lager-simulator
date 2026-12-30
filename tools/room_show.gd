extends SceneTree
## Lagerraum, Vorrat, Umkleiden und WC aus Augenhöhe, dazu Bildzeit und Zeichenaufrufe ohne und mit Einrichtung:
##   godot --path . --audio-driver Dummy --screen 1 --resolution 1280x720 -s res://tools/room_show.gd -- <Ordner> [Bild ...]

## Ort des Auges, Blickziel, Bildwinkel
const VIEWS := {
	"lagerraum_sued": [Vector3(20.0, 1.2, 49.6), Vector3(20.0, 0.0, 51.8), 60.0],
	"lagerraum": [Vector3(23.4, 1.65, 51.4), Vector3(18.4, 0.9, 47.6), 78.0],
	"lagerraum_nord": [Vector3(16.9, 1.65, 46.8), Vector3(22.4, 0.9, 50.6), 78.0],
	"vorrat": [Vector3(29.9, 1.65, 40.5), Vector3(38.0, 0.9, 40.8), 78.0],
	"vorrat_tuer": [Vector3(41.2, 1.65, 40.6), Vector3(33.0, 0.9, 40.2), 78.0],
	"herren": [Vector3(30.0, 1.65, 24.6), Vector3(37.0, 0.9, 20.5), 80.0],
	"herren_ost": [Vector3(41.2, 1.65, 25.6), Vector3(33.0, 0.9, 19.0), 78.0],
	"herren_becken": [Vector3(34.2, 1.65, 22.0), Vector3(29.6, 1.0, 19.0), 78.0],
	"damen": [Vector3(30.0, 1.65, 30.5), Vector3(37.0, 0.9, 30.8), 80.0],
	"damen_ost": [Vector3(41.2, 1.65, 28.4), Vector3(33.0, 0.9, 33.0), 78.0],
	"wc": [Vector3(30.0, 1.65, 36.5), Vector3(38.0, 0.95, 36.3), 78.0],
	"wc_ost": [Vector3(41.2, 1.65, 37.0), Vector3(33.0, 0.95, 36.4), 78.0],
	"flur": [Vector3(26.9, 1.65, 47.0), Vector3(27.1, 1.4, 34.0), 75.0],
	"flur_nord": [Vector3(27.0, 1.65, 24.0), Vector3(26.7, 1.2, 17.0), 75.0],
	"flur_sued": [Vector3(26.9, 1.65, 31.0), Vector3(27.2, 1.4, 45.0), 75.0],
	"flur_faecher": [Vector3(26.2, 1.65, 23.6), Vector3(29.3, 1.1, 20.8), 75.0],
	"flur_kinder": [Vector3(26.4, 1.65, 28.9), Vector3(29.3, 1.45, 27.3), 75.0],
	"flur_mannschaft": [Vector3(26.6, 1.65, 41.8), Vector3(29.3, 1.45, 43.4), 70.0],
	"flur_telefon": [Vector3(26.3, 1.65, 47.9), Vector3(24.5, 1.4, 46.8), 70.0],
	"flur_eimer": [Vector3(27.0, 1.65, 39.6), Vector3(24.9, 1.3, 36.8), 85.0],
	"flur_post": [Vector3(26.4, 1.65, 51.0), Vector3(29.3, 1.2, 53.2), 80.0],
	"vorraum": [Vector3(24.0, 1.65, 54.2), Vector3(20.2, 1.0, 52.9), 80.0],
	"kantine": [Vector3(30.0, 1.65, 51.2), Vector3(37.0, 1.1, 48.0), 80.0],
	"kantine_ost": [Vector3(41.2, 1.65, 52.6), Vector3(32.0, 1.0, 47.6), 80.0],
	"automaten": [Vector3(32.6, 1.65, 49.0), Vector3(32.8, 1.1, 46.9), 80.0],
	"kaffee": [Vector3(34.6, 1.65, 48.3), Vector3(34.7, 1.05, 46.9), 70.0],
	"ausgabe": [Vector3(39.0, 1.65, 48.7), Vector3(40.0, 1.1, 46.8), 78.0],
	"kantine_kicker": [Vector3(39.4, 1.65, 50.9), Vector3(41.2, 0.8, 50.2), 78.0],
	"kantine_regal": [Vector3(31.6, 1.65, 52.4), Vector3(29.5, 1.35, 53.1), 70.0],
	"kantine_tisch": [Vector3(38.2, 1.5, 48.6), Vector3(39.2, 0.7, 49.6), 70.0],
	"kantine_karten": [Vector3(38.5, 1.45, 51.1), Vector3(39.5, 0.72, 52.2), 65.0],
	"kuchen": [Vector3(35.4, 1.6, 45.3), Vector3(35.5, 0.95, 46.5), 62.0],
	"kueche": [Vector3(30.2, 1.65, 45.6), Vector3(36.0, 1.0, 43.6), 80.0],
	"kueche_ost": [Vector3(41.2, 1.65, 45.6), Vector3(35.0, 1.0, 44.0), 80.0],
	"buero": [Vector3(23.3, 5.65, 51.0), Vector3(19.1, 4.9, 43.0), 80.0],
	"buero_sued": [Vector3(17.0, 5.65, 38.2), Vector3(21.0, 4.9, 48.0), 80.0],
	"buero_ecke": [Vector3(19.9, 5.65, 47.6), Vector3(23.5, 4.9, 51.2), 78.0],
	"schreibtisch": [Vector3(13.3, 5.6, 41.6), Vector3(11.0, 4.8, 40.8), 65.0],
	"sofa": [Vector3(13.8, 5.6, 40.6), Vector3(16.0, 4.6, 37.4), 70.0],
	"buero_mitte": [Vector3(18.6, 5.65, 43.6), Vector3(21.6, 4.4, 39.2), 78.0],
	"buero_sims": [Vector3(17.9, 5.6, 42.9), Vector3(16.4, 4.8, 42.6), 60.0],
	"darunter": [Vector3(20.9, 1.7, 37.6), Vector3(19.9, 1.0, 46.0), 80.0],
	"darunter_west": [Vector3(20.5, 1.7, 39.6), Vector3(16.6, 0.2, 40.6), 70.0],
	"darunter_bank": [Vector3(20.8, 1.65, 44.0), Vector3(20.6, 0.9, 46.0), 60.0],
	"darunter_ost": [Vector3(18.0, 1.7, 41.0), Vector3(23.4, 0.7, 45.2), 78.0],
	"treppe": [Vector3(9.6, -1.35, 55.8), Vector3(17.0, 0.4, 53.2), 78.0],
	"podest": [Vector3(14.0, 0.6, 53.8), Vector3(19.4, 1.4, 53.4), 75.0],
	"herren_korb": [Vector3(34.2, 1.65, 20.6), Vector3(31.2, 1.3, 17.0), 75.0],
	"flur_schicht": [Vector3(26.6, 1.65, 48.2), Vector3(24.4, 1.4, 47.6), 75.0],
	"flur_sofa": [Vector3(25.6, 1.65, 35.4), Vector3(28.6, 1.0, 31.6), 75.0],
	"werkstatt_wand": [Vector3(20.6, 1.65, 37.8), Vector3(16.6, 1.6, 42.0), 80.0],
	"werkstatt_zeichen": [Vector3(18.6, 1.65, 41.5), Vector3(23.8, 1.7, 39.6), 80.0],
	"unterstand": [Vector3(12.6, -1.35, 78.5), Vector3(18.2, -2.0, 83.0), 75.0],
	"gruenstreifen": [Vector3(14.2, -1.35, 72.0), Vector3(8.6, -2.0, 60.0), 75.0],
	"spuren_annahme": [Vector3(-30.0, 3.2, 20.0), Vector3(-38.0, 0.0, 29.0), 75.0],
	"spuren_kreuzung": [Vector3(-6.0, 4.5, 26.0), Vector3(4.0, 0.0, 12.0), 75.0],
	"flur_handschuh": [Vector3(26.0, 1.65, 41.2), Vector3(24.5, 1.45, 40.5), 65.0],
	"flur_kaffeespur": [Vector3(28.2, 1.65, 50.6), Vector3(26.6, 0.0, 48.5), 65.0],
	"kicker_stand": [Vector3(40.6, 1.6, 53.2), Vector3(41.2, 1.5, 54.8), 65.0],
	"herren_schuhe": [Vector3(39.6, 1.6, 23.6), Vector3(41.4, 0.0, 24.8), 65.0],
	"wc_rolle": [Vector3(38.6, 1.65, 37.8), Vector3(39.6, 0.8, 36.2), 75.0],
	"damen_kette": [Vector3(32.0, 1.65, 31.6), Vector3(34.2, 1.9, 27.3), 75.0],
	"buero_papier": [Vector3(19.2, 5.6, 40.8), Vector3(17.6, 4.0, 39.4), 65.0],
	"kueche_zopf": [Vector3(38.2, 1.65, 44.9), Vector3(36.6, 1.3, 42.6), 65.0],
	"darunter_haus": [Vector3(19.0, 1.65, 40.4), Vector3(16.4, 1.35, 41.0), 60.0],
	"lagerraum_tanne": [Vector3(19.2, 1.65, 50.6), Vector3(16.6, 0.8, 48.9), 70.0],
	"vorrat_glaeser": [Vector3(33.6, 1.6, 40.0), Vector3(34.6, 1.1, 42.7), 75.0],
	"vorraum_hund": [Vector3(21.9, 1.6, 52.9), Vector3(21.0, 0.3, 54.7), 65.0],
	"vorrat_maus": [Vector3(34.0, 0.7, 41.9), Vector3(33.75, 0.05, 42.65), 50.0],
	"kueche_decke": [Vector3(36.6, 1.6, 45.6), Vector3(34.2, 2.3, 43.4), 75.0],
	"kueche_schuerzen": [Vector3(35.4, 1.6, 44.4), Vector3(36.4, 1.2, 46.4), 60.0],
	"kueche_gewuerz": [Vector3(40.6, 1.6, 44.4), Vector3(41.2, 1.45, 42.8), 60.0],
	"buero_flieger": [Vector3(21.0, 5.6, 46.3), Vector3(19.8, 5.7, 42.4), 75.0],
	"buero_fische": [Vector3(17.6, 5.5, 38.4), Vector3(16.4, 5.0, 37.7), 45.0],
	"podest_tuer": [Vector3(17.0, 1.65, 53.6), Vector3(19.3, 1.1, 53.5), 85.0],
	"raeder": [Vector3(14.0, -1.4, 58.2), Vector3(17.8, -2.5, 56.2), 75.0],
	"streugut": [Vector3(12.6, -1.4, 56.2), Vector3(9.4, -2.6, 53.0), 75.0],
	"becken_an": [Vector3(32.2, 1.6, 20.6), Vector3(29.6, 0.9, 19.6), 62.0],
	"automat_an": [Vector3(31.7, 1.6, 48.4), Vector3(31.6, 1.0, 47.2), 72.0],
	"kaffee_an": [Vector3(34.2, 1.6, 47.75), Vector3(34.1, 1.15, 47.0), 60.0],
	"wasser_an": [Vector3(35.1, 1.5, 47.9), Vector3(35.08, 1.0, 47.0), 60.0],
	"presse_an": [Vector3(15.6, 1.65, 49.4), Vector3(16.1, 1.3, 51.4), 75.0],
	"kantine_dunkel": [Vector3(30.0, 1.65, 51.2), Vector3(37.0, 1.1, 48.0), 80.0],
	"buero_dunkel": [Vector3(23.3, 5.65, 51.0), Vector3(19.1, 4.9, 43.0), 80.0],
	"halle": [Vector3(16.0, 1.7, 24.5), Vector3(30.0, 1.4, 24.5), 75.0],
	"halle_buero": [Vector3(10.0, 1.7, 29.0), Vector3(19.0, 2.8, 40.0), 75.0],
	"werkstatt": [Vector3(20.1, 1.65, 37.6), Vector3(19.4, 1.0, 46.0), 78.0],
	"halle_hauptweg": [Vector3(17.0, 1.7, 15.5), Vector3(-30.0, 1.6, 15.5), 75.0],
	"halle_sued": [Vector3(3.0, 1.7, 47.0), Vector3(-24.0, 1.6, 42.0), 75.0],
	"halle_annahme": [Vector3(-26.0, 1.7, 20.0), Vector3(-39.0, 1.8, 32.0), 75.0],
	"kuehle": [Vector3(-27.0, 1.7, -20.0), Vector3(-12.0, 1.6, -36.0), 78.0],
	"kuehle_west": [Vector3(-8.0, 1.7, -21.0), Vector3(-39.0, 1.8, -31.0), 78.0],
	"hof": [Vector3(-60.0, 0.4, 40.0), Vector3(-41.0, 1.2, 14.0), 75.0],
	"hof_sued": [Vector3(-30.0, 0.4, 64.0), Vector3(0.0, 1.2, 53.0), 75.0],
	"parkplatz": [Vector3(10.0, -1.35, 72.0), Vector3(17.5, -2.0, 56.0), 78.0],
	"garten": [Vector3(48.0, 0.4, 58.0), Vector3(42.0, 0.8, 44.0), 78.0],
	"oben": [Vector3(26.0, 32.0, 44.0), Vector3(26.0, 0.0, 38.0), 60.0],
}


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(args[0])
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var game: Game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game._saved = {}
	(game.get_node("Player") as Player).capture_mouse = false
	root.add_child(game)
	(game.get_node("Hud") as CanvasLayer).hide()
	(game.get_node("Player") as Player).hide()
	# "en" als Ansicht: alles Folgende auf Englisch
	if "en" in args:
		TranslationServer.set_locale("en")
	await create_timer(3.0).timeout
	(game.get_node("Player") as Player).rig.process_mode = Node.PROCESS_MODE_DISABLED
	var camera := Camera3D.new()
	root.add_child(camera)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	for title: String in VIEWS:
		if args.size() > 1 and title not in args.slice(1):
			continue
		var view: Array = VIEWS[title]
		camera.fov = view[2]
		camera.position = view[0]
		camera.look_at(view[1])
		camera.make_current()
		game.set_process(title != "oben")
		if title.begins_with("kuehle"):
			game.hall.open_zone(&"kuehle")
		game.hall.set_open(1.0 if title == "oben" else 0.0)
		await create_timer(1.6).timeout
		for thing: Usable in get_nodes_in_group(Usable.GROUP):
			var on: bool = title.ends_with("_an") and not thing is RoomThings.Stall and not thing is RoomThings.Switch or title.ends_with("_dunkel") and thing is RoomThings.Switch
			var stays := thing.lasts > 0.0 or thing is RoomThings.Switch
			if stays and thing.is_on() != on or not stays and on:
				thing._bump()
		# Abwechselnd ohne und mit RoomDetails, davon das schnellste Fünftel: So stört andere Last auf dem Rechner kaum.
		var details := game.find_children("RoomDetails", "", true, false)[0] as RoomDetails
		var below := game.find_children("Workshop", "", true, false)[0] as Node3D
		var times := {false: [[], []], true: [[], []]}
		var counts := {}
		for turn in 6:
			var shown := turn % 2 == 1
			details.visible = shown
			below.visible = shown
			# Sonst blendet es die Räume selbst wieder ein.
			details.set_process(shown)
			for room in details._rooms:
				room.node.visible = shown and room.node.visible
			for i in 8:
				await process_frame
			for i in 25:
				await process_frame
				times[shown][0].append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
				times[shown][1].append(RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()))
			counts[shown] = [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
					RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000]
		var line := "%-15s" % title
		for shown: bool in [false, true]:
			for list: Array in times[shown]:
				list.sort()
			line += "  %s: GPU %5.2f CPU %5.2f ms %d Aufrufe %d Tsd. Dreiecke" % ["mit" if shown else "ohne", times[shown][0][15], times[shown][1][15], counts[shown][0], counts[shown][1]]
		print(line)
		root.get_texture().get_image().save_png(args[0].path_join(title + ".png"))
	quit()
