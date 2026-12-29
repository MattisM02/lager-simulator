class_name PointSigns
extends Control
## Zeigen im Mehrspieler: Eine Taste setzt ein Zeichen auf das, was man ansieht, und alle sehen es in der Farbe dessen, der zeigt,
## mit Bild der Ware, Name und Entfernung. Jeder hat eines; ein neues ersetzt das alte. Wer dabei jemanden ansieht, grüßt. Allein gibt es das nicht.

const POINT := &"point"
const SIDE := 24.0
## So hoch (Pixel) schwebt das Schild über der Stelle.
const LIFT := 34.0
## Hier drin bleibt es: Abstand links, oben, rechts, unten.
const FREE := [24.0, 90.0, 24.0, 90.0]
const FADE := 0.5

var _game: Game
var _pictures: Dictionary
## Nummer -> Schild
var _signs := {}


class Sign extends PanelContainer:
	var since := -1.0
	var tint := Color.WHITE
	var glyph := Glyph.new(&"ziel", SIDE)
	var picture := TextureRect.new()
	var who: Label
	var away: Label

	func _init(peer: int) -> void:
		tint = PlayerLook.of(peer).vest
		mouse_filter = MOUSE_FILTER_IGNORE
		add_theme_stylebox_override("panel", Ui.glass(7, tint))
		var row := Ui.row(self, 8)
		glyph.color = tint.lerp(Color.WHITE, 0.35)
		row.add_child(glyph)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.custom_minimum_size = Vector2(SIDE, SIDE)
		picture.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_child(picture)
		who = Ui.label(row, Ui.BODY, Ui.TEXT, Ui.BOLD)
		who.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		away = Ui.label(row, Ui.SMALL, Ui.MUTED, Ui.BOLD)


func _init(game: Game, pictures: Dictionary) -> void:
	_game = game
	_pictures = pictures
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)


func _unhandled_input(event: InputEvent) -> void:
	if NetSession.current == null or not event.is_action_pressed(POINT) or event.is_echo() or not _game.player.has_control():
		return
	var hit := look()
	if hit and hit.collider is RemotePlayer:
		NetSession.current.greet((hit.collider as RemotePlayer).peer)
	elif hit:
		NetSession.current.point(hit.position, _thing(hit.collider))


## Was man ansieht, weiter als die Hand reicht.
func look() -> Dictionary:
	var player := _game.player
	var skip: Array[RID] = [player.get_rid()]
	if player.vehicle:
		skip.append(player.vehicle.get_rid())
	var eye := player.rig.camera.global_transform
	var query := PhysicsRayQueryParameters3D.create(eye.origin, eye.origin - eye.basis.z.normalized() * NetRules.POINT_RANGE, Layers.SOLID | Layers.PLAYER, skip)
	return player.get_world_3d().direct_space_state.intersect_ray(query)


static func _thing(hit: Node) -> Node3D:
	for group: String in ["pallets", "vehicles", "lying"]:
		if hit.is_in_group(group):
			return hit as Node3D
	return null


func _process(_delta: float) -> void:
	var net := NetSession.current
	var marks: Dictionary = net.marks if net else {}
	for peer: int in _signs.keys():
		if not marks.has(peer) or net.clock - marks[peer].since > NetRules.POINT_TIME:
			_signs[peer].queue_free()
			_signs.erase(peer)
	for peer: int in marks:
		if net.clock - marks[peer].since <= NetRules.POINT_TIME:
			_show(net, peer, marks[peer])
	queue_redraw()


func _show(net: NetSession, peer: int, mark: Dictionary) -> void:
	if not _signs.has(peer):
		_signs[peer] = Sign.new(peer)
		add_child(_signs[peer])
	var it: Sign = _signs[peer]
	var node: Node3D = mark.node if is_instance_valid(mark.node) else null
	if it.since != mark.since:
		it.since = mark.since
		# Auf Bewegtem wandert das Zeichen mit.
		it.set_meta(&"off", node.to_local(mark.at) if node else Vector3.ZERO)
		var good := _good_of(node)
		it.picture.texture = _pictures.get(good)
		it.picture.visible = it.picture.texture != null
		it.glyph.visible = not it.picture.visible
		it.who.text = net.people.get(peer, "")
		it.reset_size()
		Noises.play(_game, &"wood", mark.at, -4.0, 1.8)
	var at: Vector3 = node.to_global(it.get_meta(&"off")) if node else mark.at
	it.away.text = "%d m" % roundi(_game.player.global_position.distance_to(at))
	it.modulate.a = clampf((NetRules.POINT_TIME - (net.clock - mark.since)) / FADE, 0.0, 1.0)
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var spot := camera.unproject_position(at)
	if camera.is_position_behind(at):
		# Hinter der Kamera ist das Bild gespiegelt: nach unten hinaus.
		spot = size / 2 + Vector2(size.x / 2 - spot.x, size.y)
	var low := Vector2(FREE[0], FREE[1])
	var high := (size - Vector2(FREE[2], FREE[3]) - it.size).max(low)
	it.position = (spot - Vector2(it.size.x / 2, it.size.y + LIFT)).clamp(low, high).round()
	it.set_meta(&"spot", spot)


static func _good_of(node: Node3D) -> StringName:
	if node is Pallet:
		return (node as Pallet).crates[-1] if (node as Pallet).crates else &""
	return node.good if node is LooseCrate or node is Fallen else &""


## Vom Schild ein Strich zur Stelle, dort ein Punkt.
func _draw() -> void:
	for it: Sign in _signs.values():
		var spot: Vector2 = it.get_meta(&"spot", Vector2.ZERO)
		var from := Vector2(clampf(spot.x, it.position.x + 12, it.position.x + it.size.x - 12), it.position.y + (it.size.y if spot.y > it.position.y else 0.0))
		var color := Color(it.tint, it.modulate.a)
		draw_line(from, spot, color, 2.0, true)
		draw_circle(spot, 6.5, Color(0, 0, 0, 0.5 * it.modulate.a), true, -1.0, true)
		draw_circle(spot, 5.0, color, true, -1.0, true)
