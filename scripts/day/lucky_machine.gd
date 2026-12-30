class_name LuckyMachine
extends Usable
## Die Fundkiste in der Kantine: Münze rein, Hebel ziehen, drei Walzen. Was herauskommt, steht vorher fest (Wardrobe.pull),
## hier dreht es sich nur dorthin. Die Seiten der Walzen zeigen die Stufen, Farbe und Striche.

const SIZE := Vector3(0.84, 1.9, 0.6)
## Mitte und Radius der Walzen.
const REELS := Vector3(-0.05, 1.27, 0.40)
const RADIUS := 0.17
const REEL_WIDE := 0.17
const SPIN_TIME := 1.7

var _lever := Node3D.new()
var _reels: Array[Node3D] = []
var _flap := Node3D.new()
var _move: Tween


func _init() -> void:
	super()
	spot = Vector3(0, 1.25, SIZE.z)
	radius = 0.42


## Das Gehäuse gehört zum Raum, siehe StaffRooms._canteen; hier steht nur, was sich bewegt.
func _ready() -> void:
	for i in 3:
		var reel := Node3D.new()
		reel.position = REELS + Vector3((i - 1) * (REEL_WIDE + 0.02), 0, 0)
		add_child(reel)
		_show(_reel(), reel)
		_reels.append(reel)
		reel.rotation.x = _angle(i)
	_lever.position = Vector3(SIZE.x / 2 + 0.035, 1.12, 0.36)
	add_child(_lever)
	var steel := Geo.material(Color(0.75, 0.76, 0.78), 0.25, 0.85)
	_show(Geo.new().rod(steel, 0.013, Vector3.ZERO, Vector3(0, 0.36, 0.05), 12).sphere(Geo.material(Color(0.95, 0.42, 0.03), 0.25), 0.045, Vector3(0, 0.38, 0.053), Vector3.ONE, 20), _lever)
	_flap.position = Vector3(0, 0.58, SIZE.z + 0.004)
	add_child(_flap)
	_show(Geo.new().box(RoomParts.dark(), Vector3(0.5, 0.26, 0.014), Vector3(0, -0.13, 0), Vector3.ZERO, 0.004), _flap)
	Geo.sign_text(self, "FUNDKISTE", Vector3(0, 1.72, SIZE.z + 0.012), Lettering.NOTICE, Color(1.0, 0.86, 0.55))


## Bei Mitspielern hat jeder seine eigenen Münzen: Das Ding fragt nie den Host.
func use(by: Node3D) -> void:
	var player := by as Player
	if player and player.day:
		player.day.machine_used.emit(self)


## Zieht den Hebel und dreht auf diese Stufe.
func spin(tier: int) -> void:
	if _move:
		_move.kill()
	_move = create_tween().set_parallel()
	_move.tween_property(_lever, "rotation:x", 1.15, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_move.tween_property(_lever, "rotation:x", 0.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.34)
	for i in 3:
		var reel := _reels[i]
		reel.rotation.x = fposmod(reel.rotation.x, TAU)
		var turns := TAU * (3 + i)
		_move.tween_property(reel, "rotation:x", turns + _angle(tier), SPIN_TIME + i * 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(0.25)
		_move.tween_callback(_sound.bind(&"light_switch")).set_delay(0.25 + SPIN_TIME + i * 0.45)
	var end := 0.35 + SPIN_TIME + 0.9
	_move.tween_property(_flap, "rotation:x", -1.1, 0.25).set_delay(end)
	_move.tween_property(_flap, "rotation:x", 0.0, 0.4).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT).set_delay(end + 1.2)
	_sound(&"vending")


## Überspringen: Alles steht sofort da, wo es hingehört.
func finish() -> void:
	if _move and _move.is_running():
		_move.custom_step(60.0)


## So weit gedreht zeigt eine Walze diese Stufe nach vorn. Fünf Stufen, zehn Seiten.
static func _angle(tier: int) -> float:
	return tier * TAU / 10.0


func _reel() -> Geo:
	var geo := Geo.new()
	var ink := Geo.material(Color(0.05, 0.05, 0.06), 0.8)
	var flat := RADIUS * cos(PI / 10.0)
	var high := 2.0 * RADIUS * sin(PI / 10.0)
	for side in 10:
		var tier := side % 5
		var turn := -side * TAU / 10.0
		var place := Basis(Vector3.RIGHT, turn)
		var look := Vector3(rad_to_deg(turn), 0, 0)
		var tint: Color = Wearables.TIERS[tier].color
		geo.box(Geo.material(Color(tint.r * 0.8, tint.g * 0.8, tint.b * 0.8), 0.45), Vector3(REEL_WIDE, high, 0.012), place * Vector3(0, 0, flat - 0.006), look)
		for i in tier + 1:
			geo.box(ink, Vector3(0.012, high * 0.5, 0.003), place * Vector3((i - tier / 2.0) * 0.026, 0, flat + 0.0005), look)
	geo.cylinder(RoomParts.dark(), RADIUS * 0.9, REEL_WIDE - 0.004, Vector3.ZERO, Vector3(0, 0, 90), -1.0, 20)
	return geo


static func _body() -> Geo:
	var geo := Geo.new()
	var paint := Wear.lacquer(Color(0.03, 0.20, 0.22), 0.2)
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
		geo.box(glow, Vector3(0.56, 0.012, 0.012), Vector3(REELS.x, y, SIZE.z - 0.02))
	geo.box(trim, Vector3(0.62, 0.014, 0.02), Vector3(REELS.x, 1.075, SIZE.z + 0.004), Vector3.ZERO, 0.004)
	geo.box(trim, Vector3(0.62, 0.014, 0.02), Vector3(REELS.x, 1.455, SIZE.z + 0.004), Vector3.ZERO, 0.004)
	# Pfeile links und rechts zeigen die Linie an, die zählt
	for way: float in [-1.0, 1.0]:
		geo.box(trim, Vector3(0.022, 0.022, 0.01), Vector3(REELS.x + way * 0.295, REELS.y, SIZE.z + 0.002), Vector3(0, 0, 45), 0.002)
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
