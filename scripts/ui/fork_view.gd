class_name ForkView
extends PanelContainer
## Gabelkamera: Hebt der Stapler über Augenhöhe, sieht man aus der Ich-Ansicht die Palette nicht mehr.
## Dann zeigt dieses Bild vom Mast herab die Gabel, das Fach und den Lohn beim Absetzen.

const SIZE := Vector2i(340, 212)
## Ab dieser Gabelhöhe erscheint das Bild.
const HIGH := 1.5
## Mittig über der Gabel: Links und rechts ist zu sehen, ob die Palette gerade ins Fach kommt.
const EYE := Vector3(0, 2.55, 0.55)
## Auf der obersten Ebene bleibt sie unter den Dachträgern (m über dem Boden).
const TOP := Areas.CLEAR_HEIGHT - 0.3

var warm := false
var _view := SubViewport.new()
var _eye := Camera3D.new()
var _vehicle: Vehicle
var _pay: Label
var _paying: Tween


func _init() -> void:
	name = "ForkView"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modulate.a = 0.0
	visible = false
	add_theme_stylebox_override("panel", Ui.box(Ui.GLASS, Ui.RADIUS, 4, Ui.EDGE))
	_view.size = SIZE * 3 / 2
	_view.positional_shadow_atlas_size = 0
	_view.mesh_lod_threshold = 3.0
	_view.msaa_3d = Viewport.MSAA_2X
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_eye.fov = 48.0
	_eye.far = 40.0
	# Schwebende Beträge wären hier winzig, der Lohn steht groß im Bild.
	_eye.cull_mask &= ~Layers.FLOATING
	# Wird je Bild gesetzt, nicht im Physiktakt.
	_eye.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_view.add_child(_eye)
	add_child(_view)
	var picture := TextureRect.new()
	picture.texture = _view.get_texture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.custom_minimum_size = SIZE
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picture)
	var title := Ui.caption(picture, "GABELKAMERA", Ui.TEXT)
	title.position = Vector2(10, 7)
	title.add_theme_constant_override("outline_size", 6)
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	_pay = Ui.label(picture, Ui.TITLE, Ui.ACCENT, 700)
	_pay.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pay.add_theme_constant_override("outline_size", 10)
	_pay.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.08))
	_pay.position = Vector2(0, SIZE.y - 46)
	_pay.size = Vector2(SIZE.x, 36)
	_pay.modulate.a = 0.0


func _ready() -> void:
	_eye.make_current()


## vehicle: das gefahrene Fahrzeug, null in Menü und Planung. close: So nah ragt die hohe Gabel aus dem Bild.
func tick(delta: float, vehicle: Vehicle, close: bool) -> void:
	var wanted := vehicle != null and close and vehicle.fork_max > 1.0 and vehicle.fork_height > HIGH
	if wanted:
		_vehicle = vehicle
	modulate.a = move_toward(modulate.a, float(wanted), delta * 5.0)
	visible = modulate.a > 0.0 or warm
	if vehicle == null and not warm:
		modulate.a = 0.0
		visible = false


## Der Lohn fürs Einlagern, solange das Bild zu sehen ist.
func show_pay(text: String) -> void:
	_pay.text = text
	if _paying:
		_paying.kill()
	_paying = create_tween()
	_paying.tween_property(_pay, "modulate:a", 1.0, 0.12)
	_paying.tween_property(_pay, "modulate:a", 0.0, 0.5).set_delay(2.0)


func _physics_process(_delta: float) -> void:
	# 30 Bilder pro Sekunde genügen, versetzt zu den Spiegeln.
	if not is_shown() or Engine.get_physics_frames() % 2 == 0:
		return
	var fork := _vehicle.fork
	var look := Vector3(0, 0.55, _vehicle.load_z)
	var eye := fork.to_global(EYE)
	eye.y = minf(eye.y, TOP)
	_eye.global_transform = Transform3D(Basis.IDENTITY, eye).looking_at(fork.to_global(look))
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func is_shown() -> bool:
	return visible and is_instance_valid(_vehicle)
