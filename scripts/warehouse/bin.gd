class_name Bin
extends StaticBody3D
## Müllbehälter für Kaputtes: Man stellt sich davor und wirft hinein, was man an Bruch in den Händen hat.

const SIZE := Vector3(1.25, 1.05, 0.95)

static var _mesh: ArrayMesh


func _init() -> void:
	add_to_group("bins")
	name = "Bin"
	collision_layer = Layers.SOLID
	collision_mask = 0
	if _mesh == null:
		_mesh = _build()
	var look := MeshInstance3D.new()
	look.mesh = _mesh
	look.layers = Layers.INDOOR
	add_child(look)
	Geo.collider(self, SIZE, Vector3(0, SIZE.y / 2, 0))


static func _build() -> ArrayMesh:
	var geo := Geo.new()
	var steel := Geo.material(Color(0.2, 0.24, 0.27), 0.7)
	var edge := Geo.material(Color(0.12, 0.13, 0.14), 0.6)
	var inside := Geo.material(Color(0.05, 0.05, 0.05), 0.95)
	var label := Geo.material(Color(0.85, 0.7, 0.12), 0.7)
	for side: float in [-1.0, 1.0]:
		geo.box(steel, Vector3(0.05, 0.85, SIZE.z), Vector3(side * (SIZE.x / 2 - 0.025), 0.58, 0))
		geo.box(steel, Vector3(SIZE.x, 0.85, 0.05), Vector3(0, 0.58, side * (SIZE.z / 2 - 0.025)))
		geo.box(edge, Vector3(0.08, 0.06, SIZE.z + 0.04), Vector3(side * SIZE.x / 2, 1.02, 0))
		geo.box(edge, Vector3(SIZE.x + 0.04, 0.06, 0.08), Vector3(0, 1.02, side * SIZE.z / 2))
		geo.box(label, Vector3(0.5, 0.1, 0.01), Vector3(0, 0.7, side * (SIZE.z / 2 + 0.003)))
		for x: float in [-0.45, 0.45]:
			geo.cylinder(edge, 0.08, 0.05, Vector3(x, 0.08, side * 0.35), Vector3(0, 0, 90))
	geo.box(inside, Vector3(SIZE.x - 0.1, 0.03, SIZE.z - 0.1), Vector3(0, 0.62, 0))
	return geo.mesh()
