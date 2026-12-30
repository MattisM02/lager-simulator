extends SceneTree
## Der Hörer im Ohr: an allen Köpfen von beiden Seiten und zusammen mit Frisuren, Brillen und Mützen.
##   godot --path . --audio-driver Dummy --screen 1 --resolution 400x400 -s res://tools/ear_show.gd -- <Datei.jpg>

const HATS := {
	"Helm": {}, "Gehen ohne Helm": {&"bare": 1}, "Locken": {&"bare": 1, &"hairdo": 2}, "Kinnlang": {&"bare": 1, &"hairdo": 3},
	"Ohren groß": {&"bare": 1, &"ears": 8}, "Ohren klein": {&"bare": 1, &"ears": 0},
}
const WITH: Array[StringName] = [&"strickmuetze", &"kappe", &"sonnenbrille", &"sternbrille", &"schutzbrille", &"bleistift", &"kopfhoerer", &"paketkopf", &"zylinder", &"klebebandkrone", &"obstschale", &"pylonhut"]

var _camera := Camera3D.new()
var _avatar := Avatar.new()
var _sheet := Image.create(2700, 1500, false, Image.FORMAT_RGB8)
var _at := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	root.msaa_3d = Viewport.MSAA_4X
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.32, 0.35, 0.38)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.8, 0.86, 0.95)
	world.environment.ambient_light_energy = 0.6
	world.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	root.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.4
	sun.rotation_degrees = Vector3(-35, 60, 0)
	root.add_child(sun)
	root.add_child(_camera)
	_camera.fov = 24.0
	_camera.make_current()
	root.add_child(_avatar)
	for body: int in [0, 2]:
		for head in Looks.HEADS[body == 2].size():
			var look := {&"body": body, &"head": head, &"bare": 1}
			await _shoot({"look": look, "worn": {&"ohr": &"einzelhoerer"}}, 90.0, 0.34)
	await _shoot({"look": {&"bare": 1}, "worn": {&"ohr": &"einzelhoerer"}}, 40.0, 0.7)
	await _shoot({"look": {&"bare": 1}, "worn": {&"ohr": &"einzelhoerer"}}, -90.0, 0.7)
	await _shoot({"look": {&"bare": 1}, "worn": {&"ohr": &"einzelhoerer"}}, 0.0, 0.7)
	await _shoot({"look": {}, "worn": {&"ohr": &"einzelhoerer"}}, 60.0, 2.2)
	# Bart und Kiefer ganz breit, von der Seite und von schräg vorn
	for body: int in [0, 2]:
		for head in Looks.HEADS[body == 2].size():
			var look := {&"body": body, &"head": head, &"bare": 1, &"beard": 8, &"jaw": 8, &"cheeks": 8, &"wide": 8, &"ears": 8 if head % 2 else 0}
			await _shoot({"look": look, "worn": {&"ohr": &"einzelhoerer"}}, 50.0, 0.34)
	for hat: String in HATS:
		await _shoot({"look": HATS[hat], "worn": {&"ohr": &"einzelhoerer"}}, 70.0, 0.6)
	await _shoot({"look": {&"body": 2, &"head": 1, &"bare": 1, &"hairdo": 3}, "worn": {&"ohr": &"einzelhoerer"}}, 70.0, 0.6)
	for id in WITH:
		await _shoot({"look": {}, "worn": {&"ohr": &"einzelhoerer", Wearables.LIST[id].slot: id}}, 70.0, 0.6)
	_sheet.save_jpg(OS.get_cmdline_user_args()[0], 0.92)
	quit()


func _shoot(what: Dictionary, angle: float, far: float) -> void:
	_avatar.wear(what)
	for frame in 10:
		_avatar.update(null, 0.0, false, 0.0, false)
		await process_frame
	var skeleton: Skeleton3D = _avatar.find_children("*", "Skeleton3D", true, false)[0]
	var head := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 Head"))
	var spot := head.origin + Vector3(0, 0.06, 0)
	if angle == 90.0:
		spot += Vector3(0.08, 0, 0)
	var way := Basis(Vector3.UP, deg_to_rad(-angle)) * Vector3(0, 0.06, -1)
	_camera.look_at_from_position(spot + way * far * 1.4, spot)
	await process_frame
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	shot.convert(Image.FORMAT_RGB8)
	shot.resize(300, 300, Image.INTERPOLATE_LANCZOS)
	_sheet.blit_rect(shot, Rect2i(0, 0, 300, 300), Vector2i(_at % 9 * 300, _at / 9 * 300))
	_at += 1
