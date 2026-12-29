class_name PalletNoises
extends Node3D
## Wie Paletten klingen: geschoben, aufgenommen, abgesetzt, gerammt. Leer schabt Holz, voll ist alles schwer und dumpf.
## Wie voll sie ist, liest jede Funktion selbst an der Palette ab. Tempo überall in m/s.

## Schneller als das wird das Schieben nicht lauter.
const FULL_PACE := 1.6
## Ab so viel Füllung klingen Heben und Absetzen schwer.
const LADEN := 0.35
## Beide Enden der Tempoleiter für Stöße: kaum hörbar, am lautesten.
const TOUCH := 0.15
const CRASH := 4.0

var _pallet: Pallet
var _scrape: SoundMix.Loop
var _drag: SoundMix.Loop
var _wanted := 0.0
var _pace := 0.0
var _told := 0


## Die Palette rutscht über den Boden. In jedem Physikschritt rufen, solange sie rutscht; danach klingt es von selbst aus.
static func push(pallet: Pallet, speed: float) -> void:
	if absf(speed) < 0.03:
		return
	var noises := pallet.get_node_or_null(^"PalletNoises") as PalletNoises
	if noises == null:
		noises = PalletNoises.new()
		noises.name = "PalletNoises"
		noises._pallet = pallet
		pallet.add_child(noises)
	noises._wanted = clampf(absf(speed) / FULL_PACE, 0.0, 1.0)
	noises._told = Engine.get_physics_frames()


## Die Gabel fährt unter die Bretter: einmal, sobald die Spitze eintaucht.
static func enter(pallet: Pallet, at: Vector3, speed: float) -> void:
	Noises.play(pallet, &"fork_enter", at, lerpf(-10.0, 0.0, _force(speed)), lerpf(0.9, 1.1, _force(speed)))


## Gabelspitze oder Gabelrücken stößt an die Palette.
static func bump(pallet: Pallet, at: Vector3, speed: float) -> void:
	if absf(speed) >= TOUCH:
		Noises.play(pallet, &"fork_bump", at, lerpf(-14.0, 2.0, _force(speed)), lerpf(1.08, 0.88, fill(pallet)))


## Die Palette löst sich vom Boden.
static func lift(pallet: Pallet) -> void:
	Noises.play(pallet, &"pallet_up_full" if fill(pallet) > LADEN else &"pallet_up", pallet.global_position)


## Die Palette setzt auf; 0,2 ist sanft, ab 1 kracht es.
static func set_down(pallet: Pallet, speed := 0.3) -> void:
	Noises.play(pallet, &"pallet_down_full" if fill(pallet) > LADEN else &"pallet_down", pallet.global_position,
			lerpf(-9.0, 0.0, clampf(speed, 0.0, 1.0)))


## Rempler: Die Palette trifft etwas oder wird gerammt. Bei hartem Stoß rücken auch die Kisten.
static func ram(pallet: Pallet, at: Vector3, speed: float) -> void:
	if absf(speed) < TOUCH:
		return
	Noises.play(pallet, &"pallet_ram", at, lerpf(-14.0, 2.0, _force(speed)), lerpf(1.1, 0.85, fill(pallet)))
	if fill(pallet) > 0.0 and absf(speed) > 1.0:
		Noises.play(pallet, &"rattle_hit", at + Vector3.UP * 0.6, lerpf(-10.0, 0.0, _force(speed)), 0.9)


## 0 = leer, 1 = voll
static func fill(pallet: Pallet) -> float:
	return clampf(float(pallet.crates.size()) / Pallet.MAX_CRATES, 0.0, 1.0)


static func _force(speed: float) -> float:
	return clampf(inverse_lerp(TOUCH, CRASH, absf(speed)), 0.0, 1.0)


func _ready() -> void:
	_scrape = Noises.loop(self, &"pallet_scrape")
	_drag = Noises.loop(self, &"pallet_drag")


func _physics_process(delta: float) -> void:
	if Engine.get_physics_frames() - _told > 2:
		_wanted = 0.0
	# Losreißen geht schnell, Ausklingen etwas weicher.
	_pace = move_toward(_pace, _wanted, delta * (9.0 if _wanted > _pace else 6.0))
	if _pace == 0.0 and _wanted == 0.0:
		queue_free()
		return
	var full := fill(_pallet)
	var loud := pow(_pace, 0.7)
	_scrape.pitch_scale = lerpf(0.8, 1.12, _pace)
	_drag.pitch_scale = lerpf(0.78, 1.05, _pace)
	Noises.set_level(_scrape, loud * sqrt(1.0 - minf(full * 1.4, 0.92)))
	Noises.set_level(_drag, loud * sqrt(minf(full * 1.4, 1.0)))
