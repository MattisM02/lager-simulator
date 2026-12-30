extends SceneTree
## Macht aus den Rocketbox-Bewegungen eine Bibliothek für die Spielfigur, danach kommen mit bake_gaits.gd die Gangarten dazu:
##   godot --headless --path . -s res://tools/bake_worker.gd
## Erwartet idle/sit.fbx in assets/characters/worker/animations (nicht im Repo).

const FOLDER := "res://assets/characters/worker/"


func _initialize() -> void:
	var worker: Node = (load(FOLDER + "worker.fbx") as PackedScene).instantiate()
	var skeleton: Skeleton3D = worker.get_node("Skeleton3D")
	var head := skeleton.find_bone("Bip01 Head")
	var library := AnimationLibrary.new()
	for clip: String in ["idle", "sit"]:
		var scene: Node = (load(FOLDER + "animations/%s.fbx" % clip) as PackedScene).instantiate()
		var player: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
		var animation: Animation = player.get_animation(player.get_animation_list()[0]).duplicate(true)
		for track in range(animation.get_track_count() - 1, -1, -1):
			var path := animation.track_get_path(track)
			var bone := skeleton.find_bone(path.get_concatenated_subnames())
			var keep := bone >= 0 and skeleton.get_bone_parent(bone) != head and path.get_concatenated_names() == "Skeleton3D"
			var type := animation.track_get_type(track)
			if type == Animation.TYPE_POSITION_3D:
				keep = keep and bone == 0
			elif type != Animation.TYPE_ROTATION_3D:
				keep = false
			if not keep:
				animation.remove_track(track)
				continue
			if type == Animation.TYPE_POSITION_3D:
				# Auf der Stelle bewegen, das Tempo merken wir uns.
				var last := animation.track_get_key_count(track) - 1
				var way: Vector3 = animation.track_get_key_value(track, last) - animation.track_get_key_value(track, 0)
				animation.set_meta("speed", Vector2(way.x, way.z).length() / animation.length)
				for key in last + 1:
					var at: Vector3 = animation.track_get_key_value(track, key)
					animation.track_set_key_value(track, key, Vector3(0, at.y, 0))
		animation.loop_mode = Animation.LOOP_LINEAR
		library.add_animation(clip, animation)
		print("%s: %.2f s, %.2f m/s, %d Spuren" % [clip, animation.length, animation.get_meta("speed", 0.0), animation.get_track_count()])
		scene.free()
	worker.free()
	print(error_string(ResourceSaver.save(library, FOLDER + "worker_animations.res", ResourceSaver.FLAG_COMPRESS)))
	quit()
