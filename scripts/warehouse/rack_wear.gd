class_name RackWear
extends RefCounted
## Angefahrene Regale: wenige verbeulte Netze, die sich alle Regale teilen. Gedreht aufgestellt ergibt
## jedes zwei Ansichten. Welches ein Regal bekommt, hängt nur von seinem Platz ab.

## So alt gelten Regale aus der Startausstattung und aus alten Spielständen: Wie verbeult sie sind, sagt ihr Platz.
const USED := 1000
## Ab so viel Beanspruchung bekommt ein gekauftes Regal erste Kratzer, Beulen, schwere Beulen.
const STAGES: Array[int] = [15, 45, 110]
## Was eine eingelagerte Palette zählt, und ein Rempler je m/s.
const STORE := 1
const BUMP := 12.0

## Am Fahrweg steht man im Weg: bis zu diesem Abstand von der Hallenmitte trifft es Regale öfter.
const BUSY := 14.0
## Anteil der stark und der leicht verbeulten Regale am Fahrweg und anderswo.
const BUSY_SHARES := Vector2(0.55, 0.9)
const CALM_SHARES := Vector2(0.3, 0.75)

## Je Netz die Dellen bei voller Abnutzung: [Ort im Regal, Umkreis, Stoß]. Das erste ist fast heil.
const DENTS := [
	[
		[Vector3(-1.4, 0.3, 0.25), 0.3, Vector3(0.05, 0.0, 0.0)],
	],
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


## Gibt dem fertigen Netz eines Regals seine Dellen. visual liegt gerade im Regal.
static func dress(rack: Rack, visual: MeshInstance3D) -> void:
	var at := Vector2(rack.global_position.x, rack.global_position.z)
	var busy := absf(at.x) < BUSY
	var shares := BUSY_SHARES if busy else CALM_SHARES
	var luck := Wear.chance(at)
	var stage := 2 if luck < shares.x else 1 if luck < shares.y else 0
	if rack.use < USED:
		stage = STAGES.filter(func(from: int) -> bool: return rack.use >= from).size() - 1
	# Das letzte Netz ist das neue Regal.
	visual.mesh = _all()[stage]
	visual.rotation.y = 0.0
	# Die Seite mit der dicksten Beule zeigt zum Fahrweg, sonst irgendwohin.
	var along := rack.global_basis.x.x * at.x
	if along > 0.5 if busy and absf(along) > 0.5 else Wear.chance(at, 1) < 0.5:
		visual.rotation.y = PI


static func _all() -> Array[ArrayMesh]:
	var key := [Site.current, Wear.wear]
	if _key != key:
		_key = key
		_meshes.clear()
		for dents: Array in DENTS:
			var geo := Geo.new()
			Rack.add_all(geo)
			Wear.dent(geo, dents)
			_meshes.append(geo.mesh_with_lods())
		var fresh := Geo.new()
		Rack.add_all(fresh)
		Wear.freshen(fresh)
		_meshes.append(fresh.mesh_with_lods())
	return _meshes
