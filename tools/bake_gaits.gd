extends SceneTree
## Macht aus Rocketbox-Aufnahmen die Gangarten der Figuren und legt sie zu den übrigen Bewegungen (worker_animations.res):
##   godot --headless --path . -s res://tools/bake_gaits.gd -- <Ordner mit den FBX-Dateien>
## Die Dateien liegen nicht im Repo, siehe HERKUNFT.md. Alle Gangarten beginnen im selben Augenblick, wenn der linke Fuß
## aufsetzt, und laufen auf der Stelle; die Hüfte behält ihren Weg zur Seite, vor und zurück, denn dort liegt das Gewicht.
## An jeder Gangart steht:
##   speed    Tempo der Aufnahme (m/s)
##   shift    so viel Weg zur Seite fehlt der Hüfte in der Aufnahme (m)
##   stands   je Fuß (links, rechts), von wann bis wann er am Boden ist, als Anteil des Doppelschritts

const FOLDER := "res://assets/characters/worker/"
const GAITS := {"m_walk_neutral": "walk", "m_walk_neutral_01": "walk_calm", "m_walk_neutral_02": "walk_easy", "m_walk_cool_02": "walk_broad",
	"m_walk_fast_01": "walk_brisk", "f_walk_neutral": "walk_f", "f_walk_neutral_02": "walk_f_easy",
	"f_walk_fast_01": "walk_f_brisk", "m_run_neutral": "run", "m_run_fast_01": "sprint", "f_run_neutral": "run_f",
	"f_run_fast_01": "sprint_f"}
const FPS := 30.0
## So weit (m) wandert die Hüfte im Gehen von der Mitte zu jeder Seite.
const SHIFT := 0.016
## Ein Fuß steht, solange sich Ferse oder Ballen langsamer bewegt als dieser Anteil des Tempos und nah am Boden ist.
const CALM := 0.3
const LOW := 0.035
const BOTH := 0.06


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var people: Array[Node] = []
	for body: String in ["worker.fbx", "woman.scn"]:
		people.append((load(FOLDER + body) as PackedScene).instantiate())
		root.add_child(people[-1])
	var from := OS.get_cmdline_user_args()[0]
	var library: AnimationLibrary = load(FOLDER + "worker_animations.res")
	for old in library.get_animation_list():
		if library.get_animation(old).has_meta("stands"):
			library.remove_animation(old)
	for file: String in GAITS:
		var document := FBXDocument.new()
		var state := FBXState.new()
		if document.append_from_file(from.path_join(file + ".fbx"), state) != OK:
			push_error("Fehlt: " + file)
			continue
		var scene := document.generate_scene(state)
		var player: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
		var source := player.get_animation(player.get_animation_list()[0])
		if library.has_animation(GAITS[file]):
			library.remove_animation(GAITS[file])
		library.add_animation(GAITS[file], _bake(source, people[1 if file.begins_with("f_") else 0].get_node("Skeleton3D"), GAITS[file]))
		scene.free()
	print(error_string(ResourceSaver.save(library, FOLDER + "worker_animations.res", ResourceSaver.FLAG_COMPRESS)))
	quit()


func _bake(source: Animation, skeleton: Skeleton3D, title: String) -> Animation:
	var head := skeleton.find_bone("Bip01 Head")
	var root := -1
	var bones := {}
	for track in source.get_track_count():
		var bone := skeleton.find_bone(source.track_get_path(track).get_concatenated_subnames())
		if bone < 0 or skeleton.get_bone_parent(bone) == head:
			continue
		if source.track_get_type(track) == Animation.TYPE_POSITION_3D and bone == 0:
			root = track
		elif source.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			bones[bone] = track
	var long := source.length
	var count := roundi(long * FPS)
	var way := source.position_track_interpolate(root, long) - source.position_track_interpolate(root, 0.0)
	var speed := Vector2(way.x, way.z).length() / long
	var middle := Vector3.ZERO
	for i in count:
		middle += (source.position_track_interpolate(root, long * i / count) - way * i / count) / count
	# Wann welcher Fuß steht: einmal durchspielen, mit dem Weg der Aufnahme
	var feet := [["Bip01 L Foot", "Bip01 L Toe0"], ["Bip01 R Foot", "Bip01 R Toe0"]]
	var points := []
	for i in count + 1:
		skeleton.reset_bone_poses()
		for bone: int in bones:
			skeleton.set_bone_pose_rotation(bone, source.rotation_track_interpolate(bones[bone], long * i / count))
		skeleton.set_bone_pose_position(0, source.position_track_interpolate(root, long * i / count))
		var row := []
		for foot: Array in feet:
			for bone: String in foot:
				row.append(skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin)
		points.append(row)
	# Der tiefste Ballen berührt genau den Boden, egal wie lang die Beine der Aufnahme waren.
	var lift := INF
	for row: Array in points:
		lift = minf(lift, minf(row[1].y, row[3].y))
	lift = skeleton.get_bone_global_rest(skeleton.find_bone("Bip01 L Toe0")).origin.y - lift
	var stands := []
	for foot in 2:
		var down := []
		for i in count:
			var calm := false
			for point in [foot * 2, foot * 2 + 1]:
				var lowest := INF
				for row: Array in points:
					lowest = minf(lowest, row[point].y)
				var step: Vector3 = points[i + 1][point] - points[i][point]
				calm = calm or Vector2(step.x, step.z).length() * count / long < speed * CALM and points[i][point].y < lowest + LOW
			down.append(calm)
		# Der längste zusammenhängende Abschnitt, auch über das Ende hinweg
		var best := [0, 0]
		for start in count:
			var length := 0
			while length < count and down[(start + length) % count]:
				length += 1
			if length > best[1]:
				best = [start, length]
		stands.append(best)
	var first: int = stands[0][0]
	var baked := Animation.new()
	baked.length = long
	baked.loop_mode = Animation.LOOP_LINEAR
	var track := baked.add_track(Animation.TYPE_POSITION_3D)
	baked.track_set_path(track, "Skeleton3D:" + skeleton.get_bone_name(0))
	for i in count + 1:
		var part := ((i + first) % count) / float(count)
		var at := source.position_track_interpolate(root, long * part) - way * part - middle
		baked.position_track_insert_key(track, long * i / count, Vector3(at.x, at.y + middle.y + lift, at.z))
	for bone: int in bones:
		track = baked.add_track(Animation.TYPE_ROTATION_3D)
		baked.track_set_path(track, "Skeleton3D:" + skeleton.get_bone_name(bone))
		for i in count + 1:
			baked.rotation_track_insert_key(track, long * i / count, source.rotation_track_interpolate(bones[bone], long * ((i + first) % count) / count))
	baked.optimize()
	baked.set_meta("speed", speed)
	# Manche Aufnahmen halten die Hüfte genau auf der Mitte. Was am üblichen Weg fehlt, gibt Legs dazu.
	var sides := []
	for i in count:
		sides.append(source.position_track_interpolate(root, long * i / count).x)
	baked.set_meta("shift", maxf(SHIFT - (sides.max() - sides.min()) * 0.5, 0.0) if speed < 2.0 else 0.0)
	var parts := []
	for foot in 2:
		var start := posmod(stands[foot][0] - first, count) / float(count)
		parts.append(Vector2(start, start + stands[foot][1] / float(count)))
	if speed < 2.0:
		# Wer geht, hat immer einen Fuß am Boden, beim Wechsel kurz beide.
		parts[0].y = maxf(parts[0].y, parts[1].x + BOTH)
		parts[1].y = maxf(parts[1].y, 1.0 + BOTH)
	baked.set_meta("stands", parts)
	print("%-13s %.2f s %.2f m/s  Hüfte y %.3f (%+.3f)  steht links %.2f-%.2f rechts %.2f-%.2f  %d Spuren" % [title, long, speed, middle.y + lift, lift,
			parts[0].x, parts[0].y, parts[1].x, parts[1].y, baked.get_track_count()])
	return baked
