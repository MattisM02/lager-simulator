class_name WindowView
extends Node
## Trägt Regale und Ware als Höhenkarte ein, die der Shader der Hallenfenster abtastet. So sieht man
## von draußen das echte Lager, ohne dass es dafür gezeichnet wird.

const CELL := 0.25
const TALLEST := 7.0
const POST := 5.6
const POST_COLOR := Color(0.03, 0.08, 0.36)
const PAUSE := 1.5

var map: ImageTexture
var _game: Game
var _image: Image
var _wait := 0.0


func _init(game: Game) -> void:
	name = "WindowView"
	_game = game


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	var at := get_viewport().get_camera_3d().global_position
	# Drinnen und in der Planung sieht niemand durch die Fenster.
	if _game.hall.floor_rect().has_point(Vector2(at.x, at.z)):
		return
	_wait = PAUSE
	draw()


func draw() -> void:
	var size := Vector2i(_game.hall.floor_rect().size / CELL)
	if _image == null or _image.get_size() != size:
		_image = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
		map = null
	_image.fill(Color(0, 0, 0, 0))
	for rack: Store in get_tree().get_nodes_in_group("stores"):
		# Von unten nach oben: Der höchste Stapel eines Fachs bleibt stehen.
		for i in rack.slots.size():
			var pallet := rack.slots[i]
			if pallet == null or pallet.crates.is_empty():
				continue
			var spot := rack.slot_transform(i)
			_fill(spot, Vector2(0.8, 1.2), Goods.mark(pallet.crates[0]), spot.origin.y + pallet.height())
		for x: float in [-0.5, 0.5] if rack is Rack else []:
			for z: float in [-0.5, 0.5]:
				_fill(rack.global_transform.translated_local(Vector3(x * Store.LENGTH, 0, z * Rack.DEPTH)), Vector2.ONE * 0.1, POST_COLOR, POST)
	if map:
		map.update(_image)
	else:
		map = ImageTexture.create_from_image(_image)
	_game.hall.pane.set_shader_parameter("stock", map)


func _fill(where: Transform3D, size: Vector2, color: Color, top: float) -> void:
	var box := (where.basis * Vector3(size.x, 0, size.y)).abs()
	var from := Vector2i(((Vector2(where.origin.x - box.x / 2.0 - Hall.WEST, where.origin.z - box.z / 2.0 - Hall.NORTH)) / CELL).floor())
	var cells := Vector2i(maxi(roundi(box.x / CELL), 1), maxi(roundi(box.z / CELL), 1))
	_image.fill_rect(Rect2i(from, cells), Color(color, top / TALLEST))
