class_name HandGrip
extends Node3D
## Griffstelle an einem Rohr, Knauf oder Hebel, an der sich eine Hand schließt (siehe WorkerRig._grasp). Der Ursprung liegt
## in der Mitte des Rohrs. x: das Rohr entlang zur Daumenseite, y: vom Rohr zum Handrücken.

## Halbmesser dessen, was die Finger umschließen.
var radius := 0.017
## So schräg liegt das Rohr in der Hand (rad): 0 = Finger genau quer dazu.
var slant := 0.3
## Hierhin legt sich die Daumenkuppe; null = der Daumen schließt die Faust.
var thumb: Node3D


## along und back im Raum von parent.
static func create(parent: Node3D, at: Vector3, along: Vector3, back: Vector3, size: float, rest: Node3D = null) -> HandGrip:
	var grip := HandGrip.new()
	grip.transform = Transform3D(frame(along, back), at)
	grip.radius = size
	grip.thumb = rest
	parent.add_child(grip)
	return grip


static func frame(along: Vector3, back: Vector3) -> Basis:
	var x := along.normalized()
	var y := (back - x * back.dot(x)).normalized()
	return Basis(x, y, x.cross(y))
