class_name CrewLog
extends RefCounted
## Schreibt je Sekunde mit, was jeder Packer tut. Eine Zeile je Wechsel, am Ende die Summen in Sekunden je Abschnitt.
## TAT: Sekunde, Name, Auftrag, Abschnitt, Teilaufgabe, Tätigkeit, Ort des Geräts, bewegt es sich.

const STARTS := &"vor_erster_kiste"
const PACKS := &"packt"
const BRINGS := &"bringt_weg"
const NONE := &"ohne_auftrag"
## Das zählt als Stillstand: Nichts davon bringt den Auftrag voran.
const LOST: Array[String] = ["wartet", "steht", "steht_an", "rangiert", "zurueck"]

var game: Game
var _last := {}
var _sums := {}
var _whom := {}
## So viele Sekunden galten bis 485661bb zusätzlich als Stehen: kurze Griffe zwischen zwei Sekunden. Nur zum Vergleich.
var _short_grips := 0
## So viele Sekunden stand ein BT auf der Fahrt vor jemandem oder setzte seinetwegen zurück, nach dem, der dort war.
var _bt_waits := {}


func _init(watched: Game) -> void:
	game = watched


func second(number: int) -> void:
	for hauler in game.crew.haulers():
		_note_bt(hauler)
	for member in game.crew.members():
		if member.picking == null or member.jack == null:
			continue
		var before: Dictionary = _last.get(member, {})
		var now := {"at": member.jack.global_position, "yaw": member.jack.rotation.y, "on_foot": member.global_position, "hands": _hands(member)}
		var moved: float = now.at.distance_to(before.get("at", now.at))
		var does := _does(member, before, now, moved)
		var part := _part(member)
		var kind: StringName = member.duty.kind if member.duty else &"-"
		var act := does.get_slice(" ", 0)
		if kind == &"zurueck":
			act = "zurueck"
		_sums.get_or_add(part, {})[act] = _sums[part].get(act, 0) + 1
		if part != NONE and kind != &"zurueck" and act == "greift" and not member.grip.is_busy() and now.on_foot.distance_to(before.get("on_foot", now.on_foot)) <= 0.15:
			_short_grips += 1
		if act == "wartet":
			var whom := does.get_slice(" ", 1)
			_whom[whom] = _whom.get(whom, 0) + 1
		now.line = "%s %s %s %s" % [part, kind, does, "bewegt" if moved > 0.15 else "ruht"]
		if now.line != before.get("line", ""):
			print("TAT %d %s #%d %s (%.1f %.1f)" % [number, member.nickname, member.picking.order.number if member.picking.order else 0, now.line, now.at.x, now.at.z])
		_last[member] = now


func _note_bt(hauler: CrewMember) -> void:
	var drive := hauler.errand.drive
	if not hauler.errand.rides() or drive._moves.is_empty() or drive._moves[0][0] != StaffDrive.Move.DRIVE:
		return
	if drive._retreat > 0 or is_instance_valid(drive._seen) and drive._blocked > 0.0:
		var whom := _name_of(drive._seen) if is_instance_valid(drive._seen) else "setzt zurück"
		_bt_waits[whom] = _bt_waits.get(whom, 0) + 1


func close() -> void:
	print("BT GEWARTET %d s, auf %s" % [_bt_waits.values().reduce(func(sum: int, each: int) -> int: return sum + each, 0), str(_bt_waits)])
	var all := 0
	var lost := 0
	for part: StringName in _sums:
		var acts: Dictionary = _sums[part]
		var names := acts.keys()
		names.sort_custom(func(one: String, other: String) -> bool: return acts[one] > acts[other])
		print("SUMME %s: %s" % [part, ", ".join(names.map(func(act: String) -> String: return "%s %d" % [act, acts[act]]))])
		if part != NONE:
			for act: String in acts:
				all += acts[act]
				lost += acts[act] if act in LOST else 0
	print("GEWARTET AUF %s" % str(_whom))
	print("ALTE ZÄHLUNG: STILLSTAND %d von %d s" % [lost + _short_grips, all])
	print("STILLSTAND %d von %d s (%.1f %%)" % [lost, all, 100.0 * lost / maxi(all, 1)])


func _part(member: CrewMember) -> StringName:
	var picking := member.picking
	if picking.order == null:
		return NONE
	var count := picking.pallet.crates.size() if is_instance_valid(picking.pallet) else 0
	return STARTS if count == 0 else PACKS if count < picking.goods.size() else BRINGS


func _does(member: CrewMember, before: Dictionary, now: Dictionary, moved: float) -> String:
	if member.duty == null:
		# Sein Platz am Stapel oder an der Ware ist besetzt.
		return "steht_an" if member.picking.stuck == Duty.NO_SPACE else "ueberlegt" if member.picking.stuck == &"" else "steht " + member.picking.stuck
	if not member.errand.rides():
		# Kurze Griffe liegen auch einmal zwischen zwei Sekunden: Dann hat sich nur geändert, was in den Händen oder auf der Palette ist.
		if member.grip.is_busy() or now.hands != before.get("hands", now.hands):
			return "greift"
		return "geht" if now.on_foot.distance_to(before.get("on_foot", now.on_foot)) > 0.15 else "steht zu_fuss"
	var drive := member.errand.drive
	if drive._retreat > 0 or drive._creep != Vector3.ZERO:
		return "rangiert"
	if is_instance_valid(drive._seen) and drive._blocked > 0.0 and moved < 0.3:
		return "wartet " + _name_of(drive._seen)
	if moved > 0.15:
		return "faehrt"
	if absf(angle_difference(now.yaw, before.get("yaw", now.yaw))) > 0.05:
		return "dreht"
	return "hebt" if drive.is_idle() or drive._moves and drive._moves[0][0] != StaffDrive.Move.DRIVE else "steht am_geraet"


func _name_of(thing: Node) -> String:
	for member in game.crew.members():
		if thing == member or thing == member.jack or member.is_ancestor_of(thing) or member.jack and thing == member.jack.load_pallet:
			return member.nickname
	for stower in game.stowers():
		if thing == stower.truck or stower.truck and (stower.truck.is_ancestor_of(thing) or thing == stower.truck.load_pallet):
			return "Stapler"
	return "Spieler" if thing == game.player else "Palette" if thing is Pallet else String(thing.name).left(12)


func _hands(member: CrewMember) -> Vector2i:
	return Vector2i(member.grip.goods.size(), member.picking.pallet.crates.size() if is_instance_valid(member.picking.pallet) else 0)
