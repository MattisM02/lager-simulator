extends SceneTree
## Filmt und misst die Grundbewegungen der Figuren auf einer leeren Bühne: Stehen, Gehen, Rennen, Anhalten, Drehen, Kurve, Bücken.
##   Messen und aufnehmen, ohne Fenster:  godot --headless --fixed-fps 60 --path . -s res://tools/motion_show.gd -- auf=<Datei> [nur=gehen,kurve] [person=1]
##   Filmen, mehrere Aufnahmen nebeneinander (etwa vorher und nachher), braucht ein Fenster:
##                                        godot --path . -s res://tools/motion_show.gd -- film=<Ordner> von=<Datei>,<Datei> [nur=…]
## Der Film ist eine Folge von Bildern mit 30 je Sekunde, dazu ein Kontaktblatt je Aufnahme.
## Gemessen wird am fertigen Skelett:
##   rutscht  Tempo des ruhigsten Punkts am Boden (Ferse oder Ballen eines Fußes), Mitte und 95 %, in cm/s
##   ruck     größte Drehung eines Knochens zum Vorgänger in einem Bild, in Grad, Oberkörper und Beine getrennt
##   gegen    Becken gegen Schultern, ganzer Ausschlag um die Hochachse, in Grad
##   arme     ganzer Schwung der Oberarme vor und zurück, in Grad
##   hüfte    Weg der Hüfte auf/ab und zur Seite, in cm

const CELL := Vector2i(200, 300)
const COLUMNS := 12
## Bei jedem so vielten Bild wird aufgenommen.
const EVERY := 2
## Länge in Sekunden
const MOTIONS := {"stehen": 12.0, "gehen": 3.0, "rennen": 2.0, "sprint": 2.0, "bremsen": 2.5, "losrennen": 3.2, "rennkurve": 2.4, "anhalten": 4.0, "drehen": 3.0, "kurve": 3.0, "seitlich": 2.5, "buecken": 3.0}
const WALK := 1.45
## So schnell läuft die Spielfigur, und so schnell sprintet sie.
const RUN := 4.5
const SPRINT := 6.3
const BRAKE := 35.0

var _who: Avatar
var _skeleton: Skeleton3D
var _camera := Camera3D.new()
var _speed := 0.0
var _watch: MotionWatch
var _take := []
var _count := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	create_timer(220.0, true, false, true).timeout.connect(quit)
	await process_frame
	var values := {"nur": "", "person": "1", "auf": "", "film": "", "von": ""}
	for arg in OS.get_cmdline_user_args():
		values[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	var motions := MOTIONS.keys().filter(func(motion: String) -> bool: return values.nur == "" or motion in values.nur.split(","))
	if values.film != "":
		await _film(values.film, values.von.split(","), motions, int(values.person))
	else:
		await _record(values.auf, motions, int(values.person))
	quit()


func _record(path: String, motions: Array, person: int) -> void:
	var takes := {"person": person}
	# Die Füße setzt nur, wer nah an der Kamera ist.
	_stage()
	for motion: String in motions:
		# Eine neue Liste, sonst hinge der Vorlauf noch an der letzten Aufnahme.
		_take = []
		_make(person)
		_watch = MotionWatch.new(_skeleton)
		_watch.legs = _who._rig.legs
		_skeleton.skeleton_updated.connect(_measure)
		# Einschwingen in dem Zustand, mit dem die Bewegung beginnt
		for i in 90:
			_pose(motion, (i - 90) / 60.0)
			await process_frame
		_watch.clear()
		_take = []
		for i in int(MOTIONS[motion] * 60):
			_pose(motion, i / 60.0)
			await process_frame
		takes[motion] = _take
		_tell(motion)
		_who.queue_free()
		await process_frame
	if path != "":
		FileAccess.open_compressed(path, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD).store_var(takes)


func _film(folder: String, paths: PackedStringArray, motions: Array, person: int) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	_stage()
	var all := []
	var sheets: Array[Image] = []
	for path in paths:
		all.append(FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD).get_var())
		sheets.append(Image.create(CELL.x * COLUMNS, CELL.y * motions.size(), false, Image.FORMAT_RGB8))
	var people: Array[Avatar] = []
	for take: Dictionary in all:
		_make(take.get("person", person))
		_who.process_mode = Node.PROCESS_MODE_DISABLED
		(_who.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer).stop()
		for modifier: SkeletonModifier3D in _skeleton.find_children("*", "SkeletonModifier3D", true, false):
			modifier.active = false
		people.append(_who)
	var number := 0
	for row in motions.size():
		var motion: String = motions[row]
		var count: int = all[0][motion].size()
		for i in count:
			# Oben von der Seite, unten von schräg vorn
			var strip := Image.create(CELL.x * 2 * all.size(), CELL.y * 4, false, Image.FORMAT_RGB8)
			for n in all.size():
				var frame: Array = all[n][motion][mini(i, all[n][motion].size() - 1)]
				for who in people:
					who.visible = who == people[n]
				_who = people[n]
				_skeleton = _who.find_children("Skeleton3D", "Skeleton3D", true, false)[0]
				_who.transform = frame[0]
				for bone in _skeleton.get_bone_count():
					_skeleton.set_bone_pose(bone, frame[1][bone])
				for view in 2:
					_look_at_it(motion, view == 1)
					await process_frame
					await RenderingServer.frame_post_draw
					var image := root.get_texture().get_image()
					image.convert(Image.FORMAT_RGB8)
					image.resize(int(CELL.y * 2.0 * image.get_width() / image.get_height()), CELL.y * 2, Image.INTERPOLATE_LANCZOS)
					var part := image.get_region(Rect2i(image.get_width() / 2 - CELL.x, 0, CELL.x * 2, CELL.y * 2))
					strip.blit_rect(part, Rect2i(Vector2i.ZERO, part.get_size()), Vector2i(n * CELL.x * 2, view * CELL.y * 2))
					if view == 0 and i * COLUMNS % count < COLUMNS:
						part.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
						sheets[n].blit_rect(part, Rect2i(Vector2i.ZERO, CELL), Vector2i(i * COLUMNS / count * CELL.x, row * CELL.y))
			strip.save_jpg(folder.path_join("b%04d.jpg" % number), 0.85)
			number += 1
	for n in sheets.size():
		sheets[n].save_jpg(folder.path_join("blatt%d.jpg" % n), 0.88)


var _goes := 0.0


func _make(person: int) -> void:
	_who = Avatar.new()
	_who.outfit = Crew.outfit(person)
	_who.steps_in_place = true
	root.add_child(_who)
	_skeleton = _who.find_children("Skeleton3D", "Skeleton3D", true, false)[0]


## Wo die Figur zur Zeit t ist, wohin sie schaut und wie schnell sie geht.
func _pose(motion: String, t: float) -> void:
	var before := _who.position
	var stoop := 0.0
	match motion:
		"gehen": _who.position.z = -WALK * t
		"rennen": _who.position.z = -RUN * t
		"sprint": _who.position.z = -SPRINT * t
		"bremsen":
			# Aus dem Lauf in den Stand, so hart wie die Spielfigur bremst
			_who.position.z -= clampf(RUN - (t - 0.6) * BRAKE, 0.0, RUN) / 60.0
		"losrennen":
			# Aus dem Stand los, nach einer Sekunde Sprint, dann Stopp, so hart wie die Spielfigur
			var top := 0.0 if t < 0.5 or t > 2.2 else RUN if t < 1.3 else SPRINT
			_goes = move_toward(_goes, top, BRAKE / 60.0) if t > -1.4 else 0.0
			_who.position.z -= _goes / 60.0
		"rennkurve":
			var bend := PI * 0.75 * smoothstep(0.6, 1.8, t)
			_who.rotation.y = bend
			_who.position += Vector3(-sin(bend), 0, -cos(bend)) * SPRINT / 60.0
		"anhalten":
			# Anlaufen, gehen, anhalten, stehen: gleichmäßig mit 3 m/s²
			var ramp := WALK / 3.0
			var goes := clampf(t - 0.3, 0.0, 2.2)
			_who.position.z = -(WALK * (goes - ramp) if goes > ramp and goes < 2.2 - ramp else 1.5 * goes * goes if goes <= ramp
					else WALK * (2.2 - 2.0 * ramp) + WALK * ramp - 1.5 * (2.2 - goes) * (2.2 - goes)) - (WALK * ramp * 0.5 if goes > ramp and goes < 2.2 - ramp else 0.0)
		"drehen": _who.rotation.y = PI * smoothstep(0.4, 1.9, t)
		"kurve":
			var turn := PI * 0.5 * smoothstep(1.0, 1.7, t)
			_who.rotation.y = turn
			_who.position += Vector3(-sin(turn), 0, -cos(turn)) * WALK / 60.0
		"seitlich": _who.position.x = 0.9 * t
		"buecken": stoop = 0.75 * (smoothstep(0.3, 1.0, t) - smoothstep(1.7, 2.4, t))
	# Das allererste Bild springt an den Anfang des Vorlaufs.
	_speed = 0.0 if t < -1.49 else Vector2(_who.position.x - before.x, _who.position.z - before.z).length() * 60.0
	_who.stoop = stoop
	_who.update(null, _speed, false, 0.0, false)
	_look_at_it(motion)


func _look_at_it(motion: String, slanted := false) -> void:
	var at := _who.position + Vector3(0, 0.95, 0)
	var from := Vector3(0, 0.8, -5) if motion in ["stehen", "seitlich", "drehen"] else Vector3(5, 0.8, 0)
	_camera.look_at_from_position(at + (from.rotated(Vector3.UP, 0.95) if slanted else from), at)


func _stage() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 60, 0)
	root.add_child(sun)
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_COLOR
	air.environment.background_color = Color(0.55, 0.58, 0.62)
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color.WHITE
	air.environment.ambient_light_energy = 0.6
	root.add_child(air)
	# Ein Raster aus halben Metern: Daran sieht man, ob ein Fuß stehen bleibt.
	var geo := Geo.new()
	for i in 60:
		geo.box(Geo.material([Color(0.32, 0.33, 0.35), Color(0.42, 0.43, 0.45)][i % 2], 0.9), Vector3(20, 0.02, 0.5), Vector3(0, -0.01, 3.0 - i * 0.5))
	var ground := MeshInstance3D.new()
	ground.mesh = geo.mesh()
	root.add_child(ground)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = 2.15
	root.add_child(_camera)
	_camera.make_current()


func _measure() -> void:
	_count += 1
	if _count % EVERY == 0:
		var bones := []
		for bone in _skeleton.get_bone_count():
			bones.append(_skeleton.get_bone_pose(bone))
		_take.append([_who.transform.translated_local(_who._model.position), bones])
	_watch.measure(1.0 / 60.0)


func _tell(motion: String) -> void:
	print("%-9s rutscht %5.1f / %5.1f cm/s  ruck oben %4.1f° (%s) beine %4.1f° (%s)  gegen %4.1f°  arme %5.1f°  hüfte %4.1f auf/ab %4.1f seitlich" % [motion,
			_watch.slip(0.5), _watch.slip(0.95), _watch.jerk.upper, _watch.jerk_at.upper, _watch.jerk.legs, _watch.jerk_at.legs,
			_watch.width("against"), _watch.width("arm"), _watch.width("up"), _watch.width("side")])
