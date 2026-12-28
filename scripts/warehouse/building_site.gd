class_name BuildingSite
extends Node3D
## Baustelle südlich der Halle, dort wo sie als Nächstes wächst: Fundamente, Erdhügel, Bagger.
## Jede Erweiterung lässt weniger davon übrig.

const HALF := 27.4
## Im Osten endet der Sand an der Zufahrt zum Eingang.
const RIGHT := 25.3
const END := 57.0
const STEP := 0.8
## Erdhügel: x, z, Halbmesser, Höhe.
const MOUNDS: Array[Vector4] = [Vector4(-16, 20, 4.2, 1.7), Vector4(-1, 26, 5.0, 2.3), Vector4(20, 28, 3.2, 1.3), Vector4(-17, 38, 5.0, 2.5),
	Vector4(1, 44, 4.4, 1.8), Vector4(19.5, 46, 3.4, 1.4)]

var _south: float
var _noise := FastNoiseLite.new()
## Die Sandfläche als Netzdaten, sobald sie gerechnet ist.
var _ground := []


static func sand() -> ShaderMaterial:
	return Grounds.earth(Rect2(-HALF, -40.0, HALF * 2, END + 40.0), Color(0.6, 0.5, 0.38), 0.0, 0.0)


func _init(south: float) -> void:
	name = "Site"
	_south = south
	_noise.seed = 4
	_noise.frequency = 0.09


## Rechnet die Sandfläche nebenher, bevor die Baustelle ins Bild kommt: In einem Zug hielt sie es an.
func prepare(tree: SceneTree) -> void:
	var task := WorkerThreadPool.add_task(_shape_ground, false, "Baustelle")
	# Spätestens nach ein paar Bildern geht es weiter, auch wenn der Rechner gerade überlastet ist.
	for i in 6:
		if WorkerThreadPool.is_task_completed(task):
			break
		await tree.process_frame
	WorkerThreadPool.wait_for_task_completion(task)


func _ready() -> void:
	_build_ground()
	var geo := Geo.new()
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	add_child(body)
	_build_foundations(geo, body)
	_build_digger(geo, body, Vector3(13.5, 0.05, minf(_south + 11.0, 49.0)))
	# Bewehrungsstahl und Baucontainer am Rand
	var rust := Geo.material(Color(0.32, 0.15, 0.08), 0.8, 0.3)
	for i in 9:
		geo.rod(rust, 0.05, Vector3(-9.5 + (i % 5) * 0.14, 0.15 + (i / 5) * 0.12, 47.0), Vector3(-9.5 + (i % 5) * 0.14, 0.15 + (i / 5) * 0.12, 51.0), 6)
	var cabin := Vector3(22.4, 0, 54.4)
	geo.box(Geo.paint(Color(0.85, 0.86, 0.84)), Vector3(2.5, 2.6, 5.4), cabin + Vector3(0, 1.35, 0), Vector3.ZERO, 0.04)
	geo.box(Geo.paint(Color(0.1, 0.25, 0.5)), Vector3(2.54, 0.3, 5.44), cabin + Vector3(0, 2.45, 0))
	geo.box(Geo.material(Color(0.05, 0.07, 0.09), 0.1), Vector3(0.04, 0.9, 1.4), cabin + Vector3(-1.26, 1.5, 1.2))
	geo.box(Geo.paint(Color(0.3, 0.32, 0.34)), Vector3(0.04, 2.0, 0.9), cabin + Vector3(-1.26, 1.05, -1.2))
	Geo.collider(body, Vector3(2.5, 2.7, 5.4), cabin + Vector3(0, 1.35, 0))
	geo.instance(self, "Things")
	for node: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		node.layers = Layers.OUTDOOR


## Sandfläche als Höhenfeld mit ausgefranstem Rand; Farbe je Punkt: feucht, trocken, Fahrspuren.
func _shape_ground() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var from := _south + 0.4
	var columns := ceili((HALF + RIGHT) / STEP)
	var rows := ceili((END - from) / STEP)
	for row in rows + 1:
		for column in columns + 1:
			var at := Vector2(minf(-HALF + column * STEP, RIGHT), minf(from + row * STEP, END))
			tool.set_color(_color(at))
			tool.set_uv(at * 0.2)
			tool.add_vertex(Vector3(at.x, height(at), at.y))
	for row in rows:
		for column in columns:
			var i := row * (columns + 1) + column
			for corner: int in [i, i + 1, i + columns + 1, i + 1, i + columns + 2, i + columns + 1]:
				tool.add_index(corner)
	tool.generate_normals()
	_ground = tool.commit_to_arrays()


func _build_ground() -> void:
	if _ground.is_empty():
		_shape_ground()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _ground)
	_ground = []
	var look := sand()
	look.set_shader_parameter("dug", 1.0)
	var ground := MeshInstance3D.new()
	ground.name = "Sand"
	ground.mesh = mesh
	ground.material_override = look
	add_child(ground)


func height(at: Vector2) -> float:
	var edge := minf(minf(at.x + HALF, RIGHT - at.x), END - at.y) + _noise.get_noise_2dv(at * 3.0) * 2.5
	var result := lerpf(0.01, 0.035, smoothstep(0.2, 1.6, edge)) + 0.018 * _noise.get_noise_2dv(at * 2.0)
	for mound in MOUNDS:
		if _has_mound(mound):
			var far := at.distance_to(Vector2(mound.x, mound.y)) / mound.z + _noise.get_noise_2dv(at * 4.0) * 0.35
			result += mound.w * smoothstep(1.0, 0.1, far)
	return result


func _has_mound(mound: Vector4) -> bool:
	return mound.y - mound.z > _south + 2.0


func _color(at: Vector2) -> Color:
	var wet := smoothstep(0.05, 0.45, _noise.get_noise_2dv(at * 1.3 + Vector2(90, 0)))
	var tone := Color(1, 1, 1).lerp(Color(0.5, 0.43, 0.36), wet * 0.75)
	# Fahrspuren der Baumaschinen
	for x: float in [4.6, 6.4]:
		var off := absf(at.x - x - 1.5 * sin(at.y * 0.13))
		tone = tone.lerp(Color(1.25, 1.2, 1.1), 0.6 * smoothstep(0.9, 0.2, off))
	return tone


## Genau dort, wo später Stützen und Wände der Halle stehen.
func _build_foundations(geo: Geo, body: StaticBody3D) -> void:
	var fresh := Geo.textured("concrete", Color(0.8, 0.8, 0.77), 0.4, 1.0, 0.0, true)
	var rust := Geo.material(Color(0.32, 0.15, 0.08), 0.8, 0.3)
	var z := Hall.NORTH + 9.0
	while z < Hall.MAX_SOUTH:
		if z > _south + 1.5:
			for x: float in [-8.0, 8.0]:
				geo.box(fresh, Vector3(1.8, 0.3, 1.8), Vector3(x, 0.18, z), Vector3.ZERO, 0.03)
				for i in 4:
					var corner := Vector3(0.2, 0, 0.2).rotated(Vector3.UP, i * PI / 2)
					geo.rod(rust, 0.018, Vector3(x, 0.3, z) + corner, Vector3(x, 1.25, z) + corner, 5)
				Geo.collider(body, Vector3(1.8, 0.7, 1.8), Vector3(x, 0.35, z))
		z += 9.0
	var length := Hall.MAX_SOUTH - _south - 1.0
	for x: float in [Hall.WEST, Hall.EAST]:
		geo.box(fresh, Vector3(0.6, 0.16, length), Vector3(x, 0.11, _south + 1.0 + length / 2))
	geo.box(fresh, Vector3(Hall.EAST - Hall.WEST, 0.158, 0.6), Vector3(0, 0.11, Hall.MAX_SOUTH))
	for mound in MOUNDS:
		if _has_mound(mound):
			var core := CollisionShape3D.new()
			var shape := CylinderShape3D.new()
			shape.radius = mound.z * 0.62
			shape.height = mound.w
			core.shape = shape
			core.position = Vector3(mound.x, mound.w / 2, mound.y)
			body.add_child(core)


## Kettenbagger, Ausleger nach Westen.
func _build_digger(geo: Geo, body: StaticBody3D, at: Vector3) -> void:
	var yellow := Geo.paint(Color(0.95, 0.62, 0.05))
	var dark := Geo.material(Color(0.06, 0.06, 0.065), 0.7)
	var steel := Geo.material(Color(0.6, 0.6, 0.62), 0.35, 0.8)
	for side: float in [-1.0, 1.0]:
		geo.box(dark, Vector3(3.8, 0.75, 0.55), at + Vector3(0, 0.38, side * 1.1), Vector3.ZERO, 0.2)
	geo.box(dark, Vector3(2.0, 0.4, 1.8), at + Vector3(0, 0.6, 0))
	geo.box(yellow, Vector3(3.2, 1.0, 2.5), at + Vector3(0.5, 1.45, 0), Vector3.ZERO, 0.12)
	geo.box(dark, Vector3(0.7, 0.9, 2.4), at + Vector3(2.1, 1.45, 0), Vector3.ZERO, 0.15)
	geo.box(yellow, Vector3(1.5, 1.35, 1.1), at + Vector3(-0.55, 2.4, 0.68), Vector3.ZERO, 0.08)
	geo.box(Geo.material(Color(0.05, 0.08, 0.1), 0.08), Vector3(1.53, 0.75, 1.13), at + Vector3(-0.58, 2.5, 0.68), Vector3.ZERO, 0.05)
	var joint := at + Vector3(-1.0, 1.7, -0.3)
	var knee := at + Vector3(-3.6, 4.0, -0.3)
	var wrist := at + Vector3(-5.4, 1.5, -0.3)
	for part: Array in [[joint, knee, 0.45], [knee, wrist, 0.34]]:
		var way: Vector3 = part[1] - part[0]
		geo.box(yellow, Vector3(way.length() + 0.3, part[2], 0.34), (part[0] + part[1]) / 2, Vector3(0, 0, rad_to_deg(atan2(way.y, way.x))), 0.05)
	geo.rod(steel, 0.07, at + Vector3(-1.2, 2.3, -0.3), at + Vector3(-2.7, 3.5, -0.3))
	geo.rod(steel, 0.06, at + Vector3(-3.1, 4.2, -0.3), at + Vector3(-4.5, 3.2, -0.3))
	geo.box(dark, Vector3(0.9, 0.8, 1.1), wrist + Vector3(0.1, -0.4, 0), Vector3(0, 0, 25), 0.1)
	Geo.collider(body, Vector3(4.0, 3.0, 2.8), at + Vector3(0.3, 1.5, 0))
