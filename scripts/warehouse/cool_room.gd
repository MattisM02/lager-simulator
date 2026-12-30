class_name CoolRoom
extends Node3D
## Die Kühle: eigene Dämmwände und Decke um Areas.COOL, ein Rolltor, das von selbst aufgeht, drei eigene Ladetore im
## Westen. Sie entsteht beim Freischalten. Das kalte Licht kommt von den Hallenleuchten darüber, siehe Hall._show_open().

const HEIGHT := 7.0
const WALL := 0.16
const LIGHT := Color(0.8, 0.9, 1.0)
const DOOR_HEIGHT := 3.6
## So nah kommt man heran, bis das Rolltor öffnet, und so schnell läuft es (1 = ganz offen).
const REACH := 5.0
const SPEED := 0.9
const DOOR := Vector3(Areas.COOL_DOOR, 0, Areas.COOL.end.y - WALL / 2)

## Was die Halle im Blick von oben mit ausblendet.
var high: Array[GeometryInstance3D] = []
## 0 = zu, 1 = offen
var opened := 0.0

var _leaf: MeshInstance3D
var _stop: CollisionShape3D


## Wandstücke auf dem Boden, für den Planer.
static func walls() -> Array[Rect2]:
	var area := Areas.COOL
	var half := Areas.COOL_DOOR_WIDTH / 2
	var south := area.end.y - WALL
	return [Rect2(area.position.x, south, DOOR.x - half - area.position.x, WALL), Rect2(DOOR.x + half, south, area.end.x - DOOR.x - half, WALL),
			Rect2(area.end.x - WALL, area.position.y, WALL, area.size.y)]


## Liegt das Ziel auf der anderen Seite der Dämmwand, zeigt der Pfeil erst durch das Rolltor. Nur für die Anzeige.
static func through_door(step: Dictionary, from: Vector3) -> Dictionary:
	if step.is_empty() or not step.at.is_finite():
		return step
	var inside := Areas.COOL.has_point(Vector2(from.x, from.z))
	if inside == Areas.COOL.has_point(Vector2(step.at.x, step.at.z)):
		return step
	var led := step.duplicate()
	# Erst gerade davor, dann hindurch: Sonst führt der Weg gegen den Pfosten.
	var lined_up := absf(from.x - DOOR.x) < Areas.COOL_DOOR_WIDTH / 2 - 0.6
	led.at = DOOR + Vector3(0, 0, 1.5 if inside == lined_up else -1.5)
	return led


## Der Körper des Rolltors, für die Wegsuche.
func door() -> RID:
	return (_stop.get_parent() as StaticBody3D).get_rid()


func _ready() -> void:
	var low := Geo.new()
	var upper := Geo.new()
	var panel := Geo.textured("panel", Color(0.93, 0.96, 0.98), 0.35, 0.9, 0.0, true)
	var steel := Geo.material(Color(0.66, 0.69, 0.72), 0.4, 0.6)
	var blue := Wear.lacquer(Color(0.12, 0.36, 0.62), 0.4)
	for wall in walls():
		var middle := Vector3(wall.get_center().x, 0, wall.get_center().y)
		var size := Vector3(wall.size.x, 0, wall.size.y)
		low.box(panel, size + Vector3(0, Hall.CUT, 0), middle + Vector3(0, Hall.CUT / 2, 0))
		upper.box(panel, size + Vector3(0, HEIGHT - Hall.CUT, 0), middle + Vector3(0, (HEIGHT + Hall.CUT) / 2, 0))
		# Rammschutz
		low.box(steel, size + Vector3(0.05 if wall.size.x < 1.0 else 0.0, 0.3, 0.05 if wall.size.y < 1.0 else 0.0), middle + Vector3(0, 0.15, 0))
		_solid(size + Vector3(0, HEIGHT, 0), middle + Vector3(0, HEIGHT / 2, 0))
	# Über dem Tor, Decke, Torkasten
	var wide := Areas.COOL_DOOR_WIDTH
	upper.box(panel, Vector3(wide, HEIGHT - DOOR_HEIGHT, WALL), DOOR + Vector3(0, (HEIGHT + DOOR_HEIGHT) / 2, 0))
	_solid(Vector3(wide, HEIGHT - DOOR_HEIGHT, WALL), DOOR + Vector3(0, (HEIGHT + DOOR_HEIGHT) / 2, 0))
	upper.box(panel, Vector3(Areas.COOL.size.x, 0.12, Areas.COOL.size.y), Vector3(Areas.COOL.get_center().x, HEIGHT + 0.06, Areas.COOL.get_center().y))
	upper.box(steel, Vector3(wide + 0.5, 0.5, 0.4), DOOR + Vector3(0, DOOR_HEIGHT + 0.25, 0.26), Vector3.ZERO, 0.03)
	for side: float in [-1.0, 1.0]:
		var x := side * (wide / 2 + 0.07)
		low.box(blue, Vector3(0.14, Hall.CUT, 0.3), DOOR + Vector3(x, Hall.CUT / 2, 0), Vector3.ZERO, 0.02)
		upper.box(blue, Vector3(0.14, DOOR_HEIGHT - Hall.CUT, 0.3), DOOR + Vector3(x, (DOOR_HEIGHT + Hall.CUT) / 2, 0), Vector3.ZERO, 0.02)
	# Verdampfer unter der Decke, an der Nordseite
	for i in 4:
		var at := Vector3(Areas.COOL.position.x + 5.5 + i * 11.0, HEIGHT - 0.6, Areas.COOL.position.y + 1.4)
		upper.box(steel, Vector3(3.2, 0.75, 0.9), at, Vector3.ZERO, 0.03)
		for fan: float in [-1.0, 0.0, 1.0]:
			upper.box(Geo.material(Color(0.08, 0.09, 0.1), 0.6), Vector3(0.62, 0.62, 0.02), at + Vector3(fan, 0, 0.455), Vector3.ZERO, 0.0)
	# Ladetore, innen und außen geschlossen
	var shutter := SideGate.shutter()
	for z in Areas.COOL_GATES:
		for face: float in [-0.28, 0.28]:
			low.box(shutter, Vector3(0.06, Hall.CUT, 3.0), Vector3(Hall.WEST + face, Hall.CUT / 2, z))
			upper.box(shutter, Vector3(0.06, Hall.DOCK_HEIGHT - Hall.CUT, 3.0), Vector3(Hall.WEST + face, (Hall.DOCK_HEIGHT + Hall.CUT) / 2, z))
			for side: float in [-1.0, 1.0]:
				low.box(blue, Vector3(0.12, Hall.CUT, 0.16), Vector3(Hall.WEST + face, Hall.CUT / 2, z + side * 1.56))
				upper.box(blue, Vector3(0.12, Hall.DOCK_HEIGHT - Hall.CUT, 0.16), Vector3(Hall.WEST + face, (Hall.DOCK_HEIGHT + Hall.CUT) / 2, z + side * 1.56))
			upper.box(blue, Vector3(0.12, 0.2, 3.28), Vector3(Hall.WEST + face, Hall.DOCK_HEIGHT + 0.1, z))
	low.instance(self, "CoolLow", true)
	high = [upper.instance(self, "CoolHigh"), Geo.sign_text(self, "Kühle", DOOR + Vector3(0, DOOR_HEIGHT + 1.2, WALL / 2 + 0.02), Lettering.HALL, Color(0.12, 0.36, 0.62))]
	# Das Blatt hängt oben am Kasten und wird beim Öffnen kürzer.
	var leaf := Geo.new()
	leaf.box(shutter, Vector3(wide, 1.0, 0.06), Vector3(0, -0.5, 0))
	_leaf = leaf.instance(self, "CoolDoor", true)
	_leaf.position = DOOR + Vector3(0, DOOR_HEIGHT, 0)
	_stop = _solid(Vector3(wide, DOOR_HEIGHT, 0.12), DOOR + Vector3(0, DOOR_HEIGHT / 2, 0)).get_child(0)
	_move(0.0)


func _physics_process(delta: float) -> void:
	var wanted := 1.0 if _someone_near() else 0.0
	if opened != wanted:
		_move(move_toward(opened, wanted, SPEED * delta))


func _someone_near() -> bool:
	for group: String in ["player", "vehicles", "crew"]:
		for who in get_tree().get_nodes_in_group(group):
			if who is Node3D and (who as Node3D).global_position.distance_squared_to(DOOR) < REACH * REACH:
				return true
	return false


func _move(to: float) -> void:
	opened = to
	_leaf.scale.y = maxf(DOOR_HEIGHT * (1.0 - to), 0.08)
	# Wer schon darunter steht, wird nie eingeklemmt: Es schließt erst, wenn niemand mehr in der Nähe ist.
	_stop.set_deferred(&"disabled", to > 0.6)


func _solid(size: Vector3, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.position = at
	Geo.collider(body, size, Vector3.ZERO)
	add_child(body)
	return body
