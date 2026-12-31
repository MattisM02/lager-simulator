extends "res://tools/play_first_order.gd"
## Prüft, ob das Personal wirklich Ware auf die Paletten bringt: neues Spiel, Gang 1, Packer, Stapler- und BT-Fahrer.
##   godot --headless --audio-driver Dummy --fixed-fps 60 --path . -s res://tools/check_packing.gd -- [saat=3] [sekunden=930] [packer=2] [spieler=0] [voll=0] [bt=1] [figur=0] [spur=0]
## Spielt niemand mit, steht die Spielerfigur weit draußen an AWAY. Mit figur=1 bleibt sie reglos in der Halle, wo man anfängt.
## Beides nie vergleichen: Der Titel des Laufs sagt, wo sie stand.
## Endet mit „BESTANDEN“ und Code 0 oder „NICHT BESTANDEN“, den Gründen und Code 1. Fasst keinen Spielstand an.
## STOCKT: 100 s nichts auf die Palette gebracht. Ist die Ware da, fällt der Lauf durch, wenn er 100 s über die erlaubte Zeit (Weg im
## normalen Tempo und 20 s) hinaus nicht herankommt, oder wenn das Netz griff, ein Weg fehlte oder er mehrfach umkehrte. Ab 180 s immer.
## NETZ: Das Auffangnetz des Packers griff. FREI: Ein Packer hat keinen Auftrag, mit Grund.
## LIEGT: Gepacktes geht nicht hinaus, mit dem, was der BT-Fahrer tut.
## Der BT-Fahrer darf nie klemmen (NETZ BT) und nie müßig sein, solange etwas zu fahren ist (MUESSIG). Ein einzelner ist bei vier
## Packern ein gewollter Engpass. Ab bt=2 muss er mithalten: Nichts Gepacktes liegt länger als zwei Minuten, fast alles geht hinaus.
## BESTAND: Ware verschwand oder entstand. HAENGT: steht mitten in der Arbeit still. DRAUSSEN: außerhalb der Halle.
## KOMMT NICHT VORAN: sitzt an derselben Sache fest, auch über mehrere Versuche. HAENGT, MUESSIG und das hier haben zwei Stufen:
## ab 60 s AUFFÄLLIG, das wird am Ende gezählt; ab 180 s oder mit mehr als sechs Auffälligkeiten fällt der Lauf durch.
## Hängt am Ende noch jemand auffällig fest, läuft es bis zu 180 s weiter. Löst es sich nicht, fällt es durch.
## STECKT IM REGAL: steht 10 s zu Fuß in der Grundfläche eines Regals.
## spieler=1: Jemand geht und fährt dazwischen, packt eigene Aufträge, verlädt sie und bestellt nach (Bot aus play_first_order.gd). Sonst steht
## die Figur still am Startplatz. Dann bestellt niemand nach und der Eilauftrag bleibt dem Spieler: Fehlt Ware, darf ein Packer frei sein.

## Kommt der Bot so viele Sekunden nicht vom Fleck, wird es gemeldet: Dann kann auch sein Ungeschick schuld sein.
const RESTS := 45
## Hier löst die Figur nichts aus: keine Tür, kein Tor, keine Straße, kein Laster.
const AWAY := Vector3(60.0, -0.9, -30.0)


func _run() -> void:
	var errors := PackingWatch.ScriptErrors.new()
	OS.add_logger(errors)
	await process_frame
	var values := {"saat": "3", "sekunden": "930", "packer": "2", "spieler": "0", "voll": "0", "bt": "1", "figur": "0", "spur": "0"}
	for arg in OS.get_cmdline_user_args():
		if not arg.get_slice("=", 0) in values or not arg.get_slice("=", 1).is_valid_int():
			print("Unbekannt: %s" % arg)
			quit(2)
			return
		values[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	seed(int(values.saat))
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_player = _game.get_node("Player")
	_player.capture_mouse = false
	root.add_child(_game)
	_hud = _game.get_node("Hud")
	for i in 30:
		await physics_frame
	var watch := PackingWatch.new(_game, errors)
	var crew_log := CrewLog.new(_game)
	crew_log.traces = values.spur != "0"
	var outside: bool = values.spieler == "0" and values.figur == "0"
	if outside:
		_player.global_position = AWAY
	watch.open(int(values.saat), int(values.packer), values.voll != "0", int(values.bt))
	var plays: bool = values.spieler != "0"
	_game.crew._grid.scan(Hall.room_rect())
	var since := 0
	var place := Vector3.ZERO
	var last := int(values.sekunden)
	var i := -1
	while i + 1 < last or i + 1 < last + PackingWatch.STUCK and not watch.held().is_empty():
		i += 1
		if i == last:
			print("%4d s  VERLÄNGERT, noch auffällig: %s" % [i, ", ".join(watch.held())])
		watch.second(i)
		crew_log.second(i)
		if plays:
			_order_goods()
			var who: Node3D = _player.vehicle if _player.vehicle else _player
			if who.global_position.distance_to(place) > 0.5:
				place = who.global_position
				since = i
			if i % PackingWatch.EVERY == 0:
				print("%4d s  SPIELER bei %s%s, %s" % [i, place.snappedf(0.1), " auf %s" % _player.vehicle.title if _player.vehicle else "", _hud._waypoint.step().get("text", "")])
			if i - since == RESTS:
				print("%4d s  SPIELER kommt seit %d s nicht vom Fleck" % [i, RESTS])
		for k in Engine.physics_ticks_per_second:
			if plays:
				_frame += 1
				_play()
			await physics_frame
	_release()
	crew_log.close()
	var strayed: float = Vector2(_player.global_position.x - AWAY.x, _player.global_position.z - AWAY.z).length()
	print("FIGUR %s bei %s" % ["draußen" if outside else "spielt" if plays else "in der Halle", _player.global_position.snappedf(0.1)])
	if outside and strayed > 1.0:
		print("UNGÜLTIG: Die Figur blieb nicht draußen")
	var title := "Saat %s, %s s, %s Packer%s" % [values.saat, values.sekunden, values.packer, (", Spieler packt mit" if plays else "") + (", Wareneingang voll" if values.voll != "0" else "") + (", %s BT-Fahrer" % values.bt if values.bt != "1" else "") + (", Figur draußen" if outside else "")]
	quit(0 if watch.close(title, plays) else 1)
