class_name Noises
extends RefCounted
## Geräusche der Welt, aus Dateien in assets/sounds. Kurze gibt es in Varianten (crate_1.wav, crate_2.wav …; lange als .ogg),
## Schleifen als eine Datei (motor.ogg). Austauschen heißt: Datei ersetzen; eine Variante mehr: die nächste Nummer dazulegen.
## Alle Dateien sind gleich laut eingepegelt, das Verhältnis zueinander steht nur in den beiden Tabellen hier,
## was Entfernung und Wände davon übrig lassen in SoundMix.
## Woher sie stammen: assets/sounds/HERKUNFT.md, gebaut mit tools/make_sounds.py.

const FOLDER := "res://assets/sounds/"
## volume: Lautstärke in dB. reach: so viele Meter weit zu hören. pitch und sway: zufällige Spanne
## je Abspielen, in Halbtönen und dB. Kein Griff klingt genau wie der vorige.
## echo: Hallanteil von 0 bis 1 aus der Ferne, siehe ECHO_FROM. Nur für Lautes; ohne Angabe bleibt es immer trocken.
const SHOTS := {
	&"crate": {"volume": -4.0, "reach": 25.0, "pitch": 1.0, "sway": 1.5},
	&"crate_put": {"volume": -2.0, "reach": 28.0, "pitch": 0.9, "sway": 1.5},
	&"crate_wood": {"volume": -1.0, "reach": 28.0, "pitch": 0.9, "sway": 1.5},
	&"wood": {"volume": 0.0, "reach": 35.0, "pitch": 0.8, "sway": 1.0},
	&"pallet_up": {"volume": -4.0, "reach": 30.0, "pitch": 0.8, "sway": 1.0},
	&"pallet_down": {"volume": 2.0, "reach": 55.0, "pitch": 0.7, "sway": 1.0, "echo": 0.8},
	&"pallet_rack": {"volume": 1.0, "reach": 50.0, "pitch": 0.6, "sway": 1.0, "echo": 0.7},
	&"step": {"volume": -15.0, "reach": 14.0, "pitch": 1.0, "sway": 2.0},
	&"step_out": {"volume": -14.0, "reach": 14.0, "pitch": 1.0, "sway": 2.0},
	&"joint": {"volume": -9.0, "reach": 22.0, "pitch": 1.2, "sway": 2.0},
	&"brake": {"volume": -9.0, "reach": 18.0, "pitch": 0.5, "sway": 1.0},
	# WC, Umkleide, Rampe und der alte Chef
	&"tiller_grab": {"volume": -17.0, "reach": 10.0, "pitch": 1.0, "sway": 1.0},
	&"tiller_up": {"volume": -13.0, "reach": 14.0, "pitch": 0.8, "sway": 1.0},
	&"tj_stop": {"volume": -11.0, "reach": 24.0, "pitch": 0.6, "sway": 1.0},
	&"jump": {"volume": -14.0, "reach": 14.0, "pitch": 0.8, "sway": 1.0},
	&"land": {"volume": -7.0, "reach": 20.0, "pitch": 0.8, "sway": 1.0},
	&"land_wood": {"volume": -6.0, "reach": 24.0, "pitch": 0.8, "sway": 1.0},
	&"land_metal": {"volume": -6.0, "reach": 26.0, "pitch": 0.8, "sway": 1.0},
	&"land_heavy": {"volume": -8.0, "reach": 24.0, "pitch": 0.6, "sway": 1.0},
	&"land_load": {"volume": -10.0, "reach": 22.0, "pitch": 0.8, "sway": 1.5},
	&"light_switch": {"volume": -13.0, "reach": 10.0, "pitch": 1.0, "sway": 1.0},
	&"cubicle_bolt": {"volume": -14.0, "reach": 12.0, "pitch": 1.0, "sway": 1.0},
	&"water_cooler": {"volume": -14.0, "reach": 14.0, "pitch": 0.3, "sway": 0.5},
	&"vending": {"volume": -9.0, "reach": 20.0, "pitch": 0.3, "sway": 0.5},
	&"hand_grip": {"volume": -18.0, "reach": 8.0, "pitch": 1.0, "sway": 1.5},
	&"thumb_spring": {"volume": -24.0, "reach": 6.0, "pitch": 0.8, "sway": 1.0},
	&"thumb_click": {"volume": -21.0, "reach": 6.0, "pitch": 0.6, "sway": 1.0},
	&"fork_button": {"volume": -18.0, "reach": 8.0, "pitch": 0.6, "sway": 1.0},
	&"bt_pedal": {"volume": -16.0, "reach": 12.0, "pitch": 0.8, "sway": 1.0},
	&"staff_grab": {"volume": -16.0, "reach": 14.0, "pitch": 1.2, "sway": 2.0},
	&"staff_put": {"volume": -11.0, "reach": 18.0, "pitch": 1.2, "sway": 2.0},
	&"step_load": {"volume": -21.0, "reach": 12.0, "pitch": 1.2, "sway": 2.0},
	&"tap_turn": {"volume": -15.0, "reach": 10.0, "pitch": 1.0, "sway": 1.5},
	&"flush": {"volume": -8.0, "reach": 18.0, "pitch": 0.4, "sway": 1.5},
	&"soap": {"volume": -15.0, "reach": 8.0, "pitch": 0.8, "sway": 1.5},
	&"hand_dryer_stop": {"volume": -8.0, "reach": 20.0, "pitch": 0.2, "sway": 1.5},
	&"paper_towel": {"volume": -14.0, "reach": 10.0, "pitch": 0.8, "sway": 1.5},
	&"hanger": {"volume": -8.0, "reach": 10.0, "pitch": 1.0, "sway": 1.5},
	&"step_tile": {"volume": -16.0, "reach": 16.0, "pitch": 1.0, "sway": 1.5},
	&"step_concrete": {"volume": -14.0, "reach": 16.0, "pitch": 1.0, "sway": 1.5},
	&"dock_plate": {"volume": -2.0, "reach": 34.0, "pitch": 0.8, "sway": 1.5},
	&"dock_plate_big": {"volume": 4.0, "reach": 48.0, "pitch": 0.6, "sway": 1.5},
	&"matze_grumble": {"volume": -10.0, "reach": 14.0, "pitch": 0.4, "sway": 1.5},
	&"matze_throat": {"volume": -8.0, "reach": 16.0, "pitch": 0.4, "sway": 1.5},
	&"matze_sigh": {"volume": -9.0, "reach": 14.0, "pitch": 0.4, "sway": 1.5},
	&"matze_keys": {"volume": -4.0, "reach": 14.0, "pitch": 0.6, "sway": 1.5},
	&"matze_tap": {"volume": -10.0, "reach": 14.0, "pitch": 0.6, "sway": 1.5},
	# Paletten gehen über PalletNoises, Türen über DoorNoises
	&"fork_enter": {"volume": -2.0, "reach": 24.0, "pitch": 0.9, "sway": 1.5},
	&"fork_bump": {"volume": 2.0, "reach": 30.0, "pitch": 1.0, "sway": 1.5},
	&"pallet_up_full": {"volume": -4.0, "reach": 30.0, "pitch": 0.6, "sway": 1.5},
	&"pallet_down_full": {"volume": 3.0, "reach": 48.0, "pitch": 0.6, "sway": 1.5, "echo": 0.8},
	&"pallet_ram": {"volume": 2.0, "reach": 48.0, "pitch": 0.8, "sway": 1.5, "echo": 0.8},
	&"handle_wood": {"volume": -12.0, "reach": 10.0, "pitch": 0.5, "sway": 1.5},
	&"handle_steel": {"volume": -10.0, "reach": 14.0, "pitch": 0.5, "sway": 1.5},
	&"handle_glass": {"volume": -12.0, "reach": 10.0, "pitch": 0.5, "sway": 1.5},
	&"swing_wood": {"volume": -19.0, "reach": 9.0, "pitch": 0.8, "sway": 1.5},
	&"swing_steel": {"volume": -19.0, "reach": 14.0, "pitch": 0.8, "sway": 1.5},
	&"swing_glass": {"volume": -19.0, "reach": 10.0, "pitch": 0.8, "sway": 1.5},
	&"shut_wood": {"volume": -7.0, "reach": 20.0, "pitch": 0.5, "sway": 1.5},
	&"shut_steel": {"volume": -3.0, "reach": 34.0, "pitch": 0.5, "sway": 1.5},
	&"shut_glass": {"volume": -6.0, "reach": 24.0, "pitch": 0.5, "sway": 1.5},
	# Der BT: in Fahrt rund 9 bis 10 dB lauter als die Ameise
	&"bt_joint": {"volume": -3.0, "reach": 40.0, "pitch": 0.8, "sway": 1.5},
	&"bt_fork": {"volume": 4.0, "reach": 36.0, "pitch": 0.8, "sway": 1.5},
	&"bt_thud": {"volume": -2.0, "reach": 36.0, "pitch": 0.8, "sway": 1.5},
	&"bt_brake": {"volume": -3.0, "reach": 30.0, "pitch": 0.5, "sway": 1.5},
	&"bt_on": {"volume": -3.0, "reach": 26.0, "pitch": 0.2, "sway": 1.5},
	&"bt_off": {"volume": -5.0, "reach": 24.0, "pitch": 0.4, "sway": 1.5},
	&"bt_step": {"volume": -12.0, "reach": 22.0, "pitch": 0.9, "sway": 1.5},
	&"bt_seat": {"volume": -8.0, "reach": 16.0, "pitch": 0.6, "sway": 1.5},
	&"bt_honk": {"volume": 7.0, "reach": 75.0, "pitch": 0.0, "sway": 0.0, "echo": 0.6},
	&"impact": {"volume": 4.0, "reach": 55.0, "pitch": 0.8, "sway": 1.0, "echo": 0.9},
	&"clank": {"volume": -8.0, "reach": 25.0, "pitch": 0.8, "sway": 1.5},
	&"honk": {"volume": 3.0, "reach": 60.0, "pitch": 0.0, "sway": 0.0, "echo": 0.6},
	&"hiss": {"volume": 5.0, "reach": 55.0, "pitch": 0.8, "sway": 1.0, "echo": 0.6},
	&"shutter": {"volume": 3.0, "reach": 45.0, "pitch": 0.5, "sway": 1.0, "echo": 0.6},
	&"far": {"volume": -1.0, "reach": 70.0, "pitch": 1.5, "sway": 3.0},
	&"far_beep": {"volume": -16.0, "reach": 70.0, "pitch": 0.6, "sway": 2.0},
	&"rattle_hit": {"volume": -4.0, "reach": 26.0, "pitch": 1.2, "sway": 2.0},
	&"step_wet": {"volume": -13.0, "reach": 14.0, "pitch": 1.0, "sway": 2.0},
	&"bird": {"volume": -10.0, "reach": 60.0, "pitch": 1.5, "sway": 4.0},
	&"gull": {"volume": -5.0, "reach": 90.0, "pitch": 1.0, "sway": 4.0},
	# Fürs Packen vorgesehen
	&"creak": {"volume": -5.0, "reach": 25.0, "pitch": 1.0, "sway": 1.5},
	&"collapse": {"volume": 5.0, "reach": 110.0, "pitch": 0.6, "sway": 0.5, "echo": 1.0},
	# Fürs Ankommen und den Arbeitstag vorgesehen
	&"door_open": {"volume": -8.0, "reach": 20.0, "pitch": 0.4, "sway": 1.0},
	&"door_close": {"volume": -3.0, "reach": 30.0, "pitch": 0.4, "sway": 1.0},
	&"glass_door": {"volume": -5.0, "reach": 25.0, "pitch": 0.4, "sway": 1.0},
	&"locker_open": {"volume": -7.0, "reach": 22.0, "pitch": 0.5, "sway": 1.0},
	&"locker_close": {"volume": -4.0, "reach": 28.0, "pitch": 0.5, "sway": 1.0},
	&"duck": {"volume": -18.0, "reach": 10.0, "pitch": 1.0, "sway": 1.5},
	&"clothes": {"volume": -12.0, "reach": 12.0, "pitch": 0.6, "sway": 1.0},
	&"punch_clock": {"volume": -6.0, "reach": 18.0, "pitch": 0.2, "sway": 0.5},
	&"coffee": {"volume": -12.0, "reach": 15.0, "pitch": 0.2, "sway": 0.5},
	&"car_door": {"volume": -2.0, "reach": 45.0, "pitch": 0.5, "sway": 1.0},
	&"car_start": {"volume": -9.0, "reach": 50.0, "pitch": 0.2, "sway": 0.5},
	&"keys": {"volume": -14.0, "reach": 10.0, "pitch": 0.8, "sway": 1.5},
	&"stair": {"volume": -9.0, "reach": 25.0, "pitch": 0.9, "sway": 2.0},
	# Bruch, Pfützen und Aufräumen
	&"bottle_break": {"volume": 5.0, "reach": 40.0, "pitch": 0.8, "sway": 1.0, "echo": 0.5},
	&"shards": {"volume": -9.0, "reach": 20.0, "pitch": 1.0, "sway": 2.0},
	&"spill": {"volume": -2.0, "reach": 18.0, "pitch": 0.8, "sway": 1.0},
	&"drip": {"volume": -16.0, "reach": 9.0, "pitch": 1.5, "sway": 3.0},
	&"fizz": {"volume": -10.0, "reach": 14.0, "pitch": 0.6, "sway": 1.0},
	&"step_spill": {"volume": -11.0, "reach": 15.0, "pitch": 1.0, "sway": 2.0},
	&"wheel_spill": {"volume": -8.0, "reach": 20.0, "pitch": 0.8, "sway": 1.5},
	&"sweep": {"volume": -9.0, "reach": 18.0, "pitch": 0.8, "sway": 1.5},
	&"bin_throw": {"volume": -3.0, "reach": 28.0, "pitch": 1.0, "sway": 1.5},
	&"bin_glass": {"volume": -1.0, "reach": 32.0, "pitch": 0.6, "sway": 1.0},
	# Aufsitz-Scheuersaugmaschine
	&"scrub_key": {"volume": -8.0, "reach": 14.0, "pitch": 0.3, "sway": 1.0},
	&"squeegee": {"volume": -11.0, "reach": 18.0, "pitch": 0.5, "sway": 1.0},
	&"scrub_stop": {"volume": -8.0, "reach": 28.0, "pitch": 0.2, "sway": 0.5},
	# Stapeln je Bauform; tiefer und lauter gespielt ist es der Aufprall beim Einsturz
	# Packungen gehen über PackNoises
	&"put_empty": {"volume": -9.0, "reach": 18.0, "pitch": 1.0, "sway": 1.5},
	&"put_glass": {"volume": -4.0, "reach": 26.0, "pitch": 0.7, "sway": 1.5},
	&"put_pouch": {"volume": -9.0, "reach": 18.0, "pitch": 1.0, "sway": 1.5},
	&"drop_carton": {"volume": 0.0, "reach": 40.0, "pitch": 0.8, "sway": 1.5},
	&"drop_glass": {"volume": 1.0, "reach": 42.0, "pitch": 0.6, "sway": 1.5},
	&"drop_box": {"volume": 2.0, "reach": 45.0, "pitch": 0.6, "sway": 1.5},
	&"drop_crate": {"volume": 1.0, "reach": 42.0, "pitch": 0.7, "sway": 1.5},
	&"drop_shrink": {"volume": 0.0, "reach": 38.0, "pitch": 0.8, "sway": 1.5},
	&"drop_cans": {"volume": 1.0, "reach": 42.0, "pitch": 0.7, "sway": 1.5},
	&"drop_sack": {"volume": -2.0, "reach": 38.0, "pitch": 0.8, "sway": 1.5},
	&"drop_pouch": {"volume": -4.0, "reach": 28.0, "pitch": 0.9, "sway": 1.5},
	&"slide_carton": {"volume": -9.0, "reach": 20.0, "pitch": 0.8, "sway": 1.5},
	&"slide_crate": {"volume": -8.0, "reach": 24.0, "pitch": 0.8, "sway": 1.5},
	&"slide_foil": {"volume": -11.0, "reach": 18.0, "pitch": 0.8, "sway": 1.5},
	&"put_carton": {"volume": -4.0, "reach": 26.0, "pitch": 1.0, "sway": 1.5},
	&"put_shrink": {"volume": -4.0, "reach": 26.0, "pitch": 1.0, "sway": 1.5},
	&"put_box": {"volume": -2.0, "reach": 28.0, "pitch": 0.7, "sway": 1.5},
	&"put_sack": {"volume": -3.0, "reach": 24.0, "pitch": 1.0, "sway": 1.5},
	&"put_cans": {"volume": -4.0, "reach": 28.0, "pitch": 0.8, "sway": 1.5},
	&"put_rolls": {"volume": -8.0, "reach": 18.0, "pitch": 1.2, "sway": 1.5},
	&"layer_full": {"volume": -3.0, "reach": 24.0, "pitch": 0.6, "sway": 1.0},
	&"wobble": {"volume": -5.0, "reach": 22.0, "pitch": 0.8, "sway": 1.0},
	# Tagesablauf, Besprechung und Büro
	&"agree": {"volume": -11.0, "reach": 20.0, "pitch": 0.6, "sway": 1.5},
	&"typing": {"volume": -14.0, "reach": 12.0, "pitch": 0.4, "sway": 1.5},
	&"chair": {"volume": -12.0, "reach": 12.0, "pitch": 0.6, "sway": 1.5},
	&"lights_on": {"volume": -1.0, "reach": 50.0, "pitch": 0.2, "sway": 0.5, "echo": 0.4},
	&"shift_bell": {"volume": 3.0, "reach": 60.0, "pitch": 0.0, "sway": 0.5, "echo": 0.6},
	# Ameise, die auf Ruf allein kommt; unterwegs jack_drive statt motor
	&"jack_answer": {"volume": -9.0, "reach": 45.0, "pitch": 0.0, "sway": 0.5},
	&"jack_stop": {"volume": -18.0, "reach": 20.0, "pitch": 0.0, "sway": 0.5},
}
## Dauergeräusche. volume gilt bei voller Stärke, siehe set_level.
const LOOPS := {
	&"motor": {"volume": -19.0, "reach": 30.0},
	&"hj_motor": {"volume": -25.0, "reach": 14.0},
	&"hj_roll": {"volume": -22.0, "reach": 20.0},
	&"hj_pump": {"volume": -21.0, "reach": 16.0},
	&"tj_pump": {"volume": -14.0, "reach": 28.0},
	&"tj_sink": {"volume": -21.0, "reach": 18.0},
	&"crank": {"volume": -19.0, "reach": 12.0},
	&"load_sway": {"volume": -8.0, "reach": 24.0},
	&"tap": {"volume": -16.0, "reach": 12.0},
	&"hand_dryer": {"volume": -6.0, "reach": 22.0},
	&"wc_fan": {"volume": -25.0, "reach": 9.0},
	&"pallet_scrape": {"volume": -9.0, "reach": 30.0},
	&"pallet_drag": {"volume": -8.0, "reach": 32.0},
	&"door_closer": {"volume": -21.0, "reach": 8.0},
	&"passage": {"volume": -16.0, "reach": 22.0},
	&"slide": {"volume": -11.0, "reach": 20.0},
	&"slide_wet": {"volume": -11.0, "reach": 20.0},
	&"bt_motor": {"volume": -13.5, "reach": 45.0},
	&"bt_roll": {"volume": -13.0, "reach": 45.0},
	&"bt_pump": {"volume": -6.0, "reach": 38.0},
	&"bt_empty": {"volume": -16.0, "reach": 36.0},
	&"bt_heavy": {"volume": -14.0, "reach": 36.0},
	&"roll": {"volume": -17.0, "reach": 32.0},
	&"roll_out": {"volume": -15.0, "reach": 32.0},
	&"fork": {"volume": -15.0, "reach": 26.0},
	&"sink": {"volume": -19.0, "reach": 20.0},
	&"squeal": {"volume": -9.0, "reach": 30.0},
	&"freewheel": {"volume": -15.0, "reach": 20.0},
	&"whirr": {"volume": -17.0, "reach": 18.0},
	&"diesel": {"volume": -4.0, "reach": 70.0},
	&"beep": {"volume": -10.0, "reach": 50.0},
	&"road": {"volume": -1.0, "reach": 60.0},
	&"belt": {"volume": 3.0, "reach": 16.0},
	&"train": {"volume": -1.0, "reach": 380.0},
	&"jet": {"volume": -1.0, "reach": 380.0},
	&"horn": {"volume": 3.0, "reach": 380.0},
	&"rain": {"volume": -10.0},
	&"rain_roof": {"volume": -14.0},
	&"wind": {"volume": -20.0},
	&"crickets": {"volume": -26.0},
	&"canteen": {"volume": -14.0, "reach": 20.0},
	&"office": {"volume": -22.0, "reach": 20.0},
	&"rattle": {"volume": -9.0, "reach": 26.0},
	&"roll_wet": {"volume": -17.0, "reach": 34.0},
	&"hall": {"volume": -26.0},
	&"scrub_motor": {"volume": -25.0, "reach": 34.0},
	&"scrub_brush": {"volume": -22.0, "reach": 26.0},
	&"scrub_vac": {"volume": -9.0, "reach": 36.0},
	&"scrub_vac_wet": {"volume": -9.0, "reach": 32.0},
	&"tank_drain": {"volume": -10.0, "reach": 20.0},
	&"bustle": {"volume": -30.0},
	&"meeting": {"volume": -14.0, "reach": 16.0},
	&"jack_drive": {"volume": -21.0, "reach": 22.0},
	# Im Auto, rings um den Hörer
	&"car_inside": {"volume": -12.0},
	&"rain_car": {"volume": -14.0},
	&"wipers": {"volume": -21.0},
	&"blinker": {"volume": -12.0},
}
## Bis so viele Meter klingt auch Lautes ganz trocken, ab ECHO_FULL hallt es mit dem vollen Anteil aus der Tabelle.
const ECHO_FROM := 8.0
const ECHO_FULL := 28.0
## Der Hall füllt den Raum und wird deshalb mit der Entfernung viel weniger leise als das Geräusch selbst (sonst 4 m).
const ECHO_SIZE := 14.0
## Klingt aus, statt von vorn zu beginnen.
const ONCE: Array[StringName] = [&"horn"]
## So viele kurze Geräusche klingen höchstens zugleich; das älteste macht Platz.
const VOICES := 20
## Vom selben Geräusch höchstens so viele zugleich und nicht dichter als SPACING Sekunden: Stürzen dreißig Packungen
## auf einmal, klingt das voll, aber weder verwaschen noch übersteuert.
const SAME := 5
const SPACING := 0.035

## Grundflächen unter Dach, von HallSounds gemeldet. Nur dort kann es hallen, und der Boden ist glatt.
static var rooms: Array[Rect2] = []
## Flächen mit eigenem Schritt, siehe lay(): [Quelle, Schritt] -> Rechtecke
static var _floors := {}
## Nässe unter freiem Himmel von 0 bis 1, von HallSounds gemeldet.
static var wet := 0.0
static var _streams := {}
static var _playing: Array[AudioStreamPlayer3D] = []
static var _last := {}
static var _foot := 1.0


## Spielt ein Geräusch einmal an einem Ort. parent bestimmt nur, mit wem es verschwindet.
static func play(parent: Node, id: StringName, at: Vector3, volume := 0.0, pitch := 1.0) -> void:
	var sound: Dictionary = SHOTS[id]
	var camera := parent.get_viewport().get_camera_3d()
	var distance := camera.global_position.distance_to(at) if camera else 0.0
	if distance > sound.reach or _is_crowded(id, distance, camera.global_position if camera else at):
		return
	var group := SoundMix.group_of(id)
	var wall := SoundMix.wall_between(camera, at) if camera and SoundMix.GROUPS[group].walls else 0.0
	var loud: float = sound.volume + volume + SoundMix.far_db(group, distance)
	if SoundMix.VITAL.has(id):
		SoundMix.duck(SoundMix.VITAL[id] * db_to_linear(minf(volume, 0.0)) * (1.0 - smoothstep(8.0, 24.0, distance)))
	if camera:
		at = _aside(camera, at)
	var player := _start(parent, id, at, loud + SoundMix.WALL_DB * wall, pitch, SoundMix.GROUPS[group].bus)
	player.attenuation_filter_cutoff_hz = SoundMix.cutoff(distance, wall)
	var echo := echo_share(id, at, distance)
	if echo > 0.01:
		# Um das Regal herum trägt der Raum, deshalb dämpft es den Hall nur halb.
		_start(parent, id, at, loud + 0.5 * SoundMix.WALL_DB * wall + linear_to_db(echo), pitch, &"Halle")


## Zu viele gleiche auf einmal? Das nähere gewinnt, sonst übertönten fünf ferne Schritte den eigenen.
static func _is_crowded(id: StringName, distance: float, ear: Vector3) -> bool:
	var now := float(Engine.get_physics_frames()) / Engine.physics_ticks_per_second
	var last: Vector2 = _last.get(id, Vector2(-1, INF))
	if absf(now - last.x) < SPACING and distance >= last.y:
		return true
	var same := 0
	var farthest: AudioStreamPlayer3D
	var wanted := stream(id)
	for player: Variant in _playing:
		if is_instance_valid(player) and player.stream == wanted and player.bus != &"Halle" and not player.is_queued_for_deletion():
			same += 1
			if farthest == null or ear.distance_to(player.global_position) > ear.distance_to(farthest.global_position):
				farthest = player
	if same >= SAME:
		if ear.distance_to(farthest.global_position) <= distance + 0.5:
			return true
		farthest.queue_free()
	_last[id] = Vector2(now, distance)
	return false


## Genau unter oder in der Kamera spränge ein Geräusch zufällig nach links oder rechts. Es kommt deshalb von knapp davor,
## abwechselnd eine Handbreit neben der Mitte wie zwei Füße.
static func _aside(camera: Camera3D, at: Vector3) -> Vector3:
	var away := at - camera.global_position
	if Vector2(away.x, away.z).length() > 0.4:
		return at
	_foot = -_foot
	var side := camera.global_basis.x
	return at + side.cross(Vector3.UP) * -0.6 + side * 0.12 * _foot


## Wie viel Hall ein Geräusch aus dieser Entfernung bekommt: draußen, nah oder leise gar keinen.
static func echo_share(id: StringName, at: Vector3, distance: float) -> float:
	var share: float = SHOTS[id].get("echo", 0.0)
	return share * smoothstep(ECHO_FROM, ECHO_FULL, distance) if share > 0.0 and indoors(at) else 0.0


static func _start(parent: Node, id: StringName, at: Vector3, volume: float, pitch: float, bus: StringName) -> AudioStreamPlayer3D:
	_playing = _playing.filter(is_instance_valid)
	if _playing.size() >= VOICES:
		_playing.pop_front().queue_free()
	var player := _set_up(AudioStreamPlayer3D.new(), id, SHOTS[id].reach)
	player.unit_size = ECHO_SIZE if bus == &"Halle" else 4.0
	player.volume_db = volume
	player.pitch_scale = pitch
	player.bus = bus
	parent.add_child(player)
	player.global_position = at
	player.finished.connect(player.queue_free)
	player.play()
	_playing.append(player)
	return player


## Dauergeräusch an einem Gegenstand, stumm bis set_level.
static func loop(parent: Node3D, id: StringName, reach: float = LOOPS[id].reach) -> AudioStreamPlayer3D:
	var player: SoundMix.Loop = _set_up(SoundMix.Loop.new(), id, reach)
	player.group = SoundMix.group_of(id)
	player.bus = SoundMix.GROUPS[player.group].bus
	player.base = LOOPS[id].volume
	player.unit_size = reach / 6.0
	player.volume_db = -80.0
	parent.add_child(player)
	return player


## Stärke von 0 bis 1. Was stumm ist, läuft nicht mit. Entfernung und Wände rechnet SoundMix dazu.
static func set_level(player: SoundMix.Loop, level: float) -> void:
	if level < 0.003:
		if player.playing:
			player.stop()
		return
	player.level = linear_to_db(level)
	if not player.playing:
		var camera := player.get_viewport().get_camera_3d()
		if camera:
			player.far = SoundMix.far_db(player.group, camera.global_position.distance_to(player.global_position))
	player.apply()
	if not player.playing:
		# Irgendwo in der Schleife, sonst laufen zwei gleiche im Gleichschritt.
		var stream := player.stream as AudioStreamOggVorbis
		player.play(randf() * stream.get_length() if stream.loop else 0.0)


static func indoors(at: Vector3) -> bool:
	return room_at(at) >= 0


## Nummer des Raums unter Dach, draußen -1.
static func room_at(at: Vector3) -> int:
	for i in rooms.size():
		if rooms[i].has_point(Vector2(at.x, at.z)):
			return i
	return -1


## Belegt Flächen in x und z mit einem Schritt, etwa &"step_tile" oder &"step_concrete". Jede Quelle ersetzt nur ihre eigenen Flächen,
## Halle und Eingang kommen sich also nicht in die Quere. Eine leere Liste räumt auf.
static func lay(source: StringName, step: StringName, areas: Array[Rect2]) -> void:
	if areas.is_empty():
		_floors.erase([source, step])
	else:
		_floors[[source, step]] = areas.duplicate()


## Der passende Schritt für einen Ort: Lache, Halle, Hof oder nasser Hof.
static func step_at(at: Vector3) -> StringName:
	if Spills.is_wet(at):
		return &"step_spill"
	var spot := Vector2(at.x, at.z)
	for key: Array in _floors:
		if (key[1] != &"step_concrete" or wet <= 0.35) and _floors[key].any(func(area: Rect2) -> bool: return area.has_point(spot)):
			return key[1]
	return &"step" if indoors(at) else &"step_wet" if wet > 0.35 else &"step_out"


## Lädt alles, damit beim ersten Abspielen nichts stockt.
static func warm_up() -> void:
	for id: StringName in SHOTS:
		stream(id)
	for id: StringName in LOOPS:
		stream(id)


static func stream(id: StringName) -> AudioStream:
	if not _streams.has(id):
		_streams[id] = _loop_stream(id) if LOOPS.has(id) else _shot_stream(id)
	return _streams[id]


static func _loop_stream(id: StringName) -> AudioStream:
	var result: AudioStreamOggVorbis = load(FOLDER + id + ".ogg")
	result.loop = id not in ONCE
	return result


## Alle Varianten in einem: Nie zweimal dieselbe nacheinander.
static func _shot_stream(id: StringName) -> AudioStream:
	var result := AudioStreamRandomizer.new()
	result.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
	result.random_pitch_semitones = SHOTS[id].pitch
	result.random_volume_offset_db = SHOTS[id].sway
	while true:
		var file := "%s%s_%d" % [FOLDER, id, result.streams_count + 1]
		# Lange liegen als OGG vor, das spart Platz.
		var ending := ".wav" if ResourceLoader.exists(file + ".wav") else ".ogg"
		if not ResourceLoader.exists(file + ending):
			return result
		result.add_stream(-1, load(file + ending))
	return result


static func _set_up(player: AudioStreamPlayer3D, id: StringName, reach: float) -> AudioStreamPlayer3D:
	player.stream = stream(id)
	player.max_distance = reach
	player.panning_strength = SoundMix.panning()
	# Keine Schallräume im Spiel, also auch nicht danach suchen.
	player.area_mask = 0
	return player
