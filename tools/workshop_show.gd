extends SceneTree
## Bilder der Palettenwerkstatt vor einer schlichten Wand, dazu Flächen und Dreiecke:
##   godot --path . --audio-driver Dummy --screen 1 --resolution 1280x720 -s res://tools/workshop_show.gd -- <Ordner>

const WIDE := 7.5
const DEEP := 9.0
const HIGH := 3.75
const VIEWS := {
	"ganz": [Vector3(0.6, 1.9, 7.4), Vector3(0, 1.0, 0.6), 72.0], "bank": [Vector3(0.5, 1.72, 2.6), Vector3(0.05, 1.12, 0.3), 70.0],
	"links": [Vector3(1.2, 1.7, 4.6), Vector3(-3.4, 0.8, 2.2), 74.0], "rechts": [Vector3(-1.2, 1.7, 5.6), Vector3(3.2, 0.6, 2.2), 72.0],
	"nah": [Vector3(0.7, 1.45, 1.5), Vector3(0.55, 0.92, 0.5), 60.0],
}


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var folder := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(folder)
	Wear.apply()
	var stage := Node3D.new()
	root.add_child(stage)
	var shell := Geo.new()
	var wall := Wear.concrete(Color(0.72, 0.73, 0.72), 0.4)
	shell.box(Wear.concrete(Color(0.5, 0.5, 0.49), 0.5), Vector3(WIDE + 6, 0.1, DEEP + 6), Vector3(0, -0.05, DEEP / 2))
	shell.box(wall, Vector3(WIDE, HIGH, 0.1), Vector3(0, HIGH / 2, -0.05))
	shell.box(wall, Vector3(0.1, HIGH, DEEP), Vector3(-WIDE / 2 - 0.05, HIGH / 2, DEEP / 2))
	shell.box(wall, Vector3(0.1, HIGH, DEEP), Vector3(WIDE / 2 + 0.05, HIGH / 2, DEEP / 2))
	shell.box(wall, Vector3(WIDE, 0.1, DEEP), Vector3(0, HIGH + 0.05, DEEP / 2))
	shell.instance(stage)
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.environment.ambient_light_color = Color(0.8, 0.86, 0.95)
	sky.environment.ambient_light_energy = 0.8
	sky.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	sky.environment.ssao_enabled = true
	stage.add_child(sky)
	var shop := Workshop.new(WIDE, DEEP, HIGH)
	stage.add_child(shop)
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.make_current()
	var mesh := (shop.get_node("WorkshopMesh") as MeshInstance3D).mesh
	var triangles := 0
	for i in mesh.get_surface_count():
		triangles += mesh.surface_get_array_index_len(i) / 3
	print("WERKSTATT %d Flächen, %d Dreiecke" % [mesh.get_surface_count(), triangles])
	for view: String in VIEWS:
		camera.position = VIEWS[view][0]
		camera.look_at(VIEWS[view][1])
		camera.fov = VIEWS[view][2]
		for i in 12:
			await process_frame
		root.get_texture().get_image().save_png("%s/%s.png" % [folder, view])
	quit()
