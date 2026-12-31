class_name PalletOutline
extends MeshInstance3D
## Umriss auf dem Boden oder im Fach: Dort steht die Palette, wenn man jetzt absetzt. Gelb daneben, grün bei einer Punktlandung.
## Er gilt der Palette, die gleich abgesetzt wird, auch wenn sie weit hinten auf einer langen Gabel liegt.
## Aus mit der Zielhilfe in den Einstellungen.

## Luft zwischen Palette und Rahmen, Breite des Rahmens und Höhe über der Stellfläche (m).
const GAP := 0.03
const WIDE := 0.05
const ABOVE := 0.02
## So deutlich scheint er durch die eigene Last: Vom Fahrerplatz verdeckt sie ihn sonst ganz.
const THROUGH := 0.45
const NEAR := Color(1.0, 0.72, 0.1)
const FITS := Color(0.25, 0.95, 0.4)

var _paint := StandardMaterial3D.new()
var _behind := StandardMaterial3D.new()


func _init() -> void:
	name = "PalletOutline"
	top_level = true
	visible = false
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var frame := SurfaceTool.new()
	frame.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inner := Vector2(Pallet.SIZE.x, Pallet.SIZE.z) / 2.0 + Vector2.ONE * GAP
	var outer := inner + Vector2.ONE * WIDE
	var around: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for i in 4:
		var a := around[i]
		var b := around[(i + 1) % 4]
		for corner: Vector2 in [a * inner, a * outer, b * outer, a * inner, b * outer, b * inner]:
			frame.set_normal(Vector3.UP)
			frame.add_vertex(Vector3(corner.x, 0, corner.y))
	mesh = frame.commit()
	_behind.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_behind.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_behind.no_depth_test = true
	for paint: StandardMaterial3D in [_paint, _behind]:
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_paint.next_pass = _behind
	material_override = _paint


## task: Vehicle.fork_task() des eigenen Fahrzeugs, sonst leer.
func show_task(vehicle: Vehicle, task: Dictionary) -> void:
	visible = task.get("do") == &"store" and Assist.aims()
	if not visible:
		return
	var pallet: Pallet = task.slot.pallet
	var place: Transform3D = task.slot.rack.slot_transform(task.slot.index)
	var at := pallet.get_global_transform_interpolated()
	global_transform = Transform3D(Basis(Vector3.UP, at.basis.get_euler().y), Vector3(at.origin.x, place.origin.y + ABOVE, at.origin.z))
	_paint.albedo_color = FITS if vehicle.fits_exactly(task.slot) else NEAR
	_behind.albedo_color = Color(_paint.albedo_color, THROUGH)
