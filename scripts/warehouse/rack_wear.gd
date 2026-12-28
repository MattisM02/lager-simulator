class_name RackWear
extends RefCounted
## Gebrauchte Regale: wenige Netze, die sich alle Regale teilen. Gedreht aufgestellt ergibt jedes zwei Ansichten.
## Ob ein Regal leicht oder mittel abgenutzt ist, würfelt Wear nach seinem Platz.

## So alt gelten Regale aus der Startausstattung und aus alten Spielständen.
const USED := 1000
## Ein gekauftes Regal ist neu, zeigt ab FIRST Beanspruchung leichte Spuren und ab SECOND die Stufe seines Platzes.
const FIRST := 15
const SECOND := 45
## Was eine eingelagerte Palette zählt, und ein Rempler je m/s.
const STORE := 1
const BUMP := 12.0

## Plätze in der Liste der Netze; ab MEDIUM folgen die Varianten aus DENTS.
const NEW := 0
const LIGHT := 1
const MEDIUM := 2

## Je Netz die Dellen bei voller Abnutzung: [Ort im Regal, Umkreis, Stoß].
const DENTS := [
	[
		[Vector3(1.4, 0.42, -0.5), 0.3, Vector3(-0.04, 0.0, 0.11)],
		[Vector3(-1.4, 0.37, -0.1), 0.34, Vector3(0.12, -0.04, 0.0)],
		[Vector3(-0.95, 1.95, 0.5), 0.26, Vector3(0.0, 0.04, -0.09)],
	],
	[
		[Vector3(1.4, 0.38, 0.5), 0.42, Vector3(-0.07, 0.0, -0.17)],
		[Vector3(1.4, 0.27, -0.12), 0.42, Vector3(-0.19, -0.07, 0.0)],
		[Vector3(-1.4, 0.8, 0.5), 0.24, Vector3(0.02, 0.0, -0.05)],
		[Vector3(0.95, 1.95, 0.5), 0.3, Vector3(0.0, -0.07, -0.1)],
		[Vector3(-0.8, 1.95, -0.5), 0.22, Vector3(0.0, 0.03, 0.05)],
	],
]

static var _meshes: Array[ArrayMesh] = []
static var _key := []


## Gibt dem Regal das Netz, das zu seinem Alter und Platz passt. visual liegt gerade im Regal.
static func dress(rack: Rack, visual: MeshInstance3D) -> void:
	var at := Vector2(rack.global_position.x, rack.global_position.z)
	visual.mesh = _all()[look(at, rack.use)]
	visual.rotation.y = PI if Wear.chance(at, 1) < 0.5 else 0.0


## Welches Netz ein Regal an diesem Platz trägt.
static func look(at: Vector2, use := USED) -> int:
	if use < FIRST:
		return NEW
	if use < SECOND or not Wear.is_medium(at):
		return LIGHT
	return MEDIUM + int(Wear.chance(at, 2) * 0.999 * DENTS.size())


static func _all() -> Array[ArrayMesh]:
	var key := [Site.current, Wear.MEDIUM]
	if _key != key:
		_key = key
		_meshes.clear()
		for dents: Array in [[], []] + DENTS:
			var geo := Geo.new()
			Rack.add_all(geo)
			Wear.dent(geo, dents)
			Wear.grade(geo, minf(_meshes.size() * 0.5, 1.0))
			_meshes.append(geo.mesh_with_lods())
	return _meshes
