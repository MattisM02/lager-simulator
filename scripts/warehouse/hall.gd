class_name Hall
extends Node3D
## Lagerhalle aus Code. Sie wächst nach Süden (+Z) um je 10 m.
## Dach und obere Wände blenden aus, sobald die Kamera darüber steigt.

const WEST := -24.0
const EAST := 24.0
const NORTH := -18.0
const HEIGHT := 8.0
## Hof, Straßen und Wiese liegen so tief unter dem Hallenboden, dass die Ladeflächen mit ihm abschließen.
const YARD_Y := -1.0
const CUT := 2.4
const EXTENSION := 10.0
const LAMP_ENERGY := 2.26
## So hell sind die Leuchten über noch nicht freigeschalteter Fläche.
const DIMMED := 0.3
const MORNING_LIGHT := 11.0
## So viele Leuchtenreihen fasst eine Lichtfläche höchstens zusammen.
const LAMP_ROWS := 5
const SOLAR_STEPS := 10
## Lüftungsgeräte auf dem Dach: links und rechts der Mitte, in den Reihen, die Solarmodule frei lassen.
const ROOF_UNIT_X := 12.0
## Mitte des Schriftzugs auf dem Dach. Drumherum liegen keine Solarmodule.
const ROOF_NAME_Z := NORTH + 9.5
const ROOF_UNIT_Z := 15.6
const ROOF_UNIT_STEP := 15.75
const SKYLIGHTS: Array[float] = [-15.0, 1.5, 17.0]
## Die Halle steht von Anfang an ganz da. Wie weit sie freigeschaltet ist, sagt south.
const MAX_SOUTH := 52.0
## So weit reicht der Hof nach Osten, bis über die Ringstraße.
const YARD_EAST := 53.0
const DRIVE_GATE_WIDTH := 5.0
## Mitte der Tore in der Nordwand: Wareneingang links, Warenausgang rechts.
## Mitte des Leitstands an der Nordwand, zwischen Wareneingang und Fahrtor.
const OFFICE_X := -6.9
## Hier steht man, um am Leitstand zu telefonieren (x, z).
const DESK_SPOT := Rect2(OFFICE_X - 2.7, NORTH + 0.8, 3.9, 1.7)
const INBOUND_GATES: Array[float] = [-18.0, -12.0]
const OUTBOUND_GATES: Array[float] = [12.0, 18.0]
## Drittes Ausgangstor, neben dem Fahrtor. Erst da, wenn es gekauft ist.
const EXPRESS_GATE := 6.0
const EXPRESS_LANE := 2
const DOCK_WIDTH := 3.0
## Auffahrt vom Hof zum Einfahrtstor: So lang ist die Schräge, so weit stehen ihre Geländer von der Mitte.
const APPROACH := 10.0
const APPROACH_EDGE := DRIVE_GATE_WIDTH / 2 + 0.2
## Lichte Höhe der Tore: Das größte Gerät ist mit Fahrer rund 2,85 m hoch.
const DOCK_HEIGHT := 3.4
## Gelbe Einweisstreifen an den Torpfosten: Höhe, bis zu der sie reichen, und Länge eines Felds.
const DOCK_MARK := 1.5
const DOCK_MARK_STEP := 0.25
## Blech außen (linear) und an der Decke.
const FACADE := Color(0.66, 0.665, 0.66)
const PLINTH := Color(0.42, 0.45, 0.48)
const CEILING := Color(0.86, 0.87, 0.86)
## Wie viel Licht Hof und Wiese auf die Wände werfen.
const BOUNCE := 0.16
## Stahlgerüst an der Südwand: Abstand der Stützen, Höhe des Riegels.
const POST_STEP := 6.0
const RAIL := 4.1
## Bodenflächen (x/z), auf denen nicht gebaut werden darf.
const INBOUND_AREA := Rect2(-21.0, -17.2, 12.0, 6.0)
## Notausgänge: z in der West- und Ostwand, x in der Südwand. Innen und außen dieselbe Stelle.
const SIDE_EXITS: Array[float] = [-8.6, -4.0]
## Tür zu den Räumen des Eingangs, wo früher der Notausgang der Ostwand war: Mitte, Breite, Höhe.
const EAST_DOOR: float = SIDE_EXITS[1]
## Tore in der Westwand (z), je freischaltbarem Stück Halle eins.
const SIDE_GATES: Array[float] = [13.9, 23.9, 33.9, 43.9]
const DOOR_WIDTH := 1.1
const DOOR_HEIGHT := 2.05
## Offener Durchgang zum Eingang in der Ostwand: Breite und Höhe.
const EAST_OPENING := Vector2(2.4, CUT)
## Fensterfront des Büros in der Ostwand: z von/bis, unten/oben. Hier unterbricht sie das Fensterband.
const OFFICE_GLASS := Rect2(-0.8, 4.72, 9.0, 1.98)
## Schwarze Bretter an beiden Längswänden.
const NOTICES: Array[float] = [22.6, 33.2, 44.0, 53.0]
const SOUTH_EXITS: Array[float] = [-12.5, 7.0]
## Tore zum großen Parkplatz, nur Kulisse: Sie bleiben zu, außen steht je eine Wechselbrücke davor.
const SOUTH_GATES: Array[float] = [-16.0, 3.5]
const SOUTH_GATE := Vector2(4.0, 3.4)
## Gehweg von der Öffnung zum Eingang nach Norden in den Arbeitsbereich.
const MORNING_WALK := Rect2(20.4, 8.0, 1.2, 16.5)
const FLOOR_INK := Color(0.05, 0.05, 0.06)
const EMPTY_STACK := Vector3(6.5, 0, -9.0)
## Zweiter Stapel, quer zwischen den Warenausgängen: Nach dem Verladen biegt man aus der Ladebahn und setzt gerade zurück,
## von beiden Seiten.
const EMPTY_ASIDE := Vector3(15.0, 0, -9.0)
## Hier steht das Chefbüro mit seiner Treppe, in jeder Ausbaustufe frei von Regalen und Bodenreihen.
const BOSS_OFFICE := Rect2(10, 36.9, 14, 15.1)
## Steht hier in älteren Spielständen etwas, rückt es beim Laden zur Seite: Chefbüro und Platz vor dem Eingang.
const KEPT_CLEAR: Array[Rect2] = [BOSS_OFFICE, Rect2(20.0, 20.5, 4.0, 8.0)]
## Steigt mit jedem Umbau der Wände und steht im Spielstand.
const LAYOUT := 2
## Bis hier reichen Eingang und Parkplätze nach Süden.
const PUBLIC_EDGE := 88.0
## Bleibt davor frei: Stapel und ein Stück Anfahrt.
const ASIDE_AREA := Rect2(11.0, -9.7, 8.0, 1.4)
## Platz der Scheuersaugmaschine mit Ladegerät und Ablauf
const CLEANING_AREA := Rect2(EAST - 3.6, -0.2, 3.6, 2.2)

## Bis hierhin ist die Halle freigeschaltet: Nur davor wird gebaut und gelagert.
var south := 12.0:
	set(value):
		south = value
		_show_open()
## Steht in einem älteren Spielstand schon ein Regal auf dem zweiten Stapelplatz, bleibt er weg.
var has_aside := true
## Je Tor ein Lkw: erst Wareneingang, dann Warenausgang.
static var express := false
static var _floor_look: ShaderMaterial
var _lamps: Array[Light3D] = []
## Grenze der freigeschalteten Fläche.
var _edge: Node3D
var _side_gates: Array[SideGate] = []
## Grundflächen der Stufen vor den Notausgängen
var _steps: Array[Rect2] = []
var _gleam := 1.0
static var _polish := 0.0
static var _solar: StandardMaterial3D
var trucks: Array[Truck] = []
## Glas der Fensterbänder, WindowView trägt dort die Ware ein.
var pane: ShaderMaterial
var _spare: Truck

var _content: Node3D
var _fading: Array[GeometryInstance3D] = []
## Die Teile der stehenden Halle; _fading sammelt beim Ausbau schon die der neuen.
var _shown_fading: Array[GeometryInstance3D] = []
var is_building := false
var _fixed_fading: Array[GeometryInstance3D] = []
var solar_steps := 0
var _solar_shown := 0
## Bilder nach dem Bau, in denen das Dach kaum merklich durchscheint. So sind die Shader
## dafür schon übersetzt und der erste Wechsel in die Planung ruckelt nicht.
var _warm_up := 0


func _ready() -> void:
	add_to_group("hall")
	Wear.apply()
	var grounds := Grounds.new()
	grounds.position.y = YARD_Y
	add_child(grounds)
	_outdoor(grounds)
	add_child(ContactShades.new())
	# Hof und Ladestation ändern sich beim Ausbau nicht.
	_content = Node3D.new()
	_content.position.y = YARD_Y
	add_child(_content)
	_build_outside()
	_outdoor(_content)
	_content = Node3D.new()
	add_child(_content)
	_build_approach()
	_build_dock_fronts()
	_build_south_fronts()
	_build_front_signs()
	_outdoor(_content)
	_build_charging()
	CleaningStation.build(_content)
	_build_fixed_props()
	_build_break_corner()
	_build_edge()
	_fixed_fading = _fading.duplicate()
	_content = null
	rebuild()


## Schaltet das nächste Stück frei: hellere Leuchten, die Grenze rückt weiter, sein Tor geht auf.
func extend_south() -> void:
	south = minf(south + EXTENSION, MAX_SOUTH)


## Leuchten, Grenzlinie und Seitentore nach dem, was freigeschaltet ist.
func _show_open() -> void:
	if _edge == null:
		return
	_edge.visible = south < MAX_SOUTH
	_edge.position.z = south
	for gate in _side_gates:
		gate.open = gate.position.z < south
	var gleam := Site.value("lamps") as float
	for lamp: Light3D in _lamps:
		var from: float = lamp.get_meta("from")
		# Über dem Weg vom Eingang und dem Platz für die Morgenrunde ist es vom ersten Tag an hell.
		var free := 1.0 if lamp.position.x > MORNING_LIGHT else clampf((south - from) / (lamp.get_meta("to") - from), 0.0, 1.0)
		lamp.light_energy = LAMP_ENERGY * lamp.get_meta("rows") * gleam * lerpf(DIMMED, 1.0, free)
		# Danach richtet sich auch die goldene Welle, wenn sie wieder abklingt.
		lamp.set_meta(&"energy", lamp.light_energy)


## Gestrichelte Linie quer durch die Halle, dahinter ist noch nichts freigeschaltet.
func _build_edge() -> void:
	_edge = Node3D.new()
	add_child(_edge)
	var geo := Geo.new()
	var paint := ShaderMaterial.new()
	paint.shader = load("res://assets/shaders/floor_paint.gdshader")
	paint.set_shader_parameter("stains", load("res://assets/textures/floor_stains.jpg"))
	paint.render_priority = -3
	for i in 24:
		geo.box(paint, Vector3(1.1, 0.008, 0.12), Vector3(WEST + 1.0 + i * 2.0, 0.004, 0))
	geo.instance(_edge, "Edge").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for z in SIDE_GATES:
		var gate := SideGate.new(z)
		_side_gates.append(gate)
		add_child(gate)
	SideGate.frames(self, SIDE_GATES)
	_fade(SideGate.high(self, SIDE_GATES))


static func outbound_gates() -> Array[float]:
	var result := OUTBOUND_GATES.duplicate()
	if express:
		result.append(EXPRESS_GATE)
	return result


## Wo leere Paletten stehen. Die Gabel fährt je Stapel entlang seiner z-Achse hinein.
func empty_stacks() -> Array[Transform3D]:
	var result: Array[Transform3D] = [Transform3D(Basis.IDENTITY, EMPTY_STACK)]
	if has_aside:
		result.append(Transform3D(Basis(Vector3.UP, PI / 2), EMPTY_ASIDE))
	return result


static func outbound_lane(index: int) -> Rect2:
	return Rect2((OUTBOUND_GATES + [EXPRESS_GATE])[index] - 1.5, -17.2, 3.0, 6.4)


static func inbound_slot(index: int) -> Vector3:
	return Vector3(-20.0 + (index % 6) * 2.0, 0, -15.9 if index < 6 else -12.7)


## Was freigeschaltet ist.
func floor_rect() -> Rect2:
	return Rect2(WEST, NORTH, EAST - WEST, south - NORTH)


## Höhe des Bodens, auf dem Fahrzeuge stehen: Halle, Auffahrt, Hof, Parkplatz und seine Zufahrt.
static func ground_at(at: Vector3) -> float:
	var spot := Vector2(at.x, at.z)
	var front := NORTH - 0.3
	if at.z >= front and room_rect().grow(0.3).has_point(spot) or Entrance.covers(Vector3(at.x, 0.5, at.z)):
		return 0.0
	if absf(at.x) < APPROACH_EDGE and at.z < front:
		return maxf(YARD_Y * (front - at.z) / APPROACH, YARD_Y)
	if Entrance.PIT.has_point(spot):
		return Entrance.PARKING_Y
	if Entrance.RAMP.has_point(spot):
		return lerpf(YARD_Y, Entrance.PARKING_Y, (at.x - Entrance.RAMP.position.x) / Entrance.RAMP.size.x)
	return YARD_Y


## Die ganze Halle zwischen ihren Wänden.
static func room_rect() -> Rect2:
	return Rect2(WEST, NORTH, EAST - WEST, MAX_SOUTH - NORTH)


## Blendet alles über Kopfhöhe aus: 0 = geschlossen, 1 = offen.
func set_open(amount: float) -> void:
	if _warm_up > 0:
		_warm_up -= 1
		amount = maxf(amount, 0.01)
	for node in _shown_fading:
		node.transparency = amount
		node.visible = amount < 0.99
	# Ohne Dach stehen die Leuchten nicht mehr im Bild, dann stört auch ihr greller Streifen auf dem Boden.
	var gleam := lerpf(1.0, 0.12, amount)
	if not is_equal_approx(gleam, _gleam):
		_gleam = gleam
		for lamp: Light3D in _lamps:
			lamp.light_specular = gleam


## Wie weit Dach und Wände gerade ausgeblendet sind: 0 = geschlossen, 1 = offen.
func openness() -> float:
	return _shown_fading[0].transparency


## Steht die Kamera in der geschlossenen Halle, sieht sie nur durch die Tore der Nordwand hinaus.
func sees_outside(camera: Camera3D) -> bool:
	var at := camera.global_position
	if at.y > HEIGHT or not room_rect().has_point(Vector2(at.x, at.z)) or _shown_fading[0].transparency > 0.0:
		return true
	var gates := AABB(Vector3(INBOUND_GATES[0] - DOCK_WIDTH / 2, 0, NORTH - 0.5), Vector3(OUTBOUND_GATES[-1] - INBOUND_GATES[0] + DOCK_WIDTH, 4.8, 0.6))
	# Eigener Kegel: get_frustum() hinkt bei bewegter Kamera ein Bild hinterher. Leicht erweitert.
	var size := camera.get_viewport().get_visible_rect().size
	var up := deg_to_rad(camera.fov / 2.0 + 2.0)
	var side := atan(tan(up) * size.x / size.y)
	var basis := camera.global_basis.orthonormalized()
	for normal: Vector3 in [Vector3(cos(side), 0, sin(side)), Vector3(-cos(side), 0, sin(side)), Vector3(0, cos(up), sin(up)), Vector3(0, -cos(up), sin(up)), Vector3(0, 0, 1)]:
		var out := basis * normal
		if out.dot(gates.get_support(-out) - at) > 0.0:
			return false
	return true


func _notification(what: int) -> void:
	# Der wartende Lkw hängt nicht im Baum, also räumt ihn sonst niemand weg.
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_spare):
		_spare.free()


## Der zweite Stapel braucht seinen Platz, sonst verschwindet er.
func keep_aside(free: bool) -> void:
	if has_aside != free:
		has_aside = free
		rebuild()


## Baut alles neu, mit spread über mehrere Bilder verteilt, und tauscht es am Ende aus.
func rebuild(spread := false) -> void:
	var old := _content
	is_building = true
	_steps.clear()
	_fading = _fixed_fading.duplicate()
	_solar_shown = 0
	_content = Node3D.new()
	_content.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Auf einen Schlag eingehängt, kostete die ganze Halle ein langes Bild.
	_content.visible = not spread
	add_child(_content)
	for step: Callable in [_build_floor, _build_walls, _build_wall_fittings, _build_office, _build_facade, _build_columns_and_roof, _build_solar,
			_build_signs, _build_lights, _build_sun_shield, _build_props, _build_litter, _build_probe]:
		if spread:
			await get_tree().process_frame
		step.call()
	if spread:
		await get_tree().process_frame
	_content.show()
	_show_open()
	_lay_sounds()
	if old:
		old.hide()
		if spread:
			await get_tree().process_frame
		old.queue_free()
	# Sie bleiben beim Ausbau der Halle stehen, sonst verschwände einer mitten in der Fahrt.
	var gates := INBOUND_GATES + outbound_gates()
	var started := not trucks.is_empty()
	while trucks.size() < gates.size():
		if spread:
			await get_tree().process_frame
		var truck := _spare if _spare else Truck.new(trucks.size(), gates[trucks.size()])
		_spare = null
		add_child(truck)
		trucks.append(truck)
		var lane := trucks.size() - 1 - INBOUND_GATES.size()
		add_child(DockLight.new(self, truck, gates[trucks.size() - 1], lane >= 0))
		if started:
			truck.come_in()
	if trucks.size() == EXPRESS_LANE + INBOUND_GATES.size() and _spare == null:
		# Der Lkw fürs Express-Tor wartet fertig gebaut, sonst stockt das Bild beim Kauf.
		_spare = Truck.new(trucks.size(), EXPRESS_GATE)
	_shown_fading = _fading
	_warm_up = 30
	is_building = false
	_join_shadows(_content, spread)


## Fasst die Schatten zusammen, verteilt erst hinterher und höchstens ein neues Netz je Bild:
## Bis dahin stimmt der Schatten schon, er kostet nur etwas mehr.
func _join_shadows(content: Node3D, spread: bool) -> void:
	for node in content.get_children():
		if spread:
			await get_tree().process_frame
			if not is_instance_valid(content) or content != _content:
				return
		# Was beim Öffnen des Dachs ausblendet, behält seinen eigenen Schatten.
		if is_instance_valid(node) and node is MeshInstance3D and node not in _fading:
			Geo.join_shadow(node, not spread)


func _build_probe() -> void:
	var probe := ReflectionProbe.new()
	probe.size = Vector3(EAST - WEST + 1, HEIGHT + 1, MAX_SOUTH - NORTH + 1)
	probe.position = Vector3(0, HEIGHT / 2, (MAX_SOUTH + NORTH) / 2)
	probe.interior = true
	probe.enable_shadows = true  # sonst scheint die Abendsonne durch die Wände in die Spiegelung
	probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	probe.box_projection = true
	probe.intensity = 0.8
	probe.add_to_group("hall_probe")
	_content.add_child(probe)


func _build_floor() -> void:
	var length := MAX_SOUTH - NORTH
	var middle := (MAX_SOUTH + NORTH) / 2
	var body := _body(Vector3(EAST - WEST + 0.6, -YARD_Y, length + 0.6), Vector3(0, YARD_Y / 2, middle))
	var geo := Geo.new()
	geo.box(_floor_material(), Vector3(EAST - WEST + 0.6, 0.2, length + 0.6), Vector3(0, -YARD_Y / 2 - 0.1, 0))
	geo.instance(body)
	_coat_floor()

	var yellow := ShaderMaterial.new()
	yellow.shader = load("res://assets/shaders/floor_paint.gdshader")
	yellow.set_shader_parameter("stains", load("res://assets/textures/floor_stains.jpg"))
	# Die Farben sind leicht durchsichtig: Ohne feste Reihenfolge wechselt, welche oben liegt.
	yellow.render_priority = -5
	var lines := Geo.new()
	for column in 7:
		_line(lines, yellow, Vector2(-21 + column * 2, -17.2), Vector2(-21 + column * 2, -11.2))
	for z: float in [-17.2, -14.2, -11.2]:
		_line(lines, yellow, Vector2(-21, z), Vector2(-9, z))
	for index in outbound_gates().size():
		var lane := outbound_lane(index)
		_line(lines, yellow, lane.position, Vector2(lane.position.x, lane.end.y))
		_line(lines, yellow, Vector2(lane.end.x, lane.position.y), lane.end)
		_line(lines, yellow, Vector2(lane.position.x, lane.end.y), lane.end)
	# Fahrweg vom Tor durch die Halle
	for x: float in [-2.5, 2.5]:
		_line(lines, yellow, Vector2(x, NORTH), Vector2(x, MAX_SOUTH - 1.0))
	for stack in empty_stacks():
		for side: float in [-0.8, 0.8]:
			for line: Array in [[Vector3(side, 0, -0.9), Vector3(side, 0, 0.9)], [Vector3(-0.8, 0, side * 1.125), Vector3(0.8, 0, side * 1.125)]]:
				var from: Vector3 = stack * line[0]
				var to: Vector3 = stack * line[1]
				_line(lines, yellow, Vector2(from.x, from.z), Vector2(to.x, to.z))
	# Farbfelder hinter der dunklen Bodenschrift
	for x: float in INBOUND_GATES + outbound_gates():
		lines.box(yellow, Vector3(2.5, 0.008, 1.0), Vector3(x, 0.003, -10.45))
	lines.box(yellow, Vector3(2.1, 0.008, 0.36), EMPTY_STACK + Vector3(0, 0.003, 1.36))
	# Pfeile auf dem Fahrweg: rechts fahren
	var white := yellow.duplicate() as ShaderMaterial
	white.set_shader_parameter("color", Color(0.9, 0.9, 0.88))
	white.render_priority = -4
	var arrow := NORTH + 6.0
	while arrow < MAX_SOUTH - 3.0:
		for side: float in [-1.0, 1.0]:
			lines.box(white, Vector3(0.14, 0.008, 1.5), Vector3(side * 1.25, 0.003, arrow))
			for wing: float in [-1.0, 1.0]:
				lines.box(white, Vector3(0.14, 0.008, 0.7), Vector3(side * 1.25 + wing * 0.2, 0.003, arrow - side * 0.62), Vector3(0, wing * side * 40.0, 0))
		arrow += 12.0
	# Grüner Fußweg neben dem Fahrweg
	var green := yellow.duplicate() as ShaderMaterial
	green.set_shader_parameter("color", Color(0.06, 0.4, 0.17))
	green.render_priority = -6
	lines.box(green, Vector3(1.04, 0.008, length - 1.5), Vector3(3.35, 0.001, middle - 0.25))
	for x: float in [2.78, 3.92]:
		lines.box(white, Vector3(0.08, 0.008, length - 1.5), Vector3(x, 0.003, middle - 0.25))
	var walker := NORTH + 6.0
	while walker < MAX_SOUTH - 2.0:
		_walker(lines, white, Vector3(3.35, 0.003, walker))
		_floor_text("FUSSWEG", Vector3(3.35, 0, walker + 0.95), Lettering.GATE, Color(0.93, 0.93, 0.9))
		walker += 9.0
	var walk := MORNING_WALK.get_center()
	lines.box(green, Vector3(MORNING_WALK.size.x, 0.008, MORNING_WALK.size.y), Vector3(walk.x, 0.001, walk.y))
	for side: float in [-0.5, 0.5]:
		lines.box(white, Vector3(0.08, 0.008, MORNING_WALK.size.y), Vector3(walk.x + side * MORNING_WALK.size.x, 0.003, walk.y))
	for z: float in [21.0, 15.5, 10.0]:
		_walker(lines, white, Vector3(walk.x, 0.003, z))
	var instance := lines.instance(_content, "Lines")
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for stack in empty_stacks():
		for i in 3:
			var pallet := MeshInstance3D.new()
			pallet.mesh = Pallet.wood_mesh()
			pallet.transform = stack.translated(Vector3(0, i * Pallet.SIZE.y, 0))
			_content.add_child(pallet)


## Die Ostwand links und rechts der Tür zum Eingang: von/bis in z.
func _beside_door(length: float, middle: float) -> Array[Vector2]:
	return [Vector2(middle - length / 2 - 0.3, EAST_DOOR - EAST_OPENING.x / 2), Vector2(EAST_DOOR + EAST_OPENING.x / 2, middle + length / 2 + 0.3)]


## Die Westwand zwischen ihren Toren: von/bis in z.
static func _beside_gates() -> Array[Vector2]:
	var result: Array[Vector2] = []
	var from := NORTH - 0.3
	for z in SIDE_GATES:
		result.append(Vector2(from, z - DOCK_WIDTH / 2))
		from = z + DOCK_WIDTH / 2
	result.append(Vector2(from, MAX_SOUTH + 0.3))
	return result


## Säße etwas dieser halben Breite an der Westwand einem Tor im Weg?
static func _at_gate(side: float, z: float, half := 0.3) -> bool:
	return side < 0.0 and SIDE_GATES.any(func(gate: float) -> bool: return absf(z - gate) < DOCK_WIDTH / 2 + 0.6 + half)


## Was hinter geschlossener Wand liegt, muss vom Hof aus nicht gezeichnet werden, siehe hides_inside().
func _blind(size: Vector3, at: Vector3) -> void:
	var box := BoxOccluder3D.new()
	box.size = size
	var blind := OccluderInstance3D.new()
	blind.occluder = box
	blind.position = at
	_content.add_child(blind)


## Steht die Kamera draußen unter Dachhöhe, verdecken die Wände das Innere bis auf den Blick durch die Tore.
func hides_inside(camera: Camera3D) -> bool:
	var at := camera.global_position
	return at.y < HEIGHT - 0.5 and _shown_fading[0].transparency == 0.0 and not room_rect().grow(1.0).has_point(Vector2(at.x, at.z))


func _build_walls() -> void:
	var length := MAX_SOUTH - NORTH
	var middle := (MAX_SOUTH + NORTH) / 2
	var width := EAST - WEST
	_body(Vector3(0.3, HEIGHT, length + 0.6), Vector3(WEST - 0.15, HEIGHT / 2, middle))
	for part in _beside_door(length, middle):
		_body(Vector3(0.3, HEIGHT, part.y - part.x), Vector3(EAST + 0.15, HEIGHT / 2, (part.x + part.y) / 2))
	_body(Vector3(0.3, HEIGHT - EAST_OPENING.y, EAST_OPENING.x), Vector3(EAST + 0.15, (HEIGHT + EAST_OPENING.y) / 2, EAST_DOOR))
	_body(Vector3(width, HEIGHT, 0.3), Vector3(0, HEIGHT / 2, MAX_SOUTH + 0.15))
	var gate := DRIVE_GATE_WIDTH / 2
	for side: float in [-1.0, 1.0]:
		var part := EAST - gate
		_body(Vector3(part, HEIGHT, 0.3), Vector3(side * (gate + part / 2), HEIGHT / 2, NORTH - 0.15))
	_body(Vector3(DRIVE_GATE_WIDTH, HEIGHT - 4.5, 0.3), Vector3(0, (HEIGHT + 4.5) / 2, NORTH - 0.15))

	for part in _beside_gates():
		_blind(Vector3(0.02, HEIGHT, part.y - part.x), Vector3(WEST - 0.15, HEIGHT / 2, (part.x + part.y) / 2))
	# Rechtecke in der Ostwand (Stelle längs, Höhe) ohne die Tür zum Eingang und das Fenster des Büros.
	var first := middle - length / 2
	var last := middle + length / 2
	var sill := OFFICE_GLASS.position.y
	for part: Rect2 in [Rect2(first, 0, EAST_DOOR - EAST_OPENING.x / 2 - first, sill), Rect2(EAST_DOOR + EAST_OPENING.x / 2, 0, last - EAST_DOOR - EAST_OPENING.x / 2, sill),
			Rect2(first, sill, OFFICE_GLASS.position.x - first, HEIGHT - sill), Rect2(OFFICE_GLASS.end.x, sill, last - OFFICE_GLASS.end.x, HEIGHT - sill)]:
		_blind(Vector3(0.02, part.size.y, part.size.x), Vector3(EAST + 0.15, part.get_center().y, part.get_center().x))
	_blind(Vector3(width, HEIGHT, 0.02), Vector3(0, HEIGHT / 2, MAX_SOUTH + 0.15))
	var panel := _lining()
	var plinth := Wear.concrete(PLINTH, 0.35)
	var glass := Site.glass(1.0, 1.1)
	pane = ShaderMaterial.new()
	pane.shader = load("res://assets/shaders/hall_window.gdshader")
	pane.set_shader_parameter("north", NORTH)
	pane.set_shader_parameter("south", MAX_SOUTH)
	pane.set_shader_parameter("side", EAST)
	pane.set_shader_parameter("top", HEIGHT)
	pane.set_shader_parameter("night", Daylight.lamps())
	var bar := Geo.material(Color(0.5, 0.52, 0.54), 0.45, 0.6)
	var frame := Geo.paint(Color(1.0, 0.72, 0.03))
	var door := Geo.textured("shutter", Color(0.95, 0.97, 1.0), 0.5, 1.0, 0.1, true)
	var dark := Geo.material(Color(0.05, 0.05, 0.06), 0.9)
	var case := Wear.lacquer(Color(0.3, 0.32, 0.35), 0.4)
	var blue := Geo.paint(Site.color("wall"))
	var low := Geo.new()
	var high := Geo.new()
	for x: float in [WEST - 0.15, EAST + 0.15]:
		for part: Vector2 in _beside_door(length, middle) if x > 0.0 else _beside_gates():
			var at := (part.x + part.y) / 2
			low.box(plinth, Vector3(0.34, 1.0, part.y - part.x), Vector3(x, 0.5, at))
			low.box(panel, Vector3(0.3, CUT - 1.0, part.y - part.x), Vector3(x, (CUT + 1.0) / 2, at))
			low.box(blue, Vector3(0.33, 0.28, part.y - part.x), Vector3(x, 1.14, at))
		var strips: Array[Vector2] = [Vector2(NORTH + 1.0, MAX_SOUTH - 1.0)]
		if x > 0.0:
			var gap := OFFICE_GLASS
			for part: Vector2 in [Vector2(NORTH - 0.3, gap.position.x), Vector2(gap.end.x, MAX_SOUTH + 0.3)]:
				high.box(panel, Vector3(0.3, HEIGHT - CUT, part.y - part.x), Vector3(x, (HEIGHT + CUT) / 2, (part.x + part.y) / 2))
			for part: Vector2 in [Vector2(CUT, gap.position.y), Vector2(gap.end.y, HEIGHT)]:
				high.box(panel, Vector3(0.3, part.y - part.x, gap.size.x), Vector3(x, (part.x + part.y) / 2, gap.get_center().x))
			strips = [Vector2(NORTH + 1.0, gap.position.x - 0.4)]
			if MAX_SOUTH - 1.0 > gap.end.x + 2.4:
				strips.append(Vector2(gap.end.x + 0.4, MAX_SOUTH - 1.0))
		else:
			high.box(panel, Vector3(0.3, HEIGHT - DOCK_HEIGHT, length + 0.6), Vector3(x, (HEIGHT + DOCK_HEIGHT) / 2, middle))
			for part in _beside_gates():
				high.box(panel, Vector3(0.3, DOCK_HEIGHT - CUT, part.y - part.x), Vector3(x, (DOCK_HEIGHT + CUT) / 2, (part.x + part.y) / 2))
		# Außen spiegelt das Glas; Rahmen und Sprossen auf beiden Seiten, Regenrinne mit Fallrohren
		var out := signf(x)
		for strip in strips:
			var wide := strip.y - strip.x
			var at := (strip.x + strip.y) / 2
			high.box(glass, Vector3(0.34, 1.1, wide), Vector3(x, 5.0, at))
			high.box(pane, Vector3(0.02, 1.1, wide), Vector3(x + out * 0.175, 5.0, at))
			for edge: float in [-0.56, 0.56]:
				high.box(bar, Vector3(0.42, 0.07, wide + 0.1), Vector3(x, 5.0 + edge, at))
			var bars := roundi(wide / 2.0)
			for i in bars + 1:
				high.box(bar, Vector3(0.4, 1.1, 0.06), Vector3(x, 5.0, at + wide * (float(i) / bars - 0.5)))
		high.box(bar, Vector3(0.18, 0.16, length + 0.8), Vector3(x + out * 0.26, HEIGHT - 0.1, middle), Vector3.ZERO, 0.03)
		for i in 1 + int(length / 10.0):
			var z := NORTH + 0.6 + i * (length - 1.2) / int(length / 10.0)
			# Wo das Büro an die Halle stößt, läuft kein Rohr vor der Scheibe herunter.
			if x > 0.0 and z > Office.NORTH and z < Office.SOUTH:
				continue
			while _at_gate(x, z, 0.0):
				z -= 0.5
			high.cylinder(bar, 0.06, HEIGHT - CUT, Vector3(x + out * 0.42, (HEIGHT + CUT) / 2, z), Vector3.ZERO, -1.0, 8)
			low.cylinder(bar, 0.06, CUT - YARD_Y, Vector3(x + out * 0.42, (CUT + YARD_Y) / 2, z), Vector3.ZERO, -1.0, 8)
	low.box(plinth, Vector3(width, 1.0, 0.34), Vector3(0, 0.5, MAX_SOUTH + 0.15))
	low.box(blue, Vector3(width, 0.28, 0.33), Vector3(0, 1.14, MAX_SOUTH + 0.15))
	low.box(panel, Vector3(width, CUT - 1.0, 0.3), Vector3(0, (CUT + 1.0) / 2, MAX_SOUTH + 0.15))
	high.box(panel, Vector3(width, HEIGHT - CUT, 0.3), Vector3(0, (HEIGHT + CUT) / 2, MAX_SOUTH + 0.15))
	# Stahlgerüst vor der großen Fläche
	for i in int(width / POST_STEP) + 1:
		var x := -floorf(width / POST_STEP) * POST_STEP / 2 + i * POST_STEP
		high.box(bar, Vector3(0.16, HEIGHT - RAIL, 0.02), Vector3(x, (HEIGHT + RAIL) / 2, MAX_SOUTH - 0.13))
		high.box(bar, Vector3(0.02, HEIGHT - RAIL, 0.13), Vector3(x, (HEIGHT + RAIL) / 2, MAX_SOUTH - 0.065))
	high.box(bar, Vector3(width, 0.14, 0.05), Vector3(0, RAIL, MAX_SOUTH - 0.025))
	# Sockel bis zum Hof hinunter
	for side: float in [-1.0, 1.0]:
		low.box(plinth, Vector3(0.06, -YARD_Y, length + 0.7), Vector3(side * (EAST + 0.32), YARD_Y / 2 - 0.005, middle))
		low.box(plinth, Vector3(width + 0.7, -YARD_Y, 0.06), Vector3(0, YARD_Y / 2 - 0.005, middle + side * (length / 2 + 0.32)))
	# Nordwand: Stücke zwischen den Öffnungen, darüber Stürze
	var openings: Array[Vector2] = [Vector2(-gate, gate)]
	for x: float in INBOUND_GATES + outbound_gates():
		openings.append(Vector2(x - DOCK_WIDTH / 2, x + DOCK_WIDTH / 2))
	openings.sort()
	var from := WEST
	for opening: Vector2 in openings + [Vector2(EAST, EAST)]:
		var part := opening.x - from
		var x := from + part / 2
		low.box(plinth, Vector3(part, 1.0, 0.34), Vector3(x, 0.5, NORTH - 0.15))
		low.box(blue, Vector3(part, 0.28, 0.33), Vector3(x, 1.14, NORTH - 0.15))
		low.box(panel, Vector3(part, CUT - 1.0, 0.3), Vector3(x, (CUT + 1.0) / 2, NORTH - 0.15))
		high.box(panel, Vector3(part, HEIGHT - CUT, 0.3), Vector3(x, (HEIGHT + CUT) / 2, NORTH - 0.15))
		_blind(Vector3(part, HEIGHT, 0.02), Vector3(x, HEIGHT / 2, NORTH - 0.15))
		from = opening.y
	for side: float in [-1.0, 1.0]:
		low.box(frame, Vector3(0.2, CUT, 0.44), Vector3(side * gate, CUT / 2, NORTH - 0.15))
		high.box(frame, Vector3(0.2, 4.6 - CUT, 0.44), Vector3(side * gate, (4.6 + CUT) / 2, NORTH - 0.15))
	high.box(panel, Vector3(DRIVE_GATE_WIDTH, HEIGHT - 4.5, 0.3), Vector3(0, (HEIGHT + 4.5) / 2, NORTH - 0.15))
	high.box(frame, Vector3(DRIVE_GATE_WIDTH, 0.2, 0.44), Vector3(0, 4.5, NORTH - 0.15))
	var steel := Wear.lacquer(Color(0.55, 0.57, 0.6), 0.8, {"coat": 0.0})
	for x: float in INBOUND_GATES + outbound_gates():
		high.box(panel, Vector3(DOCK_WIDTH, HEIGHT - DOCK_HEIGHT, 0.3), Vector3(x, (HEIGHT + DOCK_HEIGHT) / 2, NORTH - 0.15))
		# Hochgefahrenes Rolltor mit Kasten und Schienen, Überladeblech, Kasten der Ampel
		high.box(door, Vector3(DOCK_WIDTH, 0.2, 0.06), Vector3(x, DOCK_HEIGHT + 0.08, NORTH + 0.05))
		high.box(case, Vector3(DOCK_WIDTH + 0.6, 0.45, 0.42), Vector3(x, DOCK_HEIGHT + 0.33, NORTH + 0.22), Vector3.ZERO, 0.05)
		high.box(dark, Vector3(DOCK_WIDTH + 0.1, 0.3, 0.02), Vector3(x, DOCK_HEIGHT + 0.33, NORTH + 0.425), Vector3.ZERO, 0.008)
		high.box(case, Vector3(DOCK_WIDTH, 0.07, 0.08), Vector3(x, DOCK_HEIGHT, NORTH + 0.06), Vector3.ZERO, 0.015)
		low.box(steel, Vector3(2.2, 0.03, 1.9), Vector3(x, 0.012, NORTH - 0.1))
		for i in 2:
			low.box(frame, Vector3(0.12, 0.034, 1.9), Vector3(x + (i * 2 - 1) * 1.04, 0.012, NORTH - 0.1))
		for side: float in [-1.0, 1.0]:
			# Laufschiene aus Stahl, innen die Bürstendichtung, unten gelb-schwarz
			low.box(case, Vector3(0.14, CUT, 0.14), Vector3(x + side * 1.57, CUT / 2, NORTH + 0.07), Vector3.ZERO, 0.012)
			high.box(case, Vector3(0.14, DOCK_HEIGHT + 0.12 - CUT, 0.14), Vector3(x + side * 1.57, (DOCK_HEIGHT + 0.12 + CUT) / 2, NORTH + 0.07), Vector3.ZERO, 0.012)
			low.box(dark, Vector3(0.06, CUT, 0.05), Vector3(x + side * 1.48, CUT / 2, NORTH + 0.09))
			high.box(dark, Vector3(0.06, DOCK_HEIGHT + 0.12 - CUT, 0.05), Vector3(x + side * 1.48, (DOCK_HEIGHT + 0.12 + CUT) / 2, NORTH + 0.09))
			for i in roundi(DOCK_MARK / DOCK_MARK_STEP):
				low.box(dark if i % 2 else frame, Vector3(0.146, DOCK_MARK_STEP, 0.146),
						Vector3(x + side * 1.57, (i + 0.5) * DOCK_MARK_STEP, NORTH + 0.071), Vector3.ZERO, 0.012)
			low.cylinder(frame, 0.09, 1.0, Vector3(x + side * 1.85, 0.5, NORTH + 0.5))
			low.cylinder(dark, 0.092, 0.14, Vector3(x + side * 1.85, 0.72, NORTH + 0.5))
		low.box(dark, Vector3(0.16, 0.36, 0.1), Vector3(x + 1.95, 1.75, NORTH + 0.05), Vector3.ZERO, 0.02)
	low.instance(_content, "WallsLow").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fade(high.instance(_content, "WallsHigh"))


## Was an den Längswänden hängt: Kabelbahn, Sprinklerrohr, Heizlüfter, Wandhydranten,
## Verbandskästen, Schaltkästen und die gemalten Bereichsbuchstaben.
func _build_wall_fittings() -> void:
	var steel := Geo.material(Color(0.6, 0.62, 0.64), 0.4, 0.7)
	var gray := Wear.plastic(Color(0.7, 0.71, 0.71), 0.5)
	var dark := Geo.material(Color(0.07, 0.07, 0.08), 0.7)
	var red := Geo.paint(Color(0.75, 0.04, 0.03))
	var green := Geo.paint(Color(0.02, 0.45, 0.22))
	var white := Geo.material(Color(0.92, 0.92, 0.9), 0.6)
	var yellow := Geo.paint(Color(1.0, 0.72, 0.03))
	var low := Geo.new()
	var high := Geo.new()
	var length := MAX_SOUTH - NORTH
	var middle := (MAX_SOUTH + NORTH) / 2
	for side: float in [-1.0, 1.0]:
		# x-Achse: Abstand zur Wand
		var at := func(depth: float, y: float, z: float) -> Vector3: return Vector3(side * (EAST - depth), y, z)
		high.box(steel, Vector3(0.24, 0.015, length - 0.4), at.call(0.14, 4.1, middle))
		for edge: float in [0.02, 0.26]:
			high.box(steel, Vector3(0.012, 0.08, length - 0.4), at.call(edge, 4.14, middle))
		for i in 4:
			high.rod([dark, gray, dark, red][i], 0.016, at.call(0.07 + i * 0.045, 4.125, NORTH + 0.3), at.call(0.07 + i * 0.045, 4.125, MAX_SOUTH - 0.3), 6)
		high.rod(red, 0.045, at.call(0.12, 3.82, NORTH + 0.1), at.call(0.12, 3.82, MAX_SOUTH - 0.1))
		for i in int(length / 2.5):
			var z := NORTH + 1.2 + i * 2.5
			high.box(steel, Vector3(0.26, 0.03, 0.04), at.call(0.13, 4.08, z))
			high.box(steel, Vector3(0.14, 0.04, 0.03), at.call(0.07, 3.76, z))
			high.cylinder(red, 0.06, 0.05, at.call(0.12, 3.82, z + 1.25), Vector3(90, 0, 0), -1.0, 10)
		# Heizlüfter blasen schräg in die Halle
		var heater := NORTH + 8.0
		while heater < MAX_SOUTH - 1.0:
			if _at_gate(side, heater):
				heater += 14.0
				continue
			high.box(gray, Vector3(0.42, 0.72, 0.86), at.call(0.36, 3.2, heater), Vector3.ZERO, 0.04)
			high.box(dark, Vector3(0.02, 0.56, 0.7), at.call(0.575, 3.2, heater))
			for i in 7:
				high.box(gray, Vector3(0.05, 0.012, 0.7), at.call(0.59, 2.96 + i * 0.08, heater), Vector3(0, 0, side * 30))
			high.box(steel, Vector3(0.3, 0.04, 0.05), at.call(0.15, 3.6, heater))
			for i: float in [-0.25, 0.25]:
				high.rod(steel, 0.025, at.call(0.2, 3.5, heater + i), at.call(0.2, 4.1, heater + i), 8)
			heater += 14.0
		var letter := NORTH + 3.6
		while letter < MAX_SOUTH - 1.0:
			if _at_gate(side, letter):
				letter += 14.0
				continue
			var label := Geo.sign_text(_content, "A" if side < 0 else "B", at.call(0.012, 3.05, letter), Lettering.GROUND, Site.color("wall"), -side * 90.0)
			label.shaded = true
			_fade(label)
			letter += 14.0
		# Leitung mit Schaltkasten
		for z: float in ([-9.5, 3.5] if side < 0 else [-7.0, 10.9]) + [20.5, 30.5, 40.5, 50.5]:
			if z < MAX_SOUTH - 0.5 and not _at_gate(side, z):
				high.rod(gray, 0.018, at.call(0.02, CUT, z), at.call(0.02, 4.1, z), 6)
				low.rod(gray, 0.018, at.call(0.02, 1.5, z), at.call(0.02, CUT, z), 6)
				low.box(gray, Vector3(0.1, 0.3, 0.2), at.call(0.05, 1.5, z), Vector3.ZERO, 0.015)
				low.box(dark, Vector3(0.012, 0.05, 0.05), at.call(0.105, 1.55, z))
		for z: float in [-14.0, 16.0, 26.0, 36.0, 46.0]:
			if z > MAX_SOUTH - 2.0 or _at_gate(side, z, 0.0) or _at_gate(side, z + 1.3, 0.0):
				continue
			# Wandhydrant mit Schild
			low.box(red, Vector3(0.2, 0.8, 0.74), at.call(0.1, 1.5, z), Vector3.ZERO, 0.015)
			low.box(dark, Vector3(0.006, 0.7, 0.008), at.call(0.203, 1.5, z - 0.33))
			low.box(steel, Vector3(0.03, 0.12, 0.03), at.call(0.21, 1.5, z + 0.28), Vector3.ZERO, 0.008)
			low.box(red, Vector3(0.012, 0.28, 0.28), at.call(0.008, 2.14, z), Vector3.ZERO, 0.003)
			low.ring(white, 0.065, 0.014, at.call(0.012, 2.15, z), Vector3(0, 0, 90))
			low.box(white, Vector3(0.012, 0.025, 0.1), at.call(0.012, 2.06, z + 0.05))
			# Verbandskasten
			low.box(green, Vector3(0.16, 0.42, 0.42), at.call(0.08, 1.52, z + 1.3), Vector3.ZERO, 0.015)
			low.box(green, Vector3(0.012, 0.28, 0.28), at.call(0.008, 2.14, z + 1.3), Vector3.ZERO, 0.003)
			for spot in [[0.162, 1.52, 0.2], [0.014, 2.14, 0.17]]:
				low.box(white, Vector3(0.006, spot[2], spot[2] * 0.32), at.call(spot[0], spot[1], z + 1.3))
				low.box(white, Vector3(0.006, spot[2] * 0.32, spot[2]), at.call(spot[0], spot[1], z + 1.3))
		_ram_guard(low, side)
		for z: float in NOTICES:
			if z < MAX_SOUTH - 1.5 and not _at_gate(side, z, 0.8):
				_notice_board(low, side, z)
		# Schaltschrank in der Nordecke
		low.box(gray, Vector3(0.28, 1.9, 0.9), at.call(0.14, 1.0, NORTH + 1.4), Vector3.ZERO, 0.02)
		low.box(dark, Vector3(0.006, 1.8, 0.01), at.call(0.283, 1.0, NORTH + 1.4))
		low.box(yellow, Vector3(0.006, 0.16, 0.16), at.call(0.283, 1.6, NORTH + 1.62), Vector3.ZERO)
		low.box(dark, Vector3(0.03, 0.14, 0.025), at.call(0.295, 1.05, NORTH + 1.36), Vector3.ZERO, 0.006)
	_inner_door(low, Vector3(WEST + 0.02, 0, SIDE_EXITS[0]), 90.0)
	for x: float in SOUTH_EXITS:
		_inner_door(low, Vector3(x, 0, MAX_SOUTH - 0.02), 180.0)
	_south_gates_inside(low, high)
	_indoor(low.instance(_content, "FittingsLow")).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fade(_indoor(high.instance(_content, "FittingsHigh")))


## Gelbes Rohr auf Pfosten am Fuß der Längswand, mit Lücke an der Tür.
func _ram_guard(geo: Geo, side: float) -> void:
	var yellow := Geo.paint(Color(1.0, 0.72, 0.03))
	var black := Geo.paint(Color(0.05, 0.05, 0.055))
	var door := SIDE_EXITS[0 if side < 0 else 1]
	# Im Osten bleibt auch die Stempeluhr neben der Öffnung frei.
	var gap := Vector2(door - 1.0, door + 1.0) if side < 0 else Vector2(minf(door - EAST_OPENING.x / 2, Entrance.CLOCK.z - 1.0) - 0.1, maxf(door + EAST_OPENING.x / 2, Entrance.CLOCK.z + 1.0) + 0.1)
	for part: Vector2 in [Vector2(NORTH + 2.2, gap.x), Vector2(gap.y, MAX_SOUTH - 0.4)] if side > 0.0 else _guarded_west():
		var x := side * (EAST - 0.13)
		for y: float in [0.24, 0.48]:
			geo.rod(yellow, 0.045, Vector3(x, y, part.x), Vector3(x, y, part.y), 10)
		var count := maxi(roundi((part.y - part.x) / 2.4), 1)
		for i in count + 1:
			var z := lerpf(part.x + 0.06, part.y - 0.06, float(i) / count)
			geo.box(yellow, Vector3(0.1, 0.62, 0.12), Vector3(side * (EAST - 0.07), 0.31, z), Vector3.ZERO, 0.015)
			geo.box(black, Vector3(0.104, 0.1, 0.124), Vector3(side * (EAST - 0.07), 0.36, z), Vector3.ZERO, 0.015)
			geo.box(black, Vector3(0.2, 0.015, 0.2), Vector3(side * (EAST - 0.1), 0.008, z))


## Die Westwand ohne Notausgang und Tore.
static func _guarded_west() -> Array[Vector2]:
	var result: Array[Vector2] = [Vector2(NORTH + 2.2, SIDE_EXITS[0] - 1.0)]
	var from: float = SIDE_EXITS[0] + 1.0
	for z in SIDE_GATES:
		result.append(Vector2(from, z - DOCK_WIDTH / 2 - 0.6))
		from = z + DOCK_WIDTH / 2 + 0.6
	result.append(Vector2(from, MAX_SOUTH - 0.4))
	return result


## Schwarzes Brett: Rahmen, Kork und angepinnte Zettel, jedes Brett anders belegt.
## Leitstand an der Nordwand: Steharbeitsplatz mit Bildschirmen, Etikettendrucker und Regal, daneben die Sicherheitstafel.
func _build_office() -> void:
	var gray := Wear.plastic(Color(0.68, 0.7, 0.71), 0.45)
	var steel := Geo.material(Color(0.6, 0.62, 0.64), 0.4, 0.7)
	var dark := Geo.material(Color(0.04, 0.042, 0.046), 0.55)
	var top := Wear.plastic(Color(0.62, 0.5, 0.36), 0.6, {"tender": 1.0, "reach": 2.4})
	var white := Geo.material(Color(0.92, 0.92, 0.9), 0.6)
	var card := Geo.material(Color(0.5, 0.35, 0.2), 0.9)
	var blue := Geo.paint(Site.color("wall"))
	var red := Geo.paint(Color(0.75, 0.04, 0.03))
	var yellow := Geo.paint(Color(1.0, 0.72, 0.03))
	var night := Geo.material(Color(0.02, 0.045, 0.09), 0.3, 0.0, 0.5)
	var glow := Geo.material(Color(0.15, 0.85, 0.4), 0.4, 0.0, 1.0)
	var geo := Geo.new()
	# u läuft an der Wand entlang, depth von ihr weg
	var at := func(u: float, y: float, depth: float) -> Vector3: return Vector3(OFFICE_X + u, y, NORTH + depth)
	# Lochwand, Tisch mit Schubladen und Ablage
	geo.box(blue, Vector3(3.6, 1.05, 0.04), at.call(-0.75, 1.62, 0.02), Vector3.ZERO, 0.008)
	geo.box(top, Vector3(3.6, 0.05, 0.85), at.call(-0.75, 1.05, 0.44), Vector3.ZERO, 0.012)
	geo.box(steel, Vector3(3.6, 0.03, 0.78), at.call(-0.75, 0.3, 0.42), Vector3.ZERO, 0.008)
	for u: float in [-2.5, -0.75, 1.0]:
		for depth: float in [0.08, 0.8]:
			geo.box(steel, Vector3(0.05, 1.03, 0.05), at.call(u, 0.515, depth), Vector3.ZERO, 0.008)
	geo.box(gray, Vector3(0.55, 0.66, 0.68), at.call(0.68, 0.68, 0.44), Vector3.ZERO, 0.012)
	for i in 3:
		geo.box(dark, Vector3(0.54, 0.008, 0.01), at.call(0.68, 0.78 - i * 0.2, 0.782))
		geo.box(steel, Vector3(0.2, 0.02, 0.03), at.call(0.68, 0.88 - i * 0.2, 0.795), Vector3.ZERO, 0.006)
	for i in 3:
		geo.box(card, Vector3(0.42, 0.24 + i * 0.07, 0.5), at.call(-2.15 + i * 0.52, 0.435 + i * 0.035, 0.42), Vector3(0, i * 5 - 5, 0), 0.006)
	# Zwei Bildschirme an Armen, den Inhalt zeichnet DeskScreens
	for i in 2:
		var u := DeskScreens.AT.x + i * DeskScreens.PITCH
		geo.rod(steel, 0.022, at.call(u, 1.08, 0.2), at.call(u, 1.5, 0.2), 8)
		geo.box(dark, Vector3(1.16, 0.69, 0.035), at.call(u, 1.64, 0.26), Vector3(-6, 0, 0), 0.01)
		geo.box(night, Vector3(1.11, 0.64, 0.004), at.call(u, 1.641, 0.28), Vector3(-6, 0, 0))
	geo.box(dark, Vector3(0.44, 0.02, 0.15), at.call(-1.1, 1.085, 0.6), Vector3(2, 0, 0), 0.006)
	geo.box(dark, Vector3(0.06, 0.025, 0.1), at.call(-0.76, 1.085, 0.6), Vector3.ZERO, 0.01)
	# Etikettendrucker mit herausschauendem Streifen, Handscanner in der Schale
	geo.box(gray, Vector3(0.32, 0.28, 0.36), at.call(0.05, 1.22, 0.4), Vector3.ZERO, 0.025)
	geo.box(dark, Vector3(0.26, 0.03, 0.02), at.call(0.05, 1.16, 0.582))
	geo.box(white, Vector3(0.2, 0.004, 0.16), at.call(0.05, 1.145, 0.65), Vector3(18, 0, 0))
	geo.box(glow, Vector3(0.02, 0.02, 0.006), at.call(0.16, 1.3, 0.583))
	geo.box(dark, Vector3(0.12, 0.04, 0.14), at.call(0.42, 1.095, 0.5), Vector3.ZERO, 0.01)
	geo.box(yellow, Vector3(0.05, 0.16, 0.055), at.call(0.42, 1.18, 0.5), Vector3(14, 0, 0), 0.014)
	geo.box(dark, Vector3(0.07, 0.065, 0.16), at.call(0.42, 1.275, 0.52), Vector3(-10, 0, 0), 0.018)
	# Etikettenrollen auf der Stange, Klemmbrett, Becher, Papierkorb
	geo.rod(steel, 0.012, at.call(0.02, 1.86, 0.14), at.call(0.96, 1.86, 0.14), 8)
	for i in 5:
		geo.cylinder(white if i % 2 else yellow, 0.085, 0.1, at.call(0.12 + i * 0.18, 1.86, 0.14), Vector3(0, 0, 90), -1.0, 18)
	geo.box(card, Vector3(0.24, 0.012, 0.33), at.call(-2.15, 1.082, 0.5), Vector3(0, 12, 0), 0.003)
	geo.box(white, Vector3(0.21, 0.004, 0.29), at.call(-2.15, 1.092, 0.505), Vector3(0, 12, 0))
	geo.box(steel, Vector3(0.1, 0.02, 0.03), at.call(-2.18, 1.1, 0.36), Vector3(0, 12, 0), 0.005)
	geo.cylinder(red, 0.042, 0.1, at.call(-1.78, 1.125, 0.34), Vector3.ZERO, -1.0, 18)
	geo.ring(red, 0.03, 0.008, at.call(-1.73, 1.125, 0.34), Vector3(90, 0, 0))
	geo.cylinder(dark, 0.17, 0.4, at.call(1.32, 0.2, 0.35), Vector3.ZERO, 0.2, 20)
	# Matte gegen kalte Füße
	geo.box(dark, Vector3(2.2, 0.014, 0.75), at.call(-0.5, 0.007, 1.35), Vector3.ZERO, 0.005)
	# Tafel daneben: Gebotszeichen, darunter der Hinweis auf den Zuschlag
	geo.box(white, Vector3(1.5, 1.5, 0.02), at.call(2.65, 1.5, 0.055), Vector3.ZERO, 0.004)
	geo.box(blue, Vector3(1.5, 0.3, 0.022), at.call(2.65, 2.1, 0.057), Vector3.ZERO, 0.004)
	for i in 3:
		var u := 2.17 + i * 0.48
		geo.cylinder(blue, 0.19, 0.012, at.call(u, 1.7, 0.069), Vector3(90, 0, 0), -1.0, 28)
	# Weste, Schuh, Helm
	geo.box(white, Vector3(0.15, 0.19, 0.006), at.call(2.17, 1.69, 0.078), Vector3.ZERO, 0.002)
	geo.box(blue, Vector3(0.035, 0.19, 0.008), at.call(2.17, 1.69, 0.079))
	geo.box(blue, Vector3(0.16, 0.02, 0.008), at.call(2.17, 1.66, 0.079))
	geo.box(white, Vector3(0.09, 0.14, 0.006), at.call(2.62, 1.73, 0.078))
	geo.box(white, Vector3(0.18, 0.07, 0.006), at.call(2.665, 1.64, 0.078))
	geo.cylinder(white, 0.09, 0.006, at.call(3.13, 1.71, 0.078), Vector3(90, 0, 0), -1.0, 20)
	geo.box(blue, Vector3(0.2, 0.1, 0.01), at.call(3.13, 1.645, 0.079))
	geo.box(white, Vector3(0.22, 0.025, 0.006), at.call(3.13, 1.69, 0.080))
	geo.instance(_content, "Office").layers = Layers.INDOOR
	for line: Array in [["LEITSTAND", -0.75, 2.62, Lettering.HALL, Site.color("wall"), 0.012], ["SICHERHEIT", 2.65, 2.1, Lettering.RACK, Color.WHITE, 0.073],
			["Sauber fahren zahlt %s" % Ui.times(Progress.CLEAN_FACTOR), 2.65, 1.27, Lettering.RACK, Color(0.08, 0.1, 0.16), 0.071],
			["%d m ohne Anstoßen" % roundi(Progress.CLEAN_WAY), 2.65, 0.93, Lettering.NOTICE, Color(0.3, 0.32, 0.36), 0.071]]:
		var label := Geo.sign_text(_content, line[0], at.call(line[1], line[2], line[5]), line[3], line[4])
		label.name = "OfficeText"
		label.uppercase = true
		if line[1] > 1.0:
			label.autowrap_mode = TextServer.AUTOWRAP_WORD
			label.width = 1.4 / label.pixel_size
		label.shaded = true
		label.text = Words.turn(line[0])
		if line[2] > CUT:
			_fade(label)
	_body(Vector3(3.6, 2.1, 0.86), at.call(-0.75, 1.05, 0.43))


func _notice_board(geo: Geo, side: float, z: float) -> void:
	var frame := Geo.material(Color(0.6, 0.62, 0.64), 0.4, 0.7)
	var cork := Geo.material(Color(0.42, 0.27, 0.14), 0.95)
	var paper := Geo.material(Color(0.93, 0.93, 0.9), 0.8)
	var ink := Geo.material(Color(0.25, 0.26, 0.3), 0.8)
	var heads: Array[Color] = [Site.color("wall"), Color(0.75, 0.04, 0.03), Color(0.02, 0.45, 0.22), Color(1.0, 0.72, 0.03)]
	# u läuft an der Wand entlang, depth von ihr weg
	var at := func(depth: float, y: float, u: float) -> Vector3: return Vector3(side * (EAST - depth), 1.78 + y, z + u)
	geo.box(frame, Vector3(0.05, 1.0, 1.7), at.call(0.025, 0, 0), Vector3.ZERO, 0.01)
	geo.box(cork, Vector3(0.012, 0.92, 1.62), at.call(0.048, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = roundi(z * 10.0 + side)
	for i in 8:
		if rng.randf() < 0.15:
			continue
		var y := 0.23 if i < 4 else -0.23
		var u := -0.6 + (i % 4) * 0.4
		var tall := rng.randf_range(0.3, 0.38)
		var tilt := Vector3(rng.randf_range(-3.0, 3.0), 0, 0)
		var head := Geo.paint(heads[rng.randi_range(0, heads.size() - 1)])
		geo.box(paper, Vector3(0.004, tall, 0.27), at.call(0.056, y, u), tilt)
		geo.box(head, Vector3(0.004, 0.06, 0.23), at.call(0.058, y + tall / 2 - 0.05, u), tilt)
		for line in 5:
			var width := rng.randf_range(0.1, 0.22)
			geo.box(ink, Vector3(0.004, 0.009, width), at.call(0.058, y + tall / 2 - 0.12 - line * 0.036, u), tilt)
		geo.sphere(Geo.paint(Color(0.75, 0.04, 0.03)), 0.011, at.call(0.062, y + tall / 2 - 0.012, u))


## Verwittertes Blech für Außenwände bis zur Höhe top, auch für die Nachbarhallen.
## coat: Farbe des Blechs, linear.
static func facade(top: float, coat := FACADE) -> ShaderMaterial:
	var result := _tin("facade", top)
	result.set_shader_parameter("coat", coat)
	result.set_shader_parameter("bounce", 0.0 if Site.value("night") else BOUNCE)
	return result


## Innenhaut: Wand mit Rillen oder das glatte Blech unter dem Dach.
static func _lining(ceiling := false) -> ShaderMaterial:
	var result := _tin("wall", HEIGHT)
	if ceiling:
		result.set_shader_parameter("ribbed", 0.0)
		result.set_shader_parameter("tint", CEILING)
		result.set_shader_parameter("sheet", Vector2(1.0, 9.0))
	return result


static func _tin(shader: String, top: float) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = load("res://assets/shaders/%s.gdshader" % shader)
	for part: String in ["diff", "nor"]:
		result.set_shader_parameter("panel_" + part, load("res://assets/textures/panel_%s.jpg" % part))
	result.set_shader_parameter("stains", load("res://assets/textures/floor_stains.jpg"))
	result.set_shader_parameter("top", top)
	return result



## Außenseite der Längswände und der Südwand: Kiesstreifen, Fassadenfugen, Notausgänge,
## Klimageräte, Steigleiter und das Firmenschild.
## Verwitterte Außenhaut, knapp vor den Wandquadern, damit die Halle innen hell bleibt.
func _outer_skin(low: Geo, high: Geo) -> void:
	const GAP := 0.306
	var skin := facade(HEIGHT)
	var piece := func(size: float, at: Vector3, turn: float, bottom: float) -> void:
		if bottom < CUT:
			low.sheet(skin, Vector2(size, CUT - bottom), at + Vector3(0, (CUT + bottom) / 2, 0), Vector3(0, turn, 0))
		var from := maxf(bottom, CUT)
		high.sheet(skin, Vector2(size, HEIGHT - from), at + Vector3(0, (HEIGHT + from) / 2, 0), Vector3(0, turn, 0))
	for side: float in [-1.0, 1.0]:
		if side < 0.0:
			for part in _beside_gates():
				piece.call(part.y - part.x, Vector3(-EAST - GAP, 0, (part.x + part.y) / 2), -90.0, 1.0)
			for z in SIDE_GATES:
				piece.call(DOCK_WIDTH, Vector3(-EAST - GAP, 0, z), -90.0, DOCK_HEIGHT)
			continue
		# Im Osten bleiben Tür und Fensterfront des Büros frei.
		var gap := OFFICE_GLASS
		for part: Vector2 in [Vector2(NORTH - 0.3, EAST_DOOR - EAST_OPENING.x / 2), Vector2(EAST_DOOR + EAST_OPENING.x / 2, gap.position.x), Vector2(gap.end.x, MAX_SOUTH + 0.3)]:
			piece.call(part.y - part.x, Vector3(EAST + GAP, 0, (part.x + part.y) / 2), 90.0, 1.0)
		low.sheet(skin, Vector2(gap.size.x, CUT - 1.0), Vector3(EAST + GAP, (CUT + 1.0) / 2, gap.get_center().x), Vector3(0, 90, 0))
		for part: Vector2 in [Vector2(CUT, gap.position.y), Vector2(gap.end.y, HEIGHT)]:
			high.sheet(skin, Vector2(gap.size.x, part.y - part.x), Vector3(EAST + GAP, (part.x + part.y) / 2, gap.get_center().x), Vector3(0, 90, 0))
	piece.call(EAST_OPENING.x, Vector3(EAST + GAP, 0, EAST_DOOR), 90.0, EAST_OPENING.y)
	piece.call(EAST - WEST + 0.6, Vector3(0, 0, MAX_SOUTH + GAP), 0.0, 1.0)
	# Nordseite: zwischen den Toren bis zum Sockel, darüber nur der Sturz
	var gates: Array[Vector3] = [Vector3(0, DRIVE_GATE_WIDTH / 2, 4.5)]
	for x: float in INBOUND_GATES + outbound_gates():
		gates.append(Vector3(x, DOCK_WIDTH / 2, DOCK_HEIGHT))
	gates.sort()
	var from := WEST - 0.3
	for gate: Vector3 in gates + [Vector3(EAST + 0.3, 0, 0)]:
		var to := gate.x - gate.y
		piece.call(to - from, Vector3((from + to) / 2, 0, NORTH - GAP), 180.0, 1.0)
		if gate.y > 0.0:
			piece.call(gate.y * 2, Vector3(gate.x, 0, NORTH - GAP), 180.0, gate.z)
		from = gate.x + gate.y


func _build_facade() -> void:
	var gravel := Geo.textured("concrete", Color(0.62, 0.6, 0.56), 1.6, 1.0, 0.0, true)
	var curb := Geo.textured("concrete", Color(0.75, 0.75, 0.73), 0.5, 1.0, 0.0, true)
	var bar := Geo.material(Color(0.5, 0.52, 0.54), 0.45, 0.6)
	var gray := Geo.material(Color(0.72, 0.73, 0.73), 0.5)
	var dark := Geo.material(Color(0.06, 0.06, 0.07), 0.7)
	var blue := Geo.paint(Site.color("wall"))
	var glow := Geo.material(Color(1.0, 0.86, 0.6), 0.5, 0.0, 2.5)
	var low := Geo.new()
	var high := Geo.new()
	var length := MAX_SOUTH - NORTH
	var middle := (MAX_SOUTH + NORTH) / 2
	var width := EAST - WEST
	_outer_skin(low, high)
	for side: float in [-1.0, 1.0]:
		var wall := side * (EAST + 0.3)
		var end := MAX_SOUTH + 0.9
		# Im Osten sitzen die Räume des Eingangs an der Wand.
		for part: Vector2 in [Vector2(NORTH - 0.3, end)] if side < 0.0 else [Vector2(NORTH - 0.3, Entrance.NORTH - 0.1), Vector2(Entrance.BLOCK_SOUTH + 0.1, end)]:
			low.box(gravel, Vector3(0.6, 0.06, part.y - part.x), Vector3(wall + side * 0.3, YARD_Y, (part.x + part.y) / 2))
			low.box(curb, Vector3(0.08, 0.1, part.y - part.x + 0.05), Vector3(wall + side * 0.64, YARD_Y + 0.01, (part.x + part.y) / 2))
		if side < 0.0:
			_exit_door(low, high, Vector3(wall, 0, SIDE_EXITS[0]), side * 90.0)
		high.box(blue, Vector3(0.36, 0.3, 0.36), Vector3(side * (EAST + 0.2), HEIGHT - 0.1, MAX_SOUTH + 0.2))
	var back := MAX_SOUTH + 0.3
	low.box(gravel, Vector3(width + 1.8, 0.06, 0.6), Vector3(0, YARD_Y, back + 0.3))
	low.box(curb, Vector3(width + 1.9, 0.1, 0.08), Vector3(0, YARD_Y + 0.01, back + 0.64))
	high.box(blue, Vector3(width + 0.7, 0.3, 0.1), Vector3(0, HEIGHT - 0.1, back + 0.03), Vector3.ZERO, 0.02)
	for i in 9:
		var x := WEST + i * 6.0
		if SOUTH_GATES.any(func(gate: float) -> bool: return absf(gate - x) < SOUTH_GATE.x / 2 + 0.4):
			continue
		low.box(bar, Vector3(0.09, CUT, 0.04), Vector3(x, CUT / 2, back + 0.02))
		high.box(bar, Vector3(0.09, HEIGHT - CUT - 0.2, 0.04), Vector3(x, (HEIGHT + CUT) / 2 - 0.1, back + 0.02))
	for x: float in SOUTH_EXITS:
		_exit_door(low, high, Vector3(x, 0, back), 0.0)
	_fade(Geo.sign_text(_content, "NORDHUB", Vector3(0, 5.2, back + 0.06), Lettering.FACADE, Site.color("wall")))
	# Klimageräte auf Sockeln, Leitungen an der Wand hinauf
	for i in 3:
		var at := Vector3(-9.6 + i * 1.7, YARD_Y, back + 0.62)
		low.box(curb, Vector3(1.4, 0.16, 0.8), at + Vector3(0, 0.06, 0), Vector3.ZERO, 0.02)
		low.box(gray, Vector3(1.2, 1.1, 0.55), at + Vector3(0, 0.71, 0), Vector3.ZERO, 0.03)
		low.cylinder(dark, 0.42, 0.02, at + Vector3(-0.12, 0.72, 0.275), Vector3(90, 0, 0), -1.0, 24)
		for r: float in [0.14, 0.28, 0.42]:
			low.ring(gray, r, 0.012, at + Vector3(-0.12, 0.72, 0.295), Vector3(90, 0, 0))
		for turn: float in [0.0, 90.0]:
			low.box(gray, Vector3(0.84, 0.014, 0.014), at + Vector3(-0.12, 0.72, 0.295), Vector3(0, 0, turn))
		low.rod(dark, 0.03, at + Vector3(0.5, 0.9, -0.5), at + Vector3(0.5, CUT - YARD_Y, -0.5), 8)
		high.rod(dark, 0.03, at + Vector3(0.5, CUT - YARD_Y, -0.5), at + Vector3(0.5, 4.2, -0.5), 8)
		_body(Vector3(1.4, 1.3, 0.8), at + Vector3(0, 0.65, 0))
	# Steigleiter mit Rückenschutz
	var ladder := Vector3(8.0, 0, back + 0.22)
	for side: float in [-0.25, 0.25]:
		high.box(bar, Vector3(0.05, HEIGHT + 0.9 - CUT, 0.03), ladder + Vector3(side, (HEIGHT + 0.9 + CUT) / 2, 0))
	for i in 17:
		high.rod(bar, 0.014, ladder + Vector3(-0.25, CUT + 0.1 + i * 0.28, 0), ladder + Vector3(0.25, CUT + 0.1 + i * 0.28, 0), 6)
	for i in 6:
		high.ring(bar, 0.36, 0.018, ladder + Vector3(0, 2.7 + i * 0.85, 0.3))
	for turn: float in [-60.0, 0.0, 60.0]:
		var out := Vector3(sin(deg_to_rad(turn)) * 0.36, 0, 0.3 + cos(deg_to_rad(turn)) * 0.36)
		high.rod(bar, 0.012, ladder + out + Vector3(0, 2.7, 0), ladder + out + Vector3(0, 6.95, 0), 6)
	for x: float in [-21.0, -4.0, 4.0, 21.0]:
		high.box(dark, Vector3(0.34, 0.1, 0.3), Vector3(x, 3.6, back + 0.15), Vector3.ZERO, 0.02)
		high.box(glow, Vector3(0.26, 0.012, 0.22), Vector3(x, 3.545, back + 0.15))
	var near := low.instance(_content, "FacadeLow")
	near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	near.layers = Layers.OUTDOOR
	var far := high.instance(_content, "FacadeHigh")
	far.layers = Layers.OUTDOOR
	_fade(far)


## Innenseite eines Notausgangs mit Querstange und gelb schraffierter Freifläche davor.
func _inner_door(low: Geo, at: Vector3, yaw: float) -> void:
	var leaf := Wear.plastic(Color(0.8, 0.81, 0.8), 0.5)
	var frame := Geo.material(Color(0.36, 0.38, 0.4), 0.5, 0.4)
	var dark := Geo.material(Color(0.06, 0.06, 0.07), 0.6)
	var green := Geo.paint(Color(0.02, 0.5, 0.24))
	var white := Geo.material(Color(0.92, 0.92, 0.9), 0.6)
	var yellow := Geo.paint(Color(1.0, 0.72, 0.03))
	var turn := Vector3(0, yaw, 0)
	var basis := Basis(Vector3.UP, deg_to_rad(yaw))
	var put := func(x: float, y: float, z: float) -> Vector3: return at + basis * Vector3(x, y, z)
	low.box(frame, Vector3(1.2, 2.2, 0.06), put.call(0, 1.1, 0.02), turn)
	low.box(leaf, Vector3(1.04, 2.1, 0.05), put.call(0, 1.06, 0.045), turn, 0.01)
	low.box(frame, Vector3(1.04, 0.22, 0.006), put.call(0, 0.13, 0.072), turn)
	# Querstange: draufdrücken, Tür auf
	low.rod(green, 0.022, put.call(-0.44, 1.05, 0.14), put.call(0.44, 1.05, 0.14))
	for x: float in [-0.44, 0.44]:
		low.box(dark, Vector3(0.07, 0.16, 0.11), put.call(x, 1.05, 0.1), turn, 0.012)
	low.box(dark, Vector3(0.3, 0.06, 0.06), put.call(-0.3, 2.04, 0.09), turn, 0.01)
	low.box(green, Vector3(0.34, 0.17, 0.006), put.call(0, 1.62, 0.073), turn)
	low.box(white, Vector3(0.12, 0.11, 0.008), put.call(-0.08, 1.62, 0.074), turn)
	low.box(white, Vector3(0.1, 0.022, 0.008), put.call(0.07, 1.62, 0.074), turn)
	for i in 5:
		low.box(yellow, Vector3(0.09, 0.006, 1.0), put.call(-0.5 + i * 0.25, 0.002, 0.62), turn + Vector3(0, 30, 0))


## Beton der Stufen und die Bleche an den Toren klingen anders als der Hallenboden.
func _lay_sounds() -> void:
	Noises.lay(&"halle", &"step_concrete", _steps)
	var plates: Array[Rect2] = []
	for x: float in INBOUND_GATES + outbound_gates():
		plates.append(Rect2(x - 1.1, NORTH - 1.05, 2.2, 1.9))
	VehicleSounds.bridges.assign(plates)


## Stahltür mit Vordach und Lampe. yaw 0 zeigt nach Süden, 90 nach Osten.
func _exit_door(low: Geo, high: Geo, at: Vector3, yaw: float) -> void:
	var leaf := Geo.paint(Color(0.16, 0.2, 0.25))
	var frame := Geo.material(Color(0.5, 0.52, 0.54), 0.45, 0.6)
	var step := Geo.textured("concrete", Color(0.75, 0.75, 0.73), 0.5, 1.0, 0.0, true)
	var steel := Geo.material(Color(0.75, 0.76, 0.78), 0.3, 0.9)
	var glow := Geo.material(Color(1.0, 0.86, 0.6), 0.5, 0.0, 2.5)
	var turn := Vector3(0, yaw, 0)
	var basis := Basis(Vector3.UP, deg_to_rad(yaw))
	var put := func(x: float, y: float, z: float) -> Vector3: return at + basis * Vector3(x, y, z)
	# Podest und Stufen zum Hof hinunter
	const STEPS := 5
	low.box(step, Vector3(1.6, 0.09 - YARD_Y, 0.9), put.call(0, (YARD_Y + 0.09) / 2, 0.45), turn, 0.02)
	for i in STEPS:
		var tall := -YARD_Y * (STEPS - i) / (STEPS + 1.0)
		low.box(step, Vector3(1.6, tall, 0.28), put.call(0, YARD_Y + tall / 2, 1.04 + i * 0.28), turn, 0.01)
	_body(Vector3(1.6, -YARD_Y, 0.9), put.call(0, YARD_Y / 2, 0.45)).rotation.y = deg_to_rad(yaw)
	# Unter den Stufen liegt eine Schräge, so geht man ohne Sprung hinauf und hinunter.
	var run := STEPS * 0.28
	var tilt := atan2(-YARD_Y, run)
	var ramp := _body(Vector3(1.6, 0.2, Vector2(run, YARD_Y).length()), put.call(0, YARD_Y / 2 - 0.1 * cos(tilt), 0.9 + run / 2 - 0.1 * sin(tilt)))
	ramp.rotation = Vector3(tilt, deg_to_rad(yaw), 0)
	ramp.collision_layer = Layers.SLOPE
	var far := put.call(0.8, 0, 0.9 + run) as Vector3
	var near := put.call(-0.8, 0, 0) as Vector3
	_steps.append(Rect2(near.x, near.z, far.x - near.x, far.z - near.z).abs())
	low.box(frame, Vector3(1.2, 2.2, 0.06), put.call(0, 1.18, 0.02), turn)
	low.box(leaf, Vector3(1.04, 2.08, 0.05), put.call(0, 1.13, 0.05), turn, 0.01)
	low.box(steel, Vector3(0.05, 0.2, 0.02), put.call(0.42, 1.12, 0.08), turn)
	low.rod(steel, 0.012, put.call(0.42, 1.16, 0.12), put.call(0.29, 1.16, 0.12), 8)
	for y: float in [0.4, 1.13, 1.86]:
		low.cylinder(steel, 0.018, 0.12, put.call(-0.53, y, 0.08), Vector3.ZERO, -1.0, 8)
	high.box(frame, Vector3(1.7, 0.06, 0.85), put.call(0, 2.62, 0.42), turn, 0.01)
	high.box(glow, Vector3(0.5, 0.03, 0.12), put.call(0, 2.58, 0.3), turn)


func _build_columns_and_roof() -> void:
	var white := Wear.concrete(Color(0.95, 0.95, 0.92), 0.3, {"reach": 2.6, "tender": 0.55, "soil": 0.8})
	var foot := Wear.concrete(Color(0.3, 0.32, 0.34), 0.5)
	var sheet := _lining(true)
	var pipe := Geo.material(Color(0.68, 0.7, 0.7), 0.4, 0.3)
	var black_pipe := Geo.material(Color(0.09, 0.09, 0.1), 0.5)
	var lamp := Wear.plastic(Color(1.0, 0.97, 0.9), 0.5, {"glow": 3.4, "grain": 0.05})
	var skylight := Site.glass(0.45, 1.8)
	var low := Geo.new()
	var high := Geo.new()
	var length := MAX_SOUTH - NORTH
	var middle := (MAX_SOUTH + NORTH) / 2
	var z := NORTH + 9.0
	while z < MAX_SOUTH - 1.0:
		for x: float in [-8.0, 8.0]:
			low.box(white, Vector3(0.45, CUT, 0.45), Vector3(x, CUT / 2, z), Vector3.ZERO, 0.03)
			low.box(foot, Vector3(0.55, 0.5, 0.55), Vector3(x, 0.25, z), Vector3.ZERO, 0.03)
			high.box(white, Vector3(0.45, HEIGHT - CUT, 0.45), Vector3(x, (HEIGHT + CUT) / 2, z), Vector3.ZERO, 0.03)
			_body(Vector3(0.5, HEIGHT, 0.5), Vector3(x, HEIGHT / 2, z))
		high.box(white, Vector3(EAST - WEST, 0.7, 0.4), Vector3(0, HEIGHT - 0.45, z), Vector3.ZERO, 0.03)
		z += 9.0
	for i in 7:
		high.box(white, Vector3(0.22, 0.4, length), Vector3(WEST + 3 + i * 7.0, HEIGHT - 0.2, middle))
	high.box(sheet, Vector3(EAST - WEST, 0.05, length), Vector3(0, HEIGHT + 0.1, middle))
	for i in int((EAST - WEST) / 0.5):
		high.box(sheet, Vector3(0.22, 0.07, length), Vector3(WEST + 0.25 + i * 0.5, HEIGHT + 0.05, middle))
	# Abschluss zwischen Wand und Trapezblech, sonst blitzt der Himmel durch
	for x: float in [WEST - 0.05, EAST + 0.05]:
		high.box(sheet, Vector3(0.2, 0.3, length + 0.4), Vector3(x, HEIGHT, middle))
	for edge: float in [NORTH - 0.05, MAX_SOUTH + 0.05]:
		high.box(sheet, Vector3(EAST - WEST + 0.4, 0.3, 0.2), Vector3(0, HEIGHT, edge))
	for i in 3:
		high.rod(pipe, 0.09, Vector3(-5.5 + i * 0.35, HEIGHT - 1.0, NORTH), Vector3(-5.5 + i * 0.35, HEIGHT - 1.0, MAX_SOUTH))
	high.rod(black_pipe, 0.06, Vector3(9.5, HEIGHT - 0.95, NORTH), Vector3(9.5, HEIGHT - 0.95, MAX_SOUTH))
	z = NORTH + 2.5
	while z < MAX_SOUTH - 1.0:
		for i in 6:
			if not _over_office(-20.0 + i * 8.0, z, 1.2):
				high.box(lamp, Vector3(0.1, 0.05, 2.2), Vector3(-20.0 + i * 8.0, HEIGHT - 1.3, z))
		z += 4.0
	z = NORTH + 5.0
	while z < MAX_SOUTH - 2.0:
		for x: float in SKYLIGHTS:
			if _over_office(x, z, 1.4):
				continue
			high.box(skylight, Vector3(1.6, 0.06, 2.2), Vector3(x, HEIGHT, z))
		z += 9.0
	low.instance(_content, "ColumnsLow").layers = Layers.INDOOR
	_fade(_indoor(high.instance(_content, "Roof")))
	_build_shafts()
	_build_roof_top()


## Das Dach von oben, für Luftbild und Übergang: Dachbahnen, Attika, Lichtkuppeln, Lüftung und Laufsteg.
func _build_roof_top() -> void:
	const TOP := HEIGHT + 0.14
	var length := MAX_SOUTH - NORTH
	var middle := (MAX_SOUTH + NORTH) / 2
	var skin := ShaderMaterial.new()
	skin.shader = load("res://assets/shaders/roof.gdshader")
	skin.set_shader_parameter("stains", load("res://assets/textures/floor_stains.jpg"))
	skin.set_shader_parameter("area", Vector4(WEST, NORTH, EAST, MAX_SOUTH))
	skin.set_shader_parameter("units", Vector3(ROOF_UNIT_X, NORTH + ROOF_UNIT_Z, ROOF_UNIT_STEP))
	var trim := Geo.paint(Site.color("wall"))
	var metal := Geo.material(Color(0.62, 0.64, 0.65), 0.45, 0.35)
	var pale := Geo.material(Color(0.74, 0.75, 0.75), 0.6)
	var dark := Geo.material(Color(0.07, 0.075, 0.08), 0.8)
	var dome := Geo.material(Color(0.5, 0.62, 0.7), 0.15)
	var geo := Geo.new()
	geo.sheet(skin, Vector2(EAST - WEST, length), Vector3(0, TOP, middle), Vector3(-90, 0, 0))
	for side: float in [-1.0, 1.0]:
		geo.box(trim, Vector3(0.34, 0.42, length + 0.68), Vector3(side * (EAST + 0.17), HEIGHT + 0.2, middle))
		geo.box(metal, Vector3(0.42, 0.04, length + 0.76), Vector3(side * (EAST + 0.17), HEIGHT + 0.42, middle))
	for edge: float in [NORTH - 0.17, MAX_SOUTH + 0.17]:
		geo.box(trim, Vector3(EAST - WEST, 0.42, 0.34), Vector3(0, HEIGHT + 0.2, edge))
		geo.box(metal, Vector3(EAST - WEST, 0.04, 0.42), Vector3(0, HEIGHT + 0.42, edge))
	var z := NORTH + 5.0
	while z < MAX_SOUTH - 2.0:
		for x: float in SKYLIGHTS:
			if _over_office(x, z, 1.4):
				continue
			geo.box(pale, Vector3(1.8, 0.22, 2.4), Vector3(x, TOP + 0.11, z))
			geo.box(dome, Vector3(1.56, 0.2, 2.16), Vector3(x, TOP + 0.28, z), Vector3.ZERO, 0.09)
		z += 9.0
	z = NORTH + ROOF_UNIT_Z
	while z < MAX_SOUTH - 2.5:
		for side: float in [-1.0, 1.0]:
			var at := Vector3(side * ROOF_UNIT_X, TOP, z)
			geo.box(dark, Vector3(2.8, 0.2, 1.5), at + Vector3(0, 0.1, 0))
			geo.box(pale, Vector3(3.0, 1.0, 1.7), at + Vector3(0, 0.7, 0), Vector3.ZERO, 0.04)
			geo.box(dark, Vector3(2.4, 0.6, 0.03), at + Vector3(0, 0.72, 0.86))
			for fan: float in [-0.72, 0.72]:
				geo.cylinder(dark, 0.55, 0.03, at + Vector3(fan, 1.21, 0), Vector3.ZERO, -1.0, 24)
				geo.ring(metal, 0.56, 0.04, at + Vector3(fan, 1.23, 0))
				for blade in 3:
					geo.box(metal, Vector3(1.04, 0.015, 0.12), at + Vector3(fan, 1.235, 0), Vector3(0, blade * 60.0 + 15.0, 0))
			# Rohr zum Laufsteg hin, dort geht es durch das Dach.
			geo.rod(metal, 0.16, at + Vector3(-side * 1.5, 0.5, 0), at + Vector3(-side * 3.2, 0.5, 0), 12)
			geo.box(pale, Vector3(0.6, 0.75, 0.6), at + Vector3(-side * 3.4, 0.375, 0), Vector3.ZERO, 0.03)
		z += ROOF_UNIT_STEP
	z = NORTH + 6.5
	while z < MAX_SOUTH - 2.0:
		for x: float in [-16.0, 8.0]:
			geo.cylinder(metal, 0.16, 0.5, Vector3(x, TOP + 0.25, z), Vector3.ZERO, -1.0, 12)
			geo.cylinder(pale, 0.34, 0.12, Vector3(x, TOP + 0.52, z), Vector3.ZERO, 0.22, 16)
		z += 7.0
	# Laufsteg für die Wartung, mit Kabelbahn daneben
	geo.box(Geo.material(Color(0.33, 0.35, 0.36), 0.8), Vector3(0.8, 0.05, length - 2.0), Vector3(0, TOP + 0.06, middle))
	geo.box(metal, Vector3(0.14, 0.1, length - 2.0), Vector3(-0.56, TOP + 0.08, middle))
	_build_roof_details(geo, TOP, metal, pale, dark)
	var top := geo.instance(_content, "RoofTop")
	top.layers = Layers.OUTDOOR
	_fade(top)
	# Groß aufs Dach gemalt, links und rechts vom Laufsteg
	for part: Array in [["NORD", -12.0], ["HUB", 12.0]]:
		var paint := Geo.sign_text(_content, part[0], Vector3(part[1], TOP + 0.02, ROOF_NAME_Z), Lettering.ROOF, Color(0.86, 0.88, 0.9, 0.9))
		paint.name = "RoofName"
		paint.rotation_degrees.x = -90.0
		paint.shaded = true
		paint.layers = Layers.OUTDOOR
		_fade(paint)


## Was auf einem Industriedach sonst noch steht: Luftkanäle, Blitzschutz, Abläufe, Ausstieg und Antennen.
func _build_roof_details(geo: Geo, top: float, metal: Material, pale: Material, dark: Material) -> void:
	var bright := Geo.material(Color(0.72, 0.74, 0.76), 0.3, 0.7)
	var warn := Geo.material(Color(0.85, 0.6, 0.05), 0.5)
	var length := MAX_SOUTH - NORTH
	var middle := (MAX_SOUTH + NORTH) / 2
	for side: float in [-1.0, 1.0]:
		# Fangleitung auf Betonfüßen, an den Ecken eine Fangstange
		geo.rod(metal, 0.02, Vector3(side * 23.2, top + 0.14, NORTH + 0.8), Vector3(side * 23.2, top + 0.14, MAX_SOUTH - 0.8), 5)
		var z := NORTH + 1.5
		while z < MAX_SOUTH - 1.0:
			geo.box(pale, Vector3(0.22, 0.12, 0.22), Vector3(side * 23.2, top + 0.06, z))
			z += 3.0
		for edge: float in [NORTH + 1.0, MAX_SOUTH - 1.0]:
			geo.cylinder(pale, 0.3, 0.14, Vector3(side * 22.8, top + 0.07, edge), Vector3.ZERO, -1.0, 14)
			geo.rod(metal, 0.025, Vector3(side * 22.8, top + 0.1, edge), Vector3(side * 22.8, top + 3.2, edge), 6)
		# Abläufe mit Laubkorb
		z = NORTH + 6.0
		while z < MAX_SOUTH - 1.0:
			geo.cylinder(dark, 0.3, 0.05, Vector3(side * 22.6, top + 0.025, z), Vector3.ZERO, -1.0, 16)
			geo.cylinder(metal, 0.16, 0.16, Vector3(side * 22.6, top + 0.1, z), Vector3.ZERO, 0.08, 12)
			z += 12.0
		# Luftkanal vom Gerät nach außen, mit Flanschen
		z = NORTH + ROOF_UNIT_Z
		while z < MAX_SOUTH - 2.5:
			geo.box(bright, Vector3(5.2, 0.6, 0.75), Vector3(side * (ROOF_UNIT_X + 4.1), top + 0.62, z), Vector3.ZERO, 0.02)
			geo.box(bright, Vector3(0.95, 0.95, 0.95), Vector3(side * (ROOF_UNIT_X + 7.0), top + 0.47, z), Vector3.ZERO, 0.03)
			for i in 4:
				geo.box(metal, Vector3(0.05, 0.7, 0.85), Vector3(side * (ROOF_UNIT_X + 2.4 + i * 1.3), top + 0.62, z))
				geo.box(dark, Vector3(0.1, 0.32, 0.6), Vector3(side * (ROOF_UNIT_X + 2.4 + i * 1.3), top + 0.16, z))
			# Stromkabel zur Kabelbahn
			geo.box(metal, Vector3(ROOF_UNIT_X - 4.2, 0.06, 0.1), Vector3(side * (ROOF_UNIT_X - 4.2) / 2.0 + side * 0.5, top + 0.05, z + 0.5))
			z += ROOF_UNIT_STEP
		# Geländer am Laufsteg
		for height: float in [0.55, 1.05]:
			geo.rod(warn, 0.022, Vector3(side * 0.43, top + height, NORTH + 1.0), Vector3(side * 0.43, top + height, MAX_SOUTH - 1.0), 6)
		z = NORTH + 1.0
		while z < MAX_SOUTH - 0.9:
			geo.rod(warn, 0.022, Vector3(side * 0.43, top, z), Vector3(side * 0.43, top + 1.05, z), 6)
			z += 2.0
	# Ausstieg neben dem Laufsteg, Klappe steht offen
	var hatch := Vector3(2.4, top, NORTH + 3.4)
	geo.box(pale, Vector3(1.5, 0.45, 1.5), hatch + Vector3(0, 0.22, 0), Vector3.ZERO, 0.03)
	geo.box(dark, Vector3(1.2, 0.02, 1.2), hatch + Vector3(0, 0.455, 0))
	geo.box(bright, Vector3(1.5, 0.06, 1.5), hatch + Vector3(0, 1.08, -0.98), Vector3(68, 0, 0), 0.02)
	# Funkmast mit Schüssel
	var mast := Vector3(-3.6, top, NORTH + 3.2)
	geo.box(pale, Vector3(1.2, 0.16, 1.2), mast + Vector3(0, 0.08, 0))
	geo.rod(metal, 0.06, mast, mast + Vector3(0, 4.2, 0), 10)
	for i in 3:
		geo.box(pale, Vector3(0.18, 1.1, 0.12), mast + Vector3(0, 3.5, 0) + Vector3(0.3, 0, 0).rotated(Vector3.UP, i * TAU / 3), Vector3(0, i * 120.0 + 90.0, 0), 0.03)
	geo.cylinder(pale, 0.55, 0.22, mast + Vector3(0, 1.7, 0.3), Vector3(55, 0, 0), 0.12, 20)


## Solarfelder in langen Reihen, mit Lücken für Wartungswege. Nur aus der Luft zu sehen.
## Sichtbares Tageslicht unter den Dachfenstern: je ein schräger Lichtkasten und ein Fleck am Boden.
func _build_shafts() -> void:
	const LEAN := Vector3(1.9, 0, 1.3)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z := NORTH + 5.0
	var count := 0
	while z < MAX_SOUTH - 2.0:
		for x in SKYLIGHTS:
			if _over_office(x, z, 1.4):
				continue
			var top := Vector3(x, HEIGHT - 0.05, z)
			var bottom := Vector3(x, 0.02, z) + LEAN
			var corners := [Vector3(-0.8, 0, -1.1), Vector3(0.8, 0, -1.1), Vector3(0.8, 0, 1.1), Vector3(-0.8, 0, 1.1)]
			for i in 4:
				var a: Vector3 = corners[i]
				var b: Vector3 = corners[(i + 1) % 4]
				_quad(tool, [top + a, top + b, bottom + b * 1.35, bottom + a * 1.35], Vector2(0, count + i * 0.7))
			_quad(tool, corners.map(func(at: Vector3) -> Vector3: return bottom + at * 1.6), Vector2(1, 0))
			count += 1
		z += 9.0
	var light := ShaderMaterial.new()
	light.shader = load("res://assets/shaders/shaft.gdshader")
	# Nach den Markierungen, aber vor den Lachen: Sonst läge der Lichtfleck wie Milch auf dunklem Wein.
	light.render_priority = -3
	light.set_shader_parameter("tint", Color(0.6, 0.7, 1.0) if Site.value("night") else Color(1.0, 0.94, 0.82))
	light.set_shader_parameter("strength", Site.value("glass_light"))
	tool.set_material(light)
	var shafts := MeshInstance3D.new()
	shafts.name = "Shafts"
	shafts.mesh = tool.commit()
	shafts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shafts.layers = Layers.INDOOR
	_content.add_child(shafts)
	_fade(shafts)


func _quad(tool: SurfaceTool, at: Array, kind: Vector2) -> void:
	var normal: Vector3 = (at[1] - at[0]).cross(at[3] - at[0]).normalized()
	for i: int in [0, 1, 2, 0, 2, 3]:
		tool.set_normal(normal)
		tool.set_uv([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)][i])
		tool.set_uv2(kind)
		tool.add_vertex(at[i])


## Solarfelder für die Dächer: sechs Module je Fläche.
static func solar() -> StandardMaterial3D:
	const PANELS := 6
	if _solar == null:
		var image := Image.create(64, 64, false, Image.FORMAT_RGB8)
		for y in 64:
			for x in 64:
				var frame := x < 3 or x > 60 or y < 3 or y > 60
				var wire := x % 10 == 0 or y % 16 == 0
				image.set_pixel(x, y, Color(0.72, 0.75, 0.78) if frame else Color(0.1, 0.13, 0.2) if wire else Color(0.035, 0.055, 0.12))
		image.generate_mipmaps()
		_solar = StandardMaterial3D.new()
		_solar.albedo_texture = ImageTexture.create_from_image(image)
		_solar.uv1_scale = Vector3(PANELS, 1, 1)
		_solar.roughness = 0.25
		_solar.metallic = 0.3
		_solar.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return _solar


## So viele Zehntel des Dachs tragen Solarmodule.
func show_solar(steps: int, drop := false) -> void:
	solar_steps = steps
	_build_solar(drop)


func _build_solar(drop := false) -> void:
	if _solar_shown >= solar_steps:
		return
	var fields := _solar_fields()
	while _solar_shown < solar_steps:
		_add_solar(fields.slice(fields.size() * _solar_shown / SOLAR_STEPS, fields.size() * (_solar_shown + 1) / SOLAR_STEPS), drop)
		_solar_shown += 1


func _add_solar(fields: Array[Vector3], drop: bool) -> void:
	var shade := Geo.material(Color(0.5, 0.52, 0.55), 0.9)
	var geo := Geo.new()
	for at in fields:
		geo.sheet(shade, Vector2(6.6, 0.5), at + Vector3(0, -0.15, -0.75), Vector3(-90, 0, 0))
		geo.sheet(solar(), Vector2(6.6, 1.15), at, Vector3(-78, 0, 0))
	var panels := geo.instance(_content, "Solar%d" % _solar_shown)
	panels.layers = Layers.OUTDOOR
	_fade(panels)
	if not _shown_fading.is_empty():
		panels.transparency = openness()
		panels.visible = panels.transparency < 0.99
	if drop:
		panels.create_tween().tween_property(panels, "position:y", 0.0, 0.9).from(6.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)


## Plätze für Solarmodule, von der Nordkante aus gezählt.
func _solar_fields() -> Array[Vector3]:
	var fields: Array[Vector3] = []
	var row := 0
	var z := NORTH + 1.6
	while z < MAX_SOUTH - 1.2:
		for i in 6:
			# Hier und da fehlt ein Feld, wie bei Lüftern und Dachluken.
			if (row * 7 + i * 5) % 17 == 0 or row % 9 == 8:
				continue
			if absf(z - ROOF_NAME_Z) < 3.6:
				continue
			var at := Vector3(WEST + 4.0 + i * 8.0, HEIGHT + 0.42, z)
			var light := fposmod(z - NORTH - 5.0 + 4.5, 9.0) - 4.5
			if absf(light) < 1.9 and SKYLIGHTS.any(func(x: float) -> bool: return absf(x - at.x) < 4.2):
				continue
			fields.append(at)
		row += 1
		z += 1.75
	return fields


## Schrift auf dem Boden, von Süden lesbar.
func _floor_text(text: String, at: Vector3, height: float, color: Color) -> void:
	var label := Geo.sign_text(_content, text, at + Vector3(0, 0.014, 0), height, color)
	label.rotation_degrees.x = -90
	# Nach dem durchscheinenden Griff in der Hand gemalt: Der schreibt Tiefe, und die Schrift bleibt dahinter verborgen.
	label.render_priority = 1
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Fußgänger-Zeichen, rund 1,3 m hoch: Kopf, Rumpf, Arme und Beine im Schritt.
func _walker(geo: Geo, paint: Material, at: Vector3) -> void:
	geo.cylinder(paint, 0.1, 0.008, at + Vector3(0.02, 0, -0.54))
	for limb: Array in [
		[Vector2(0.0, -0.38), Vector2(0.0, 0.08), 0.17],
		[Vector2(0.03, -0.36), Vector2(0.21, -0.14), 0.065], [Vector2(0.21, -0.14), Vector2(0.31, -0.04), 0.06],
		[Vector2(-0.03, -0.36), Vector2(-0.2, -0.16), 0.065], [Vector2(-0.2, -0.16), Vector2(-0.24, 0.02), 0.06],
		[Vector2(0.03, 0.05), Vector2(0.13, 0.32), 0.085], [Vector2(0.13, 0.32), Vector2(0.2, 0.62), 0.075],
		[Vector2(-0.03, 0.05), Vector2(-0.09, 0.33), 0.085], [Vector2(-0.09, 0.33), Vector2(-0.27, 0.58), 0.075],
	]:
		var from: Vector2 = limb[0]
		var to: Vector2 = limb[1]
		var middle := (from + to) / 2
		geo.box(paint, Vector3(limb[2], 0.008, from.distance_to(to) + 0.04), at + Vector3(middle.x, 0, middle.y),
				Vector3(0, rad_to_deg(atan2(to.x - from.x, to.y - from.y)), 0))


func _build_signs() -> void:
	var white := Wear.plastic(Color(0.95, 0.95, 0.93), 0.8, {"tender": 0.3})
	var wire := Geo.material(Color(0.75, 0.75, 0.75), 0.6)
	var plates := Geo.new()
	var names := {}
	for i in INBOUND_GATES.size():
		names[INBOUND_GATES[i]] = "WE %d" % (i + 1)
	for i in outbound_gates().size():
		names[outbound_gates()[i]] = "WA %d" % (i + 1)
	for x: float in names:
		plates.box(white, Vector3(1.5, 0.7, 0.03), Vector3(x, 4.2, -11.0))
		for face: float in [-1.0, 1.0]:
			_fade(Geo.sign_text(_content, names[x], Vector3(x, 4.2, -11.0 + face * 0.02), Lettering.HALL, Color(0.08, 0.1, 0.16), 0.0 if face > 0 else 180.0))
		plates.rod(wire, 0.008, Vector3(x, 4.5, -11), Vector3(x, HEIGHT, -11))
		_floor_text(names[x], Vector3(x, 0, -10.45), Lettering.GROUND, FLOOR_INK)
	# Bereiche an den Stützen, Hallenschild an der Südwand
	var blue := Geo.paint(Site.color("sign"))
	var row_z := NORTH + 9.0
	var number := 1
	while row_z < MAX_SOUTH - 1.0:
		for side: float in [-1.0, 1.0]:
			plates.box(blue, Vector3(0.85, 0.85, 0.5), Vector3(side * 8.0, 3.5, row_z), Vector3.ZERO, 0.02)
			for face: float in [-1.0, 1.0]:
				_fade(Geo.sign_text(_content, "%s%d" % ["A" if side < 0 else "B", number],
						Vector3(side * 8.0, 3.5, row_z + face * 0.262), Lettering.HALL, Color.WHITE, 0.0 if face > 0 else 180.0))
		number += 1
		row_z += 9.0
	plates.box(blue, Vector3(9.0, 1.7, 0.06), Vector3(-6, 4.7, MAX_SOUTH - 0.04), Vector3.ZERO, 0.02)
	_fade(Geo.sign_text(_content, "NORDHUB", Vector3(-7.6, 4.7, MAX_SOUTH - 0.08), Lettering.GROUND, Color.WHITE, 180.0))
	_fade(Geo.sign_text(_content, "HALLE 09", Vector3(-3.4, 4.7, MAX_SOUTH - 0.08), Lettering.HALL, Color(1.0, 0.75, 0.1), 180.0))
	_fade(_indoor(plates.instance(_content, "Signs")))
	_floor_text("LEERPALETTEN", EMPTY_STACK + Vector3(0, 0, 1.36), Lettering.GATE, FLOOR_INK)


func _build_outside() -> void:
	var asphalt := Geo.asphalt()
	var concrete := Geo.textured("concrete", Color(0.7, 0.7, 0.68), 0.3, 1.0, 0.0, true)
	var line := Geo.material(Color(0.85, 0.85, 0.82), 0.8)
	var geo := Geo.new()
	geo.box(asphalt, Vector3(37 + YARD_EAST, 0.02, 40), Vector3((YARD_EAST - 37) / 2, -0.014, NORTH - 20.3))
	for i in 9:
		geo.box(line, Vector3(0.12, 0.004, 13), Vector3(-24 + i * 6.0, 0.0, NORTH - 7.0))
	for i in 15:
		geo.box(line, Vector3(2.6, 0.004, 0.14), Vector3(-33 + i * 6.0, 0.0, NORTH - 27.0))
	# Bordstein rund um den Hof
	geo.box(concrete, Vector3(37.2 + YARD_EAST, 0.16, 0.2), Vector3((YARD_EAST - 37.2) / 2, 0.05, NORTH - 40.4))
	for x: float in [-37.1, YARD_EAST + 0.1]:
		geo.box(concrete, Vector3(0.2, 0.16, 40), Vector3(x, 0.05, NORTH - 20.3))
	geo.instance(_content, "Outside", true).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Der Himmel spiegelt sich nur draußen; sonst scheint die Sonne durch die Wände auf den Boden.
	var yard := ReflectionProbe.new()
	yard.size = Vector3(150, 30, 100)
	yard.position = Vector3(0, 10, NORTH - 50.5)
	yard.origin_offset = Vector3(0, -6, 30)
	yard.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	yard.add_to_group("sky_probes")
	_content.add_child(yard)

	# Zaun mit alpha-gestanzten Gitterfeldern
	var fence := Geo.new()
	var post := Geo.paint(Color(0.12, 0.3, 0.2))
	var grid := _fence_material()
	for i in 37:
		fence.box(post, Vector3(0.06, 2.1, 0.06), Vector3(-37.5 + i * 2.5, 1.05, NORTH - 41.2))
	fence.sheet(grid, Vector2(90, 2.0), Vector3(7.5, 1.02, NORTH - 41.2))
	for i in 9:
		_model("shrub_03", Vector3(-34 + i * 8.5, 0, NORTH - 42.4), i * 77.0, 2.6 + (i % 3) * 0.5)
	for i in 4:
		var lantern := _model("street_lamp_01", Vector3(-30 + i * 20.0, 0, NORTH - 39.6), 0.0, 1.7)
		_light_lantern(lantern)
	for i in 4:
		_model("concrete_road_barrier", Vector3([-5.4, 3.7 if express else 5.4][i % 2], 0, NORTH - 3.0 - (i / 2) * 1.8), 90.0)
	fence.instance(_content, "Fence")


## Außenwand: Hallenname über der Einfahrt, Tornummern und Leuchten über den Laderampen.
## Torwülste mit Vorhang bis auf das Dach des Aufliegers, darunter zwei Rampenpuffer.
## Rolltore der Südwand von innen, immer zu.
func _south_gates_inside(low: Geo, high: Geo) -> void:
	var case := Wear.lacquer(Color(0.3, 0.32, 0.35), 0.4)
	var dark := Geo.material(Color(0.05, 0.05, 0.055), 0.6)
	var yellow := Geo.paint(Color(1.0, 0.72, 0.03))
	var half := SOUTH_GATE.x / 2
	for x in SOUTH_GATES:
		low.box(SideGate.shutter(), Vector3(SOUTH_GATE.x, CUT, 0.06), Vector3(x, CUT / 2, MAX_SOUTH - 0.04))
		high.box(SideGate.shutter(), Vector3(SOUTH_GATE.x, SOUTH_GATE.y - CUT, 0.06), Vector3(x, (SOUTH_GATE.y + CUT) / 2, MAX_SOUTH - 0.04))
		high.box(case, Vector3(SOUTH_GATE.x + 0.6, 0.45, 0.42), Vector3(x, SOUTH_GATE.y + 0.2, MAX_SOUTH - 0.22), Vector3.ZERO, 0.05)
		for side: float in [-1.0, 1.0]:
			var edge := x + side * (half + 0.07)
			low.box(case, Vector3(0.14, CUT, 0.14), Vector3(edge, CUT / 2, MAX_SOUTH - 0.07), Vector3.ZERO, 0.012)
			high.box(case, Vector3(0.14, SOUTH_GATE.y - CUT, 0.14), Vector3(edge, (SOUTH_GATE.y + CUT) / 2, MAX_SOUTH - 0.07), Vector3.ZERO, 0.012)
			for i in 6:
				low.box(dark if i % 2 else yellow, Vector3(0.146, 0.25, 0.146), Vector3(edge, (i + 0.5) * 0.25, MAX_SOUTH - 0.071), Vector3.ZERO, 0.012)
			low.cylinder(yellow, 0.09, 1.0, Vector3(x + side * (half + 0.3), 0.5, MAX_SOUTH - 0.5))
			low.cylinder(dark, 0.092, 0.14, Vector3(x + side * (half + 0.3), 0.72, MAX_SOUTH - 0.5))


## Dieselben Tore vom Parkplatz aus: Torwulst, Puffer, Nummer und eine Wechselbrücke davor.
func _build_south_fronts() -> void:
	const LENGTH := 7.4
	var dark := Geo.material(Color(0.05, 0.05, 0.055), 0.6)
	var white := Geo.material(Color(0.8, 0.8, 0.77), 0.8)
	var front := MAX_SOUTH + 0.32
	var half := SOUTH_GATE.x / 2
	var geo := Geo.new()
	for i in SOUTH_GATES.size():
		var x := SOUTH_GATES[i]
		geo.box(SideGate.shutter(), Vector3(SOUTH_GATE.x, SOUTH_GATE.y, 0.05), Vector3(x, SOUTH_GATE.y / 2, front + 0.03))
		geo.box(dark, Vector3(SOUTH_GATE.x + 0.3, 0.6, 0.6), Vector3(x, SOUTH_GATE.y, front + 0.3), Vector3.ZERO, 0.08)
		for side: float in [-1.0, 1.0]:
			geo.box(dark, Vector3(0.7, SOUTH_GATE.y + 0.1, 0.6), Vector3(x + side * (half - 0.2), SOUTH_GATE.y / 2, front + 0.3), Vector3.ZERO, 0.08)
			geo.box(dark, Vector3(0.28, 0.5, 0.3), Vector3(x + side * 0.95, -0.32, front + 0.2), Vector3.ZERO, 0.03)
			# Fahrspur zum Anfahren
			geo.box(white, Vector3(0.12, 0.004, 9.4), Vector3(x + side * 1.9, YARD_Y, front + 5.4))
		var body := MeshInstance3D.new()
		body.name = "SwapBody"
		body.mesh = SideGate.swap_body(LENGTH, [Color(0.84, 0.85, 0.85), Color(0.83, 0.6, 0.06)][i], [Site.color("wall"), Color(0.12, 0.14, 0.1)][i])
		body.position = Vector3(x, 0, front + 0.62 + LENGTH / 2)
		_content.add_child(body)
		Grounds.letter(body, Grounds.TRAILERS[i], 0.0)
		for label: Label3D in body.get_children():
			label.position.y = 1.85
		_body(Vector3(2.5, 4.0, LENGTH), body.position + Vector3.UP)
	geo.instance(_content, "SouthFronts").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_dock_fronts() -> void:
	var seal := Geo.material(Color(0.05, 0.05, 0.055), 0.6)
	var steel := Wear.lacquer(Color(0.55, 0.57, 0.6), 0.8, {"coat": 0.0})
	var geo := Geo.new()
	for x: float in INBOUND_GATES + outbound_gates():
		for side: float in [-1.0, 1.0]:
			geo.box(seal, Vector3(0.35, DOCK_HEIGHT + 0.2, 0.5), Vector3(x + side * 1.42, DOCK_HEIGHT / 2 + 0.1, NORTH - 0.39), Vector3.ZERO, 0.08)
			geo.box(steel, Vector3(0.34, 0.62, 0.03), Vector3(x + side * 0.95, -0.4, NORTH - 0.37))
			geo.box(seal, Vector3(0.26, 0.5, 0.14), Vector3(x + side * 0.95, -0.4, NORTH - 0.45), Vector3.ZERO, 0.03)
		geo.box(seal, Vector3(3.1, 0.4, 0.5), Vector3(x, DOCK_HEIGHT + 0.1, NORTH - 0.39), Vector3.ZERO, 0.08)
		geo.box(seal, Vector3(2.7, DOCK_HEIGHT - 2.75, 0.03), Vector3(x, (DOCK_HEIGHT + 2.75) / 2, NORTH - 0.6))
	geo.instance(_content, "DockFronts").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Schräge vom Hof zum Einfahrtstor, links und rechts Borde mit Geländer.
func _build_approach() -> void:
	var concrete := Geo.textured("concrete", Color(0.7, 0.7, 0.68), 0.3, 1.0, 0.0, true)
	var yellow := Geo.paint(Color(1.0, 0.72, 0.03))
	var geo := Geo.new()
	var front := NORTH - 0.3
	var slope := atan2(-YARD_Y, APPROACH)
	var long := Vector2(APPROACH, YARD_Y).length()
	var tilt := Vector3(-rad_to_deg(slope), 0, 0)
	var middle := Vector3(0, YARD_Y / 2, front - APPROACH / 2)
	var normal := Basis(Vector3.RIGHT, -slope) * Vector3.UP
	geo.box(Geo.asphalt(), Vector3(APPROACH_EDGE * 2, 0.3, long), middle - normal * 0.15, tilt)
	var body := _body(Vector3(APPROACH_EDGE * 2, 0.3, long + 0.3), middle - normal * 0.15)
	body.rotation.x = -slope
	body.collision_layer = Layers.SLOPE
	for side: float in [-1.0, 1.0]:
		var edge := side * (APPROACH_EDGE + 0.1)
		geo.box(concrete, Vector3(0.24, 1.3, long), middle + Vector3(edge, 0, 0) - normal * 0.5, tilt)
		var wall := _body(Vector3(0.24, 2.2, long), middle + Vector3(edge, 0, 0))
		wall.rotation.x = -slope
		var top := Vector3(edge, 0.1, front)
		var foot := Vector3(edge, YARD_Y + 0.1, front - APPROACH)
		for up: float in [0.55, 1.0]:
			geo.rod(yellow, 0.03, top + Vector3.UP * up, foot + Vector3.UP * up, 8)
		for i in 6:
			var at := top.lerp(foot, 0.01 + i * 0.196)
			geo.rod(yellow, 0.03, at, at + Vector3.UP, 8)
	geo.instance(_content, "Approach")


func _build_front_signs() -> void:
	var geo := Geo.new()
	var blue := Geo.paint(Site.color("sign"))
	var lamp := Geo.material(Color(1.0, 0.93, 0.78), 0.4, 0.0, 3.0)
	var dark := Geo.material(Color(0.06, 0.065, 0.075), 0.6)
	var wall := NORTH - 0.32
	geo.box(blue, Vector3(8.4, 1.5, 0.12), Vector3(0, 5.75, wall), Vector3.ZERO, 0.03)
	_fade(Geo.sign_text(_content, "NORDHUB", Vector3(0, 5.75, wall - 0.075), Lettering.FACADE, Color.WHITE, 180.0))
	var number := 1
	for x: float in INBOUND_GATES + outbound_gates():
		geo.box(blue, Vector3(1.0, 1.0, 0.08), Vector3(x, 4.35, wall), Vector3.ZERO, 0.02)
		_fade(Geo.sign_text(_content, str(number), Vector3(x, 4.35, wall - 0.055), Lettering.GROUND, Color.WHITE, 180.0))
		for side: float in [-1.0, 1.0]:
			geo.box(dark, Vector3(0.34, 0.12, 0.34), Vector3(x + side * 1.5, 4.5, wall - 0.12), Vector3.ZERO, 0.02)
			geo.box(lamp, Vector3(0.26, 0.02, 0.24), Vector3(x + side * 1.5, 4.435, wall - 0.13))
		number += 1
	_fade(geo.instance(_content, "FrontSigns"))


func _fence_material() -> StandardMaterial3D:
	var image := Image.create(64, 128, true, Image.FORMAT_RGBA8)
	image.fill(Color(0.1, 0.26, 0.17, 0.0))
	var wire := Color(0.1, 0.26, 0.17, 1.0)
	for x in range(0, 64, 16):
		image.fill_rect(Rect2i(x, 0, 3, 128), wire)
	for y in range(0, 128, 42):
		image.fill_rect(Rect2i(0, y, 64, 3), wire)
	image.generate_mipmaps()
	var result := StandardMaterial3D.new()
	result.albedo_texture = ImageTexture.create_from_image(image)
	result.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	result.cull_mode = BaseMaterial3D.CULL_DISABLED
	result.uv1_scale = Vector3(180, 3, 1)
	result.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return result


## Gescanntes Modell aus assets/models (Poly Haven).
func _model(model: String, at: Vector3, turn_y := 0.0, size := 1.0) -> Node3D:
	var node: Node3D = (load("res://assets/models/%s/%s.gltf" % [model, model]) as PackedScene).instantiate()
	node.position = at
	node.rotation_degrees.y = turn_y
	node.scale = Vector3.ONE * size
	# Die Scans sind sehr fein; auf Abstand reicht viel weniger.
	for mesh: GeometryInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		mesh.lod_bias = 0.3
		# Wie in _fade: Dann teilen sich ausblendbare und feste Modelle einen Shader.
		for i in (mesh as MeshInstance3D).mesh.get_surface_count():
			var look := (mesh as MeshInstance3D).mesh.surface_get_material(i) as BaseMaterial3D
			if look and look.transparency in [BaseMaterial3D.TRANSPARENCY_DISABLED, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS]:
				look.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	_content.add_child(node)
	return node


## Nachts brennt die Laterne: Glas und Birne glühen, darunter liegt ein warmer Lichtfleck.
func _light_lantern(lantern: Node3D) -> void:
	var glow := Daylight.lens(Color(1.0, 0.8, 0.5), 5.0)
	for mesh: MeshInstance3D in lantern.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var part := mesh.mesh.surface_get_material(i).resource_name
			if part.ends_with("_glass") or part.ends_with("_bulb"):
				mesh.set_surface_override_material(i, glow)
	var light := OmniLight3D.new()
	light.position = lantern.position + Vector3.UP * 5.3
	light.light_color = Color(1.0, 0.8, 0.52)
	light.light_energy = 4.0
	light.omni_range = 11.0
	light.light_cull_mask = ~Layers.INDOOR & 0xFFFFFFFF
	light.distance_fade_enabled = true
	light.distance_fade_begin = 90.0
	light.distance_fade_length = 20.0
	light.add_to_group("lanterns")
	Daylight.lamp(light)
	_content.add_child(light)


## Versiegelung des Bodens: 0 = stumpfer Beton, 1 = frisch poliert.
static func polish(amount: float) -> void:
	_polish = amount
	if _floor_look:
		_floor_look.set_shader_parameter("polish", amount)


## Farbige Beschichtung im Wareneingang und vor jedem Ausgang, den es schon gibt.
func _coat_floor() -> void:
	var fields: Array[Vector4] = []
	for index in outbound_gates().size():
		fields.append(_field(outbound_lane(index)))
	while fields.size() < OUTBOUND_GATES.size() + 1:
		fields.append(Vector4.ZERO)
	_floor_look.set_shader_parameter("inbound", _field(INBOUND_AREA))
	_floor_look.set_shader_parameter("outbound", fields)
	_floor_look.set_shader_parameter("south", MAX_SOUTH)


static func _field(area: Rect2) -> Vector4:
	return Vector4(area.get_center().x, area.get_center().y, area.size.x / 2, area.size.y / 2)


func _floor_material() -> ShaderMaterial:
	if _floor_look:
		return _floor_look
	var result := ShaderMaterial.new()
	_floor_look = result
	result.set_shader_parameter("polish", _polish)
	result.shader = load("res://assets/shaders/floor.gdshader")
	result.set_shader_parameter("detail_diff", load("res://assets/textures/floor_diff.jpg"))
	result.set_shader_parameter("detail_nor", load("res://assets/textures/floor_nor.jpg"))
	result.set_shader_parameter("detail_arm", load("res://assets/textures/floor_arm.jpg"))
	result.set_shader_parameter("stains", load("res://assets/textures/floor_stains.jpg"))
	result.set_shader_parameter("care", FloorCare.reset())
	return result


## Echte Flächenlichter unter den Leuchtröhren. Sie bleiben an, wenn das Dach ausblendet:
## Das Licht im Lager sieht in jeder Ansicht gleich aus.
## Läge etwas dieser halben Länge unter der Decke über dem Chefbüro?
static func _over_office(x: float, z: float, half: float) -> bool:
	return BOSS_OFFICE.intersects(Rect2(x - 0.5, z - half, 1.0, half * 2))


func _build_lights() -> void:
	# Eine Lichtfläche deckt mehrere Leuchtenreihen ab: fast gleiches Bild, viel weniger teure
	# Lichter. Noch längere Flächen verziehen an ihren Enden die Schatten.
	_lamps.clear()
	var total := ceili((MAX_SOUTH - NORTH - 4.5) / 8.0)
	var parts := ceili(total / float(LAMP_ROWS))
	for part in parts:
		var first := total * part / parts
		var rows := total * (part + 1) / parts - first
		for i in 6:
			var x := -20.0 + i * 8.0
			# Über dem Chefbüro hängen keine Leuchten.
			var count := rows
			while count > 1 and _over_office(x, NORTH + 4.5 + (first + count - 1) * 8.0, 4.0):
				count -= 1
			var light := AreaLight3D.new()
			light.area_size = Vector2(0.25, count * 8.0 - 1.8)
			light.area_range = 9.0
			light.area_attenuation = 1.0
			# Das Stück Halle darunter, siehe _show_open().
			light.set_meta(&"rows", count)
			light.set_meta(&"from", NORTH + first * 8.0)
			light.set_meta(&"to", minf(NORTH + (first + count) * 8.0, MAX_SOUTH))
			light.light_color = Color(1.0, 0.975, 0.935)
			light.position = Vector3(x, HEIGHT - 1.36, NORTH + 4.5 + first * 8.0 + (count - 1) * 4.0)
			light.rotation_degrees.x = -90
			light.shadow_enabled = true
			light.shadow_blur = 0.8
			light.shadow_bias = 0.06
			# Weit weg sieht man die Lampenschatten kaum, sie kosten aber genauso viel.
			light.distance_fade_enabled = true
			light.distance_fade_begin = 400.0
			light.distance_fade_shadow = 38.0
			light.add_to_group("lamps")
			light.light_specular = _gleam
			_lamps.append(light)
			_content.add_child(light)


## Ladestation und Infotafel an der Westwand.
func _build_charging() -> void:
	var geo := Geo.new()
	var grey := Geo.paint(Color(0.32, 0.35, 0.39))
	var dark := Geo.material(Color(0.05, 0.05, 0.06), 0.6)
	var green := Geo.material(Color(0.2, 1.0, 0.35), 0.4, 0.0, 2.5)
	var screen := Geo.material(Color(0.35, 0.7, 1.0), 0.3, 0.0, 1.2)
	var night := Geo.material(Color(0.03, 0.08, 0.16), 0.4)
	var plate := Geo.material(Color(0.75, 0.77, 0.79), 0.4, 0.6)
	var blue := Geo.paint(Site.color("sign"))
	var ink := Color(0.93, 0.94, 0.95)
	for i in 3:
		var at := Vector3(WEST + 0.24, 0, -3.4 + i * 1.2)
		geo.box(dark, Vector3(0.44, 0.1, 0.74), at + Vector3(0, 0.05, 0))
		geo.box(grey, Vector3(0.44, 1.35, 0.74), at + Vector3(0, 0.77, 0), Vector3.ZERO, 0.03)
		geo.box(dark, Vector3(0.01, 0.3, 0.5), at + Vector3(0.221, 1.2, 0))
		geo.box(screen, Vector3(0.01, 0.14, 0.24), at + Vector3(0.227, 1.24, -0.09))
		# Anzeige: Ladestand als Balken, darunter Klartext; Typenschild und Not-Aus
		var level: float = [1.0, 0.64, 0.0][i]
		geo.box(night, Vector3(0.004, 0.036, 0.2), at + Vector3(0.232, 1.272, -0.09))
		if level > 0.0:
			geo.box(green, Vector3(0.004, 0.026, 0.19 * level), at + Vector3(0.2345, 1.272, 0.005 - 0.095 * level))
		Geo.sign_text(_content, ["VOLL 100 %", "LÄDT 64 %", "BEREIT"][i], at + Vector3(0.234, 1.212, -0.09), Lettering.SCREEN, Color(0.02, 0.06, 0.12), 90.0)
		geo.box(Geo.material(Color(0.95, 0.75, 0.05), 0.6), Vector3(0.004, 0.1, 0.1), at + Vector3(0.227, 1.1, 0.26))
		geo.box(plate, Vector3(0.004, 0.09, 0.2), at + Vector3(0.227, 0.78, 0.2))
		for line in 4:
			geo.box(dark, Vector3(0.002, 0.007, 0.15 if line % 2 else 0.11), at + Vector3(0.2295, 0.81 - line * 0.02, 0.2))
		geo.cylinder(Geo.paint(Color(0.75, 0.08, 0.05)), 0.026, 0.03, at + Vector3(0.245, 1.1, 0.26), Vector3(0, 0, 90))
		geo.box(green, Vector3(0.012, 0.05, 0.05), at + Vector3(0.227, 1.24, 0.15))
		for slot in 6:
			geo.box(dark, Vector3(0.006, 0.018, 0.5), at + Vector3(0.221, 0.35 + slot * 0.055, 0))
		# Kabel hängt im Bogen am Haken
		var last := at + Vector3(0.24, 0.92, -0.2)
		for step in 9:
			var t := (step + 1) / 9.0
			var next := at + Vector3(0.25, 0.92 - sin(t * PI) * 0.5, -0.2 + t * 0.4)
			geo.rod(dark, 0.017, last, next)
			last = next
		geo.box(Geo.paint(Color(0.75, 0.08, 0.05)), Vector3(0.06, 0.13, 0.08), last, Vector3.ZERO, 0.01)
		_body(Vector3(0.44, 1.45, 0.74), at + Vector3(0, 0.73, 0))
	geo.box(blue, Vector3(0.03, 0.42, 3.6), Vector3(WEST + 0.03, 1.95, -2.2), Vector3.ZERO, 0.01)
	Geo.sign_text(_content, "LADESTATION", Vector3(WEST + 0.05, 1.95, -2.2), Lettering.GATE, Color.WHITE, 90.0)
	# Infotafel mit Aushängen
	var board := Vector3(WEST + 0.04, 1.62, 2.2)
	geo.box(Geo.material(Color(0.62, 0.64, 0.66), 0.4, 0.7), Vector3(0.05, 1.12, 2.1), board, Vector3.ZERO, 0.01)
	geo.box(Geo.material(Color(0.2, 0.27, 0.36), 0.95), Vector3(0.01, 1.02, 2.0), board + Vector3(0.026, 0, 0))
	var heads: Array[Color] = [Color(0.05, 0.4, 0.2), Color(0.8, 0.5, 0.03), Color(0.7, 0.07, 0.05), Color(0.05, 0.22, 0.55)]
	for i in 4:
		var sheet := board + Vector3(0.034, 0.02, 0.72 - i * 0.48)
		geo.box(Geo.material(ink, 0.85), Vector3(0.004, 0.62, 0.42), sheet)
		geo.box(Geo.material(heads[i], 0.8), Vector3(0.004, 0.12, 0.42), sheet + Vector3(0.002, 0.25, 0))
		for line in 7:
			geo.box(Geo.material(Color(0.35, 0.37, 0.4), 0.9), Vector3(0.002, 0.012, 0.34 if line % 3 else 0.22), sheet + Vector3(0.003, 0.13 - line * 0.055, 0))
		Geo.sign_text(_content, ["ERSTE HILFE", "SCHICHTPLAN", "SICHERHEIT", "HALLENPLAN"][i], sheet + Vector3(0.007, 0.25, 0), Lettering.NOTICE, Color.WHITE, 90.0)
	geo.instance(_content, "Charging").layers = Layers.INDOOR


func _indoor(mesh: MeshInstance3D) -> MeshInstance3D:
	mesh.layers = Layers.INDOOR
	return mesh


## Hält die Abendsonne draußen, auch wenn Dach und Wände ausgeblendet sind. Nur durch das
## Tor scheint sie herein. Eigene Ebene: Das Grundlicht von oben beachtet diese Kästen nicht.
func _build_sun_shield() -> void:
	# Abstand zu Wand und Dach, sonst schimmern Lichtstreifen durch.
	const GAP := 0.9
	var geo := Geo.new()
	var mat := Geo.material(Color.BLACK)
	var top := HEIGHT + GAP
	var outside := EAST + GAP
	var part := outside - DRIVE_GATE_WIDTH / 2
	for side: float in [-1.0, 1.0]:
		geo.box(mat, Vector3(part, top, 0.3), Vector3(side * (outside + DRIVE_GATE_WIDTH / 2) / 2, top / 2, NORTH - 0.12))
	geo.box(mat, Vector3(DRIVE_GATE_WIDTH, top - 4.5, 0.3), Vector3(0, (top + 4.5) / 2, NORTH - 0.12))
	# Kurze Stücke: Bei langen Platten verrechnet sich die Schattentiefe, und die Sonne scheint durch.
	var pieces := ceili((MAX_SOUTH + GAP - NORTH) / 5.0)
	var length := (MAX_SOUTH + GAP - NORTH) / pieces
	for i in pieces:
		var z := NORTH + (i + 0.5) * length
		for side: float in [-1.0, 1.0]:
			geo.box(mat, Vector3(0.2, top, length + 0.02), Vector3(side * outside, top / 2, z))
			geo.box(mat, Vector3(outside + 0.1, 0.2, length + 0.3), Vector3(side * (outside + 0.1) / 2, top, z))
	var shield := geo.instance(_content, "SunShield")
	shield.layers = Layers.SUN_SHIELD
	shield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


## Was in jedem Lager herumsteht: Leergut, Palettenstapel, Feuerlöscher, Fluchtwegschilder.
func _build_props() -> void:
	var red := Geo.paint(Color(0.85, 0.05, 0.03))
	var dark := Geo.material(Color(0.05, 0.05, 0.055), 0.6)
	var white := Geo.material(Color(0.92, 0.92, 0.9), 0.6)
	var exit := Geo.material(Color(0.02, 0.6, 0.28), 0.4, 0.0, 1.3)
	var geo := Geo.new()
	var high := Geo.new()
	# Leergut-Türme und Palettenstapel an der Südwand
	var pallets: Array[Transform3D] = []
	var crates: Array[Transform3D] = []
	var worn: Array[Color] = []
	for i in 5:
		var at := Vector3(12.6 + i * 1.7, 0, MAX_SOUTH - 0.95)
		pallets.append(Transform3D(Basis.IDENTITY, at))
		var layers := 7 - (i * 3) % 4
		for n in layers * 4:
			var place := Pallet.crate_place(i + 40, n)
			crates.append(Transform3D(Basis.IDENTITY, at) * (place[0] as Transform3D))
			worn.append((place[1] as Color).lerp(Pallet.WORN, 0.22))
		var height := Pallet.SIZE.y + layers * Goods.CRATE_SIZE.y
		_body(Vector3(0.82, height, 1.22), at + Vector3.UP * height / 2)
	crowd(_content, crates, Goods.crate_mesh(&""), worn)
	crowd(_content, pallets, Pallet.wood_mesh())
	pallets.clear()
	for i in 3:
		# Nicht vor die Ausbauwand
		var at := Vector3(-22.8 if i < 2 else -21.2, 0, MAX_SOUTH - 1.4 - (i % 2) * 1.6)
		for n in 9 - i * 2:
			pallets.append(Transform3D(Basis(Vector3.UP, deg_to_rad(90.0 + (n * 7 % 5 - 2) * 0.8)), at + Vector3.UP * n * Pallet.SIZE.y))
		var height := (9 - i * 2) * Pallet.SIZE.y
		_body(Vector3(1.22, height, 0.84), at + Vector3.UP * height / 2)
	crowd(_content, pallets, Pallet.wood_mesh())
	# Feuerlöscher an den Stützen
	var z := NORTH + 9.0
	while z < MAX_SOUTH - 1.0:
		for side: float in [-1.0, 1.0]:
			var at := Vector3(side * 8.0, 0, z + 0.33)
			geo.cylinder(red, 0.075, 0.42, at + Vector3(0, 1.05, 0))
			geo.sphere(red, 0.075, at + Vector3(0, 1.26, 0), Vector3(1, 0.6, 1))
			geo.cylinder(dark, 0.02, 0.1, at + Vector3(0, 1.34, 0))
			geo.rod(dark, 0.01, at + Vector3(0.02, 1.36, 0), at + Vector3(0.1, 1.05, 0.02))
			_extinguisher_sign(geo, red, white, at + Vector3(0, 1.85, -0.09))
			# Gelb-schwarzer Anfahrschutz
			for stripe in 5:
				geo.box(dark if stripe % 2 else Geo.paint(Color(1.0, 0.72, 0.03)), Vector3(0.47, 0.12, 0.47),
						Vector3(side * 8.0, 0.56 + stripe * 0.12, z), Vector3.ZERO, 0.02)
		z += 9.0
	# Fluchtwegschilder an der Südwand
	for x: float in SOUTH_EXITS:
		high.box(exit, Vector3(0.9, 0.34, 0.05), Vector3(x, 2.75, MAX_SOUTH - 0.05), Vector3.ZERO, 0.01)
		_fade(Geo.sign_text(_content, "AUSGANG", Vector3(x, 2.75, MAX_SOUTH - 0.08), Lettering.RACK, Color.WHITE, 180.0))
	geo.instance(_content, "Props")
	_fade(_indoor(high.instance(_content, "PropsHigh")))


func _build_litter() -> void:
	var busy: Array[Rect2] = [INBOUND_AREA]
	for index in outbound_gates().size():
		busy.append(outbound_lane(index))
	# Wo die Obstreihen anfangen, fällt am meisten herunter.
	busy.append(Rect2(-19.0, -6.5, 10.0, 13.5))
	_content.add_child(Litter.new(room_rect(), busy))


## Brandschutzzeichen „Feuerlöscher“ mit weißem Rand, zeigt nach +Z. Nur flache Körper: Es hängt an jeder Stütze.
func _extinguisher_sign(geo: Geo, red: Material, white: Material, at: Vector3) -> void:
	geo.box(white, Vector3(0.3, 0.3, 0.008), at)
	geo.box(red, Vector3(0.28, 0.28, 0.01), at + Vector3(0, 0, 0.001))
	# Flasche mit Schulter, Hals, Griff und Schlauch, daneben die Flamme
	var on := at + Vector3(0.035, -0.02, 0.006)
	var face := Vector3(90, 0, 0)
	for part: Array in [[Vector2(0.075, 0.15), Vector2(0, -0.015), 0.0], [Vector2(0.02, 0.03), Vector2(0, 0.105), 0.0],
			[Vector2(0.06, 0.012), Vector2(-0.012, 0.122), 14.0], [Vector2(0.008, 0.07), Vector2(-0.056, 0.085), -14.0],
			[Vector2(0.036, 0.036), Vector2(-0.113, -0.028), 45.0], [Vector2(0.024, 0.024), Vector2(-0.077, -0.046), 45.0]]:
		geo.box(white, Vector3(part[0].x, part[0].y, 0.002), on + Vector3(part[1].x, part[1].y, 0), Vector3(0, 0, part[2]))
	for spot: Vector3 in [Vector3(0, 0.06, 0.0375), Vector3(-0.113, -0.052, 0.027), Vector3(-0.077, -0.064, 0.018)]:
		geo.cylinder(white, spot.z, 0.002, on + Vector3(spot.x, spot.y, 0), face, -1.0, 12)


## Zerknüllte Stretchfolie: ein flacher Haufen mit scharfen Graten und dunklen Tälern.
func _film_heap(geo: Geo, at: Vector3, size: Vector2) -> void:
	const COLUMNS := 84
	const ROWS := 62
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	noise.fractal_octaves = 3
	noise.frequency = 2.6
	noise.domain_warp_enabled = true
	noise.domain_warp_amplitude = 0.35
	noise.domain_warp_frequency = 1.5
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in ROWS + 1:
		for column in COLUMNS + 1:
			var u := column * 2.0 / COLUMNS - 1.0
			var v := row * 2.0 / ROWS - 1.0
			var spot := Vector2(u * size.x, v * size.y) / 2.0
			var fold := noise.get_noise_2dv(spot) * 0.5 + 0.5
			var rim := (1.0 - pow(absf(u), 5.0)) * (1.0 - pow(absf(v), 5.0))
			var dome := 0.2 * (1.0 - u * u * 0.8) * (1.0 - v * v * 0.8)
			tool.set_color(Color.WHITE * lerpf(0.1, 1.0, pow(smoothstep(0.15, 0.9, fold), 1.6)))
			tool.set_uv(spot)
			tool.add_vertex(Vector3(spot.x, rim * (dome + fold * 0.15), spot.y))
	for row in ROWS:
		for column in COLUMNS:
			var i := row * (COLUMNS + 1) + column
			for corner: int in [i, i + 1, i + COLUMNS + 1, i + 1, i + COLUMNS + 2, i + COLUMNS + 1]:
				tool.add_index(corner)
	tool.generate_normals()
	var film := StandardMaterial3D.new()
	film.albedo_color = Color(0.72, 0.77, 0.82)
	film.vertex_color_use_as_albedo = true
	film.roughness = 0.16
	film.metallic_specular = 0.8
	geo.append(film, tool.commit_to_arrays(), Transform3D(Basis.IDENTITY, at), Basis.IDENTITY)


## Pausenecke des Personals: Stehtische mit Bechern und ein Kaffeeautomat.
func _build_break_corner() -> void:
	var geo := Geo.new()
	var steel := Geo.material(Color(0.7, 0.72, 0.75), 0.3, 0.8)
	var top := Geo.textured("wood", Color(1.0, 0.86, 0.66), 1.3)
	var dark := Geo.material(Color(0.05, 0.05, 0.06), 0.6)
	var coffee := Geo.material(Color(0.12, 0.05, 0.02), 0.3)
	var cups: Array[Color] = [Color(0.93, 0.93, 0.9), Color(0.8, 0.12, 0.08), Color(0.08, 0.25, 0.6), Color(0.95, 0.65, 0.05)]
	for table: Vector3 in Crew.TABLES:
		geo.cylinder(dark, 0.26, 0.03, table + Vector3(0, 0.015, 0), Vector3.ZERO, -1.0, 28)
		geo.cylinder(steel, 0.035, 1.05, table + Vector3(0, 0.54, 0), Vector3.ZERO, -1.0, 16)
		geo.cylinder(dark, 0.385, 0.02, table + Vector3(0, 1.065, 0), Vector3.ZERO, -1.0, 36)
		geo.cylinder(top, 0.38, 0.03, table + Vector3(0, 1.09, 0), Vector3.ZERO, -1.0, 36)
		for i in 4:
			var at := table + Vector3(0.05, 1.105, 0.26).rotated(Vector3.UP, (i + 0.5) * PI / 2)
			geo.cylinder(Geo.paint(cups[i]), 0.034, 0.09, at + Vector3(0, 0.045, 0), Vector3.ZERO, 0.04, 16)
			geo.cylinder(coffee, 0.034, 0.002, at + Vector3(0, 0.0905, 0), Vector3.ZERO, -1.0, 16)
		_body(Vector3(0.5, 1.1, 0.5), table + Vector3(0, 0.55, 0))
	# Kaffeeautomat, Front nach Osten
	var machine := Vector3(WEST + 0.36, 0, -6.2)
	var red := Geo.paint(Color(0.45, 0.05, 0.04))
	geo.box(dark, Vector3(0.6, 0.08, 0.7), machine + Vector3(0, 0.04, 0))
	geo.box(red, Vector3(0.66, 1.75, 0.76), machine + Vector3(0, 0.955, 0), Vector3.ZERO, 0.03)
	var front := machine + Vector3(0.332, 0, 0)
	geo.box(Geo.material(Color(1.0, 0.85, 0.6), 0.4, 0.0, 1.1), Vector3(0.006, 0.42, 0.62), front + Vector3(0, 1.52, 0), Vector3.ZERO, 0.002)
	Geo.sign_text(_content, "KAFFEE", front + Vector3(0.008, 1.52, 0), Lettering.RACK, Color(0.25, 0.08, 0.03), 90.0)
	geo.box(dark, Vector3(0.006, 0.36, 0.3), front + Vector3(0, 0.95, 0.12))
	geo.cylinder(Geo.paint(cups[0]), 0.03, 0.08, front + Vector3(0.02, 0.83, 0.12), Vector3.ZERO, 0.036, 14)
	for i in 6:
		geo.box(steel, Vector3(0.012, 0.035, 0.1), front + Vector3(0, 1.18 - i * 0.065, -0.22), Vector3.ZERO, 0.003)
	geo.box(Geo.material(Color(0.3, 1.0, 0.5), 0.4, 0.0, 2.0), Vector3(0.008, 0.03, 0.12), front + Vector3(0, 1.24, -0.22))
	_body(Vector3(0.66, 1.83, 0.76), machine + Vector3(0, 0.915, 0))
	geo.instance(_content, "BreakCorner").layers = Layers.INDOOR


## Was beim Ausbau stehen bleibt: Werkstattecke, Container, Kartons, Uhr und Kameras.
func _build_fixed_props() -> void:
	var dark := Geo.material(Color(0.05, 0.05, 0.055), 0.6)
	var exit := Geo.material(Color(0.02, 0.6, 0.28), 0.4, 0.0, 1.3)
	var bin := Geo.paint(Color(0.1, 0.3, 0.55))
	var geo := Geo.new()
	var high := Geo.new()
	# Fluchtwegschilder über dem Tor und an den Seiten
	high.box(exit, Vector3(0.9, 0.34, 0.05), Vector3(0, 5.0, NORTH + 0.1), Vector3.ZERO, 0.01)
	_fade(Geo.sign_text(_content, "AUSGANG", Vector3(0, 5.0, NORTH + 0.13), Lettering.RACK, Color.WHITE))
	for side: float in [-1.0, 1.0]:
		var spot := Vector3(side * 23.95, 2.75, SIDE_EXITS[0 if side < 0 else 1])
		high.box(exit, Vector3(0.05, 0.34, 0.9), spot, Vector3.ZERO, 0.01)
		_fade(Geo.sign_text(_content, "AUSGANG", spot - Vector3(side * 0.03, 0, 0), Lettering.RACK, Color.WHITE, -side * 90.0))
	# Folien-Container und Folienrollen neben dem Leerpaletten-Platz
	var corner := Vector3(22.7, 0, -7.5)
	geo.box(bin, Vector3(1.44, 0.96, 1.04), corner + Vector3(0, 0.6, 0), Vector3.ZERO, 0.04)
	for x: float in [-0.76, 0.76]:
		geo.box(bin, Vector3(0.07, 0.08, 1.2), corner + Vector3(x, 1.1, 0), Vector3.ZERO, 0.02)
		geo.rod(dark, 0.016, corner + Vector3(x * 1.08, 0.92, -0.3), corner + Vector3(x * 1.08, 0.92, 0.3))
		for z: float in [-0.3, 0.3]:
			geo.rod(dark, 0.012, corner + Vector3(x * 0.94, 0.92, z), corner + Vector3(x * 1.08, 0.92, z))
	for z: float in [-0.565, 0.565]:
		geo.box(bin, Vector3(1.59, 0.08, 0.07), corner + Vector3(0, 1.1, z), Vector3.ZERO, 0.02)
	for side: float in [-1.0, 1.0]:
		for i in 5:
			geo.box(bin, Vector3(0.05, 0.86, 0.03), corner + Vector3(-0.6 + i * 0.3, 0.6, side * 0.53), Vector3.ZERO, 0.01)
		for z: float in [-0.35, 0.35]:
			geo.box(bin, Vector3(0.03, 0.86, 0.05), corner + Vector3(side * 0.73, 0.6, z), Vector3.ZERO, 0.01)
	geo.box(Geo.material(Color(0.93, 0.94, 0.95), 0.6), Vector3(0.012, 0.24, 0.62), corner + Vector3(-0.75, 0.62, 0), Vector3.ZERO, 0.004)
	Geo.sign_text(_content, "NUR FOLIE", corner + Vector3(-0.758, 0.62, 0), Lettering.RACK, Color(0.03, 0.2, 0.5), -90.0)
	_film_heap(geo, corner + Vector3(0, 1.08, 0), Vector2(1.46, 1.06))
	for x: float in [-0.6, 0.6]:
		for dz: float in [-0.4, 0.4]:
			geo.cylinder(dark, 0.07, 0.05, corner + Vector3(x, 0.07, dz), Vector3(0, 0, 90))
	_body(Vector3(1.5, 1.3, 1.1), corner + Vector3(0, 0.65, 0))
	# Werkstattecke an der Ostwand, Müll, Kartons
	_model("metal_tool_chest", Vector3(23.3, 0, 5.2), -90.0, 1.25)
	_model("tool_cart", Vector3(22.9, 0, 7.0), -90.0)
	_model("industrial_storage_cart", Vector3(22.7, 0, 9.0), 0.0)
	_body(Vector3(1.4, 1.3, 5.2), Vector3(23.2, 0.65, 7.1))
	_model("utility_box_02", Vector3(23.75, 1.0, 3.4), -90.0)
	_model("ladder_sectioned_01", Vector3(23.6, 0, -6.35), -90.0, 1.3)
	# Der Besen lehnt an der Wand.
	var broom := _model("plastic_broom", Vector3(23.6, 0.01, -5.7), -90.0)
	broom.basis = Basis(Vector3.BACK, -0.21) * broom.basis
	for i in 3:
		_model("trashbag", Vector3(23.1 - i * 0.55, 0, -9.0 - (i % 2) * 0.4), i * 110.0, 1.2)
	_model("hand_truck", Vector3(-22.9, 0, -7.0), 70.0)
	for i in 5:
		_model("cardboard_box_01", Vector3(-23.2 + (i % 2) * 0.6, 0.35 * (i / 2), -5.2 + (i % 2) * 0.12), i * 8.0 - 12.0)
	_model("industrial_pastic_container", Vector3(-23.2, 0, -3.8), 90.0)
	_body(Vector3(1.4, 1.1, 4.2), Vector3(-23.2, 0.55, -5.4))
	for side: float in [-1.0, 1.0]:
		_fade_model(_model("security_camera_01", Vector3(side * 7.7, 4.6, NORTH + 9.0), side * -90.0, 1.4))
	_fade_model(_model("wall_clock", Vector3(9.1, 3.6, NORTH + 0.05), 0.0, 1.8))
	geo.instance(_content, "FixedProps")
	_fade(_indoor(high.instance(_content, "FixedPropsHigh")))


## Viele gleiche Dinge in einem Zeichenaufruf.
static func crowd(parent: Node, places: Array[Transform3D], mesh: Mesh, colors: Array[Color] = []) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = not colors.is_empty()
	many.mesh = mesh
	many.instance_count = places.size()
	for i in places.size():
		many.set_instance_transform(i, places[i])
		if many.use_colors:
			many.set_instance_color(i, colors[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	parent.add_child(node)


func _line(geo: Geo, mat: Material, from: Vector2, to: Vector2) -> void:
	var size := (to - from).abs() + Vector2(0.12, 0.12)
	var center := (from + to) / 2
	geo.box(mat, Vector3(size.x, 0.008, size.y), Vector3(center.x, 0.002, center.y))


func _body(size: Vector3, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.position = at
	Geo.collider(body, size, Vector3.ZERO)
	_content.add_child(body)
	return body


func _outdoor(root: Node) -> void:
	for node: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		if node.layers == 1:
			node.layers = Layers.OUTDOOR


func _fade_model(model: Node3D) -> void:
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		_fade(mesh)


func _fade(node: GeometryInstance3D) -> void:
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fading.append(node)
	if node is Label3D:
		(node as Label3D).render_priority = 1
	elif node is MeshInstance3D:
		# Halb durchsichtige Teile schreiben sonst keine Tiefe: Die Decke übermalt dann ihre
		# Träger, und sie verschwinden beim Ausblenden schlagartig.
		var mesh := (node as MeshInstance3D).mesh
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i) as BaseMaterial3D
			if mat:
				mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
