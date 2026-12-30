class_name Waypoint
extends Control
## Zeigt auf den nächsten Handgriff: Schild über dem Ziel, am Bildrand mit Pfeil, dazu ein Ring am Boden.

## Hier drin bleibt das Schild: Abstand links, oben, rechts, unten.
const FREE := [30.0, 130.0, 30.0, 90.0]
const LIFT := 2.1
## Kantenlänge von Zeichen und Bild.
const SIDE := 26.0
## Näher als so viele Meter braucht man keinen Wegweiser mehr.
const NEAR := 2.0

var _sign: PanelContainer
var _text: Label
## Taste, die hier gebraucht wird.
var _key: KeyCap
var _glyph: Glyph
var _picture: TextureRect
var _pictures: Dictionary
var _look := []
## Farbe des Ziels: die der gesuchten Ware, sonst die übliche.
var color := Ui.ACCENT
var _distance: Label
var _arrow: Polygon2D
var _ring := MeshInstance3D.new()
var _material := ShaderMaterial.new()
var _step := {}
var _shown := 0.0


## Sprechblase, die gerade zu lesen ist, im Bild.
var bubble := Rect2()


func _init(pictures: Dictionary) -> void:
	_pictures = pictures
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_arrow = Polygon2D.new()
	_arrow.polygon = PackedVector2Array([Vector2(0, -8), Vector2(11, 0), Vector2(0, 8)])
	_arrow.color = Ui.ACCENT
	_arrow.antialiased = true
	add_child(_arrow)
	_sign = Ui.panel(self, Ui.glass(7, Color(Ui.ACCENT, 0.55)))
	_sign.mouse_filter = MOUSE_FILTER_IGNORE
	var line := Ui.row(_sign, 8)
	_key = Ui.key(line, "E", Ui.BODY, true)
	_key.hide()
	_glyph = Glyph.new(&"", SIDE)
	line.add_child(_glyph)
	_picture = TextureRect.new()
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.custom_minimum_size = Vector2(SIDE, SIDE)
	_picture.mouse_filter = MOUSE_FILTER_IGNORE
	_picture.hide()
	line.add_child(_picture)
	_text = Ui.label(line, Ui.BODY, Ui.TEXT, Ui.BOLD)
	_distance = Ui.label(line, Ui.SMALL, Ui.ACCENT, Ui.BOLD)
	_material.shader = load("res://assets/shaders/beacon.gdshader")
	var plane := PlaneMesh.new()
	plane.size = Vector2(2, 2)
	plane.material = _material
	_ring.mesh = plane
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.top_level = true
	add_child(_ring)


func step() -> Dictionary:
	return _step


## Zeichen, Bild und Zahl; der ganze Satz nur mit worded oder wenn es kein Zeichen gibt.
func show_step(next: Dictionary, worded := false) -> void:
	if next.is_empty():
		_step = {}
		_look = []
		return
	_paint(next.good, next.get("ready", false), next.get("wrong", false))
	var key: String = next.get("key", "")
	var plain: bool = worded or next.sign == &"" and next.good == &""
	var look := [key, next.sign, next.good, next.text if plain else next.note]
	if look != _look:
		_look = look
		_key.visible = key != ""
		if key:
			_key.key = key
		_glyph.visible = next.sign != &""
		_glyph.id = next.sign
		_picture.visible = next.good != &""
		_text.text = look[3]
		_text.visible = _text.text != ""
		# Wo die Taste steht, ist man schon da.
		_distance.visible = next.at.is_finite() and key == ""
		_sign.reset_size()
	# Das Bild neuer Ware kann später fertig werden als der Hinweis.
	_picture.texture = _pictures.get(next.good)
	if _step.is_empty() or next.at != _step.at:
		_shown = 0.0 if _step.is_empty() or next.text != _step.text else _shown
	_step = next


## Wie weit das Schild Anzeigen ausweicht.
var _aside := Vector2.ZERO


## ready: Hier und jetzt passt es, also grün. wrong: Das muss wieder weg, also rot.
func _paint(good: StringName, ready: bool, wrong: bool) -> void:
	var wanted := Ui.BAD if wrong else Goods.mark(good) if good else Ui.MONEY if ready else Ui.ACCENT
	if wanted == color:
		return
	color = wanted
	_sign.add_theme_stylebox_override("panel", Ui.glass(7, Color(color, 0.8)))
	_glyph.color = Ui.MONEY if ready else Ui.ACCENT
	Ui.tint(_text, Ui.BAD if wrong else Ui.TEXT)
	_arrow.color = color
	_material.set_shader_parameter("tint", color)


## avoid: Anzeigen, die das Schild nicht verdecken darf.
func tick(delta: float, player: Player, wanted: bool, avoid: Array[Control]) -> void:
	var active := wanted and not _step.is_empty()
	var placed: bool = active and (_step.at as Vector3).is_finite()
	var away := player.global_position.distance_to(Vector3(_step.at.x, player.global_position.y, _step.at.z)) if placed else INF
	_shown = move_toward(_shown, 1.0 if active and (away > NEAR or _step.has("key")) else 0.0, delta * 4.0)
	visible = _shown > 0.0
	_ring.visible = placed
	modulate.a = _shown
	if placed:
		_ring.global_position = Vector3(_step.at.x, _ground(_step.at) + 0.03, _step.at.z)
		_ring.scale = Vector3(_step.radius, 1, _step.radius)
		_material.set_shader_parameter("strength", clampf((away - 0.8) / 1.5, 0.0, 1.0))
	if not visible or _step.is_empty():
		return
	_arrow.visible = placed
	if not placed:
		_sign.position = Vector2((size.x - _sign.size.x) / 2, FREE[1])
		return
	# Wer schon davorsteht, braucht keine Meter.
	_distance.text = "%d m" % roundi(away) if away >= 1.5 else ""
	var camera := get_viewport().get_camera_3d()
	var target: Vector3 = _step.at + Vector3.UP * LIFT
	var spot := camera.unproject_position(target)
	var middle := size / 2
	var behind := camera.is_position_behind(target)
	if behind:
		# Hinter der Kamera ist das Bild gespiegelt: Der kürzere Weg führt nach unten hinaus.
		spot = middle + Vector2(middle.x - spot.x, absf(middle.y - spot.y) + size.y)
	var half := _sign.size / 2
	var low := Vector2(FREE[0], FREE[1]) + half
	var high := (size - Vector2(FREE[2], FREE[3]) - half).max(low)
	var straight := spot.clamp(low, high)
	var taken: Array[Rect2] = []
	for other in avoid:
		if other.visible:
			taken.append(other.get_rect().grow(8))
	if bubble.has_area():
		taken.append(bubble.grow(8))
	if player.vehicle and player.rig.is_first_person():
		taken.append_array(player.vehicle.panel_rects(camera))
	var free := PlanMarks.free_spot(Rect2(straight - half, _sign.size), Rect2(low - half, high - low + _sign.size), taken)
	# Nur das Ausweichen gleitet, dem Ziel selbst folgt das Schild sofort.
	_aside = _aside.lerp(free.get_center() - straight, 1.0 - exp(-14.0 * delta))
	# Beim schnellen Umschauen glitte es sonst hinter den Karten hindurch.
	if taken.any(func(other: Rect2) -> bool: return other.intersects(Rect2(straight + _aside - half, _sign.size))):
		_aside = free.get_center() - straight
	var held := straight + _aside
	_sign.position = (held - half).round()
	var off := spot - held
	if off.length() > 6.0:
		var way := off.normalized()
		# Am Rand des Schilds, wo die Richtung hinausführt
		var reach := minf(half.x / maxf(absf(way.x), 0.001), half.y / maxf(absf(way.y), 0.001))
		_arrow.position = held + way * (reach + 5.0)
		_arrow.rotation = way.angle()
	else:
		_arrow.position = held + Vector2(0, half.y + 5.0)
		_arrow.rotation = PI / 2


## Boden unter einem Ziel: Der Parkplatz liegt tiefer, im Büro ist man oben.
static func _ground(at: Vector3) -> float:
	return at.y if at.y < -0.5 or at.y > Entrance.ROOF else 0.0
