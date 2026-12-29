class_name Charger
extends Node3D
## Ladegerät an der Wand (Wand bei z = 0, es schaut nach +Z) mit Kabel, Halter für den Stecker und Leuchte.
## Der Ursprung liegt auf dem Boden. Spieler, Personal und Mitspieler gehen dieselben Schritte: next_step nennt den nächsten,
## step_at den Ort dafür, do_step führt ihn aus.

const HIGH := 1.18

var cable: PowerCable
## Hier hängt der Stecker, wenn er frei ist.
var holder := Node3D.new()
## Gerät, in dem der Stecker steckt.
var port: ChargePort
var _outlet := Node3D.new()
var _lamp := Geo.material(Color(0.9, 0.92, 0.95), 0.35, 0.0, 1.0).duplicate() as StandardMaterial3D
var _time := 0.0


func _ready() -> void:
	_build()
	_outlet.position = Vector3(-0.09, HIGH - 0.27, 0.12)
	_outlet.basis = Basis(Vector3.RIGHT, PI / 2)
	add_child(_outlet)
	# Der Stecker steckt schräg von oben im Halter, das Kabel hängt nach vorn unten heraus.
	holder.position = Vector3(0.3, HIGH - 0.02, 0.1)
	holder.basis = Basis(Vector3.RIGHT, deg_to_rad(62.0))
	add_child(holder)
	cable = PowerCable.new(_outlet, Balance.CABLE)
	cable.grip = holder
	cable.floor_y = global_position.y
	add_child(cable)
	BatteryPlug.male(cable.plug)
	cable.landed.connect(func(force: float) -> void:
		Noises.play(self, &"drop_box", cable.tip(), minf(force * 2.0 - 16.0, -6.0), 1.7))


func _build() -> void:
	var dark := Geo.material(Color(0.13, 0.14, 0.16), 0.5)
	var grey := Geo.material(Color(0.42, 0.44, 0.47), 0.45, 0.3)
	var yellow := Geo.material(Color(1.0, 0.64, 0.02), 0.45)
	var geo := Geo.new()
	geo.box(grey, Vector3(0.34, 0.5, 0.02), Vector3(0, HIGH, 0.01), Vector3.ZERO, 0.004)
	geo.box(dark, Vector3(0.3, 0.46, 0.17), Vector3(0, HIGH, 0.1), Vector3.ZERO, 0.022)
	geo.box(yellow, Vector3(0.302, 0.07, 0.172), Vector3(0, HIGH + 0.12, 0.1), Vector3.ZERO, 0.02)
	geo.box(_lamp, Vector3(0.2, 0.018, 0.008), Vector3(0, HIGH + 0.05, 0.186), Vector3.ZERO, 0.004)
	for i in 6:
		geo.box(Geo.material(Color(0.03, 0.03, 0.03), 0.9), Vector3(0.2, 0.007, 0.004), Vector3(0, HIGH - 0.06 - i * 0.018, 0.1855))
	# Verschraubung am Kabelaustritt
	geo.cylinder(grey, 0.02, 0.05, Vector3(-0.09, HIGH - 0.25, 0.12), Vector3.ZERO, -1.0, 12)
	# Halter: Platte und Köcher, aus dem der Stecker schaut
	geo.box(grey, Vector3(0.1, 0.16, 0.012), Vector3(0.3, HIGH, 0.006), Vector3.ZERO, 0.003)
	geo.rod(grey, 0.012, Vector3(0.3, HIGH - 0.02, 0.0), Vector3(0.3, HIGH - 0.02, 0.085))
	geo.box(dark, Vector3(0.112, 0.074, 0.045), Vector3(0.3, HIGH - 0.012, 0.095), Vector3(62, 0, 0), 0.008)
	geo.instance(self, "Box")


func charging() -> bool:
	return port != null


## Der nächste Handgriff am Gerät: abends (charge) bis zum Laden, morgens bis zum Losfahren; &"" = fertig.
## open Haube auf, pull Buchse vom Gerät abziehen, take Ladestecker nehmen, mate verbinden; part trennen, hang Ladestecker
## aufhängen, lift Buchse aufheben, connect ins Gerät stecken, shut Haube zu.
func next_step(at: ChargePort, charge: bool, hand: Node3D) -> StringName:
	if charge:
		if at.link == ChargePort.Link.CHARGE:
			return &""
		if not at.open:
			return &"open"
		if at.link == ChargePort.Link.DRIVE:
			return &"pull"
		return &"mate" if cable.grip == hand else &"take"
	if at.link == ChargePort.Link.CHARGE:
		return &"part"
	if at.charger == null and cable.grip == hand:
		return &"hang"
	if at.link == ChargePort.Link.LOOSE:
		return &"connect" if at.lead.grip == hand else &"lift"
	return &"shut" if at.open else &""


## Wo die Hand für diesen Schritt hinmuss, bei Steckern in deren Lage.
func step_at(step: StringName, at: ChargePort) -> Transform3D:
	match step:
		&"open", &"shut":
			return at.lid.global_transform.translated_local(Vector3(0, -0.4, -0.12))
		&"pull", &"lift":
			return at.lead.plug.global_transform
		&"take", &"part":
			return cable.plug.global_transform
		&"mate":
			# Beide Stecker treffen sich in der Ablage, auch wenn die Buchse gerade herunterhängt.
			return at.cradle.global_transform * at.mate.transform
		&"hang":
			return holder.global_transform
		_:
			return at.seat.global_transform


## Falsch, wenn es gerade nicht geht (die Haube schwingt noch).
func do_step(step: StringName, at: ChargePort, hand: Node3D) -> bool:
	match step:
		&"open", &"shut":
			return at.set_open(step == &"open")
		&"pull", &"lift":
			return at.pull(hand)
		&"take":
			at.let_go()
			take(hand)
		&"part":
			take(hand)
		&"mate":
			return plug_in(at)
		&"hang":
			hang_up()
		&"connect":
			return at.connect_drive()
		_:
			return false
	return true


## Ladestecker in die Hand, vom Halter, von der Buchse oder vom Boden.
func take(hand: Node3D) -> void:
	if port:
		Noises.play(self, &"cubicle_bolt", cable.tip(), -7.0, 0.7)
	_free_port()
	cable.firm = false
	cable.grip = hand


## Verbindet mit der Buchse, wenn sie nicht mehr im Gerät steckt.
func plug_in(into: ChargePort) -> bool:
	if not into.is_open() or into.link != ChargePort.Link.LOOSE:
		return false
	_free_port()
	port = into
	into.set_charger(self)
	cable.firm = true
	cable.grip = into.mate
	Noises.play(self, &"cubicle_bolt", into.mate.global_position, -4.0, 0.9)
	return true


func hang_up() -> void:
	_free_port()
	cable.firm = true
	cable.grip = holder
	Noises.play(self, &"hanger", holder.global_position, -12.0, 1.1)


func drop() -> void:
	_free_port()
	cable.grip = null


func _free_port() -> void:
	if port:
		port.set_charger(null)
	port = null


## Grün und langsam atmend, solange es lädt, sonst ein ruhiges Weiß.
func _process(delta: float) -> void:
	_time += delta
	var color := Color(0.25, 0.95, 0.4) if port else Color(0.9, 0.92, 0.95)
	_lamp.albedo_color = color
	_lamp.emission = color
	_lamp.emission_energy_multiplier = 2.2 + 1.2 * sin(_time * 2.4) if port else 0.5
