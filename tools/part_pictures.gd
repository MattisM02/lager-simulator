extends SceneTree
## Macht die Bilder der Teile für Fundkiste und Spind neu, nach jedem neuen oder geänderten Teil:
##   godot --path . --audio-driver Dummy --screen 1 --resolution 320x320 -s res://tools/part_pictures.gd -- [Teil …]

const SIDE := 160
const BIG := 640
## Was man nur an der Figur sieht: Mitte und halbe Höhe des Ausschnitts.
## Mützen sind innen rund; allein sähen sie aus wie ein Ball.
const ON_HEAD: Array[StringName] = [&"strickmuetze", &"kappe", &"pflaster", &"rote_nase", &"einzelhoerer"]
const CROPS := {&"weste": [Vector3(0, 1.24, 0), 0.36], &"schuhe": [Vector3(0, 0.1, -0.03), 0.23], &"gesicht": [Vector3(0, 1.655, -0.08), 0.12], &"kopf": [Vector3(0, 1.74, 0), 0.2],
		&"ohr": [Vector3(0.08, 1.665, -0.012), 0.045], &"quietscheente": [Vector3(0, 1.78, 0), 0.22]}


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var studio := SubViewport.new()
	studio.size = Vector2i(BIG, BIG)
	studio.own_world_3d = true
	studio.transparent_bg = true
	studio.msaa_3d = Viewport.MSAA_8X
	studio.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(studio)
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color(0, 0, 0, 0)
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color(0.82, 0.88, 1.0)
	air.ambient_light_energy = 0.8
	air.tonemap_mode = Environment.TONE_MAPPER_AGX
	var camera := Camera3D.new()
	camera.environment = air
	camera.fov = 20.0
	camera.near = 0.02
	studio.add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.8
	studio.add_child(sun)
	var avatar := Avatar.new()
	studio.add_child(avatar)
	var args := OS.get_cmdline_user_args()
	for id: StringName in Wearables.LIST:
		if not args.is_empty() and String(id) not in args:
			continue
		var part: Dictionary = Wearables.LIST[id]
		avatar.wear({"worn": {part.slot: id}})
		for i in 12:
			avatar.update(null, 0.0, false, 0.0, false)
			await process_frame
		avatar._rig._shade_plane.mesh = null
		var alone := part.has("gear") and not part.has("on_helmet") and id not in ON_HEAD
		var box := AABB()
		for mesh: MeshInstance3D in avatar.find_children("*", "MeshInstance3D", true, false):
			var its: bool = avatar._worn_gear.any(func(holder: Node) -> bool: return holder.is_ancestor_of(mesh))
			mesh.visible = its or not alone
			if its:
				var around := mesh.global_transform * mesh.get_aabb()
				box = box.merge(around) if box.size != Vector3.ZERO else around
		var middle := box.get_center()
		var half := maxf(box.size.length() * 0.42, box.size.y * 0.56)
		if not alone:
			if part.slot == &"haende":
				var skeleton: Skeleton3D = avatar.find_children("*", "Skeleton3D", true, false)[0]
				middle = (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 L Hand"))).origin + Vector3(0, -0.06, 0)
				half = 0.15
			else:
				middle = CROPS.get(id, CROPS[part.slot])[0]
				half = CROPS.get(id, CROPS[part.slot])[1]
		var way := Vector3(0.5, 0.3, 1.0 if part.slot in [&"ruecken", &"guertel"] else -1.0).normalized() if part.slot != &"ohr" else Vector3(1, 0.12, -0.45).normalized()
		camera.look_at_from_position(middle + way * half / tan(deg_to_rad(10.0)), middle)
		sun.rotation = camera.rotation + Vector3(-0.6, 0.6, 0)
		await process_frame
		await RenderingServer.frame_post_draw
		var shot := studio.get_texture().get_image()
		shot.convert(Image.FORMAT_RGBA8)
		shot.fix_alpha_edges()
		shot.resize(SIDE, SIDE, Image.INTERPOLATE_LANCZOS)
		shot.save_png("res://assets/parts/%s.png" % id)
		print("BILD ", id, " ", box.size)
	quit()
