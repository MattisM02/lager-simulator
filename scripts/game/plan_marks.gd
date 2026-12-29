class_name PlanMarks
extends Node3D
## Was die Planung im Lager selbst zeigt: über einem Ausgang, was dort wartet oder geladen ist, und einen Ring dort, wo es klemmt.

const EARNED := Color(0.55, 1.0, 0.65)
const WAITING := Color(1.0, 0.8, 0.25)
const URGENT := Color(1.0, 0.42, 0.2)

## Abstand der Schilder zu Karten, Bildrand und voneinander.
const GAP := 10.0
## So weit (in Bildpunkten) weicht ein Regalschild höchstens aus, sonst gehört es sichtbar zu keinem Regal mehr.
const RACK_REACH := 95.0

const LOAD_BAR := 0.36
## Zeichen vor einer Zeile: Kantenlänge und Luft bis zum Text, in Metern.
const ICON := 0.52
const ICON_GAP := 0.14
## Die Schilder liegen über den Namen des Personals, das darunter durchgeht.
const ON_TOP := 8
## Luft zwischen Text und Rand der Karte, in Metern.
const CARD_PAD := Vector2(0.7, 0.3)

## Flächen der Anzeige, hinter denen kein Schild liegen soll. Das HUD trägt sie ein.
var panels: Array[Rect2] = []
## Meldungen oben in der Mitte: Auch ihnen weichen die Schilder hier aus.
var messages: Array[Rect2] = []
## F1: auch Schilder ohne Neuigkeit, dazu Verdienst je Ausgang und Zahlen an den Regalen.
var full := false
var _game: Game
## Schild -> Platz im Lager, und wie weit es im Bild davon weggerückt ist.
var _homes := {}
var _shifts := {}
var _signs: Array[Label3D] = []
## Unter jedem Torschild: wie voll der Lkw ist.
var _loads: Array[ShaderMaterial] = []
## Schild -> die dunkle Karte dahinter.
var _cards := {}
## Schild -> [Text, Größe der Karte], damit der Text nicht in jedem Bild neu vermessen wird.
var _sizes := {}
## Schild -> seine Zeichen, eines je Zeile.
var _icons := {}
var _hall_sign: Label3D
## Prämien, die im Wareneingang noch auf dem Boden stehen.
var _bonus_sign: Label3D
var _ring := MeshInstance3D.new()
var _look := ShaderMaterial.new()
var _wait := 0.0
## Ob gerade eine Stelle gezeigt wird und wie stark der Ring schon zu sehen ist.
var _pointing := false
var _strength := 0.0


func _init(game: Game) -> void:
	_game = game
	for lane in Hall.OUTBOUND_GATES.size() + 1:
		var spot := Hall.outbound_lane(lane).get_center()
		_signs.append(_sign(Vector3(spot.x, 3.4, spot.y)))
		_loads.append(_load_bar(_signs[-1]))
	_hall_sign = _sign(Vector3(Wing.EAST - Wing.WIDTH / 2, Wing.HEIGHT + 2.0, Wing.SOUTH - 9.0))
	# Unter dem Wareneingang: Darüber verdeckte es Paletten und die erwarteten Lieferungen.
	_bonus_sign = _sign(Vector3(Hall.INBOUND_AREA.get_center().x, 0.6, Hall.INBOUND_AREA.end.y + 2.9))
	_bonus_sign.modulate = WAITING
	_look.shader = load("res://assets/shaders/beacon.gdshader")
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	_ring.mesh = plane
	_ring.material_override = _look
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_ring)


## Je Palette im Lkw ein Feld, wie die Ladeanzeige am Tor selbst.
func _load_bar(sign: Label3D) -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = load("res://assets/shaders/slot_bar.gdshader")
	look.set_shader_parameter("count", Truck.CAPACITY)
	look.set_shader_parameter("size", Vector2(2.3, LOAD_BAR))
	look.render_priority = ON_TOP + 2
	var bar := MeshInstance3D.new()
	bar.name = "Loads"
	bar.mesh = QuadMesh.new()
	bar.material_override = look
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar.custom_aabb = AABB(Vector3(-3, -3, -3), Vector3(6, 6, 6))
	sign.add_child(bar)
	return look


static func load_colors(truck: Truck) -> PackedColorArray:
	var result := PackedColorArray()
	var there := truck.loads if truck.is_docked() else 0
	for i in 9:
		result.append(Store.FREE if i >= there else EARNED if truck.loads >= Truck.CAPACITY else WAITING)
	return result


func _sign(at: Vector3) -> Label3D:
	var result := Geo.sign_text(self, "", at, 0.62, EARNED)
	result.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	result.no_depth_test = true
	result.outline_size = 10
	result.outline_modulate = Color(0.01, 0.015, 0.02)
	result.render_priority = ON_TOP + 2
	result.outline_render_priority = ON_TOP + 1
	result.visible = false
	result.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_homes[result] = at
	_shifts[result] = Vector2.ZERO
	_cards[result] = card_behind(result)
	_cards[result].render_priority = ON_TOP
	_cards[result].set_shader_parameter("dense", 0.97)
	return result


## Beschriftet ein Schild. lines: [Zeichen oder leer, Text] je Zeile. Das Zeichen steht vor dem Text.
func _write(sign: Label3D, lines: Array) -> void:
	var icons: Array = _icons.get_or_add(sign, [])
	var font := Crew.tag_font(sign)
	var width := func(text: String) -> float: return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, sign.font_size).x * sign.pixel_size
	var room := " ".repeat(ceili((ICON + ICON_GAP) / width.call(" ")))
	var high := font.get_height(sign.font_size) * sign.pixel_size
	var texts := lines.map(func(line: Array) -> String: return line[1] if line[0] == &"" else room + line[1])
	sign.text = "\n".join(texts)
	while icons.size() < lines.size():
		var fresh := GlyphSprite.new(ICON)
		fresh.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		fresh.no_depth_test = true
		fresh.render_priority = ON_TOP + 2
		fresh.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		sign.add_child(fresh)
		icons.append(fresh)
	for i in icons.size():
		var icon: GlyphSprite = icons[i]
		icon.id = lines[i][0] if i < lines.size() else &""
		if icon.id != &"":
			icon.modulate = sign.modulate
			icon.offset = Vector2(ICON / 2 - width.call(texts[i]) / 2, ((lines.size() - 1) / 2.0 - i) * high) / icon.pixel_size


## Dunkle Karte hinter einem Schild. Größe und Farbe trägt ein, wer das Schild bewegt.
static func card_behind(sign: Label3D) -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = load("res://assets/shaders/sign_card.gdshader")
	look.render_priority = 1
	var card := MeshInstance3D.new()
	card.name = "Card"
	card.mesh = QuadMesh.new()
	card.material_override = look
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	card.custom_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
	sign.add_child(card)
	return look


## Platz der Karte in Metern: Text und, am Tor, der Ladebalken darunter.
func card_size(sign: Label3D) -> Vector2:
	var known: Array = _sizes.get(sign, ["", Vector2.ZERO])
	if known[0] == sign.text:
		return known[1]
	var size := Crew.tag_size(sign)
	if sign in _signs:
		size = Vector2(maxf(size.x, 2.3), size.y + LOAD_BAR)
	_sizes[sign] = [sign.text, size + CARD_PAD]
	return size + CARD_PAD


func _fit_cards(amount: float) -> void:
	for sign: Label3D in _cards:
		if not sign.visible:
			continue
		var look: ShaderMaterial = _cards[sign]
		look.set_shader_parameter("size", card_size(sign))
		look.set_shader_parameter("drop", LOAD_BAR / 2 if sign in _signs else 0.0)
		look.set_shader_parameter("tint", sign.modulate)
		look.set_shader_parameter("amount", amount)


## Rückt die Schilder, die sonst verdeckt oder angeschnitten wären, ins freie Bild.
func _seat(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	var screen := get_viewport().get_visible_rect()
	var taken := panels + messages
	for sign: Label3D in _homes:
		var home: Vector3 = _homes[sign]
		if not sign.visible or camera.is_position_behind(home):
			continue
		var at := camera.unproject_position(home)
		var wanted := Vector2.ZERO
		# Was gar nicht im Bild ist, klebt auch nicht am Rand.
		if screen.has_point(at):
			var depth := -(camera.global_transform.affine_inverse() * home).z
			var scaling := screen.size.y / (2.0 * depth * tan(deg_to_rad(camera.fov) / 2.0))
			var size := card_size(sign) * scaling
			# Der Ladebalken hängt unter dem Text, die Karte sitzt also etwas tiefer als das Schild.
			var corner := at - size / 2.0 + Vector2(0, LOAD_BAR * scaling / 2.0 if sign in _signs else 0.0)
			var box := free_spot(Rect2(corner, size), screen.grow(-GAP), taken)
			taken.append(box)
			wanted = box.position - corner
		var shift: Vector2 = (_shifts[sign] as Vector2).lerp(wanted, 1.0 - exp(-12.0 * delta))
		_shifts[sign] = shift
		sign.global_position = home if shift.length() < 0.5 else camera.project_position(at + shift,
				-(camera.global_transform.affine_inverse() * home).z)


## Die Schilder halb verdeckter Regale rutschen seitlich neben die Karte.
func _seat_racks() -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	var screen := get_viewport().get_visible_rect()
	# Größer als jedes Schild: Was weiter weg liegt, braucht keine genaue Rechnung.
	var near := panels.map(func(card: Rect2) -> Rect2: return card.grow(110.0))
	for rack: Store in get_tree().get_nodes_in_group("stores"):
		if not rack.tag or not rack.tag.visible:
			continue
		var home := rack.to_global(Vector3(0, rack.tag_height(), 0))
		var at := Vector2.INF if camera.is_position_behind(home) else camera.unproject_position(home)
		var close := false
		for card: Rect2 in near:
			close = close or card.has_point(at)
		# Nur bewegen, was sich bewegt: Jedes Setzen meldet Schild und Balken neu an den Renderer.
		if not rack.tag.global_position.is_equal_approx(home):
			rack.tag.global_position = home
		if not close:
			continue
		var shift := beside(Crew.tag_rect(rack.tag, camera), screen, panels)
		if shift != 0.0:
			rack.tag.global_position = camera.project_position(at + Vector2(shift, 0),
					-(camera.global_transform.affine_inverse() * home).z)


## Wie weit box seitlich rücken muss, um von den Karten wegzukommen; 0, wenn es zu weit wäre.
static func beside(box: Rect2, screen: Rect2, cards: Array[Rect2]) -> float:
	for card in cards:
		if card.intersects(box):
			var left := card.position.x - GAP - box.end.x
			var right := card.end.x + GAP - box.position.x
			var shift := left if -left < right else right
			var moved := Rect2(box.position + Vector2(shift, 0), box.size)
			if absf(shift) > RACK_REACH or not screen.encloses(moved) or cards.any(func(other: Rect2) -> bool: return other.intersects(moved)):
				return 0.0
			return shift
	return 0.0


## Der nächste freie Platz für box: im Bild und neben allen belegten Flächen.
static func free_spot(box: Rect2, screen: Rect2, taken: Array[Rect2]) -> Rect2:
	var start := Rect2(box.position.clamp(screen.position, (screen.end - box.size).max(screen.position)), box.size)
	var blocked := func(spot: Rect2) -> bool: return taken.any(func(other: Rect2) -> bool: return other.intersects(spot))
	if not blocked.call(start):
		return start
	var xs: Array[float] = [start.position.x]
	var ys: Array[float] = [start.position.y]
	for other in taken:
		xs.append_array([other.position.x - GAP - box.size.x, other.end.x + GAP])
		ys.append_array([other.position.y - GAP - box.size.y, other.end.y + GAP])
	var best := start
	var least := INF
	for x in xs:
		for y in ys:
			var spot := Rect2(Vector2(x, y), box.size)
			var way := spot.position.distance_to(box.position)
			if way < least and screen.encloses(spot) and not blocked.call(spot):
				best = spot
				least = way
	return best


## Zeigt auf die Stelle aus Report.advice; ohne Ort verschwindet der Ring.
func point(advice: Dictionary) -> void:
	_pointing = advice.has("at")
	if not _pointing:
		return
	_ring.position = advice.at + Vector3(0, 0.05, 0)
	_ring.scale = Vector3(advice.wide, 1, advice.wide)
	_look.set_shader_parameter("tint", URGENT if advice.urgent else Ui.ACCENT)


## Wo das Schild einer Ladebahn schwebt.
func lane_spot(lane: int) -> Vector3:
	return _signs[lane].position


## amount: wie weit die Planung eingeblendet ist, wie bei den Schildern der Regale.
func show_marks(amount: float, delta: float) -> void:
	visible = amount > 0.01
	if not visible:
		return
	_strength = move_toward(_strength, 1.0 if _pointing or _game.warm_up else 0.0, delta * 4.0)
	_ring.visible = _strength > 0.0
	_look.set_shader_parameter("strength", _strength * amount)
	for look in _loads:
		look.set_shader_parameter("amount", amount)
	for sign in _signs + [_hall_sign, _bonus_sign]:
		sign.transparency = 1.0 - amount
		for icon: GlyphSprite in _icons.get(sign, []):
			icon.transparency = 1.0 - amount
	_seat(delta)
	_seat_racks()
	_fit_cards(amount)
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.25
	for lane in _signs.size():
		_signs[lane].visible = false
		if lane >= _game.served_lanes():
			continue
		var open := 0
		var worth := 0
		for order in _game.orders:
			if order.lane == lane and order.helper < 0:
				open += 1
				worth += _game.reward_for(order, true)
		var truck := _game.truck_at(lane)
		# Der Name des Ausgangs steht schon am Boden: Ein Schild braucht nur, wo etwas los ist.
		var bonus := truck.is_docked() and truck.loads > 0 and truck.has_room()
		if not (full or open or truck.loads > 0):
			continue
		_signs[lane].visible = true
		_signs[lane].modulate = WAITING if open else EARNED
		# Welches Tor es ist, steht darunter auf dem Boden. Die Worte dazu kommen mit F1.
		var lines := [["", "WA %d" % (lane + 1) + (tr(": %d offen") % open if open else "")]] if full else []
		if open:
			if not full:
				lines.append([&"vertraege", "%d×" % open])
			lines.append(["", "+" + Ui.euro(worth)])
		elif full:
			lines.append(["", tr("%s/min") % Ui.euro(_game.report.per_minute(lane))])
		if full and not truck.is_docked():
			lines.append(["", tr("Lkw unterwegs")])
		elif bonus:
			lines.append(["", tr("Lkw voll: +%s") % Ui.euro(_game.full_truck_bonus(lane))] if full else [&"verladen", "+" + Ui.euro(_game.full_truck_bonus(lane))])
		if lines.is_empty():
			lines.append([&"verladen", ""])
		_write(_signs[lane], lines)
		_loads[lane].set_shader_parameter("fields", load_colors(truck))
		_loads[lane].set_shader_parameter("drop", Crew.tag_size(_signs[lane]).y / 2 + LOAD_BAR / 2)
	var waiting := get_tree().get_nodes_in_group("loose").filter(func(pallet: Pallet) -> bool: return pallet.brings_bonus()).size()
	_bonus_sign.visible = waiting > 0
	_write(_bonus_sign, [["", tr("%d× einlagern") % waiting] if full else [&"fach", "%d×" % waiting], ["", "+" + Ui.euro(waiting * _game.storing_pay())]])
	var wing := _game.progress.wing_income()
	_hall_sign.visible = wing > 0.0
	_hall_sign.text = tr("Halle 2\n%s/min") % Ui.euro(roundi(wing * 60.0))
