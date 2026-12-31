class_name Avatar
extends Node3D
## Lagerarbeiter: Modell und Bewegungsaufnahmen aus Microsoft Rocketbox (MIT-Lizenz).

const FOLDER := "res://assets/characters/worker/"
## Ab diesem Tempo wird aus Gehen Laufen.
## Mit den Augen im Kopf wirft sich der Rücken höchstens so weit (rad), sonst steht er bei einer Vollbremsung im Bild.
const FIRST_SWAY := 0.04
## So schnell (1/s) geht der Schritt im Sprung dem Aufsetzen entgegen.
const AIR_STEP := 4.0
## Die ersten Schritte sind um so viel kürzer, und so lange (s) dauert es bis zur vollen Länge.
const FIRST_STEPS := 0.74
const FIRST_TIME := 0.55
## So lange (s) gehen Bewegungen ineinander über: los und in den Lauf, und zurück in den Stand.
const EASE := 0.32
## So viel (rad je rad/s) sind Kopf und Schultern beim Drehen voraus.
const LEADS := Vector2(0.2, 0.09)
const EASE_OUT := 0.35
## So hoch über der Unterkante einer Kiste sitzt der Griff.
const GRIP_UP := 0.08
## So weit steht der Körper aus den eigenen Augen zurück, wenn er Packungen seitlich hält: geradeaus, und mehr je Radiant nach unten.
const HUG := Vector2(0.08, 0.08)
## Dasselbe im Quersitz; das zweite nur beim Blick nach unten in den eigenen Schoß.
const ASIDE := Vector2(0.03, 0.12)
## [ab Stufe von „Leichte Schuhe“, Farbe]
const SHOES := [[1, Color(0.04, 0.2, 0.75)], [4, Color(0.75, 0.04, 0.03)], [7, Color(0.95, 0.6, 0.08)]]
const GLOW_FROM := 6
const GLOW_SOLE := Color(0.25, 0.65, 1.0)
const GOLD_HELMET := 10
const CHEER_TIME := 1.8
const NOD_TIME := 1.1
const GREET_TIME := 1.3
## Spitze der Zigarette, im Raum ihres Netzes.
const EMBER := Vector3(0, 0, 0.062)
## Was man an der Spielfigur neu sieht: Ausbau -> Stufe -> Text.
const NEWS := {
	&"schuhe": {1: "blaue Schuhe", 4: "rote Schuhe", 6: "Schuhe mit leuchtender Sohle", 7: "goldene Schuhe"},
	&"tragen": {1: "einen Tragegurt", 2: "Schultergurte", 3: "goldene Schnallen am Gurt"},
}

## Handschuhe und Arbeitsschmutz der Spielfigur
const GLOVES := Color(0.5, 0.52, 0.54)
const SOIL := 0.55
## Haaransatz ohne Kopfbedeckung, Höhe in der Ruhepose (siehe worker.gdshader)
const HAIRLINE := 1.722
## Haut der Hände passend zum Gesicht. Nur die Körpertextur von m107 zeigt selbst bloße Hände.
const HAND_SKIN := {"sf004": Color(0.56, 0.38, 0.24), "f101": Color(0.7, 0.52, 0.38), "sf003": Color(0.68, 0.5, 0.36), "f170": Color(0.6, 0.42, 0.29),
	"m108": Color(0.54, 0.35, 0.23), "m102": Color(0.33, 0.21, 0.14)}
const BARE: Array[String] = ["m107", "m101", "m102", "f170"]
## Handgelenk in der Ruhepose, je Körper: m, f (siehe worker.gdshader)
const WRIST := {"m": -0.362, "f": -0.468}
## Diese Köpfe sind für den Körper zu klein geraten; danach ist die Person etwa 7,6 Köpfe hoch.
const HEAD_SIZE := {"f170": 1.06, "sf003": 1.06, "sf004": 1.07, "m108": 1.03}
## Oberkante der Hände im Körperbild
const HAND_TOP := {"m": 0.831, "f": 0.7965}
## Was jemand am Kopf oder am Gürtel trägt, sieht man nur von nahem.
const GEAR_RANGE := 22.0

## Farben dieser Person, siehe worker.gdshader. "helmet" färbt den Helm, "body" und "head" wählen
## Teile aus parts/. Dazu, was sie unverwechselbar macht: "gloves", "soil", "girth", "beard",
## "stance" (Vorlage, Neigung zur Seite, Kopf gesenkt), "habit" (siehe WorkerStance), "mood" (siehe WorkerFace)
## und "gear" (siehe _add_gear). "hat": &"muetze", &"kappe" oder &"ohne" statt des Helms, in "hat_color".
## Fürs Gesicht "hair" (Farbe), "age", "freckles", für die Kleidung "bulk", "worn", "plaid". Leer = die Spielfigur.
var outfit := {}
## Das Auge gleitet beim Auf- und Absteigen nach. Steckt es dabei noch zu tief oder zu weit hinten, weicht der Körper so
## weit nach unten und hinten aus, sonst sieht man kurz in den eigenen Kragen.
var eye_lag := Vector3.ZERO

## Bewegt Figuren sparsam, denn jede kostet je Bild rund 0,3 ms: Außerhalb des Bilds ruhen sie, weiter weg als
## CALM Meter bekommen sie jedes zweite, dritte und sechste Bild eine neue Haltung. Ohne Fenster sieht niemand hin,
## aber die Tests prüfen Hände und Füße.
static var thrifty := DisplayServer.get_name() != "headless"
const CALM := [12.0, 25.0, 60.0]
var _every := 1
var _owed := 0.0
var _turn := randi() % 6

var _player: AnimationPlayer
var _style: WalkStyle
## Wo die Figur im letzten Bild war und wohin sie gerade geht, vom Körper aus (siehe Legs.way).
var _was := Vector3.INF
var _way := Vector2(0, 1)
## So lange (s) geht oder läuft sie schon.
var _going := 0.0
var _momentum := Momentum.new()
var _rig: WorkerRig
var _agree := 0.0
var _model: Node3D
var _heading := 0.0
## Hält Packungen seitlich statt Kisten am Griff.
var hugs := false
## Langsamer als WALKS_FROM setzt er einzelne Schritte, statt im Gehen über den Boden zu rutschen.
var steps_in_place := false
const WALKS_FROM := 0.55
var _carry_hands: Array[PalmRest] = []
var _free: Array[bool] = [false, false]
## Lehnt sich gegen das Gewicht zurück (rad) und geht unter der Last in die Knie (0 bis 1).
var strain := 0.0
## Bückt sich nach etwas am Boden (0 bis 1).
var stoop := 0.0
## Hände über dem Kopf, und wie lange noch gejubelt wird.
var _cheer_hands: Array[Node3D] = []
var _cheer := 0.0
var _greet := 0.0
## Sitzt so: Hüfte im Raum der Figur (INF = steht), Füße, Neigung nach vorn.
var _hip := Vector3.INF
var _feet: Array[Node3D] = []
var _lean := 0.0
var _tip := 0.0
## Kaffeepause: beide Hände um den Becher, alle paar Sekunden ein Schluck.
var has_break := false
const SIP_EVERY := 8.0
const SIP_TIME := 2.4
var _cup: Node3D
var _cup_hands: Array[Node3D] = []
var _sip := randf() * SIP_EVERY
## Körper und Helm, an denen man Ausrüstung und Rang sieht.
var _hollow_looks: Array[ShaderMaterial] = []
var _hollow := false
var _body_look: ShaderMaterial
var _helmet_look: ShaderMaterial
## Beim Personal: der Kopf und der Helm darauf; null, wenn es Mütze, Kappe oder nichts trägt.
var _head_look: ShaderMaterial
var _helmet: MeshInstance3D
## Netze mit Ruhepose, je Teil einmal für alle.
## Wo an der Weste von m107 die Bändel sitzen, in der Ruhepose des Netzes.
const TIES := AABB(Vector3(-0.072, -0.212, 1.137), Vector3(0.119, 0.057, 0.053))

static var _posed := {}


func _ready() -> void:
	_build()
	for side: float in [-1.0, 1.0]:
		var hand := PalmRest.new()
		hand.transform = Transform3D(Basis(Vector3(0, 0, side), Vector3(side, 0, 0), Vector3(0, -1, 0)) * Basis(), Vector3(side * 0.29, 1.03, -0.46))
		add_child(hand)
		_carry_hands.append(hand)
		var high := Node3D.new()
		add_child(high)
		_cheer_hands.append(high)
	add_to_group("avatars")


## Figur, Kopf und Kleidung nach outfit.
func _build() -> void:
	var body: String = outfit.get("body", "m107")
	var woman := body.begins_with("f")
	_model = (load(FOLDER + ("woman.scn" if woman else "worker.fbx")) as PackedScene).instantiate()
	_model.rotation.y = PI
	add_child(_model)
	if outfit.is_empty():
		var mesh: MeshInstance3D = _model.find_children("*", "MeshInstance3D", true, false)[0]
		if not _posed.has("whole"):
			var whole := ArrayMesh.new()
			for part: String in ["body", "head", "helmet"]:
				_add_posed(whole, _part_mesh("m107", part), AABB(), 0.0, INF, part == "body" and _fits("m107"))
			_posed["whole"] = whole
		mesh.mesh = _posed["whole"]
		mesh.skin = _part_mesh("m107", "body").get_meta("skin")
		for i in 3:
			mesh.set_surface_override_material(i, _material("m107", ["body", "head", "helmet"][i]))
		_body_look = mesh.get_surface_override_material(0)
		_head_look = mesh.get_surface_override_material(1)
		_hollow_looks = [_body_look, _head_look]
		_helmet_look = mesh.get_surface_override_material(2)
		_helmet_look.set_shader_parameter("shell", true)
		# Der Körper reicht mit IK weit über die Ruhepose hinaus.
		mesh.extra_cull_margin = 1.0
	else:
		for old: Node in _model.find_children("*", "MeshInstance3D", true, false):
			old.free()
		_wear(body, "body", body)
		_wear(outfit.head, "head", outfit.head)
		_hollow_looks = [_body_look, _head_look]
		_wear("f101" if woman else "m107", "helmet", "m107")
		if outfit.has("hat"):
			(_model.get_node("Skeleton3D").get_child(-1) as MeshInstance3D).hide()
			if outfit.hat != &"ohne":
				_add_gear(outfit.hat)
		else:
			_helmet = _model.get_node("Skeleton3D").get_child(-1)
	_player = _model.find_children("*", "AnimationPlayer", true, false)[0]
	_player.add_animation_library("worker", load(FOLDER + "worker_animations.res"))
	_rig = WorkerRig.new()
	_model.get_node("Skeleton3D").add_child(_rig)
	if not outfit.is_empty():
		_rig.smaller = 0.068 if woman else 0.0
		if not outfit.get("own_skin", false):
			_rig.head_size = HEAD_SIZE.get(outfit.get("head", ""), 1.0)
		# Die Spielfigur steht so, wie man sie steuert.
		if not _own:
			_rig.stance = WorkerStance.new()
			_rig.stance.name = outfit.get("habit", &"")
		_rig.face = WorkerFace.new(_model.get_node("Skeleton3D"))
		_rig.face.mood.merge(outfit.get("mood", {}), true)
	for item: StringName in outfit.get("gear", []):
		_add_gear(item)
	# Feste Figuren mit einer Frisur aus Strähnen, sonst macht das _restyle und equip.
	if not _own and outfit.has("hairdo"):
		for low: bool in [false, true]:
			if HairStyles.has_part(outfit.hairdo, low) and (low or outfit.get("hat", &"") == &"ohne"):
				var half := &"haar_unten" if low else &"haar_oben"
				_add_gear(half, {"hat": half, "hairdo": outfit.hairdo, "hair": outfit.hair})
		if outfit.hairdo in HairStyles.ON_SCALP:
			_head_look.set_shader_parameter("colors", load(FOLDER + outfit.head + "_head_scalp.jpg"))
			_head_look.set_shader_parameter("on_scalp", true)
			# Das gemalte Haar der festen Figuren entfällt, sonst hängt es als Fransen auf der Stirn.
			_head_look.set_shader_parameter("hairline", 0.0)
			_head_look.set_shader_parameter("cropped", 0.0)
			_head_look.set_shader_parameter("hair_line", HairStyles.hairline_row(outfit.head, outfit.hairdo))
	_style = WalkStyle.new(outfit, _own)
	_player.play("worker/idle")
	# Nicht alle atmen im selben Takt.
	_player.seek(randf() * _player.current_animation_length)


## Hängt ein Stück Ausrüstung an seinen Knochen. Gebaut wird in Metern in der Ruhepose:
## x zur linken Hand, y nach oben, z nach vorn.
## Farben stehen in look, sonst gilt outfit.
func _add_gear(item: StringName, look := outfit) -> BoneAttachment3D:
	var skeleton: Skeleton3D = _model.get_node("Skeleton3D")
	var geo := Geo.new()
	var dark := Geo.material(Color(0.05, 0.055, 0.06), 0.6)
	var bone := "Bip01 Head"
	var woman: bool = (outfit.get("body", "m107") as String).begins_with("f")
	var place := Transform3D.IDENTITY
	var lower := _lower(outfit)
	var shape: Array[TriangleMesh] = []
	var on_skin := func(from: Vector3, way: Vector3) -> Vector3:
		if shape.is_empty():
			shape.append(_head_shape(outfit))
		return _on_skin(shape[0], from + lower, way) - lower
	match item:
		&"gehoerschutz":
			var shell := Geo.material(Color(0.8, 0.07, 0.05), 0.4)
			# Kapseln auf den Ohren, Bügel in den Helm gesteckt
			for side: float in [-1.0, 1.0]:
				geo.rod(dark, 0.004, Vector3(side * 0.106, 1.69, -0.012), Vector3(side * 0.112, 1.728, -0.008), 8)
				geo.cylinder(dark, 0.036, 0.022, Vector3(side * 0.088, 1.668, -0.012), Vector3(0, 0, 90 + side * 5), -1.0, 20)
				geo.cylinder(shell, 0.034, 0.024, Vector3(side * 0.108, 1.668, -0.012), Vector3(0, 0, 90 + side * 5), 0.026 if side < 0.0 else 0.034, 20)
		&"muetze":
			# Strickmütze mit Umschlag
			var wool := Geo.material(look.get("hat_color", look.helmet), 0.95)
			geo.sphere(wool, 0.1, Vector3(0, 1.745, 0.0), Vector3(0.91, 0.95, 1.1), 28)
			geo.sphere(wool, 0.1, Vector3(0, 1.738, 0.003), Vector3(0.945, 0.3, 1.135), 28)
		&"kappe":
			var cotton := Geo.material(look.get("hat_color", look.helmet), 0.9)
			geo.sphere(cotton, 0.1, Vector3(0, 1.735, 0.0), Vector3(0.91, 0.92, 1.1), 28)
			geo.box(cotton, Vector3(0.145, 0.006, 0.085), Vector3(0, 1.734, 0.13), Vector3(12, 0, 0), 0.003)
			geo.sphere(cotton, 0.007, Vector3(0, 1.828, 0.0))
		&"schiebermuetze":
			# Flache alte Tweedmütze: nach vorn gezogen, Schirm fast verdeckt
			var tweed := _tweed(look.get("hat_color", look.helmet))
			var seam := Geo.material(Color(look.get("hat_color", look.helmet) * 0.45, 1.0), 1.0)
			geo.sphere(tweed, 0.1, Vector3(0, 1.733, -0.004), Vector3(0.87, 0.27, 1.07), 32)
			geo.sphere(tweed, 0.1, Vector3(0, 1.745, 0.006), Vector3(0.905, 0.38, 1.13), 40)
			for i in 6:
				# Nähte von der Mitte zum Rand
				var line: Array[Vector3] = []
				for part in 9:
					var out := Vector3(cos(i * TAU / 6.0 + 0.5), 0, sin(i * TAU / 6.0 + 0.5)) * sin(part / 8.0 * PI / 2) + Vector3.UP * cos(part / 8.0 * PI / 2)
					line.append(Vector3(0, 1.745, 0.006) + out * Vector3(0.0907, 0.0383, 0.1132))
				geo.hose(seam, 0.0007, line, 2)
			geo.cylinder(tweed, 0.077, 0.006, Vector3(0, 1.727, 0.098), Vector3(15, 0, 0), -1.0, 40)
			# Alt und eingefallen: hinten und an einer Seite eingedrückt, vorn auf den Schirm gezogen
			geo.dent(Vector3(0.03, 1.79, -0.035), 0.075, Vector3(0, -0.017, 0))
			geo.dent(Vector3(-0.04, 1.787, 0.03), 0.05, Vector3(0, -0.009, 0))
			geo.dent(Vector3(0, 1.757, 0.115), 0.05, Vector3(0, -0.006, 0.008))
		&"armbanduhr":
			# Über dem Bund des Ärmels, Zifferblatt auf dem Handrücken
			bone = "Bip01 R Hand"
			var steel := Geo.material(Color(0.62, 0.63, 0.65), 0.3, 0.9)
			var middle := skeleton.get_bone_global_rest(skeleton.find_bone(bone)).origin
			var along := (middle - skeleton.get_bone_global_rest(skeleton.find_bone("Bip01 R Forearm")).origin).normalized()
			var up := (Vector3.UP - along * along.y).normalized()
			var across := along.cross(up)
			middle += along * 0.012
			for i in 20:
				var from := up.rotated(along, i * TAU / 20.0)
				var to := up.rotated(along, (i + 1) * TAU / 20.0)
				for shift: float in [-0.005, 0.0, 0.005]:
					geo.rod(dark, 0.0035, middle + along * shift + across * from.dot(across) * 0.034 + up * from.dot(up) * 0.027,
							middle + along * shift + across * to.dot(across) * 0.034 + up * to.dot(up) * 0.027, 6)
			geo.rod(steel, 0.018, middle + up * 0.024, middle + up * 0.036, 24)
			geo.rod(Geo.material(Color(0.93, 0.92, 0.86), 0.3), 0.0152, middle + up * 0.03, middle + up * 0.0366, 24)
			geo.rod(dark, 0.0011, middle + up * 0.037, middle + up * 0.037 + along * 0.011, 4)
			geo.rod(dark, 0.0013, middle + up * 0.037, middle + up * 0.037 + across * 0.008, 4)
		&"brille":
			# Schutzbrille: Rahmen rund um jedes Glas, Nasensteg, Bügel bis hinter das Ohr
			var glass := Geo.material(Color(0.75, 0.82, 0.85, 0.13), 0.04)
			glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			glass.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
			for side: float in [-1.0, 1.0]:
				var rim: Array[Vector3] = []
				for corner: Vector2 in [Vector2(0.010, 1.697), Vector2(0.016, 1.706), Vector2(0.050, 1.707), Vector2(0.063, 1.699),
						Vector2(0.061, 1.676), Vector2(0.050, 1.663), Vector2(0.024, 1.663), Vector2(0.012, 1.676)]:
					# Das Glas folgt der Stirn: außen liegt es weiter hinten.
					rim.append(Vector3(side * corner.x, corner.y, 0.147 - 6.4 * corner.x * corner.x))
				for i in rim.size():
					geo.rod(dark, 0.0017, rim[i], rim[(i + 1) % rim.size()], 6)
				geo.box(glass, Vector3(0.048, 0.04, 0.001), Vector3(side * 0.037, 1.685, 0.1385), Vector3(0, side * 25, 0))
				geo.rod(dark, 0.0019, rim[3], Vector3(side * 0.081, 1.692, 0.085), 6)
				geo.rod(dark, 0.0019, Vector3(side * 0.081, 1.692, 0.085), Vector3(side * 0.085, 1.684, -0.01), 6)
			geo.rod(dark, 0.0018, Vector3(-0.010, 1.697, 0.1465), Vector3(0.010, 1.697, 0.1465), 6)
		&"scanner":
			bone = "Bip01 Pelvis"
			geo.box(dark, Vector3(0.05, 0.1, 0.07), Vector3(-0.205, 0.94, 0.0), Vector3(0, 0, 4), 0.012)
			geo.box(Geo.material(Color(0.0, 0.4, 0.42), 0.4), Vector3(0.04, 0.045, 0.09), Vector3(-0.208, 1.0, 0.005), Vector3(-12, 0, 4), 0.012)
		&"ausweis":
			bone = "Bip01 Spine2"
			geo.box(Geo.material(Color(0.93, 0.93, 0.9), 0.4), Vector3(0.054, 0.082, 0.003), Vector3(0.095, 1.27, 0.142), Vector3(-8, 14, 0), 0.001)
			geo.box(Geo.material(Color(0.05, 0.2, 0.5), 0.5), Vector3(0.054, 0.02, 0.004), Vector3(0.095, 1.3, 0.1385), Vector3(-8, 14, 0))
			geo.box(dark, Vector3(0.02, 0.024, 0.004), Vector3(0.083, 1.268, 0.146), Vector3(-8, 14, 0))
		&"namensschild":
			bone = "Bip01 Spine2"
			place = Transform3D(Basis.from_euler(Vector3(-0.1, 0.28, 0)), Vector3(0.092, 1.365, 0.158))
			geo.box(Geo.material(Color(0.78, 0.79, 0.8), 0.35, 0.6), Vector3(0.07, 0.022, 0.003), Vector3.ZERO, Vector3.ZERO, 0.001)
		&"schnauzbart":
			# Dicht und weich: dunkler Grund, darüber feine Strähnen, die sich nach außen legen und unten ausfransen
			var tint: Color = look.get("hair", Color(0.4, 0.4, 0.4))
			var base := Geo.material(Color(Color(tint.r, tint.g, tint.b) * 0.55, 1.0), 0.95)
			for side: float in [-1.0, 1.0]:
				for i in 5:
					var x := 0.003 + i * 0.0042
					geo.sphere(base, 0.0065, Vector3(side * x, 1.6245 - 0.00025 * i * i, 0.1395 - 13.0 * x * x), Vector3(0.9, 0.95 - 0.06 * i, 0.75), 8)
				for i in 90:
					var out := i / 89.0
					for layer in 3:
						# Goldener Schnitt statt Zufall: ungleichmäßig, aber jedes Mal gleich
						var odd := fposmod(i * 0.618 + layer * 0.37, 1.0)
						var x := lerpf(0.0004, 0.028, out) + 0.0012 * (fposmod(odd * 7.3, 1.0) - 0.5)
						var shade := Color(tint.r, tint.g, tint.b) * (0.62 + 0.13 * floorf(odd * 5.0))
						var hair := Geo.material(Color(shade, 1.0), 0.9)
						var root := Vector3(side * x * 0.85, 1.6315 - 0.0085 * out * out - layer * 0.0035, 0.1425 - 13.0 * x * x)
						var knee := root + Vector3(side * (0.001 + 0.003 * out), -0.006, 0.0022 - 0.0004 * layer)
						var tip := knee + Vector3(side * (0.001 + 0.004 * out + 0.002 * (odd - 0.5)), -0.003 - 0.0065 * odd - 0.003 * sin(out * 3.0) + layer * 0.0015, -0.0012 - 0.002 * out)
						geo.rod(hair, 0.0006, root, knee, 4)
						geo.rod(hair, 0.0004, knee, tip, 3)
		&"klemmbrett":
			# Klemmt unter dem linken Arm
			bone = "Bip01 Spine1"
			var lean := Vector3(8, 82, 0)
			geo.box(Geo.textured("wood", Color(0.5, 0.33, 0.2), 3.0), Vector3(0.23, 0.32, 0.005), Vector3(0.236, 1.2, 0.03), lean, 0.002)
			geo.box(Geo.material(Color(0.93, 0.92, 0.87), 0.95), Vector3(0.21, 0.28, 0.004), Vector3(0.241, 1.19, 0.031), lean)
			geo.box(Geo.material(Color(0.6, 0.62, 0.65), 0.35, 0.8), Vector3(0.1, 0.028, 0.012), Vector3(0.241, 1.345, 0.052), lean, 0.003)
		&"schluessel":
			# Großer Bund am Gürtel, viel mehr Schlüssel, als die Halle Türen hat
			bone = "Bip01 Pelvis"
			var steel := Geo.material(Color(0.62, 0.63, 0.65), 0.3, 0.9)
			var brass := Geo.material(Color(0.72, 0.52, 0.2), 0.35, 0.9)
			geo.box(dark, Vector3(0.012, 0.05, 0.02), Vector3(-0.212, 0.925, 0.06), Vector3(0, -25, 0), 0.003)
			geo.ring(steel, 0.026, 0.0022, Vector3(-0.222, 0.885, 0.064), Vector3(0, 0, 80))
			for i in 7:
				var swing := (i - 3) * 0.2
				var tip := Vector3(-0.225, 0.865, 0.064) + Vector3(-0.004 * (i % 3), -cos(swing), sin(swing)) * Vector3(1, 0.062, 0.062)
				geo.rod(steel if i % 2 else brass, 0.0024, Vector3(-0.225, 0.867, 0.064 + swing * 0.02), tip, 5)
				geo.box(steel if i % 2 else brass, Vector3(0.0025, 0.016, 0.018), Vector3(-0.225, 0.865, 0.064).lerp(tip, 0.25), Vector3(rad_to_deg(-swing), 0, 0))
				geo.box(steel if i % 2 else brass, Vector3(0.0025, 0.012, 0.009), tip + Vector3(0, 0.006, 0.004), Vector3(rad_to_deg(-swing), 0, 0))
		&"becher":
			# In der linken Hand, gebaut in ihrem Raum: x die Finger, y zum Daumen, z aus der Handfläche
			bone = "Bip01 L Hand"
			var china := Geo.material(look.get("cup", Color(0.85, 0.83, 0.76)), 0.3)
			geo.cylinder(china, 0.038, 0.1, Vector3(0.085, 0.01, 0.052), Vector3.ZERO, 0.041, 20)
			geo.cylinder(Geo.material(Color(0.09, 0.04, 0.015), 0.25), 0.036, 0.002, Vector3(0.085, 0.0605, 0.052))
			geo.ring(china, 0.026, 0.0055, Vector3(0.125, 0.01, 0.06), Vector3(90, 0, 0))
			var hand := skeleton.get_bone_global_rest(skeleton.find_bone(bone)).origin
			var index := skeleton.get_bone_global_rest(skeleton.find_bone("Bip01 L Finger1")).origin
			var little := skeleton.get_bone_global_rest(skeleton.find_bone("Bip01 L Finger4")).origin
			var along := ((index + little) / 2 - hand).normalized()
			var up := index - little
			up = (up - along * up.dot(along)).normalized()
			place = Transform3D(Basis(along, up, along.cross(up)), hand)
		&"oberlippenbart":
			# Kurz gestutzt: feine Härchen dicht an der Haut
			var tint: Color = look.get("hair", Color(0.1, 0.05, 0.03))
			var skin := _head_shape(outfit)
			var dice := RandomNumberGenerator.new()
			dice.seed = 9
			for side: float in [-1.0, 1.0]:
				for i in 620:
					# Zu den Enden schmaler und tiefer, am Rand lichter und feiner, so gibt es keine Kante.
					var out := dice.randf()
					var high := clampf(dice.randfn(0.0, 0.45), -1.0, 1.0)
					var x := 0.0325 * out
					var root := _on_skin(skin, Vector3(side * x, 1.6335 - 0.0115 * out * out + high * lerpf(0.0062, 0.0026, out), 0.3), Vector3.FORWARD)
					var tip := root + Vector3(side * (0.0008 + 0.003 * out + dice.randfn(0.0, 0.0007)), -dice.randf_range(0.003, 0.0055), 0)
					tip = _on_skin(skin, Vector3(tip.x, tip.y, 0.3), Vector3.FORWARD) + Vector3(0, 0, dice.randf_range(0.0004, 0.0018))
					var hair := Geo.material(Color(Color(tint.r, tint.g, tint.b) * (0.6 + 0.3 * dice.randi_range(0, 3)), 1.0), 0.9)
					geo.rod(hair, lerpf(0.00042, 0.00022, maxf(out, absf(high))), root, tip, 3)
		&"ohrstecker":
			geo.sphere(Geo.material(Color(0.9, 0.91, 0.93), 0.25, 0.5), 0.0032, _on_skin(_head_shape(outfit), Vector3(0.3, 1.648, 0.004), Vector3.LEFT) - Vector3(0.0015, 0, 0), Vector3.ONE, 12)
		&"zigarette":
			# Zwischen Zeige- und Mittelfinger, quer zur Hand: Filter zur Handfläche, Glut zum Handrücken. Die Glut ist die letzte Fläche.
			bone = "Bip01 R Finger11"
			geo.rod(Geo.material(Color(0.75, 0.42, 0.15), 0.8), 0.0039, Vector3(0, 0, -0.022), Vector3(0, 0, 0.0), 8)
			geo.rod(Geo.material(Color(0.93, 0.92, 0.89), 0.8), 0.0038, Vector3.ZERO, Vector3(0, 0, 0.055), 8)
			var ember: StandardMaterial3D = Geo.material(Color(0.9, 0.22, 0.04), 0.9, 0.0, 1.4).duplicate()
			geo.rod(ember, 0.0036, Vector3(0, 0, 0.055), EMBER, 8)
			var hand := skeleton.get_bone_global_rest(skeleton.find_bone("Bip01 R Hand")).origin
			var index := skeleton.get_bone_global_rest(skeleton.find_bone(bone)).origin
			var middle := skeleton.get_bone_global_rest(skeleton.find_bone("Bip01 R Finger21")).origin
			var along := (index - hand).normalized()
			var up := index - middle
			up = (up - along * up.dot(along)).normalized()
			place = Transform3D(Basis(along, up, along.cross(up)), (index + middle) / 2 + along * 0.012)
		&"haar_oben", &"haar_unten":
			pass # wächst unten in _grow_hair()
		_ when WearParts.BONES.has(item):
			bone = WearParts.BONES[item]
			WearParts.build(item, geo, look.get("hat_color", Color.WHITE), on_skin, _ear(lower) if item == &"einzelhoerer" else Vector3.ZERO,
					Vector3(1.0 if woman else 0.0, outfit.get("girth", 0.0), outfit.get("bulk", 0.0)))
		_:
			push_error("Unbekannte Ausrüstung: %s" % item)
			return null
	var holder := BoneAttachment3D.new()
	holder.name = item
	holder.bone_name = bone
	skeleton.add_child(holder)
	var piece := MeshInstance3D.new() if item in HAIR else geo.instance(holder, "Gear")
	if item in HAIR:
		piece.name = "Gear"
		holder.add_child(piece)
		_grow_hair(piece, look, item == &"haar_unten")
	var shift := lower if woman and bone == "Bip01 Head" else Vector3(0, -0.06, 0) if woman and WearParts.BONES.has(item) else Vector3.ZERO
	# Der kleine Kopf ist schmaler: Bügel stünden sonst ab.
	if woman and _own and item in [&"brille", &"sonnenbrille", &"sternbrille"]:
		place.basis = Basis.from_scale(Vector3(0.92, 1, 1))
	piece.transform = skeleton.get_bone_global_rest(skeleton.find_bone(bone)).affine_inverse() * place.translated(shift)
	if item == &"namensschild":
		Geo.sign_text(piece, "BJÖRN", Vector3(0, 0, 0.0022), 0.012)
	# Was statt des Helms auf dem Kopf sitzt, bleibt auch von weitem.
	if item != look.get("hat", &""):
		piece.visibility_range_end = GEAR_RANGE
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return holder


## Wo im Bild des Kopfes die Stirn liegt.
static var _foreheads := {}


func _forehead() -> Vector2:
	var key: String = outfit.head + outfit.body[0]
	if not _foreheads.has(key):
		_foreheads[key] = _find_forehead()
	return _foreheads[key]


func _find_forehead() -> Vector2:
	var mesh := _part_mesh(outfit.head, "head")
	var from := Vector3(0.02, -0.3, 1.722) + (Vector3(0, 0.064, -0.073) if outfit.body[0] == "f" else Vector3.ZERO)
	var hit := mesh.generate_triangle_mesh().intersect_ray(from, Vector3(0, 1000, 0))
	if hit.is_empty():
		return Vector2(0.5, 0.5)
	var arrays := mesh.surface_get_arrays(0)
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var spots: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var a := corners[hit.face_index * 3]
	var b := corners[hit.face_index * 3 + 1]
	var c := corners[hit.face_index * 3 + 2]
	var share := Geometry3D.get_triangle_barycentric_coords(hit.position, points[a], points[b], points[c])
	return spots[a] * share.x + spots[b] * share.y + spots[c] * share.z


## Wo der Hörer im rechten Ohr sitzt. Verschobene Ohren nehmen ihn mit.
func _ear(lower: Vector3) -> Vector3:
	var head: String = outfit.get("head", "m107")
	var at: Vector3 = WearParts.EARS.get(head, WearParts.EARS["m107"])
	var shape: Dictionary = outfit.get("shape", {})
	return at + HeadShape.ear_push(_part_mesh(head, "head"), Vector3(at.x, -(at.z + lower.z), at.y + lower.y), shape)


## Eine Frisur kostet bis zu 0,2 s je Hälfte. Gleiche Frisuren teilen sich ein Netz, neue entstehen nebenher.
const HAIR: Array[StringName] = [&"haar_oben", &"haar_unten"]
const MOST_HAIR := 40
static var _hair := {}
static var _comb := Mutex.new()
## Frisuren sofort fertig statt ein paar Bilder später: für den Spiegel am Spind und Tests.
var hair_at_once := not thrifty


## Beim Wechsel bleibt alles, wie es ist, bis Kopf und Frisur nebenher fertig sind, siehe wear().
var keeps_hair := false
var _awaited := {}
var _combing := false


func _grow_hair(piece: MeshInstance3D, look: Dictionary, low: bool) -> void:
	var key := _hair_key(outfit, look, low)
	if _hair.has(key):
		piece.mesh = _hair[key]
		return
	var whom := piece.get_instance_id()
	_make_hair(outfit, look, low, hair_at_once, func() -> void:
		if is_instance_id_valid(whom):
			(instance_from_id(whom) as MeshInstance3D).mesh = _hair[key])


static func _hair_key(person: Dictionary, look: Dictionary, low: bool) -> Array:
	return [look.hairdo, look.hair, low, person.get("head", "m107"), _lower(person), person.get("cut", 0.0),
			(person.get("shape", {}) as Dictionary).duplicate()]


## done kommt im Haupt-Thread, wenn das Netz in _hair liegt.
static func _make_hair(person: Dictionary, look: Dictionary, low: bool, at_once: bool, done: Callable) -> void:
	var key := _hair_key(person, look, low)
	var geo := Geo.new()
	var build := _hair_job(geo, look.hairdo, look.hair, low, person.get("head", "m107"), _head_shape(person), _lower(person))
	if at_once:
		build.call()
		_put_hair(geo.mesh(), key)
		done.call()
		return
	var task := [0]
	task[0] = WorkerThreadPool.add_task(func() -> void:
		build.call()
		(func() -> void:
			WorkerThreadPool.wait_for_task_completion(task[0])
			_put_hair(await geo.mesh_bit_by_bit(), key)
			done.call()).call_deferred())


static func _hair_missing(fresh: Dictionary) -> bool:
	return fresh.has("hairdo") and [false, true].any(func(low: bool) -> bool:
		return HairStyles.has_part(fresh.hairdo, low) and not _hair.has(_hair_key(fresh, fresh, low)))


## Bereitet Kopf, Bilder und Frisur von fresh nebenher vor und zieht dann an, was inzwischen gewählt ist. Bis dahin bleibt
## die Figur, wie sie ist. Im Thread wird nur gerechnet und geladen, Netze und Zwischenspeicher gehören dem Haupt-Thread.
func _build_ahead(fresh: Dictionary) -> void:
	if not _head_missing(fresh):
		_comb_ahead(fresh)
		return
	var whom := get_instance_id()
	var shape: Dictionary = fresh.shape.duplicate()
	var key := _head_key(fresh)
	var needed := files(fresh)
	var shown: Array = HeadShape.own(_arrays_of(_posed_head(fresh))) if shape else []
	var lods: Dictionary = _posed_head(fresh).get_meta("lods", {}) if shape else {}
	var bare: Array = HeadShape.own(_arrays_of(_rest_head(fresh))) if shape else []
	var done := {}
	var task := [0]
	task[0] = WorkerThreadPool.add_task(func() -> void:
		done.files = needed.map(func(file: String) -> Resource: return load(file))
		if shape:
			HeadShape.form(shown, shape)
			HeadShape.form(bare, shape)
			done.skin = _solid(bare)
		(func() -> void:
			WorkerThreadPool.wait_for_task_completion(task[0])
			_hold(fresh.head, done.files)
			if shape:
				var mesh := ArrayMesh.new()
				HeadShape.add_to(mesh, shown, lods)
				_keep_head(key, mesh, done.skin)
			if is_instance_id_valid(whom):
				(instance_from_id(whom) as Avatar)._comb_ahead(fresh)).call_deferred())


## Kämmt die fehlenden Hälften von fresh nebenher und zieht dann an, was inzwischen gewählt ist.
func _comb_ahead(fresh: Dictionary) -> void:
	var halves := [false, true].filter(func(low: bool) -> bool:
		return HairStyles.has_part(fresh.hairdo, low) and not _hair.has(_hair_key(fresh, fresh, low)))
	var left := [halves.size()]
	if halves.is_empty():
		_combing = false
		if _awaited:
			wear(_awaited)
		return
	var whom := get_instance_id()
	for low: bool in halves:
		_make_hair(fresh, fresh, low, false, func() -> void:
			left[0] -= 1
			if left[0] > 0 or not is_instance_id_valid(whom):
				return
			var figure: Avatar = instance_from_id(whom)
			figure._combing = false
			if figure._awaited:
				figure.wear(figure._awaited))


## Die Frauen sind kleiner, ihr Kopf sitzt tiefer und weiter hinten. Gebaut wird immer für den großen Kopf.
static func _lower(person: Dictionary) -> Vector3:
	return Vector3(0, -0.073, -0.064) if (person.get("body", "m107") as String).begins_with("f") else Vector3.ZERO


static func _put_hair(mesh: ArrayMesh, key: Array) -> void:
	if _hair.size() >= MOST_HAIR:
		_hair.clear()
	_hair[key] = mesh


## Ohne Bezug auf die Figur, denn sie kann verschwinden, bevor die Frisur fertig ist.
static func _hair_job(geo: Geo, style: StringName, tint: Color, low: bool, head: String, shape: TriangleMesh, lower: Vector3) -> Callable:
	return func() -> void:
		_comb.lock()
		HairStyles.build(style, geo, tint, func(from: Vector3, way: Vector3) -> Vector3:
			return _on_skin(shape, from + lower, way) - lower, low, head)
		_comb.unlock()


## Beim Laden: alle Netze, aus denen diese Leute bestehen, und die Schädel zum Rasieren. Sonst stockt das Bild,
## wenn mitten im Spiel jemand anfängt oder sich am Spind umzieht.
static func warm_up(looks: Array) -> void:
	for look: Dictionary in looks:
		var person := Avatar.new()
		person.outfit = look
		person._posed_part(look.body, "body")
		person._posed_part("f101" if look.body.begins_with("f") else "m107", "helmet")
		person.free()
	for small: bool in Looks.HEADS:
		for head: String in Looks.HEADS[small]:
			for cut: float in [0.0, Looks.TAILS.get(head, 0.0)]:
				_arrays_of(_posed_head({"head": head, "cut": cut}))
				_arrays_of(_rest_head({"head": head, "cut": cut}))
			for body: String in ["f101"] if small else ["m107", "f101"]:
				var person := Avatar.new()
				person.outfit = {"head": head, "body": body}
				person._forehead()
				person.free()
			if head not in Looks.FULL_HAIR:
				HeadShape.round_ahead(_arrays_of(_rest_head({"head": head, "cut": Looks.TAILS.get(head, 0.0)})))


## Der Kopf in der Ruhepose, um etwas genau auf die Haut zu setzen.
static func _head_shape(person: Dictionary) -> TriangleMesh:
	if person.get("shape", {}):
		return _shaped(person)[1]
	if person.get("cut", 0.0) > 0.0:
		return _rest_head(person).generate_triangle_mesh()
	return _part_mesh(person.get("head", "m107"), "head").generate_triangle_mesh()


## Köpfe mit eigener Form: [Netz zum Zeigen, Haut zum Aufsetzen]. Gleiche Köpfe teilen sich beides, denn Formen kostet 25 ms.
const MOST_HEADS := 12
static var _formed := {}
## Rechenlisten der Netze in Ruhepose. Aus dem Netz selbst zu lesen hieße, auf die Grafikkarte zu warten.
static var _lists := {}
## Was ein Kopf an Dateien braucht, für die zuletzt gezeigten Köpfe. Sonst lüde jeder Wechsel die Bilder neu.
const MOST_HELD := 3
static var _held := {}


static func _head_key(person: Dictionary) -> Array:
	return [person.get("head", "m107"), person.get("cut", 0.0), (person.get("shape", {}) as Dictionary).duplicate()]


static func _shaped(person: Dictionary) -> Array:
	var key := _head_key(person)
	if not _formed.has(key):
		var skin := HeadShape.own(_arrays_of(_rest_head(person)))
		HeadShape.form(skin, person.shape)
		var shown := HeadShape.own(_arrays_of(_posed_head(person)))
		HeadShape.form(shown, person.shape)
		var mesh := ArrayMesh.new()
		HeadShape.add_to(mesh, shown, _posed_head(person).get_meta("lods", {}))
		_keep_head(key, mesh, _solid(skin))
	return _formed[key]


static func _keep_head(key: Array, mesh: ArrayMesh, skin: TriangleMesh) -> void:
	if _formed.size() >= MOST_HEADS:
		_formed.clear()
	_formed[key] = [mesh, skin]


static func _head_missing(fresh: Dictionary) -> bool:
	return fresh.has("head") and (not _held.has(fresh.head) or fresh.shape and not _formed.has(_head_key(fresh)))


static func _hold(head: String, resources: Array) -> void:
	_held.erase(head)
	_held[head] = resources
	if _held.size() > MOST_HELD:
		_held.erase(_held.keys()[0])


static func _solid(arrays: Array) -> TriangleMesh:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var faces := PackedVector3Array()
	for corner in (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array):
		faces.append(points[corner])
	var solid := TriangleMesh.new()
	solid.create_from_faces(faces)
	return solid


static func _arrays_of(mesh: ArrayMesh) -> Array:
	if not _lists.has(mesh):
		_lists[mesh] = mesh.surface_get_arrays(0)
	return _lists[mesh]


## Das gezeigte Netz des Kopfs vor der eigenen Form.
static func _posed_head(person: Dictionary) -> ArrayMesh:
	var head: String = person.get("head", "m107")
	var cut: float = person.get("cut", 0.0)
	var key := head + "head" + ("cut" if cut > 0.0 else "")
	if not _posed.has(key):
		_posed[key] = _with_rest_pose(_part_mesh(head, "head"), AABB(), cut, _raise(head))
	return _posed[key]


## Derselbe Kopf ohne den Latz am Hals.
static func _rest_head(person: Dictionary) -> ArrayMesh:
	var head: String = person.get("head", "m107")
	var cut: float = person.get("cut", 0.0)
	var key := head + "rest" + ("cut" if cut > 0.0 else "")
	if not _posed.has(key):
		_posed[key] = _with_rest_pose(_part_mesh(head, "head"), AABB(), cut)
	return _posed[key]


## Wo ein Strahl von from aus die Haut trifft, in den Achsen von _add_gear.
static func _on_skin(shape: TriangleMesh, from: Vector3, way: Vector3) -> Vector3:
	# Das Netz liegt: y zeigt nach hinten, z nach oben. Die Richtung ist absichtlich lang: Mit einer kurzen übersieht Godot
	# die kleinen Dreiecke des feinen Kopfs, der Strahl trifft dann erst den Hinterkopf.
	var far := Vector3(way.x, -way.z, way.y) * 1000.0
	var hit := shape.intersect_ray(Vector3(from.x, -from.z, from.y), far)
	if hit.is_empty():
		# Genau zwischen zwei Dreiecken durch: eine Spur daneben noch einmal.
		hit = shape.intersect_ray(Vector3(from.x + 0.0007, -from.z + 0.0005, from.y + 0.0009), far)
	if hit.is_empty():
		return from + way * 0.16
	var at: Vector3 = hit.position
	return Vector3(at.x, at.z, -at.y)


## Eigene Sachen: Jacke, Hose und Straßenschuhe statt Weste, Helm und Sicherheitsschuhen.
const HOME_JACKET := Color(0.13, 0.17, 0.25)
const HOME_CLOTH := Color(0.2, 0.21, 0.24)
const HOME_SHOES := Color(0.75, 0.75, 0.72)
## Farben von Weste und Arbeitshose aus dem Bild der Figur, für den Spind.
const WORK_VEST := Color(1.0, 0.35, 0.02)
const WORK_CLOTH := Color(0.07, 0.09, 0.13)
var _works := true
var _gear := [0, 0, 1]
## Nummer als Mitspieler, siehe mark_player().
var _mark := -1


## Was am Spind gewählt ist, siehe Wardrobe.shown(): Platz -> Teil. Teile am Körper wechseln sofort, Farben setzt equip().
var _worn := {}
## Spielfigur mit eigenem Gesicht, siehe Looks.
var _own := false
var _worn_gear: Array[BoneAttachment3D] = []
## Haare zum Anhängen: Frisur und Schnurrbart.
var _hair_gear: Array[BoneAttachment3D] = []


func wear(look: Dictionary) -> void:
	var fresh := Looks.outfit(look.get("look", {}))
	_awaited = {}
	if keeps_hair and fresh != outfit and (_head_missing(fresh) or _hair_missing(fresh)):
		# Wer schnell weiterblättert, bekommt nur das Letzte: Es läuft immer nur ein Aufbau.
		_awaited = look.duplicate(true)
		if not _combing:
			_combing = true
			_build_ahead(fresh)
		return
	_worn = look.get("worn", {})
	for holder in _worn_gear:
		holder.free()
	_worn_gear.clear()
	if fresh != outfit:
		_restyle(fresh)
	for slot: StringName in _worn:
		var part: Dictionary = Wearables.LIST[_worn[slot]]
		if part.has("gear"):
			var tint: Color = part.get("color", Color.WHITE)
			_worn_gear.append(_add_gear(part.gear, {"hat": part.gear if slot == &"kopf" else &"", "hat_color": tint, "helmet": tint}))
	equip.callv(_gear)


## Anderes Gesicht oder anderer Körper: Die Figur wird neu gebaut, die Haltung kommt mit dem nächsten update().
func _restyle(fresh: Dictionary) -> void:
	outfit = fresh
	_own = not fresh.is_empty()
	remove_child(_model)
	_model.free()
	_hollow = false
	_build()
	_hair_gear.clear()
	if _own:
		for low: bool in [false, true]:
			if HairStyles.has_part(outfit.hairdo, low):
				var half := &"haar_unten" if low else &"haar_oben"
				_hair_gear.append(_add_gear(half, {"hat": half, "hairdo": outfit.hairdo, "hair": outfit.hair}))
		if outfit.moustache == 2:
			_hair_gear.append(_add_gear(&"schnauzbart"))
	if _mark >= 0:
		mark_player(_mark)


func _on_helmet() -> bool:
	return _worn.has(&"kopf") and Wearables.LIST[_worn[&"kopf"]].has("on_helmet")


## Farbe des getragenen Teils an diesem Platz, sonst otherwise.
func _worn_color(slot: StringName, otherwise: Color) -> Color:
	return Wearables.LIST[_worn[slot]].color if _worn.has(slot) else otherwise


func dress(for_work: bool) -> void:
	if for_work != _works:
		_works = for_work
		equip.callv(_gear)


## Die Sachen dieser Person für den Spind, in denselben Farben wie am Körper, siehe Clothes.
func clothes(for_work: bool) -> Dictionary:
	if not for_work:
		var jacket: Color = outfit.get("jacket", HOME_JACKET)
		return {"work": false, "top": jacket, "sweater": outfit.get("jacket", HOME_CLOTH), "trousers": outfit.get("trousers", outfit.get("jacket", HOME_CLOTH)),
				"shoes": HOME_SHOES, "sole": Color(0.88, 0.88, 0.86), "bag": Color(0.2, 0.25, 0.16)}
	var shoes := Color(0.045, 0.045, 0.05)
	for step: Array in SHOES:
		if _gear[0] >= step[0]:
			shoes = step[1]
	var look := PlayerLook.of(_mark) if _mark >= 0 else {}
	shoes = _worn_color(&"schuhe", shoes)
	var hat: Color = Color(1.0, 0.68, 0.12) if _gear[2] >= GOLD_HELMET else outfit.get("helmet", Color(0.92, 0.75, 0.1))
	return {"work": true, "top": look.get("vest", _worn_color(&"weste", WORK_VEST)), "trousers": WORK_CLOTH, "shoes": shoes,
			"sole": GLOW_SOLE if _gear[0] >= GLOW_FROM else Color(0.1, 0.1, 0.1), "hat": look.get("helmet", hat)}


## Zeigt die Ausbauten an der Spielfigur: Schuhe, Tragegurt und ab Lagerstufe 10 den goldenen Helm.
func equip(shoes: int, harness: int, level: int) -> void:
	_gear = [shoes, harness, level]
	_body_look.set_shader_parameter("vest", Color(0, 0, 0, 0) if _works else outfit.get("jacket", HOME_JACKET))
	_body_look.set_shader_parameter("plain", not _works)
	_body_look.set_shader_parameter("cloth", outfit.get("cloth", Color(0, 0, 0, 0)) if _works and _own else Color(0, 0, 0, 0) if _works else outfit.get("jacket", HOME_CLOTH))
	_body_look.set_shader_parameter("legs", Color(0, 0, 0, 0) if _works else outfit.get("trousers", Color(0, 0, 0, 0)))
	# Was am Helm sitzt, hängt mit ihm im Spind.
	for holder in _worn_gear:
		holder.visible = _works or not _on_helmet() or holder.bone_name != "Bip01 Head" or holder.name == &"einzelhoerer"
		if holder.name == &"einzelhoerer" and (outfit.get("hairdo", &"") == &"bob" or _worn.has(&"kopf") and Wearables.LIST[_worn[&"kopf"]].has("ears")):
			holder.visible = false
	var off: bool = not _works or not _on_helmet() and (_worn.has(&"kopf") or outfit.get("bare", false))
	_helmet_look.set_shader_parameter("stowed", off)
	_head_look.set_shader_parameter("airy", off)
	for holder in _hair_gear:
		if holder.name == &"haar_oben":
			holder.visible = off and not (_worn.has(&"kopf") and Wearables.LIST[_worn[&"kopf"]].has("covers"))
	if outfit.is_empty() or _own:
		var hat: Dictionary = Wearables.LIST[_worn[&"kopf"]] if _worn.has(&"kopf") else {}
		_head_look.set_shader_parameter("pressed", hat.has("covers"))
		_head_look.set_shader_parameter("press", hat.get("press", 0.02))
		# Manche Köpfe tragen den Schatten des Helms im Bild; ohne Helm nehmen sie das Bild ohne ihn (tools/helmet_shadow.py).
		var head: String = outfit.get("head", "m107")
		var on_scalp: bool = outfit.get("hairdo", &"") in HairStyles.ON_SCALP
		if on_scalp or head in BARE:
			_head_look.set_shader_parameter("colors", load(FOLDER + head + ("_head_scalp.jpg" if on_scalp else "_head_bare.jpg" if off else "_head_color.jpg")))
			_head_look.set_shader_parameter("on_scalp", on_scalp)
			_head_look.set_shader_parameter("hair_line", HairStyles.hairline_row(head, outfit.get("hairdo", &"")))
		_body_look.set_shader_parameter("gloves", _worn_color(&"haende", GLOVES))
		_body_look.set_shader_parameter("glove_kind", 0 if not _worn.has(&"haende") else 2 if Wearables.LIST[_worn[&"haende"]].has("metal") else 1)
	_body_look.set_shader_parameter("shoes_gold", _worn.has(&"schuhe") and Wearables.LIST[_worn[&"schuhe"]].has("metal"))
	_body_look.set_shader_parameter("vest_gold", _works and _worn.has(&"weste") and Wearables.LIST[_worn[&"weste"]].has("metal"))
	if _works:
		_body_look.set_shader_parameter("vest", _worn_color(&"weste", Color(0, 0, 0, 0)))
	if not _works:
		shoes = 0
		harness = 0
	var color := Color(0, 0, 0, 0) if _works else HOME_SHOES
	for step: Array in SHOES:
		if shoes >= step[0]:
			color = step[1]
	if _works:
		color = _worn_color(&"schuhe", color)
	_body_look.set_shader_parameter("shoes", color)
	_body_look.set_shader_parameter("sole", GLOW_SOLE if shoes >= GLOW_FROM else Color(0.88, 0.88, 0.86))
	_body_look.set_shader_parameter("sole_glow", 1.6 if shoes >= GLOW_FROM else 0.0)
	_body_look.set_shader_parameter("harness", harness)
	_helmet_look.set_shader_parameter("vest", outfit.helmet if _own and outfit.helmet.a > 0.0 else Color(1.0, 0.68, 0.12) if level >= GOLD_HELMET else Color(0, 0, 0, 0))
	_helmet_look.set_shader_parameter("rough", 0.18 if level >= GOLD_HELMET else 0.35)


## Wo die Hände an der Ware liegen, im Raum der Figur: [links, rechts] wie aus HoldPose.hands, {} = freie Hand.
func hold(rests: Array[Dictionary]) -> void:
	for i in 2:
		_free[i] = rests[i].is_empty()
		if rests[i]:
			_carry_hands[i].transform = rests[i].at
			_carry_hands[i].bend = rests[i].bend


func _hold_cup() -> void:
	if not _cup:
		var geo := Geo.new()
		var tint: Color = [Color(0.93, 0.93, 0.9), Color(0.8, 0.12, 0.08), Color(0.08, 0.25, 0.6), Color(0.95, 0.65, 0.05)].pick_random()
		geo.cylinder(Wear.lacquer(tint, 0.0, {"level": 0.0}), 0.034, 0.09, Vector3.ZERO, Vector3.ZERO, 0.04, 16)
		geo.cylinder(Geo.material(Color(0.12, 0.05, 0.02), 0.3), 0.034, 0.002, Vector3(0, 0.0455, 0))
		_cup = geo.instance(self)
		for i in 2:
			var hand := Node3D.new()
			add_child(hand)
			_cup_hands.append(hand)
	_sip = fmod(_sip + get_process_delta_time(), SIP_EVERY)
	var up := sin(clampf(_sip / SIP_TIME, 0.0, 1.0) * PI)
	up = smoothstep(0.0, 0.8, up)
	var at := Vector3(0, 1.16, -0.33).lerp(Vector3(0, 1.545, -0.2), up)
	_cup.transform = Transform3D(Basis(Vector3.RIGHT, 0.75 * up), at)
	_cup.show()
	for i in 2:
		_cup_hands[i].position = at + Vector3(-0.045 + 0.09 * i, 0, 0.01)
	_rig.hands = _cup_hands


## Nickt zweimal kurz.
func agree() -> void:
	_agree = NOD_TIME


func is_agreeing() -> bool:
	return _agree > 0.0


## Hebt kurz die rechte Hand, wenn sie frei ist.
func greet() -> void:
	_greet = GREET_TIME


func is_greeting() -> bool:
	return _greet > 0.0


## Setzt sich hin und bleibt sitzen. hip im Raum der Figur, feet links und rechts, lean unter 0 heißt zurückgelehnt.
## elbow: Dort liegt der linke Ellbogen auf. tip: So weit kippt das Becken nach vorn, damit es bis an die Lehne passt.
func sit(hip: Vector3, feet: Array[Node3D], lean := 0.0, elbow := Vector3.INF, tip := 0.0) -> void:
	_rig.elbow = elbow
	_hip = hip
	_feet = feet
	_lean = lean
	_tip = tip


## Führt die Zigarette zum Mund.
func draw_smoke(on: bool) -> void:
	if _rig.stance:
		_rig.stance.draws = on


## Reißt kurz die Arme hoch. Wer trägt oder fährt, behält die Hände, wo sie sind.
func cheer() -> void:
	_cheer = CHEER_TIME


## Haltung im Stehen, siehe WorkerStance; &"" lässt die Arme hängen.
func stand(habit: StringName) -> void:
	if _rig.stance:
		_rig.stance.name = habit


## Zeigt mit der rechten Hand dorthin (Ort in der Welt), INF nimmt sie wieder herunter.
func point_at(at: Vector3) -> void:
	if _rig.stance:
		var way := to_local(at) - Vector3(0, 1.4, 0)
		# Das Skelett blickt andersherum als die Figur.
		_rig.stance.point = Vector3(-way.x, way.y, -way.z).normalized() if at.is_finite() else Vector3.INF


## Wippt mit dem Fuß, solange er steht.
func tap(on: bool) -> void:
	if _rig.stance:
		_rig.stance.taps = on


## Hebt das rechte Handgelenk und schaut auf die Uhr.
func check_time(on: bool) -> void:
	if _rig.stance:
		_rig.stance.checks = on


## Was die linke Hand hält, behält sie auch im Gehen oben.
func keep_left_hand_up() -> void:
	_rig.stance.holds = 0


## Bewegt den Mund, etwa für das Team-Meeting.
func talk(on: bool) -> void:
	if _rig.face:
		_rig.face.talking = on


## Rang des Personals, 0 bis 4.
func show_rank(rank: int) -> void:
	for look: ShaderMaterial in [_body_look, _helmet_look]:
		look.set_shader_parameter("rank", rank)


func helmet() -> MeshInstance3D:
	return _helmet


## Nur Personal, in der Pause: Helm samt Gehörschutz und Handschuhe ab oder wieder an. Farben und Rang bleiben, wie sie sind.
func bare(head: bool, hands: bool) -> void:
	_body_look.set_shader_parameter("bare_hands", hands)
	if _helmet == null or _helmet.visible != head:
		return
	_helmet.visible = not head
	# Unter dem Helm ist das Haar angedrückt.
	_head_look.set_shader_parameter("pressed", not head)
	var muffs := _helmet.get_parent().get_node_or_null("gehoerschutz") as Node3D
	if muffs:
		muffs.visible = not head


## Feierabend: bloße Hände, Strickjacke statt Arbeitszeug.
func wear_private(cloth := Color(0.2, 0.21, 0.23)) -> void:
	_body_look.set_shader_parameter("gloves", Color(0, 0, 0, 0))
	_body_look.set_shader_parameter("cloth", cloth)
	_body_look.set_shader_parameter("vest", cloth)


## Macht einen Mitspieler auf einen Blick erkennbar: Farbe an Weste und Helm, Nummer auf Rücken, Brust und Helm.
## Nach jedem equip() erneut aufrufen, das setzt die Helmfarbe zurück.
func mark_player(number: int) -> void:
	_mark = number
	var look := PlayerLook.of(number)
	_body_look.set_shader_parameter("vest", look.vest)
	_body_look.set_shader_parameter("gloves", look.gloves)
	_helmet_look.set_shader_parameter("vest", look.helmet)
	for part: ShaderMaterial in [_body_look, _helmet_look]:
		part.set_shader_parameter("badge", posmod(number, PlayerLook.LOOKS.size()) + 1)
	_body_look.set_shader_parameter("badge_tint", look.ink)
	_helmet_look.set_shader_parameter("badge_tint", look.helmet_ink)


static func _pull_in(arrays: Array, cut: float) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var each := bones.size() / points.size()
	var spot := Vector3(0, cut - 0.008, 1.6)
	var near := 0
	for i in points.size():
		if points[i].y <= cut and points[i].distance_squared_to(spot) < points[near].distance_squared_to(spot):
			near = i
	for i in points.size():
		if points[i].y <= cut:
			continue
		points[i] = spot
		normals[i] = Vector3(0, 1, 0)
		for k in each:
			bones[i * each + k] = bones[near * each + k]
			weights[i * each + k] = weights[near * each + k]
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights


## Dasselbe Netz, jeder Punkt kennt zusätzlich seine Lage in der Ruhepose. without: Dreiecke, die ganz darin liegen, fallen weg.
## cut: Ein Zopf hinter dieser Tiefe wird in den Kopf gezogen (0 = bleibt). Er hat eigene Knochen, darum hier und nicht im Shader.
## tuck: Beim Kopf verschwindet der Brustlatz unter dem Shirt, sonst tritt Haut hindurch (Zuschlag auf die Höhe, INF = nicht).
static func _with_rest_pose(source: Mesh, without := AABB(), cut := 0.0, tuck := INF, fit := false) -> ArrayMesh:
	var result := ArrayMesh.new()
	_add_posed(result, source, without, cut, tuck, fit)
	return result


static func _add_posed(result: ArrayMesh, source: Mesh, without: AABB, cut: float, tuck: float, fit := false) -> void:
	var arrays := source.surface_get_arrays(0)
	if cut > 0.0:
		_pull_in(arrays, cut)
	if tuck < INF:
		var bib: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for k in bib.size():
			bib[k].y += 0.025 * smoothstep(1.482, 1.468, bib[k].z + tuck) * smoothstep(0.02, -0.015, bib[k].y)
		arrays[Mesh.ARRAY_VERTEX] = bib
	arrays[Mesh.ARRAY_CUSTOM0] = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).to_byte_array().to_float32_array()
	# Anliegende Weste aus tools/fit_vests.gd; CUSTOM0 behält die alte Lage, an ihr hängen die Höhen im Shader.
	if fit:
		arrays[Mesh.ARRAY_VERTEX] = source.get_meta("fit")
		arrays[Mesh.ARRAY_NORMAL] = source.get_meta("fit_turn")
		arrays[Mesh.ARRAY_BONES] = source.get_meta("fit_bones")
		arrays[Mesh.ARRAY_WEIGHTS] = source.get_meta("fit_weights")
	# Fernstufen aus tools/refine_people.gd
	var lods: Dictionary = source.get_meta("lods", {}).duplicate()
	if without.has_volume():
		var at_rest: PackedVector3Array = source.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		arrays[Mesh.ARRAY_INDEX] = _outside(at_rest, arrays[Mesh.ARRAY_INDEX], without)
		for error: float in lods:
			lods[error] = _outside(at_rest, lods[error], without)
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods,
			Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	result.set_meta("lods", lods)


## Die Dreiecke, die nicht ganz in diesem Raum liegen.
static func _outside(points: PackedVector3Array, corners: PackedInt32Array, without: AABB) -> PackedInt32Array:
	var kept := PackedInt32Array()
	for at in range(0, corners.size(), 3):
		if not (without.has_point(points[corners[at]]) and without.has_point(points[corners[at + 1]]) and without.has_point(points[corners[at + 2]])):
			kept.append_array(corners.slice(at, at + 3))
	return kept


## Fischgrät mit Noppen, in Metern des Körpers aufgetragen.
static func _tweed(tint: Color) -> StandardMaterial3D:
	const SIZE := 64
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var weave := Image.create_empty(SIZE, SIZE, true, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			var slant := x if x % 32 < 16 else -x
			var light := 0.62 + 0.3 * float(posmod(slant + y, 8) < 4) + dice.randf_range(-0.1, 0.1)
			weave.set_pixel(x, y, Color(light, light * 0.98, light * 0.93))
	weave.generate_mipmaps()
	var result := StandardMaterial3D.new()
	result.albedo_color = tint
	result.albedo_texture = ImageTexture.create_from_image(weave)
	result.roughness = 1.0
	result.uv1_triplanar = true
	result.uv1_scale = Vector3.ONE * 26.0
	return result


## Alle Dateien, die eine Person mit diesem Aussehen braucht, zum Vorladen.
static func files(look: Dictionary) -> Array[String]:
	var woman: bool = look.body.begins_with("f")
	var found: Array[String] = [FOLDER + ("woman.scn" if woman else "worker.fbx"),
		FOLDER + "parts/%s_body.res" % look.body, FOLDER + "parts/%s_head.res" % look.head,
		FOLDER + "parts/%s_helmet.res" % ("f101" if woman else "m107")]
	for part: String in [look.body + "_body", look.head + "_head", "m107_helmet"]:
		found.append(FOLDER + part + "_color.jpg")
		found.append(FOLDER + part + "_normal.jpg")
	# Rasiert, unter einer Mütze und als Glanz hat ein Kopf eigene Bilder.
	if look.get("shape", {}) or look.has("hairdo"):
		for kind: String in ["scalp", "bare", "gloss"]:
			var file: String = FOLDER + look.head + "_head_%s.jpg" % kind
			if ResourceLoader.exists(file):
				found.append(file)
	return found


## So viel tiefer sitzt ein Kopf oder Körper der kleineren Größe; ihre Köpfe heißen f… und sf….
static func _raise(person: String) -> float:
	return 0.0 if person.begins_with("m") else 0.068


## Alle Teile hängen am selben Skelett, darum passt jeder Kopf auf jeden Körper derselben Größe.
## Körper oder Helm in Ruhepose, passend zu outfit.
func _posed_part(person: String, part: String) -> ArrayMesh:
	# Über einem Bauch stünden die Bändel der Weste in der Luft, am Hemd gibt es keine.
	var loose: bool = part == "body" and person == "m107" and (outfit.get("girth", 0.0) > 0.05 or outfit.has("shirt"))
	var fit := part == "body" and _fits(person)
	var key := person + part + ("untied" if loose else "") + ("fit" if fit else "")
	if not _posed.has(key):
		_posed[key] = _with_rest_pose(_part_mesh(person, part), TIES if loose else AABB(), 0.0, INF, fit)
	return _posed[key]


func _wear(person: String, part: String, look: String) -> void:
	var piece := MeshInstance3D.new()
	var source := _part_mesh(person, part)
	if part == "head":
		piece.mesh = _shaped(outfit)[0] if outfit.get("shape", {}) else _posed_head(outfit)
	else:
		piece.mesh = _posed_part(person, part)
	piece.skin = source.get_meta("skin")
	piece.extra_cull_margin = 1.0
	var material := _material(look, part)
	material.set_shader_parameter("raise", _raise(person))
	piece.material_override = material
	if part != "helmet":
		_hollow_looks.append(material)
	if part == "body":
		_body_look = material
	elif part == "helmet":
		_helmet_look = material
	else:
		_head_look = material
	_model.get_node("Skeleton3D").add_child(piece)
	piece.skeleton = NodePath("..")


static func _part_mesh(person: String, part: String) -> Mesh:
	return load(FOLDER + "parts/%s_%s.res" % [person, part])


## Trägt diese Person die anliegende Weste? Trikot und Karohemd bleiben, wie sie sind.
func _fits(person: String) -> bool:
	return not outfit.has("jersey") and not outfit.has("plaid") and _part_mesh(person, "body").has_meta("fit")


func _material(look: String, part: String) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://assets/shaders/worker.gdshader")
	material.set_shader_parameter("colors", load(FOLDER + "%s_%s_color.jpg" % [look, part]))
	material.set_shader_parameter("bumps", load(FOLDER + "%s_%s_normal.jpg" % [look, part]))
	material.set_shader_parameter("rough", {"body": 0.82, "head": 0.55, "helmet": 0.35}[part])
	var body := part == "body"
	material.set_shader_parameter("fabric", body)
	material.set_shader_parameter("face", part == "head")
	material.set_shader_parameter("flush", outfit.get("flush", 0.22))
	material.set_shader_parameter("beard", outfit.get("beard", 0.0) if part == "head" else 0.0)
	if body:
		material.set_shader_parameter("tailored", _fits(outfit.get("body", "m107")))
		material.set_shader_parameter("stains", load("res://assets/textures/floor_stains.jpg"))
		material.set_shader_parameter("wrist", WRIST[look[0]])
		material.set_shader_parameter("bare_skin", HAND_SKIN.get(outfit.get("head", ""), Color(0, 0, 0, 0)) if look != "m107" else Color(0, 0, 0, 0))
		material.set_shader_parameter("hand_top", HAND_TOP[look[0]])
		material.set_shader_parameter("gloves", GLOVES if outfit.is_empty() or _own else outfit.get("gloves", Color(0, 0, 0, 0)))
		material.set_shader_parameter("soil", outfit.get("soil", SOIL))
		material.set_shader_parameter("girth", outfit.get("girth", 0.0))
		for feature: String in ["bulk", "worn"]:
			material.set_shader_parameter(feature, outfit.get(feature, 0.0))
		material.set_shader_parameter("jersey", outfit.get("jersey", 0))
		material.set_shader_parameter("shirt_color", outfit.get("shirt", Color(0, 0, 0, 0)))
		material.set_shader_parameter("muscle", outfit.get("muscle", 0.0))
		material.set_shader_parameter("plaid", outfit.get("plaid", Color(0, 0, 0, 0)))
	elif part == "head":
		material.set_shader_parameter("stains", load("res://assets/textures/floor_stains.jpg"))
		for feature: String in ["age", "freckles", "cropped", "neck"]:
			material.set_shader_parameter(feature, outfit.get(feature, 0.0))
		for feature: String in ["trim", "lip_hair"]:
			material.set_shader_parameter(feature, outfit.get(feature, 0.0))
		material.set_shader_parameter("gloss", load(FOLDER + look + "_head_gloss.jpg"))
		material.set_shader_parameter("skin", SkinTone.shade(look, outfit.get("tone", Vector3.ONE)) if not outfit.has("own_skin") else outfit.get("tone", Vector3.ONE))
		if outfit.has("shaved"):
			material.set_shader_parameter("shaved", true)
			material.set_shader_parameter("under_curls", outfit.get("hairdo", &"") == &"locken")
			material.set_shader_parameter("scalp_at", _forehead())
		material.set_shader_parameter("iris", outfit.get("iris", Color(0, 0, 0, 0)))
		material.set_shader_parameter("hair_tint", outfit.get("hair", Color(0, 0, 0, 0)))
		material.set_shader_parameter("hairline", outfit.get("hairline", HAIRLINE) if outfit.get("hat", &"") == &"ohne" or outfit.has("cropped") else 0.0)
	material.set_shader_parameter("pressed", part == "head" and not outfit.is_empty() and not _own and outfit.get("hat", &"") != &"ohne")
	if outfit.is_empty() or part == "head":
		return material
	material.set_shader_parameter("vest", outfit.helmet if part == "helmet" else outfit.vest)
	material.set_shader_parameter("shell", part == "helmet")
	material.set_shader_parameter("cloth", outfit.cloth)
	material.set_shader_parameter("skin", outfit.skin)
	return material


## look: Blickrichtung relativ zum Körper.
## Geduckt und rutschend, je 0 bis 1.
var leap := Leap.new()
var low := 0.0
var flat := 0.0


## Tablett, mit dem die Hände beschäftigt sind, im Gehen wie im Sitzen.
var at_table: LunchTray


## Wohin sich die Figur bewegt, vom Körper aus, siehe Legs.way.
func _heads(step: float) -> Vector2:
	var moved := global_position - _was if _was.is_finite() else Vector3.ZERO
	_was = global_position
	if moved.length_squared() > 1e-6 and moved.length_squared() < 1.0:
		moved = global_basis.inverse() * moved
		_way = _way.lerp(Vector2(-moved.x, -moved.z).normalized(), 1.0 - exp(-10.0 * step))
	return _way


## Stellt die Beine auf den gewählten Gang ein und gibt zurück, wie viele Doppelschritte je Sekunde es sind. Schneller heißt
## auch: längere Schritte.
func _steps(speed: float, heads: Vector2) -> float:
	var legs := _rig.legs
	var mix := _rig.mix
	var back := signf(speed)
	if heads.y < -0.2:
		# Rückwärts läuft der Schritt rückwärts.
		heads = -heads
		back = -back
	legs.walks = true
	legs.way = heads.normalized() if heads.length() > 0.1 else Vector2(0, 1)
	legs.stands = mix.stands
	legs.shift = mix.shift
	legs.stretch = clampf(sqrt(absf(speed) / (mix.stride * mix.beat)) * _style.length, 0.55, 1.35)
	# Losgelaufen wird mit kurzen, schnellen Schritten.
	legs.stretch *= lerpf(FIRST_STEPS, 1.0, smoothstep(0.0, FIRST_TIME, _going))
	return absf(speed) / (mix.stride * legs.stretch) * back


## Von Gang zu Gang geht es im selben Schritt weiter; aus dem Stand hebt sich zuerst der Fuß, der gerade leer steht.
func _change_clip(clip: String) -> void:
	var before := _player.current_animation
	var at := _player.current_animation_position / _player.current_animation_length if before != "" else 0.0
	var goes_on := before != "" and _player.get_animation(before).has_meta("stands")
	# Von Gang zu Gang blendet schon GaitMix.
	_player.play(clip, EASE_OUT if not _rig.legs.walks else 0.0 if goes_on else EASE)
	if not _rig.legs.walks:
		return
	if not goes_on:
		var free := 1 if _rig.stance and _rig.stance.side() > 0.0 else 0
		at = fposmod((_rig.legs.stands[free] as Vector2).y - 0.04, 1.0)
	# Sofort schreiben, sonst läge ein Bild lang noch der alte Gang unter der neuen Mischung.
	_player.seek(at * _player.current_animation_length, goes_on)


func update(vehicle: Vehicle, speed: float, carrying: bool, look: float, first_person: bool, pitch := 0.0) -> void:
	# Die Spielfigur rechnet im Takt der Physik, das Personal im Takt der Bilder.
	var step := get_physics_process_delta_time() if Engine.is_in_physics_frame() else get_process_delta_time()
	_cheer = maxf(_cheer - step, 0.0)
	_greet = maxf(_greet - step, 0.0)
	_rig.raise = 0.0 if vehicle or carrying else clampf(minf(_greet, GREET_TIME - _greet) / 0.28, 0.0, 1.0)
	var spin := clampf(angle_difference(_heading, rotation.y) / maxf(step, 0.001), -4.0, 4.0)
	_heading = rotation.y
	if vehicle or first_person or _hip.is_finite():
		_momentum.rest()
	else:
		_momentum.follow(global_position, speed, spin, _rig.mix.gear, not carrying and at_table == null, step)
		speed = _momentum.speed
	_rig.legs.carry = _momentum.hips
	_momentum.lean *= 1.0 - flat
	var clip := "worker/idle"
	var pace := 1.0
	_rig.legs.walks = false
	_rig.legs.plants = false
	var heads := _heads(step)
	_rig.hip = Vector3.INF
	_rig.lean = 0.0
	_rig.tip = 0.0
	_rig.feet = []
	_rig.hands = []
	_rig.palms_inward = vehicle == null
	if _cup:
		_cup.hide()
	var led := vehicle as HandJack
	_rig.on_floor = vehicle == null or led != null
	_rig.low = maxf(low, stoop if not first_person else 0.0) if vehicle == null else 0.0
	_rig.flat = flat
	_rig.leap = leap if vehicle == null else null
	_rig.at_ease = vehicle == null and low <= 0.0 and speed < 0.1 and not carrying and not has_break and _cheer <= 0.0 and leap.state == Leap.GROUND
	if vehicle:
		_rig.hands = vehicle.hands
		_rig.feet = vehicle.feet
		_rig.lean = vehicle.lean
		_rig.legs.plants = led != null
		if led and absf(led.steps_pace) > 0.12:
			clip = "worker/walk"
			_rig.mix.single(_player.get_animation(clip))
			# Die Füße gehen dorthin, wohin sich der Körper wirklich bewegt, auch zur Seite.
			pace = _steps(absf(led.steps_pace), heads) * _player.get_animation(clip).length
		if vehicle.hip.is_finite():
			clip = "worker/sit"
			_rig.hip = (vehicle.hip - vehicle.seat).rotated(Vector3.UP, -vehicle.seat_turn)
	elif _hip.is_finite():
		clip = "worker/sit"
		_rig.hip = _hip
		_rig.feet = _feet
		_rig.lean = _lean
		_rig.tip = _tip
		_rig.on_floor = false
	else:
		if carrying:
			_rig.hands = [null if _free[0] else _carry_hands[0], null if _free[1] else _carry_hands[1]] as Array[Node3D]
		elif _cheer > 0.0:
			for i in 2:
				# Die Fäuste pumpen zweimal nach oben.
				_cheer_hands[i].position = Vector3(-0.34 + 0.68 * i, 1.93 + 0.1 * absf(sin(_cheer * 5.0)), -0.12)
			_rig.hands = _cheer_hands
		elif has_break and speed < 0.2:
			_hold_cup()
		_rig.legs.plants = leap.state == Leap.GROUND and flat < 0.5
		if speed > (WALKS_FROM if steps_in_place else 0.2) and flat < 0.5:
			if _going == 0.0 and flat > 0.0:
				# Aus dem Rutschen geht es gleich im Lauf weiter, nicht mit Gehschritten.
				_rig.mix.gear = 1.0
			clip = _rig.mix.choose(speed, _style.gaits, _player, step, _going)
			pace = _steps(speed, heads) * _player.get_animation(clip).length
	if at_table:
		_rig.hands = at_table.hands
	if _player.current_animation != clip:
		_change_clip(clip)
	_going = _going + step if _rig.legs.walks else 0.0
	if not _rig.legs.walks:
		_rig.mix.fade(step, EASE_OUT)
	if _rig.legs.walks:
		_rig.legs.phase = _player.current_animation_position / _player.current_animation_length
		_rig.mix.phase = _rig.legs.phase
	# In der Luft läuft niemand weiter.
	var in_air := vehicle == null and leap.state == Leap.AIR
	_rig.legs.flies = in_air or vehicle == null and flat > 0.0
	_player.speed_scale = pace
	if in_air and _rig.legs.walks:
		# Bis zur Landung kommt der linke Fuß nach vorn, mit ihm geht es gleich weiter.
		_player.speed_scale = maxf(0.98 - _rig.legs.phase, 0.0) * _player.current_animation_length * AIR_STEP
	elif in_air:
		_player.speed_scale = 0.1
	_rig.look = clampf(wrapf(look, -PI, PI), -1.1, 1.1)
	_rig.twist = 0.0
	_rig.nod = clampf(-pitch, -0.35, 0.5) * 0.6
	if _agree > 0.0:
		_agree = maxf(_agree - step, 0.0)
		_rig.nod += 0.5 * absf(sin(_agree / NOD_TIME * TAU))
	if vehicle:
		# Gas, Bremse und Kurven spürt man im Sitz stärker als das Fahrzeug selbst.
		# Auf dem Fahrrad neigt sich der Fahrer schon mit dem Rad.
		_rig.sway = (Vector2(-vehicle.body.rotation.x, -vehicle.body.rotation.z) * 2.5).limit_length(0.2) if vehicle.has_fork else Vector2.ZERO
		if vehicle.seat_turn != 0.0:
			# Quer sitzend: Der Kopf geht zur Fahrtrichtung, die Schultern ein Stück mit.
			if absf(vehicle.speed) > 0.15 and not first_person:
				_rig.look = 1.1 * signf(vehicle.speed)
			_rig.twist = _rig.look * 0.3
		elif vehicle.speed < -0.15 and not first_person and vehicle.has_fork and led == null:
			# Schulterblick nach hinten
			_rig.look = -1.1
			_rig.twist = -0.55
	else:
		if not first_person:
			# Wer sich dreht, schaut zuerst hin, dann kommen die Schultern, zuletzt Becken und Füße.
			_rig.look = clampf(_rig.look + spin * LEADS.x, -1.1, 1.1)
			_rig.twist = spin * LEADS.y
		_rig.sway = Vector2(0.018 * speed, 0.0) if first_person else _momentum.lean
		# Der Blick bleibt vorn, auch wenn sich der Rumpf neigt.
		_rig.nod -= _momentum.lean.x * 0.4
		var stance: Vector3 = outfit.get("stance", Vector3.ZERO)
		_rig.sway += Vector2(stance.x, stance.y)
		_rig.nod += stance.z
		if carrying:
			_rig.sway.x -= strain
	if first_person:
		_rig.sway = _rig.sway.limit_length(FIRST_SWAY)
	_rig.hide_head = first_person
	# Am Steuer sitzen Kragen und Rücken fast in der Kamera.
	var hollow := first_person and vehicle != null
	if hollow != _hollow:
		_hollow = hollow
		for part in _hollow_looks:
			part.set_shader_parameter("hollow", hollow)
	# Ohne Rumpf hingen die Riemen frei in der Luft, und in einem Sitz mit Lehne ist hinten kein Platz: Dann bleibt es abgelegt.
	var back := not hollow and not (vehicle is Forklift or vehicle is LongJack or vehicle is Scrubber)
	for holder in _worn_gear:
		if holder.bone_name == "Bip01 Spine2" and holder.visible != back:
			holder.visible = back
	# Innen sitzt die Kamera in den Augen, also etwas vor dem Hals.
	# Beim Blick nach unten rückt der Körper zurück, sonst sieht man in den Kragen.
	_model.position.z = 0.13 + 0.2 * maxf(0.0, -pitch) if first_person else 0.0
	# Quer sitzend steht der Kragen seitlich vom Blick, und die Hände müssen bis an Kurbel und Hebel reichen.
	if first_person and vehicle and vehicle.seat_turn != 0.0:
		_model.position.z = ASIDE.x + ASIDE.y * maxf(0.0, -pitch) * absf(sin(look))
	# Mit Packungen im Arm bleibt er näher dran, sonst reichen die Hände nicht hin.
	if first_person and hugs and carrying:
		_model.position.z = HUG.x + HUG.y * maxf(0.0, -pitch)
	# Lehnt sich das Auge zurück, geht der Körper halb mit; weiter reichen die Arme nicht.
	if first_person and vehicle:
		_model.position.z += maxf(0.0, -vehicle.eye_reach) / 2.0
	# Beim Ziehen dreht sich der Blick ohne den Körper: Er bleibt hinter dem Auge, sonst sieht man in den Kragen.
	var behind := _model.position.z
	_model.position.x = behind * sin(look) if first_person and led else 0.0
	if first_person and led:
		_model.position.z = behind * cos(look)
	_model.position.y = eye_lag.y if first_person else 0.0
	_model.position.z += eye_lag.z if first_person else 0.0
	_model.position += global_basis.inverse() * _momentum.offset()
	if thrifty and not outfit.is_empty():
		_take_turn(step)


## Wie oft diese Figur eine neue Haltung braucht: 1 = jedes Bild, 0 = gar nicht.
func _wanted_every() -> int:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return 1
	var at := camera.global_transform.affine_inverse() * (global_position + Vector3.UP)
	var away := at.length()
	if away < 4.0:
		return 1
	# Der Rand lässt Platz für den Körper und für Waren in den Händen.
	var high := -at.z * tan(deg_to_rad(camera.fov / 2.0)) + 2.0
	if camera.projection == Camera3D.PROJECTION_PERSPECTIVE and (at.z > 2.0 or absf(at.y) > high \
			or absf(at.x) > high * get_viewport().get_visible_rect().size.aspect() + 2.0):
		return 0
	return 1 if away < CALM[0] else 2 if away < CALM[1] else 3 if away < CALM[2] else 6


func _take_turn(step: float) -> void:
	var every := _wanted_every()
	var skeleton: Skeleton3D = _rig.get_parent()
	if (every == 1) != (_every == 1):
		_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE if every == 1 else AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_IDLE if every == 1 else Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	# Kommt sie gerade ins Bild, stimmt die Haltung sofort.
	var enters := _every == 0 and every > 0
	_every = every
	if every == 1:
		return
	_owed = minf(_owed + step, 0.5)
	_turn += 1
	if enters or every > 0 and _turn % every == 0:
		_player.advance(_owed)
		skeleton.advance(_owed)
		_owed = 0.0
