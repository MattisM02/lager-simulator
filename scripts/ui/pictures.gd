class_name Pictures
extends Node
## Bilder der echten Modelle für Knöpfe und Listen, je einmal gerendert.

## Seitenlänge der Aufnahmen in Punkten.
const SIDE := 128

## Ware -> Bild ihrer Kiste oder ihres Umkartons: das, was man in die Hand nimmt.
var goods := {}
## Schon verteilte, noch leere Bilder: Die Kachel steht sofort da, die Aufnahme folgt.
var _asked: Array[StringName] = []
## Für so viele der nächsten kommt der Aufdruck schon im Hintergrund von der Platte.
const AHEAD := 4
## So viele Bilder lang sieht es nicht nach neuer Ware, wenn alles da ist.
const REST := 20
var _rest := 0
## Diese Ware hat ihr Netz schon, als Nächstes kommt die Aufnahme.
var _built := &""


func _init() -> void:
	for good: StringName in Goods.CATALOG:
		_take(good)


## Je Bild nur ein Schritt, damit nichts stockt: erst das Netz, dann die Aufnahme.
func _process(_delta: float) -> void:
	if _asked.is_empty():
		_rest -= 1
		if _rest <= 0:
			_rest = REST
			for good: StringName in Goods.listed():
				of_good(good)
		return
	for good: StringName in _asked.slice(0, AHEAD):
		if Goods.is_pack(good):
			PackModels.ask(good)
	var next := _asked[0]
	if not PackModels.is_here(next):
		return
	if _built != next:
		_built = next
		Goods.unit_mesh(next, Goods.unit(next))
		return
	_asked.pop_front()
	_take(next)


## Bild einer Ware, auch einer gesperrten. Es entsteht erst, wenn es jemand sehen will, und ist bis dahin durchsichtig.
func of_good(good: StringName) -> Texture2D:
	if not goods.has(good):
		goods[good] = _blank()
		_asked.append(good)
	return goods[good]


func _blank() -> ImageTexture:
	return ImageTexture.create_from_image(Image.create_empty(SIDE, SIDE, true, Image.FORMAT_RGBA8))


func _take(good: StringName) -> void:
	var crate := MeshInstance3D.new()
	crate.mesh = Goods.unit_mesh(good, Goods.unit(good))
	var shot := of([crate], Vector3(0.5, 0.45, 0.9) if Goods.is_pack(good) else Vector3(0.7, 1.1, 0.9))
	if not goods.has(good):
		goods[good] = _blank()
	_keep(shot, goods[good])


## Aus der Aufnahme wird ein festes Bild mit kleineren Fassungen: So ist es auch auf 18 Punkten scharf statt pixelig,
## und die Bühne dafür bleibt nicht im Speicher.
func _keep(shot: ViewportTexture, picture: ImageTexture) -> void:
	var studio: SubViewport = get_child(-1)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	# Ohne Bildschirm, etwa in Prüfungen, gibt es keine Aufnahme.
	if DisplayServer.get_name() == "headless":
		studio.queue_free()
		return
	# Gleich abzuholen hieße, auf die Grafikkarte zu warten: So kommt es ein paar Bilder später von selbst.
	var device := RenderingServer.get_rendering_device()
	var there := RenderingServer.texture_get_rd_texture(shot.get_rid()) if device else RID()
	if there.is_valid() and device.texture_get_format(there).format == RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM:
		device.texture_get_data_async(there, 0, func(data: PackedByteArray) -> void:
			# Die Antwort kommt mitten im Bildwechsel, da ginge ein neues Bild verloren.
			_develop.call_deferred(Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_RGBA8, data), picture)
			if is_instance_valid(studio):
				studio.queue_free())
		return
	_develop(shot.get_image(), picture)
	studio.queue_free()


func _develop(image: Image, picture: ImageTexture) -> void:
	if image == null or image.is_empty():
		return
	image.convert(Image.FORMAT_RGBA8)
	image.fix_alpha_edges()
	image.generate_mipmaps()
	picture.update(image)


func of(parts: Array[MeshInstance3D], from := Vector3(0.7, 1.0, 0.9)) -> Texture2D:
	var studio := SubViewport.new()
	studio.size = Vector2i(SIDE, SIDE)
	studio.own_world_3d = true
	studio.transparent_bg = true
	studio.msaa_3d = Viewport.MSAA_4X
	studio.render_target_update_mode = SubViewport.UPDATE_ONCE
	# Ein Standbild: Geglättet würde die Kamera beim Aufbau eine Warnung auslösen.
	studio.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(studio)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-60, 30, 0)
	light.light_energy = 1.6
	studio.add_child(light)
	var air := Environment.new()
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color.WHITE
	air.ambient_light_energy = 0.7
	var camera := Camera3D.new()
	camera.environment = air
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	studio.add_child(camera)
	# Die Kamera rückt so, dass das Modell das Bild gerade füllt.
	var view := Basis.looking_at(-from)
	var frame := AABB()
	for part in parts:
		studio.add_child(part)
		var box := Transform3D(view.inverse(), Vector3.ZERO) * part.transform * part.get_aabb()
		frame = box if part == parts[0] else frame.merge(box)
	camera.size = maxf(frame.size.x, frame.size.y) * 1.04
	camera.transform = Transform3D(view, view * (frame.get_center() + Vector3.BACK * (frame.size.z / 2 + 1.0)))
	return studio.get_texture()


## Regal mit kräftigen Balken: Die echten wären auf dem Knopf dünner als ein Bildpunkt.
func rack(posts: Color, beams: Color) -> Array[MeshInstance3D]:
	var post := Geo.material(posts, 0.6)
	var beam := Geo.material(beams, 0.6)
	var geo := Geo.new()
	for x: float in [-1.4, 1.4]:
		for z: float in [-0.6, 0.6]:
			geo.box(post, Vector3(0.24, 3.4, 0.24), Vector3(x, 1.7, z))
		for y: float in [0.5, 1.7, 2.9]:
			geo.box(post, Vector3(0.12, 0.12, 1.2), Vector3(x, y, 0))
	for y: float in [1.1, 2.4]:
		for z: float in [-0.6, 0.6]:
			geo.box(beam, Vector3(2.8, 0.24, 0.16), Vector3(0, y, z))
		geo.box(Geo.material(Color(0.6, 0.45, 0.28), 0.9), Vector3(2.6, 0.08, 1.1), Vector3(0, y + 0.12, 0))
	var part := MeshInstance3D.new()
	part.mesh = geo.mesh()
	return [part]


## Ein Stück Bodenreihe: drei volle Obstpaletten.
func floor_row(paint: Material = null) -> Array[MeshInstance3D]:
	var parts: Array[MeshInstance3D] = []
	var goods_there := Goods.of(&"boden")
	for i in FloorBlock.PER_LEVEL:
		var at := Vector3((i - 1) * Store.PLACE_STEP, 0, 0)
		var layers := Balance.PALLET_LAYERS - i * 2
		var meshes: Array[Mesh] = [Pallet.far_wood_mesh(), Pallet.stack_mesh(0, layers * 4, true)]
		if goods_there:
			meshes.append(Goods.far_load_mesh(goods_there[i % goods_there.size()], 0))
		for mesh in meshes:
			var part := MeshInstance3D.new()
			part.mesh = mesh
			part.material_override = paint
			part.position = at + (Vector3.UP * (Pallet.SIZE.y + (layers - 1) * Goods.CRATE_SIZE.y) if mesh == meshes[-1] and meshes.size() > 2 else Vector3.ZERO)
			parts.append(part)
	return parts


## Kleine Halle, an die ein neues Stück angebaut wird.
func hall() -> Array[MeshInstance3D]:
	var wall := Geo.material(Color(0.85, 0.86, 0.87), 0.7)
	var stripe := Geo.material(Color(0.02, 0.07, 0.4), 0.6)
	var added := Geo.material(Ui.ACCENT, 0.6)
	var geo := Geo.new()
	geo.box(Geo.material(Color(0.45, 0.45, 0.45), 0.9), Vector3(4.8, 0.1, 3.0), Vector3(0, 0, -0.5))
	geo.box(added, Vector3(4.8, 0.1, 1.5), Vector3(0, 0, 1.85))
	for mat: Material in [wall, added]:
		var length := 3.0 if mat == wall else 1.5
		var middle := -0.5 if mat == wall else 1.85
		for side: float in [-1.0, 1.0]:
			geo.box(mat, Vector3(0.15, 1.3, length), Vector3(side * 2.4, 0.65, middle))
	geo.box(wall, Vector3(4.95, 1.3, 0.15), Vector3(0, 0.65, -2.0))
	geo.box(stripe, Vector3(4.6, 0.25, 0.02), Vector3(0, 0.45, -1.9))
	var part := MeshInstance3D.new()
	part.mesh = geo.mesh()
	return [part]
