class_name LuckyMachine
extends Usable
## Die Fundkiste in der Kantine: Münze rein, Hebel ziehen, dann kommt die Kiste aus dem Fenster, und ihr Deckel springt auf.
## Was herauskommt, steht vorher fest (Wardrobe.pull), das Band dazu zeigt DrawBelt.

signal opened

const SIZE := Vector3(0.84, 1.9, 0.6)
## Mitte des Fensters.
const WINDOW := Vector3(-0.05, 1.27, 0.40)
const CRATE := Vector3(0.4, 0.24, 0.27)
## Platz der Kiste im Fenster, Mitte ihres Bodens.
const PLACE := Vector3(-0.05, 1.085, 0.42)
## So weit vor den Augen geht sie auf; näher am Automaten rückt sie heran und wird kleiner.
const NEAR := 0.86
const OPEN := -1.95

var _lever := Node3D.new()
var _crate := Node3D.new()
var _lid := Node3D.new()
var _lock := Node3D.new()
var _coin: Node3D
var _light := OmniLight3D.new()
## Hellt die Vorderseite auf, solange die Kiste vor den Augen schwebt: Von der Decke fällt dort kaum Licht hin.
var _front := OmniLight3D.new()
var _move: Tween
var _shown := Transform3D()


func _init() -> void:
	super()
	spot = Vector3(0, 1.25, SIZE.z)
	radius = 0.42


## Das Gehäuse gehört zum Raum, siehe StaffRooms._canteen; hier steht nur, was sich bewegt.
func _ready() -> void:
	_lever.position = Vector3(SIZE.x / 2 + 0.035, 1.12, 0.36)
	add_child(_lever)
	var steel := Geo.material(Color(0.75, 0.76, 0.78), 0.25, 0.85)
	_show(Geo.new().rod(steel, 0.013, Vector3.ZERO, Vector3(0, 0.36, 0.05), 12).sphere(Geo.material(Color(0.95, 0.42, 0.03), 0.25), 0.045, Vector3(0, 0.38, 0.053), Vector3.ONE, 20), _lever)
	Geo.sign_text(self, "FUNDKISTE", Vector3(0, 1.72, SIZE.z + 0.012), Lettering.NOTICE, Color(1.0, 0.86, 0.55))
	_crate.position = PLACE
	add_child(_crate)
	_show(_box(), _crate)
	_lid.position = Vector3(0, CRATE.y, -CRATE.z / 2)
	_crate.add_child(_lid)
	_show(_top(), _lid)
	_lock.position = Vector3(0, 0.005, CRATE.z + 0.012)
	_lid.add_child(_lock)
	_show(_padlock(), _lock)
	_coin = _show(Geo.new().cylinder(Geo.material(Color(1.0, 0.76, 0.2), 0.25, 0.9, 0.25), 0.026, 0.005, Vector3.ZERO, Vector3(90, 0, 0), -1.0, 28), _crate)
	_coin.hide()
	_light.light_color = Color(1.0, 0.8, 0.45)
	_light.omni_range = 0.9
	_light.position = Vector3(0, CRATE.y * 0.9, 0)
	_light.light_energy = 0.0
	_light.hide()
	_crate.add_child(_light)
	_front.light_color = Color(1.0, 0.94, 0.85)
	_front.omni_range = 1.1
	_front.light_specular = 0.2
	_front.position = Vector3(-0.15, CRATE.y + 0.25, 0.6)
	_front.light_energy = 0.0
	_front.hide()
	_crate.add_child(_front)


## Bei Mitspielern hat jeder seine eigenen Münzen: Das Ding fragt nie den Host.
func use(by: Node3D) -> void:
	var player := by as Player
	if player and player.day:
		player.day.machine_used.emit(self)


## Zieht den Hebel, holt die Kiste vor die Kamera und öffnet sie. at: wo ihre Mitte im Bild steht, in Teilen des Bildes.
func open_crate(camera: Camera3D, at := Vector2(0.5, 0.3)) -> void:
	_rest()
	var gap := to_local(camera.global_position).z - SIZE.z - CRATE.z
	var depth := clampf(gap, 0.3, NEAR)
	var size := depth / NEAR
	var look := camera.global_basis.orthonormalized() * Basis(Vector3.RIGHT, 0.72) * Basis(Vector3.UP, -0.25)
	var middle := camera.project_position(camera.get_viewport().get_visible_rect().size * at, depth)
	_shown = Transform3D(look.scaled(Vector3.ONE * size), middle - look.y * CRATE.y * size * 0.6)
	var from := _crate.global_transform
	var time := Balance.DRAW_CRATE_TIME
	_move = create_tween().set_parallel()
	_move.tween_property(_lever, "rotation:x", 1.15, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_move.tween_property(_lever, "rotation:x", 0.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.27)
	_move.tween_method(_fly.bind(from, _shown), 0.0, 1.0, time * 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(time * 0.1)
	_move.tween_callback(_sound.bind(&"slide_crate", 4.0)).set_delay(time * 0.1)
	# Die Münze ist der Schlüssel: Sie rutscht ins Schloss, das Schloss springt weg, der Deckel auf.
	var slot := Vector3(0, CRATE.y - 0.03, CRATE.z / 2 + 0.03)
	_coin.position = slot + Vector3(0.03, 0.2, 0.09)
	_coin.rotation = Vector3(0, PI / 2, 0)
	_move.tween_callback(_coin.show).set_delay(time * 0.36)
	_move.tween_property(_coin, "position", slot, time * 0.17).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN).set_delay(time * 0.38)
	_move.tween_callback(func() -> void:
		_coin.hide()
		_sound(&"locker_open", 0.0, 1.5)).set_delay(time * 0.56)
	_move.tween_property(_lock, "rotation:x", 2.6, time * 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).set_delay(time * 0.57)
	_move.tween_callback(_sound.bind(&"crate_wood")).set_delay(time * 0.68)
	_move.tween_property(_lid, "rotation:x", OPEN, time * 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(time * 0.66)
	_light.show()
	_front.show()
	_move.tween_property(_front, "light_energy", 0.9, time * 0.3).set_delay(time * 0.1)
	_move.tween_property(_light, "light_energy", 1.6, time * 0.2).set_delay(time * 0.68)
	_move.tween_callback(func() -> void: opened.emit()).set_delay(time)


## Die offene Kiste fährt zurück ins Fenster und geht wieder zu.
func put_back() -> void:
	if _move:
		_move.kill()
	_move = create_tween().set_parallel()
	_move.tween_method(_fly.bind(_crate.global_transform, global_transform * Transform3D(Basis(), PLACE)), 0.0, 1.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_move.tween_property(_lid, "rotation:x", 0.0, 0.3).set_delay(0.1)
	_move.tween_property(_light, "light_energy", 0.0, 0.3)
	_move.tween_property(_front, "light_energy", 0.0, 0.4)
	_move.chain().tween_callback(_rest)


## Überspringen: Alles steht sofort da, wo es hingehört.
func finish() -> void:
	_rest()


func _rest() -> void:
	if _move:
		_move.kill()
	_lever.rotation.x = 0.0
	_crate.transform = Transform3D(Basis(), PLACE)
	_lid.rotation.x = 0.0
	_lock.rotation.x = 0.0
	_coin.hide()
	for light: OmniLight3D in [_light, _front]:
		light.hide()
		light.light_energy = 0.0


func _fly(part: float, from: Transform3D, to: Transform3D) -> void:
	_crate.global_transform = from.interpolate_with(to, part)


## Lattenkiste mit Blechecken und Riegel, oben offen. Ursprung in der Mitte des Bodens.
static func _box() -> Geo:
	var geo := Geo.new()
	var wood := Wear.wood(Color(0.74, 0.55, 0.34), 1.6)
	var dark := Wear.wood(Color(0.5, 0.35, 0.21), 1.6)
	var steel := Geo.material(Color(0.36, 0.39, 0.42), 0.4, 0.7)
	var half := CRATE / 2
	var thick := 0.012
	geo.box(dark, Vector3(CRATE.x - 0.01, thick, CRATE.z - 0.01), Vector3(0, thick / 2, 0))
	var slat := CRATE.y / 3.0
	for i in 3:
		var y := slat * (i + 0.5)
		for way: float in [-1.0, 1.0]:
			geo.box(wood, Vector3(CRATE.x, slat - 0.005, thick), Vector3(0, y, way * (half.z - thick / 2)), Vector3.ZERO, 0.002)
			geo.box(wood, Vector3(thick, slat - 0.005, CRATE.z - 2 * thick), Vector3(way * (half.x - thick / 2), y, 0), Vector3.ZERO, 0.002)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			geo.box(dark, Vector3(0.022, CRATE.y - 0.004, 0.022), Vector3(x * (half.x - 0.022), CRATE.y / 2, z * (half.z - 0.022)))
			for y: float in [0.02, CRATE.y - 0.022]:
				geo.box(steel, Vector3(0.05, 0.038, 0.004), Vector3(x * (half.x - 0.0235), y, z * (half.z + 0.002)), Vector3.ZERO, 0.001)
				geo.box(steel, Vector3(0.004, 0.038, 0.05), Vector3(x * (half.x + 0.002), y, z * (half.z - 0.021)), Vector3.ZERO, 0.001)
				geo.cylinder(steel, 0.004, 0.003, Vector3(x * (half.x - 0.034), y, z * (half.z + 0.005)), Vector3(90, 0, 0), -1.0, 10)
	# Stern in der Mitte, wie auf der Münze
	var gold := Geo.material(Color(0.98, 0.72, 0.2), 0.35, 0.6)
	geo.cylinder(gold, 0.04, 0.004, Vector3(0, CRATE.y * 0.4, half.z + 0.002), Vector3(90, 0, 0), -1.0, 36)
	for i in 5:
		var turn := i * TAU / 5.0
		var out := Vector3(sin(turn), cos(turn), 0)
		geo.cylinder(dark, 0.009, 0.026, Vector3(0, CRATE.y * 0.4, half.z + 0.0045) + out * 0.012, Vector3(0, 0, -rad_to_deg(turn)), 0.0, 3)
	return geo


## Der Deckel hängt hinten, Ursprung an den Bändern.
static func _top() -> Geo:
	var geo := Geo.new()
	var wood := Wear.wood(Color(0.74, 0.55, 0.34), 1.6)
	var dark := Wear.wood(Color(0.5, 0.35, 0.21), 1.6)
	var steel := Geo.material(Color(0.36, 0.39, 0.42), 0.4, 0.7)
	var slat := (CRATE.z + 0.012) / 3.0
	for i in 3:
		geo.box(wood, Vector3(CRATE.x + 0.012, 0.014, slat - 0.004), Vector3(0, 0.008, slat * (i + 0.5) - 0.004), Vector3.ZERO, 0.002)
	for x: float in [-0.13, 0.13]:
		geo.box(dark, Vector3(0.034, 0.01, CRATE.z), Vector3(x, 0.02, CRATE.z / 2), Vector3.ZERO, 0.002)
	geo.box(steel, Vector3(0.05, 0.006, 0.07), Vector3(0, 0.018, CRATE.z - 0.028), Vector3.ZERO, 0.001)
	geo.box(steel, Vector3(0.05, 0.03, 0.004), Vector3(0, 0.004, CRATE.z + 0.009), Vector3.ZERO, 0.001)
	return geo


static func _padlock() -> Geo:
	var geo := Geo.new()
	var brass := Geo.material(Color(0.9, 0.66, 0.22), 0.3, 0.75)
	geo.box(brass, Vector3(0.056, 0.05, 0.018), Vector3(0, -0.032, 0.004), Vector3.ZERO, 0.005)
	geo.box(Geo.material(Color(0.03, 0.03, 0.03), 0.8), Vector3(0.005, 0.03, 0.002), Vector3(0, -0.032, 0.0135))
	return geo


static func _body() -> Geo:
	var geo := Geo.new()
	var paint := Wear.lacquer(Color(0.05, 0.38, 0.40), 0.1)
	var trim := Geo.material(Color(0.95, 0.62, 0.16), 0.3, 0.5)
	var dark := RoomParts.dark()
	var glow := Geo.material(Color(1.0, 0.82, 0.5), 0.5, 0.0, 2.2)
	var side := SIZE.x / 2
	# Rahmen um das Fenster: Seiten, Rücken, oben und unten
	geo.box(paint, Vector3(SIZE.x, SIZE.y, 0.05), Vector3(0, SIZE.y / 2, 0.025))
	for way: float in [-1.0, 1.0]:
		geo.box(paint, Vector3(0.05, SIZE.y - 0.06, SIZE.z - 0.05), Vector3(way * (side - 0.025), SIZE.y / 2 + 0.03, SIZE.z / 2 + 0.025), Vector3.ZERO, 0.012)
	geo.box(dark, Vector3(SIZE.x - 0.06, 0.06, SIZE.z - 0.08), Vector3(0, 0.03, SIZE.z / 2 - 0.02))
	geo.box(paint, Vector3(SIZE.x - 0.09, 0.44, SIZE.z - 0.06), Vector3(0, 1.67, SIZE.z / 2 + 0.03), Vector3.ZERO, 0.008)
	geo.box(paint, Vector3(SIZE.x - 0.09, 0.48, SIZE.z - 0.06), Vector3(0, 0.84, SIZE.z / 2 + 0.03), Vector3.ZERO, 0.008)
	geo.box(paint, Vector3(SIZE.x - 0.09, 0.25, SIZE.z - 0.06), Vector3(0, 0.185, SIZE.z / 2 + 0.03), Vector3.ZERO, 0.008)
	# Fenster: rechts und links zu, dahinter dunkel, oben und unten Licht
	geo.box(dark, Vector3(SIZE.x - 0.1, 0.38, 0.02), Vector3(0, 1.265, 0.2))
	for x: float in [-0.355, 0.31]:
		geo.box(paint, Vector3(0.08 if x < 0.0 else 0.13, 0.38, 0.03), Vector3(x, 1.265, SIZE.z - 0.017))
	for y: float in [1.09, 1.44]:
		geo.box(glow, Vector3(0.56, 0.012, 0.012), Vector3(WINDOW.x, y, SIZE.z - 0.02))
	geo.box(trim, Vector3(0.62, 0.014, 0.02), Vector3(WINDOW.x, 1.075, SIZE.z + 0.004), Vector3.ZERO, 0.004)
	geo.box(trim, Vector3(0.62, 0.014, 0.02), Vector3(WINDOW.x, 1.455, SIZE.z + 0.004), Vector3.ZERO, 0.004)
	# Kopf mit Leuchtband
	geo.box(dark, Vector3(0.7, 0.17, 0.012), Vector3(0, 1.72, SIZE.z + 0.004), Vector3.ZERO, 0.004)
	for y: float in [1.622, 1.818]:
		geo.box(glow, Vector3(0.7, 0.01, 0.014), Vector3(0, y, SIZE.z + 0.004))
	# Münzschlitz
	geo.box(Geo.material(Color(0.7, 0.71, 0.72), 0.3, 0.8), Vector3(0.09, 0.13, 0.014), Vector3(0.28, 0.93, SIZE.z + 0.005), Vector3.ZERO, 0.005)
	geo.box(dark, Vector3(0.008, 0.055, 0.004), Vector3(0.28, 0.945, SIZE.z + 0.013))
	# Ausgabe: ein Stück Rollenbahn hinter der Klappe
	geo.box(dark, Vector3(0.54, 0.29, 0.02), Vector3(0, 0.455, 0.3))
	for i in 5:
		geo.cylinder(Geo.material(Color(0.6, 0.62, 0.64), 0.35, 0.7), 0.014, 0.5, Vector3(0, 0.335, 0.34 + i * 0.055), Vector3(0, 0, 90), -1.0, 12)
	# Lager des Hebels
	geo.cylinder(trim, 0.05, 0.04, Vector3(side + 0.018, 1.12, 0.36), Vector3(0, 0, 90), -1.0, 24)
	return geo
