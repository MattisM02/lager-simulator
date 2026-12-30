class_name DockLight
extends Node3D
## Ampel neben einem Tor und, am Warenausgang, die Ladeanzeige am Torkasten: je Palette im Lkw ein Feld.
## Grün heißt: Hier steht ein Lkw mit Platz.

var _hall: Hall
var _truck: Truck
var _counts := false
var _lamps: MeshInstance3D
var _fields: MeshInstance3D
var _shown := []
## Rolltor: zu, solange kein Lkw am Tor steht. Sonst ginge es einen Meter in den Hof hinunter.
var _leaf: MeshInstance3D
var _stop: CollisionShape3D


func _init(hall: Hall, truck: Truck, gate: float, counts: bool) -> void:
	name = "DockLight"
	_hall = hall
	_truck = truck
	_counts = counts
	transform = Hall.DOCKS * Transform3D(Basis.IDENTITY, Vector3(gate, 0, Hall.FRONT))


func _ready() -> void:
	var geo := Geo.new()
	var top := Hall.DOCK_HEIGHT
	geo.box(Geo.textured("shutter", Color(0.95, 0.97, 1.0), 0.5, 1.0, 0.1, true), Vector3(Hall.DOCK_WIDTH, top, 0.05), Vector3(0, -top / 2, 0))
	_leaf = geo.instance(self, "Leaf")
	_leaf.position = Vector3(0, top, 0.05)
	_leaf.scale.y = 0.01 if _truck.is_docked() else 1.0
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	_stop = Geo.collider(body, Vector3(Hall.DOCK_WIDTH, top, 0.1), Vector3(0, top / 2, -0.1))
	add_child(body)


func is_green() -> bool:
	return _truck.has_room()


## Wie viele Felder leuchten. Ohne Lkw am Tor keins.
func filled() -> int:
	return _truck.loads if _counts and _truck.is_docked() else 0


func _process(delta: float) -> void:
	var open := _truck.is_docked()
	_stop.disabled = open
	_leaf.scale.y = move_toward(_leaf.scale.y, 0.01 if open else 1.0, delta / 1.6)
	_leaf.visible = _leaf.scale.y > 0.011
	if _fields:
		# Der Torkasten blendet mit der Wand aus.
		_fields.visible = _hall.openness() < 0.5
	var now := [is_green(), filled()]
	if now == _shown:
		return
	_shown = now
	for old: MeshInstance3D in [_lamps, _fields]:
		if old:
			old.queue_free()
	_lamps = null
	_fields = null
	var geo := Geo.new()
	var green := Geo.material(Color(0.05, 1.0, 0.3), 0.3, 0.0, 2.5) if now[0] else Geo.material(Color(0.02, 0.2, 0.06), 0.3)
	var red := Geo.material(Color(0.25, 0.02, 0.02), 0.3) if now[0] else Geo.material(Color(1.0, 0.06, 0.03), 0.3, 0.0, 2.5)
	geo.sphere(green, 0.05, Vector3(1.95, 1.66, 0.1), Vector3(1, 1, 0.4))
	geo.sphere(red, 0.05, Vector3(1.95, 1.84, 0.1), Vector3(1, 1, 0.4))
	_lamps = geo.instance(self, "Lamps")
	_lamps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _counts:
		return
	var bar := Geo.new()
	var full: bool = now[1] >= Truck.CAPACITY
	var on := Geo.material(Color(0.1, 1.0, 0.35) if full else Color(1.0, 0.62, 0.08), 0.4, 0.0, 1.8)
	var off := Geo.material(Color(0.1, 0.11, 0.13), 0.35)
	for i in Truck.CAPACITY:
		bar.box(on if i < now[1] else off, Vector3(0.4, 0.17, 0.02), Vector3((i - (Truck.CAPACITY - 1) / 2.0) * 0.48, Hall.DOCK_HEIGHT + 0.33, 0.435), Vector3.ZERO, 0.008)
	_fields = bar.instance(self, "Fields")
	_fields.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
