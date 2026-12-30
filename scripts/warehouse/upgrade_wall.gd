class_name UpgradeWall
extends Node3D
## Wand mit einem Fach je Ausbau. Jede gekaufte Stufe steht dort als Gegenstand.
## Neues stellt sich erst auf, wenn man hinsieht: in der Nähe oder aus der Planung.
## Wer davorsteht, kauft hier direkt; das Preisschild leuchtet, sobald das Geld reicht.

const CELL := Vector2(0.92, 0.92)
const COLUMNS := 5
const DEPTH := 0.24
const BOTTOM := 0.35
## Bleibt unter der Schnitthöhe der Wände, sonst schwebte sie in der Planung.
const WIDTH := CELL.x * COLUMNS
const NEAR := 11.0
const AFFORDABLE := Color(0.45, 1.0, 0.5)
const TOO_DEAR := Color(0.62, 0.66, 0.72)

## Je Ausbau: Plätze nebeneinander und übereinander.
## Hier steht nur ein Teil des Ausbaubaums: was man früh oft kauft und was nicht ohnehin in der Halle zu sehen ist.
const GRID := {
	&"vertraege": Vector2i(10, 3), &"schuhe": Vector2i(4, 2), &"tragen": Vector2i(3, 1), &"auftraege": Vector2i(5, 2),
	&"personal": Vector2i(4, 2), &"einkauf": Vector2i(5, 2), &"ameise_tempo": Vector2i(3, 1), &"schulung": Vector2i(6, 2),
	&"ameise_hub": Vector2i(3, 1), &"einkaeufer": Vector2i(1, 1),
}

var _game: Game
var _shown := {}
var _items := {}
var _counts := {}
var _prices := {}
var _header: Label3D
var _frame: MeshInstance3D
var _frame_look := Geo.material(Color.WHITE, 0.5, 0.0, 1.0).duplicate() as StandardMaterial3D
var _body: StaticBody3D
var _gain: Label3D
var _flash := MeshInstance3D.new()
var _glow: Tween
## Fach, für das die Taste noch gedrückt ist, wie im Menü.
var _holding := &""
var _repeats := 0
var _wait := 0.0


func _init(game: Game) -> void:
	name = "UpgradeWall"
	_game = game


func _ready() -> void:
	_build_shelves()
	_build_frame()
	_build_lights()
	for id: StringName in GRID:
		_show(id, _game.progress.count(id))


var _price_wait := 0.0


func _process(delta: float) -> void:
	var player := _game.player
	var aimed := &"" if player.in_menu or player.rig.is_plan() else player.aimed_upgrade()
	_frame.visible = aimed != &""
	if aimed != &"":
		_frame.position = _corner(aimed)
		var color := AFFORDABLE if can_buy(aimed) else TOO_DEAR
		_frame_look.albedo_color = color
		_frame_look.emission = color
	_keep_buying(aimed, delta)
	_price_wait -= delta
	if _price_wait <= 0.0:
		_price_wait = 0.1
		_show_prices()
	if player.in_menu or not (player.rig.is_plan() or player.global_position.distance_to(global_position) < NEAR):
		return
	for id: StringName in GRID:
		var owned := _game.progress.count(id)
		if owned != _shown[id]:
			var grown: bool = owned > _shown[id]
			_show(id, owned)
			if grown:
				_pop(_items[id][1])


## Ausbau, dessen Fach der Blick trifft, oder leer.
func aimed_at(hit: Dictionary) -> StringName:
	if hit.is_empty() or hit.collider != _body:
		return &""
	var at := to_local(hit.position)
	var column := floori((at.x + WIDTH / 2) / CELL.x)
	var row := floori((at.y - BOTTOM) / CELL.y)
	if column < 0 or column >= COLUMNS or row < 0 or row > 1:
		return &""
	return GRID.keys()[(1 - row) * COLUMNS + column]


func can_buy(id: StringName) -> bool:
	var progress := _game.progress
	return progress.is_unlocked(id) and not progress.is_maxed(id) and _game.money >= progress.price(id)


## Hinweis zum anvisierten Fach. Nur wo ein Kauf möglich ist, steht die Taste davor.
func offer(id: StringName) -> String:
	var progress := _game.progress
	var title := tr(Progress.UPGRADES[id].name)
	var missing := progress.missing(id)
	if progress.lacks_jack(id) and Progress.entry(id).has("by_hand"):
		return tr("%s   ·   nach dem ersten Auftrag") % title
	if progress.lacks_jack(id):
		return tr("%s   ·   erst %s") % [title, tr("Ameise")]
	if progress.level >= progress.needed(id) and missing:
		return tr("%s   ·   erst %s") % [title, tr(Progress.UPGRADES[missing[0]].name)]
	if not progress.is_unlocked(id):
		return tr("%s   ·   ab Lagerstufe %d") % [title, progress.needed(id)]
	if progress.is_maxed(id):
		return tr("%s   ·   voll ausgebaut") % title
	var price := progress.price(id)
	if _game.money < price:
		return tr("%s   ·   es fehlen %s") % [title, Ui.euro(price - _game.money)]
	return tr("E  %s kaufen   ·   %s   ·   %s") % [title, Ui.euro(price), progress.effect(id, progress.count(id) + 1)]


func buy(id: StringName) -> void:
	_holding = id
	_repeats = 0
	_wait = Shop.HOLD_DELAY
	_try(id)


## Gedrückt halten kauft weiter, bis das Geld nicht mehr reicht oder der Blick das Fach verlässt.
func _keep_buying(aimed: StringName, delta: float) -> void:
	if _holding == &"":
		return
	if aimed != _holding or not Input.is_action_pressed("interact") or not can_buy(_holding):
		_holding = &""
		return
	_wait -= delta
	if _wait <= 0.0:
		_repeats += 1
		_wait = maxf(Shop.HOLD_SLOW * pow(0.85, _repeats), Shop.HOLD_FAST)
		_try(_holding)


func _try(id: StringName) -> void:
	var done := _game.buy_upgrade(id)
	_game.wall_used.emit(done)
	if done:
		_cheer(id)


## Das Fach leuchtet auf, und was der Kauf bringt, kommt groß heraus.
func _cheer(id: StringName) -> void:
	var middle := _corner(id) + Vector3(CELL.x / 2, CELL.y / 2 - 0.03, 0)
	if _gain:
		_gain.queue_free()
	_gain = _text(_game.progress.effect(id, _game.progress.count(id)), middle + Vector3(0, 0.1, DEPTH + 0.05), Lettering.RACK, Color(1.0, 0.8, 0.25))
	_gain.name = "Gain"
	_gain.no_depth_test = true
	_gain.outline_size = 26
	_gain.outline_modulate = Color(0.04, 0.05, 0.08)
	_gain.render_priority = 5
	_gain.outline_render_priority = 4
	# In der dritten Person steht man weiter weg und davor.
	var big := 1.0 if _game.player.rig.is_first_person() else 2.0
	var tween := _gain.create_tween().set_parallel()
	tween.tween_property(_gain, "scale", Vector3.ONE * big, 0.35).from(Vector3.ONE * 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_gain, "position", _gain.position + Vector3(0, 0.22 + 0.85 * (big - 1.0), 0.12), 1.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(_gain, "transparency", 1.0, 0.4).set_delay(1.4)
	tween.chain().tween_callback(_gain.queue_free)
	_flash.position = middle + Vector3(0, 0, 0.03)
	_flash.show()
	if _glow:
		_glow.kill()
	_glow = _flash.create_tween()
	_glow.tween_property(_flash, "transparency", 1.0, 0.7).from(0.25).set_ease(Tween.EASE_OUT)
	_glow.tween_callback(_flash.hide)


func _show_prices() -> void:
	var ready := 0
	var progress := _game.progress
	for id: StringName in GRID:
		var label: Label3D = _prices[id]
		var open := can_buy(id)
		ready += int(open)
		var text := Ui.euro(progress.price(id))
		if progress.is_maxed(id):
			text = "voll"
		elif not progress.is_unlocked(id):
			text = tr("ab Stufe %d") % progress.needed(id)
		if label.text != text:
			label.text = text
		var color := AFFORDABLE if open else TOO_DEAR
		if label.modulate != color:
			label.modulate = color
	var note := tr("%d kaufbar") % ready if ready else ""
	if _header.text != note:
		_header.text = note


## Wie viele Gegenstände gerade im Fach stehen.
func shown(id: StringName) -> int:
	return _shown[id]


func _show(id: StringName, owned: int) -> void:
	_shown[id] = owned
	for old: Node in _items.get(id, []):
		old.queue_free()
	_items[id] = []
	var most: int = Progress.UPGRADES[id].max
	(_counts[id] as Label3D).text = "%d/%d" % [owned, most]
	(_counts[id] as Label3D).modulate = Color(1.0, 0.78, 0.25) if owned > 0 else Color(0.5, 0.54, 0.6)
	if owned == 0:
		return
	# Das neueste Stück ist ein eigenes Teil, damit es sich einzeln aufstellen kann.
	var rest := Geo.new()
	for i in owned - 1:
		_add_item(rest, id, i, _place(id, i))
	var newest := Geo.new()
	_add_item(newest, id, owned - 1, Vector3.ZERO)
	for geo: Geo in [rest, newest]:
		var mesh := geo.instance(self, "Items")
		mesh.layers = Layers.INDOOR
		mesh.visibility_range_end = 45.0
		_items[id].append(mesh)
	(_items[id][1] as Node3D).position = _place(id, owned - 1)


func _pop(piece: Node3D) -> void:
	piece.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	piece.scale = Vector3.ONE * 0.01
	var tween := piece.create_tween()
	tween.tween_property(piece, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	Noises.play(self, &"wood", piece.global_position, -6.0, 1.5)


static func _corner(id: StringName) -> Vector3:
	var index := GRID.keys().find(id)
	return Vector3(-WIDTH / 2 + (index % COLUMNS) * CELL.x, BOTTOM + (1 - index / COLUMNS) * CELL.y, 0)


## Fuß des i-ten Gegenstands im Fach.
static func _place(id: StringName, i: int) -> Vector3:
	var grid: Vector2i = GRID[id]
	var step := Vector2((CELL.x - 0.08) / grid.x, 0.74 / grid.y)
	var row := i / grid.x
	return _corner(id) + Vector3(0.04 + (i % grid.x + 0.5) * step.x, 0.03 + (grid.y - 1 - row) * step.y, DEPTH / 2)


## Lichtleisten in den Fächern: Was hier steht, soll man sehen wollen.
func _build_lights() -> void:
	var strip := Geo.material(Color(1.0, 0.93, 0.8), 0.4, 0.0, 2.6)
	var geo := Geo.new()
	for id: StringName in GRID:
		geo.box(strip, Vector3(CELL.x - 0.09, 0.012, 0.018), _corner(id) + Vector3(CELL.x / 2, CELL.y - 0.115, DEPTH - 0.03))
	var strips := geo.instance(self, "Strips")
	strips.layers = Layers.INDOOR
	strips.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for side: float in [-1.0, 1.0]:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(side * WIDTH / 4, BOTTOM + CELL.y, 0.95)
		lamp.omni_range = 2.1
		lamp.light_energy = 0.9
		lamp.light_color = Color(1.0, 0.92, 0.8)
		lamp.light_specular = 0.2
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 25.0
		add_child(lamp)
	var glow := QuadMesh.new()
	glow.size = CELL - Vector2(0.05, 0.05)
	_flash.mesh = glow
	_flash.name = "Flash"
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	look.albedo_color = Color(1.0, 0.75, 0.3, 0.8)
	_flash.material_override = look
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash.layers = Layers.INDOOR
	_flash.hide()
	add_child(_flash)


func _build_shelves() -> void:
	var back := Geo.textured("concrete", Color(0.5, 0.54, 0.58), 0.6, 0.9)
	var steel := Geo.textured("paint", Color(0.62, 0.65, 0.68), 1.2, 0.8, 0.7)
	var blue := Geo.paint(Site.color("sign"))
	var dark := Geo.material(Color(0.04, 0.05, 0.07), 0.6)
	var geo := Geo.new()
	var height := CELL.y * 2
	geo.box(back, Vector3(WIDTH, height, 0.02), Vector3(0, BOTTOM + height / 2, 0.01))
	for i in COLUMNS + 1:
		geo.box(steel, Vector3(0.025, height, DEPTH), Vector3(-WIDTH / 2 + i * CELL.x, BOTTOM + height / 2, DEPTH / 2), Vector3.ZERO, 0.004)
	for i in 3:
		geo.box(steel, Vector3(WIDTH, 0.025, DEPTH), Vector3(0, BOTTOM + i * CELL.y, DEPTH / 2), Vector3.ZERO, 0.004)
	geo.box(blue, Vector3(WIDTH + 0.025, 0.17, DEPTH), Vector3(0, BOTTOM + height + 0.095, DEPTH / 2), Vector3.ZERO, 0.01)
	_text("AUSBAUTEN", Vector3(0, BOTTOM + height + 0.095, DEPTH + 0.014), Lettering.RACK, Color.WHITE)
	for id: StringName in GRID:
		var corner := _corner(id)
		geo.box(blue, Vector3(CELL.x - 0.03, 0.09, 0.012), corner + Vector3(CELL.x / 2, CELL.y - 0.06, DEPTH - 0.01))
		var title := _text(Progress.UPGRADES[id].name, corner + Vector3(0.04, CELL.y - 0.06, DEPTH + 0.012), Lettering.NOTICE, Color.WHITE)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_counts[id] = _text("", corner + Vector3(CELL.x - 0.04, CELL.y - 0.06, DEPTH + 0.012), Lettering.NOTICE, Color.WHITE)
		_counts[id].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var grid: Vector2i = GRID[id]
		# Zwischenböden, wo Dinge stehen; Papier und Medaillen hängen an der Rückwand.
		if grid.y == 2 and id != &"schulung":
			geo.box(steel, Vector3(CELL.x - 0.03, 0.012, DEPTH - 0.04), corner + Vector3(CELL.x / 2, 0.39, DEPTH / 2))
		if id == &"tragen":
			for i in grid.x:
				geo.rod(steel, 0.008, _place(id, i) + Vector3(0, 0.62, -DEPTH / 2), _place(id, i) + Vector3(0, 0.64, -0.02))
		# Preisschild an der Vorderkante des Fachbodens
		geo.box(dark, Vector3(0.4, 0.09, 0.008), corner + Vector3(CELL.x / 2, 0.058, DEPTH + 0.004), Vector3.ZERO, 0.003)
		_prices[id] = _text("", corner + Vector3(CELL.x / 2, 0.058, DEPTH + 0.012), Lettering.NOTICE, Color.WHITE)
	_header = _text("", Vector3(WIDTH / 2 - 0.05, BOTTOM + height + 0.095, DEPTH + 0.014), Lettering.NOTICE, AFFORDABLE)
	_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	geo.instance(self, "Shelves").layers = Layers.INDOOR
	_body = StaticBody3D.new()
	_body.collision_layer = Layers.WORLD
	_body.collision_mask = 0
	add_child(_body)
	Geo.collider(_body, Vector3(WIDTH, height + 0.2, DEPTH), Vector3(0, BOTTOM + height / 2, DEPTH / 2))


## Leuchtender Rahmen um das Fach, auf das man schaut.
func _build_frame() -> void:
	var geo := Geo.new()
	var front := DEPTH + 0.008
	for side: float in [0.0, 1.0]:
		geo.box(_frame_look, Vector3(0.022, CELL.y + 0.022, 0.014), Vector3(side * CELL.x, CELL.y / 2, front))
		geo.box(_frame_look, Vector3(CELL.x + 0.022, 0.022, 0.014), Vector3(CELL.x / 2, side * CELL.y, front))
	_frame = geo.instance(self, "Frame")
	_frame.layers = Layers.INDOOR
	_frame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_frame.visible = false


func _text(text: String, at: Vector3, height: float, color: Color) -> Label3D:
	var label := Geo.sign_text(self, text, at, height, color)
	label.layers = Layers.INDOOR
	label.visibility_range_end = 30.0
	return label


## Ein Gegenstand mit seinem Fuß bei at, Vorderseite nach +Z.
static func _add_item(geo: Geo, id: StringName, i: int, at: Vector3) -> void:
	var dark := Geo.material(Color(0.05, 0.05, 0.06), 0.7)
	var chrome := Geo.material(Color(0.8, 0.82, 0.85), 0.2, 0.9)
	var gold := Geo.material(Color(0.95, 0.68, 0.18), 0.3, 0.8)
	var orange := Geo.paint(Color(1.0, 0.45, 0.04))
	var paper := Geo.material(Color(0.93, 0.93, 0.9), 0.85)
	var wall := Vector3(0, 0, 0.026 - DEPTH / 2)
	match id:
		&"vertraege":
			at += wall + Vector3(0, 0.12, 0)
			geo.box(dark, Vector3(0.072, 0.17, 0.006), at)
			geo.box(paper, Vector3(0.062, 0.16, 0.004), at + Vector3(0, 0, 0.003))
			for line in 5:
				geo.box(dark, Vector3(0.044, 0.004, 0.002), at + Vector3(0, 0.05 - line * 0.018, 0.005))
			geo.cylinder(Geo.paint(Color(0.75, 0.06, 0.05)), 0.011, 0.004, at + Vector3(0.012, -0.055, 0.006), Vector3(90, 0, 0), -1.0, 12)
		&"schuhe":
			var tone: Color = [Color(0.55, 0.32, 0.12), Color(0.1, 0.1, 0.11), Color(0.12, 0.25, 0.5), Color(0.65, 0.1, 0.08)][i % 4]
			for side: float in [-0.038, 0.038]:
				var foot := at + Vector3(side, 0, 0)
				geo.box(Geo.material(Color(0.9, 0.88, 0.82), 0.8), Vector3(0.062, 0.02, 0.18), foot + Vector3(0, 0.01, 0), Vector3.ZERO, 0.006)
				geo.box(Geo.material(tone, 0.6), Vector3(0.058, 0.045, 0.17), foot + Vector3(0, 0.042, 0), Vector3.ZERO, 0.015)
				geo.box(Geo.material(tone, 0.6), Vector3(0.056, 0.11, 0.08), foot + Vector3(0, 0.1, -0.045), Vector3.ZERO, 0.014)
				for lace in 3:
					geo.box(paper, Vector3(0.034, 0.006, 0.006), foot + Vector3(0, 0.072 + lace * 0.022, 0.03 - lace * 0.013))
		&"tragen":
			var middle := at + Vector3(0, 0.36, -0.03)
			var last := middle + Vector3(0, 0.26, 0)
			for step in 16:
				var angle := (step + 1) / 16.0 * TAU
				var next := middle + Vector3(sin(angle) * 0.1, cos(angle) * 0.26, 0)
				geo.rod(orange if step % 4 else dark, 0.013, last, next)
				last = next
			geo.box(chrome, Vector3(0.07, 0.05, 0.03), middle - Vector3(0, 0.26, 0), Vector3.ZERO, 0.006)
		&"auftraege":
			var tone := Color.from_hsv(fposmod(i * 0.381, 1.0), 0.75, 0.7)
			geo.box(chrome, Vector3(0.14, 0.02, 0.07), at + Vector3(0, 0.01, 0), Vector3.ZERO, 0.004)
			geo.box(Geo.paint(tone), Vector3(0.14, 0.2, 0.02), at + Vector3(0, 0.12, 0), Vector3.ZERO, 0.006)
			match i % 3:
				0:
					geo.cylinder(paper, 0.045, 0.006, at + Vector3(0, 0.13, 0.012), Vector3(90, 0, 0), -1.0, 20)
				1:
					geo.box(paper, Vector3(0.065, 0.065, 0.006), at + Vector3(0, 0.13, 0.012), Vector3(0, 0, 45))
				2:
					for bar in 3:
						geo.box(paper, Vector3(0.02, 0.04 + bar * 0.03, 0.006), at + Vector3(-0.03 + bar * 0.03, 0.105 + bar * 0.015, 0.012))
		&"personal":
			var tint: Color = Crew.LOOKS[i % Crew.LOOKS.size()][2]
			var shell := Geo.paint(tint)
			geo.cylinder(dark, 0.02, 0.05, at + Vector3(0, 0.025, 0), Vector3.ZERO, -1.0, 10)
			geo.cylinder(shell, 0.1, 0.012, at + Vector3(0, 0.056, 0.01), Vector3.ZERO, -1.0, 24)
			geo.cylinder(shell, 0.085, 0.05, at + Vector3(0, 0.085, 0), Vector3.ZERO, 0.078, 24)
			geo.cylinder(shell, 0.078, 0.035, at + Vector3(0, 0.127, 0), Vector3.ZERO, 0.05, 24)
			geo.cylinder(shell, 0.05, 0.014, at + Vector3(0, 0.151, 0), Vector3.ZERO, 0.02, 24)
			geo.box(shell, Vector3(0.022, 0.02, 0.13), at + Vector3(0, 0.15, 0), Vector3.ZERO, 0.006)
		&"einkauf":
			var tone: Color = [Color(0.8, 0.1, 0.06), Color(0.2, 0.5, 0.12), Color(1.0, 0.45, 0.08), Color(1.0, 0.85, 0.1)][i % 4]
			for layer in 2:
				geo.box(dark, Vector3(0.14, 0.07, 0.17), at + Vector3(0, 0.037 + layer * 0.075, 0), Vector3.ZERO, 0.008)
			geo.box(Geo.material(tone, 0.5), Vector3(0.12, 0.02, 0.15), at + Vector3(0, 0.15, 0), Vector3.ZERO, 0.008)
			geo.box(Geo.paint(Color(0.95, 0.8, 0.1)), Vector3(0.06, 0.035, 0.004), at + Vector3(0, 0.05, 0.087))
		&"ameise_tempo":
			geo.box(dark, Vector3(0.17, 0.02, 0.13), at + Vector3(0, 0.01, 0), Vector3.ZERO, 0.004)
			geo.cylinder(orange, 0.068, 0.17, at + Vector3(0, 0.095, 0), Vector3(0, 0, 90), -1.0, 24)
			for fin in 6:
				geo.cylinder(dark, 0.076, 0.007, at + Vector3(-0.06 + fin * 0.024, 0.095, 0), Vector3(0, 0, 90), -1.0, 24)
			geo.cylinder(chrome, 0.014, 0.25, at + Vector3(0.01, 0.095, 0), Vector3(0, 0, 90), -1.0, 12)
			geo.box(dark, Vector3(0.07, 0.04, 0.06), at + Vector3(0, 0.18, 0), Vector3.ZERO, 0.006)
		&"schulung":
			at += wall + Vector3(0, 0.12, 0)
			var ribbon := Geo.paint([Color(0.05, 0.25, 0.7), Color(0.75, 0.06, 0.05), Color(0.05, 0.5, 0.2)][i % 3])
			for side: float in [-1.0, 1.0]:
				geo.box(ribbon, Vector3(0.022, 0.15, 0.004), at + Vector3(side * 0.017, 0.11, 0.002), Vector3(0, 0, side * -12.0))
			geo.cylinder(gold, 0.045, 0.01, at + Vector3(0, 0.02, 0.008), Vector3(90, 0, 0), -1.0, 28)
			geo.cylinder(chrome, 0.03, 0.012, at + Vector3(0, 0.02, 0.009), Vector3(90, 0, 0), -1.0, 28)
		&"ameise_hub":
			geo.box(dark, Vector3(0.09, 0.03, 0.12), at + Vector3(0, 0.015, 0), Vector3.ZERO, 0.005)
			geo.cylinder(Geo.paint(Color(0.95, 0.7, 0.05)), 0.034, 0.36, at + Vector3(0, 0.21, 0), Vector3.ZERO, -1.0, 20)
			geo.cylinder(dark, 0.038, 0.03, at + Vector3(0, 0.4, 0), Vector3.ZERO, -1.0, 20)
			geo.cylinder(chrome, 0.016, 0.2, at + Vector3(0, 0.5, 0), Vector3.ZERO, -1.0, 16)
			geo.cylinder(dark, 0.026, 0.03, at + Vector3(0, 0.61, 0), Vector3(90, 0, 0), -1.0, 16)
		&"einkaeufer":
			geo.box(dark, Vector3(0.24, 0.015, 0.16), at + Vector3(0, 0.008, 0), Vector3.ZERO, 0.004)
			geo.box(dark, Vector3(0.04, 0.16, 0.03), at + Vector3(0, 0.09, -0.03))
			geo.box(dark, Vector3(0.62, 0.38, 0.03), at + Vector3(0, 0.36, -0.01), Vector3.ZERO, 0.008)
			geo.box(Geo.material(Color(0.04, 0.12, 0.25), 0.3, 0.0, 0.8), Vector3(0.59, 0.35, 0.004), at + Vector3(0, 0.36, 0.006))
			for bar in 7:
				var tall := 0.05 + 0.03 * bar + 0.02 * (bar % 2)
				geo.box(Geo.material(Color(0.3, 1.0, 0.5), 0.4, 0.0, 1.8), Vector3(0.045, tall, 0.004), at + Vector3(-0.21 + bar * 0.07, 0.215 + tall / 2, 0.009))
