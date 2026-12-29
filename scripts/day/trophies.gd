class_name Trophies
extends Node3D
## Andenken an die Meilensteine auf dem Sideboard im Büro: je einer ein kleines Stück auf einem Sockel.
## Mit jeder Stufe wächst es, erst Holz, dann Bronze, Silber und Gold. Ohne Stufe steht nur der leere Sockel da.
## Zählen und belohnen tut Progress.MILESTONES, hier sieht man es nur.

const STEP := 0.29
## Ab so vielen Stufen das nächste Material.
const METALS := [[0, Color(0.5, 0.33, 0.19), 0.0, 0.8], [2, Color(0.56, 0.3, 0.13), 0.85, 0.4], [4, Color(0.72, 0.74, 0.77), 0.95, 0.25], [7, Color(0.72, 0.46, 0.12), 0.95, 0.3]]
const LEAST := 0.8
const MOST := 1.25

var _progress: Progress
var _shown := {}


func _init(progress: Progress) -> void:
	_progress = progress


func _ready() -> void:
	refresh()
	_progress.milestone_reached.connect(func(_id: StringName, _tier: int) -> void: refresh())


static func metal_of(tier: int) -> int:
	var result := 0
	for i in METALS.size():
		if tier >= METALS[i][0]:
			result = i
	return result


func refresh() -> void:
	var ids := Progress.MILESTONES.keys()
	for i in ids.size():
		var tier := _progress.tier(ids[i])
		if _shown.get(ids[i], -1) == tier:
			continue
		_shown[ids[i]] = tier
		var old := get_node_or_null(String(ids[i]))
		if old:
			remove_child(old)
			old.queue_free()
		var geo := Geo.new()
		geo.box(Geo.material(Color(0.05, 0.045, 0.045), 0.35), Vector3(0.17, 0.05, 0.17), Vector3(0, 0.025, 0), Vector3.ZERO, 0.006)
		if tier > 0:
			var data: Array = METALS[metal_of(tier)]
			_shape(geo, Geo.material(data[1], data[3], data[2]), ids[i])
		var piece := geo.instance(self, String(ids[i]), true)
		piece.position.x = (i - (ids.size() - 1) / 2.0) * STEP
		piece.rotation.y = deg_to_rad(8.0 - 4.0 * (i * 3 % 5))
		piece.scale = Vector3.ONE * lerpf(LEAST, MOST, minf(tier / 9.0, 1.0))


## Alle stehen auf dem Sockel, höchstens 22 cm hoch.
static func _shape(geo: Geo, mat: Material, id: StringName) -> void:
	const FOOT := 0.05
	match id:
		&"shipped":
			geo.box(mat, Vector3(0.075, 0.075, 0.13), Vector3(0, FOOT + 0.065, 0.015), Vector3.ZERO, 0.005)
			geo.box(mat, Vector3(0.07, 0.055, 0.04), Vector3(0, FOOT + 0.05, -0.075), Vector3.ZERO, 0.01)
			for x: float in [-0.036, 0.036]:
				for z: float in [-0.07, 0.05]:
					geo.cylinder(mat, 0.02, 0.014, Vector3(x, FOOT + 0.02, z), Vector3(0, 0, 90), -1.0, 14)
		&"crates":
			for i in 3:
				geo.box(mat, Vector3(0.12, 0.05, 0.09), Vector3((i % 2) * 0.012, FOOT + 0.028 + i * 0.054, 0), Vector3(0, i * 9, 0), 0.006)
		&"stored":
			for x: float in [-0.06, 0.06]:
				geo.box(mat, Vector3(0.012, 0.2, 0.07), Vector3(x, FOOT + 0.1, 0))
			for y: float in [0.05, 0.12, 0.19]:
				geo.box(mat, Vector3(0.13, 0.01, 0.07), Vector3(0, FOOT + y, 0))
			geo.box(mat, Vector3(0.045, 0.045, 0.05), Vector3(-0.026, FOOT + 0.078, 0))
			geo.box(mat, Vector3(0.045, 0.045, 0.05), Vector3(0.028, FOOT + 0.148, 0))
		&"precise":
			geo.rod(mat, 0.008, Vector3(0, FOOT, 0), Vector3(0, FOOT + 0.06, 0), 8)
			for ring: float in [0.075, 0.045]:
				_ring(geo, mat, ring, 0.007, Vector3(0, FOOT + 0.13, 0))
			geo.sphere(mat, 0.018, Vector3(0, FOOT + 0.13, 0), Vector3.ONE, 14)
		&"gripped":
			geo.box(mat, Vector3(0.075, 0.08, 0.03), Vector3(0, FOOT + 0.06, 0), Vector3.ZERO, 0.012)
			for i in 4:
				geo.rod(mat, 0.009, Vector3(-0.027 + i * 0.018, FOOT + 0.09, 0), Vector3(-0.036 + i * 0.024, FOOT + [0.15, 0.17, 0.165, 0.14][i], 0), 8)
			geo.rod(mat, 0.01, Vector3(0.035, FOOT + 0.05, 0), Vector3(0.068, FOOT + 0.095, 0), 8)
		&"driven":
			geo.rod(mat, 0.008, Vector3(0, FOOT, 0), Vector3(0, FOOT + 0.05, 0), 8)
			_ring(geo, mat, 0.075, 0.009, Vector3(0, FOOT + 0.13, 0))
			for turn: float in [90.0, 210.0, 330.0]:
				geo.rod(mat, 0.008, Vector3(0, FOOT + 0.13, 0), Vector3(cos(deg_to_rad(turn)), sin(deg_to_rad(turn)), 0) * 0.07 + Vector3(0, FOOT + 0.13, 0), 8)
			geo.sphere(mat, 0.02, Vector3(0, FOOT + 0.13, 0), Vector3(1, 1, 0.6), 12)
		&"earned":
			for i in 5:
				geo.cylinder(mat, 0.05, 0.014, Vector3(0.006 * (i % 2), FOOT + 0.008 + i * 0.016, 0), Vector3.ZERO, -1.0, 24)
			geo.cylinder(mat, 0.05, 0.014, Vector3(0, FOOT + 0.135, 0), Vector3(80, 0, 0), -1.0, 24)
		_:
			geo.rod(mat, 0.012, Vector3(-0.03, FOOT + 0.02, 0), Vector3(0.03, FOOT + 0.14, 0), 10)
			_ring(geo, mat, 0.024, 0.009, Vector3(0.042, FOOT + 0.165, 0))
			geo.sphere(mat, 0.022, Vector3(-0.032, FOOT + 0.02, 0), Vector3.ONE, 12)


static func _ring(geo: Geo, mat: Material, radius: float, thick: float, at: Vector3) -> void:
	const PARTS := 20
	for i in PARTS:
		var from := Vector3(cos(i * TAU / PARTS), sin(i * TAU / PARTS), 0) * radius
		var to := Vector3(cos((i + 1) * TAU / PARTS), sin((i + 1) * TAU / PARTS), 0) * radius
		geo.rod(mat, thick, at + from, at + to, 8)
