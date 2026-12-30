extends SceneTree
## Alle Köpfe dicht von vorn mit kräftiger Augenfarbe, zum Nachmessen von Looks.IRIS:
##   godot --path . --audio-driver Dummy --screen 1 --resolution 500x260 -s res://tools/eyes_show.gd -- <Datei.jpg>


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color.WHITE
	world.environment.ambient_light_energy = 1.0
	root.add_child(world)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 0.052
	camera.make_current()
	var avatar := Avatar.new()
	root.add_child(avatar)
	var sheet := Image.create(1500, 1560, false, Image.FORMAT_RGB8)
	var at := 0
	for body in [0, 2]:
		for head in Looks.HEADS[body == 2].size():
			for dyed in 2:
				avatar.wear({"look": Looks.change(Looks.change(Looks.change({&"bare": 1}, &"body", body), &"head", head), &"eyes", 3 * dyed)})
				for frame in 12:
					avatar.update(null, 0.0, false, 0.0, false)
					await process_frame
				if dyed == 0 and head > 0:
					continue
				var bone := avatar.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
				var place := bone.global_transform * bone.get_bone_global_pose(bone.find_bone("Bip01 Head"))
				var spot := Vector3(place.origin.x, place.origin.y + 0.06, place.origin.z)
				camera.look_at_from_position(spot + Vector3(0, 0, -1), spot)
				await process_frame
				await RenderingServer.frame_post_draw
				var shot := root.get_texture().get_image()
				shot.convert(Image.FORMAT_RGB8)
				shot.resize(500, 260)
				sheet.blit_rect(shot, Rect2i(0, 0, 500, 260), Vector2i(at % 3 * 500, at / 3 * 260))
				at += 1
	sheet.save_jpg(OS.get_cmdline_user_args()[0], 0.92)
	quit()
