extends "res://tools/benchmark.gd"
## Bilder der vollen Halle (braucht ein Fenster): eine Reihe von vorn, der Blick in eine Gasse und die Halle von oben.
##   godot --path . --audio-driver Dummy --fixed-fps 60 -s res://tools/hall_pictures.gd -- 1080p hoch regal ordner=<Ordner>


func _scenes() -> void:
	var folder := "user://halle"
	for word in OS.get_cmdline_user_args():
		if word.begins_with("ordner="):
			folder = word.trim_prefix("ordner=")
	DirAccess.make_dir_recursive_absolute(folder)
	(_game.get_node("Hud") as CanvasLayer).visible = false
	var own := Camera3D.new()
	own.fov = 52.0
	root.add_child(own)
	stand(Vector3(8, 0, 6), 0.0, 0.0)
	await _wait(1.0)
	_player.visible = false
	for shot: Array in [["reihe", Vector3(8.0, 3.4, 5.2), Vector3(8.0, 2.9, -8.0)], ["gasse", Vector3(-5.5, 1.75, -13.0), Vector3(8.0, 2.3, -13.0)],
			["eck", Vector3(-9.0, 5.6, 11.0), Vector3(6.0, 1.0, -12.0)]]:
		own.look_at_from_position(shot[1], shot[2])
		own.make_current()
		await _wait(1.0)
		await _save(folder.path_join(shot[0] + ".png"))
	# In der Planung ist das Dach weg.
	stand(Vector3(-16, 0, 5), 0.0, CameraRig.PLAN)
	own.look_at_from_position(Vector3(-16, 92, 38), Vector3(-16, 0, 7))
	own.make_current()
	await _wait(2.5)
	await _save(folder.path_join("oben.png"))


func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("Bild: ", path)
