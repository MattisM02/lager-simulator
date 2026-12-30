class_name CrewWatch
extends RefCounted
## Sieht dem Personal zu und zählt, was es bei echten Menschen nicht gibt: Körper in etwas Festem, Sprünge, rutschende
## Füße, Kisten aus dem Nichts, Hände neben der Kiste. Jeder Verstoß kommt mit Ort, Zeit und Beteiligten ins Protokoll.
## Benutzt von tools/check_crew.gd und tests/crew_test.gd.

## So dick ist der Rumpf ohne Arme (Meter). Etwas schmaler als das, was beim Gehen Platz braucht.
const BODY := 0.19
## Mitte zu Mitte, darunter stecken zwei Leute ineinander.
const TOUCH := 0.4
## Ab so vielen Bildern hintereinander zählt eine Berührung.
const FRAMES := 2
## Schneller als so (m/s) kommt niemand vom Fleck, und so schnell (rad/s) dreht sich niemand.
const LEAP := 6.0
const SPIN := 7.0
## Das ruhigere Bein darf so schnell über den Boden gehen (m/s, dazu Anteil am Tempo), bevor es rutscht.
const SLIDE := 0.3
const SLIDE_SHARE := 0.3
## So lange (Sekunden) steht jemand, der eigentlich geht.
const STANDS := 6.0
## So weit neben ihrem Platz darf eine Kiste auftauchen oder verschwinden, und so weit die Hand von ihr weg sein.
const CRATE_OFF := 0.12
const HAND_OFF := 0.13
## So tief (m) in einer Kiste zählt eine Hand als darin.
const IN_GOODS := 0.02

const KINDS := {
	"fahrzeug": "Körper im Fahrzeug", "spieler": "Körper im Spieler", "kollege": "Körper im Kollegen",
	"palette": "Körper in Palette", "wand": "Körper in Wand, Regal, Möbel", "wagen_fest": "gefahrenes Fahrzeug in etwas Festem", "ware_fest": "getragene Ware in etwas Festem",
	"hand_fest": "Hand in etwas Festem", "sprung": "Sprung", "drehung": "Drehung ruckartig", "rutscht": "Füße rutschen",
	"steht": "steht fest", "kiste_neu": "Kisten erscheinen", "kiste_weg": "Kisten verschwinden", "kiste_springt": "Kiste springt",
	"hand_fern": "Hand neben der Kiste", "kiste_durch": "Kiste durch andere Kisten",
}

var game: Game
var time := 0.0
## Art -> Anzahl, Art -> Sekunden.
var counts := {}
var seconds := {}
var events: Array[Dictionary] = []
## Kisten, die schon beim Aufstellen auf der Palette lagen, und solche, die jemand hingetragen hat.
var packed_before := 0
var carried := 0
var walked := 0.0
var driven := 0.0
var members_time := 0.0

var _seen := {}
var _open := {}
var _capsule := CapsuleShape3D.new()
var _crate := BoxShape3D.new()
var _palm := SphereShape3D.new()


func _init(watched: Game) -> void:
	game = watched
	_capsule.radius = BODY
	_capsule.height = 1.25
	_crate.size = Goods.CRATE_SIZE * 0.8
	_palm.radius = 0.03
	for kind: String in KINDS:
		counts[kind] = 0
		seconds[kind] = 0.0


## Einmal je Bild, nachdem sich alle bewegt haben.
func look(delta: float) -> void:
	time += delta
	var members := game.crew.members()
	for i in members.size():
		var member := members[i]
		members_time += delta
		if not _seen.has(member):
			_start(member)
		var last: Dictionary = _seen[member]
		if member.errand.rides() or member.errand._climbs != 0:
			_watch_vehicle(member, last, delta)
			continue
		_watch_body(member, last, delta)
		for k in range(i + 1, members.size()):
			_touch(member, "kollege", members[k].nickname, _flat(member.global_position - members[k].global_position) < TOUCH, delta)
		_watch_way(member, last, delta)
		_watch_crates(member, last, delta)
	_close_old()


func _start(member: CrewMember) -> void:
	_seen[member] = {"at": member.global_position, "yaw": member.rotation.y, "still": 0.0, "held": 0, "spots": [], "pallet": null, "packed": 0,
			"bones": {}, "feet": {}, "slides": 0.0}
	var skeleton: Skeleton3D = member.find_children("*", "Skeleton3D", true, false)[0]
	var rig: WorkerRig = member._avatar._rig
	var bones := {}
	for side: String in ["L", "R"]:
		for part: String in ["Hand", "Foot", "Toe0"]:
			bones[side + part] = skeleton.find_bone("Bip01 %s %s" % [side, part])
	# Außerhalb davon nennt das Skelett die Haltung ohne die Hände an der Kiste.
	rig.modification_processed.connect(func() -> void:
		for part: String in bones:
			_seen[member].bones[part] = skeleton.global_transform * skeleton.get_bone_global_pose(bones[part]).origin)


func _watch_body(member: CrewMember, last: Dictionary, delta: float) -> void:
	var at := member.global_position
	var hit := {}
	for body: Object in _inside(_capsule, Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.9), Layers.SOLID):
		var found := _name(body)
		hit[found[0] + "|" + found[1]] = found
	for other in game.crew.members():
		if other.pallet and is_instance_valid(other.pallet):
			var local := other.pallet.to_local(at).abs()
			if local.x < Pallet.SIZE.x / 2 + BODY - 0.05 and local.z < Pallet.SIZE.z / 2 + BODY - 0.05:
				hit["palette|Personal"] = ["palette", "Palette des Personals"]
	# Wer sitzt, ist auf dem Stuhl, und der gehört zum Klotz um den Tisch.
	if member.is_seated():
		hit.clear()
	for found: Array in hit.values():
		_touch(member, found[0], found[1], true, delta)
	if game.player.vehicle == null:
		var gap := at - game.player.global_position
		_touch(member, "spieler", "zu Fuß", _flat(gap) < TOUCH and absf(gap.y) < 1.0, delta)
	for side: String in ["L", "R"]:
		var hand: Vector3 = last.bones.get(side + "Hand", Vector3.INF)
		if hand.is_finite() and last.held == 0:
			var found := _inside(_palm, Transform3D(Basis.IDENTITY, hand), Layers.SOLID).filter(func(body: Object) -> bool: return not body is Pallet or _is_in_goods(member, body as Pallet, hand))
			_touch(member, "hand_fest", _name(found[0])[1] if found else "", not found.is_empty(), delta)


## Fährt sie: Dann zählt, woran das Fahrzeug stößt. Paletten darf die Gabel berühren.
func _watch_vehicle(member: CrewMember, last: Dictionary, delta: float) -> void:
	last.at = member.global_position
	last.yaw = member.rotation.y
	last.feet = {}
	last.slides = 0.0
	var vehicle := member.errand.drive.vehicle
	if vehicle == null:
		return
	var step := _flat(vehicle.global_position - last.get("drove", vehicle.global_position))
	last.drove = vehicle.global_position
	driven += step
	if step > LEAP * delta + 0.05:
		_note(member, "sprung", "%s %.2f m" % [vehicle.title, step], vehicle.global_position)
	for shape in vehicle._shapes:
		if shape.disabled or not shape.shape is BoxShape3D:
			continue
		var box := BoxShape3D.new()
		box.size = ((shape.shape as BoxShape3D).size - Vector3.ONE * 0.08).maxf(0.02)
		for body: Object in _inside(box, shape.global_transform, Layers.SOLID & ~Layers.GOODS | Layers.PLAYER | Layers.STAFF):
			if body != vehicle and body != member.gait.body:
				_touch(member, "wagen_fest", "%s an %s" % [vehicle.title, _name(body)[1]], true, delta)


func _watch_way(member: CrewMember, last: Dictionary, delta: float) -> void:
	var at := member.global_position
	var step := _flat(at - last.at)
	var speed := step / maxf(delta, 0.0001)
	var seen := game.crew.is_seen(at) or game.crew.is_seen(last.at)
	if step > LEAP * delta + 0.02:
		if seen:
			_note(member, "sprung", "%.2f m" % step, at)
	else:
		walked += step
	var turn := absf(angle_difference(last.yaw, member.rotation.y)) / maxf(delta, 0.0001)
	_touch(member, "drehung", "", turn > SPIN and seen, delta)
	# Was am ruhigsten ist, Ferse oder Ballen, trägt. Rutscht auch das, schwebt der Körper über den Boden.
	var feet := INF
	for side: String in ["LToe0", "RToe0", "LFoot", "RFoot"]:
		if last.bones.has(side) and last.feet.has(side):
			feet = minf(feet, _flat(last.bones[side] - last.feet[side]) / maxf(delta, 0.0001))
		if last.bones.has(side):
			last.feet[side] = last.bones[side]
	var slides := feet < INF and feet > SLIDE + SLIDE_SHARE * speed and step < LEAP * delta
	last.slides = last.slides + delta if slides else 0.0
	_touch(member, "rutscht", "", last.slides > 0.08, delta)
	last.still = 0.0 if step > 0.15 * delta or not member.is_on_the_way() else last.still + delta
	_touch(member, "steht", "", last.still > STANDS, delta)
	last.at = at
	last.yaw = member.rotation.y


func _watch_crates(member: CrewMember, last: Dictionary, delta: float) -> void:
	var spots: Array[Transform3D] = []
	for crate in member.grip._nodes:
		if crate.visible:
			spots.append(crate.global_transform)
	var held := spots.size()
	var pallet: Pallet = member.pallet if is_instance_valid(member.pallet) else null
	var packed := pallet.crates.size() if pallet else 0
	var fresh: bool = pallet == null or pallet.get_instance_id() != last.pallet
	var grown := 0 if fresh else packed - int(last.packed)
	if fresh:
		packed_before += packed
	if held > last.held:
		for i in range(last.held, held):
			if _off_shelf(spots[i].origin, last.get("shelf", [])) > CRATE_OFF:
				_note(member, "kiste_neu", "in der Hand", member.global_position)
	elif held < last.held and member.grip.phase == Grip.Phase.RELEASE:
		for i in range(held, last.held):
			carried += 1
			if _off_pallet(last.spots[i].origin, member.grip._pallet) > CRATE_OFF:
				_note(member, "kiste_springt", "beim Ablegen", member.global_position)
		grown = 0
	elif held < last.held:
		var gone: int = last.held - held
		carried += mini(gone, maxi(grown, 0))
		for i in maxi(gone - maxi(grown, 0), 0):
			_note(member, "kiste_weg", "aus der Hand", member.global_position)
		for i in range(held, last.held):
			if grown > 0 and _off_pallet(last.spots[i].origin, pallet) > CRATE_OFF:
				_note(member, "kiste_springt", "beim Ablegen", member.global_position)
		grown -= gone
	elif member.grip.phase == Grip.Phase.RELEASE:
		# Gebucht ist schon, die Hände zeigen es ein Bild später.
		grown -= held
	var source := member.grip._pallet
	last.shelf = range(source.crates.size()).map(func(i: int) -> Vector3: return (source.global_transform * source._place_of(i)).origin) if member.grip.phase == Grip.Phase.REACH and is_instance_valid(source) else []
	for i in maxi(grown, 0):
		_note(member, "kiste_neu", "auf der Palette", pallet.global_position)
	for i in mini(held, last.held):
		if spots[i].origin.distance_to(last.spots[i].origin) > LEAP * delta + 0.02:
			_note(member, "kiste_springt", "in der Hand", member.global_position)
	if held:
		_watch_grip(member, last, spots, delta)
	last.held = held
	last.spots = spots
	last.packed = packed
	last.pallet = pallet.get_instance_id() if pallet else 0


## Steckt die Hand in einer Kiste, die gerade nicht genommen wird? Anfassen darf sie jede.
func _is_in_goods(member: CrewMember, pallet: Pallet, hand: Vector3) -> bool:
	for i in pallet.crates.size():
		var at := pallet.global_transform * pallet._place_of(i)
		if member.grip.phase != Grip.Phase.NONE and member.grip._there.any(func(spot: Transform3D) -> bool: return spot.origin.distance_to(at.origin) < 0.05):
			continue
		var good := pallet.crates[i]
		var size := Goods.unit_size(good, Goods.unit(good)) if Goods.is_pack(good) else Goods.CRATE_SIZE
		if AABB(Vector3(-size.x / 2, 0, -size.z / 2), size).grow(-IN_GOODS).has_point(at.affine_inverse() * hand):
			return true
	return false


## Steckt die Kiste in den Händen in einer, die auf der Palette liegen bleibt?
func _cuts_goods(member: CrewMember, spot: Transform3D) -> bool:
	var pallet := member.grip._pallet
	if member.grip.phase not in [Grip.Phase.LIFT, Grip.Phase.LOWER] or not is_instance_valid(pallet):
		return false
	var held: StringName = member.grip.goods[0]
	var mine := Goods.unit_size(held, Goods.unit(held))
	for i in pallet.crates.size():
		var at := pallet.global_transform * pallet._place_of(i)
		if member.grip._there.any(func(there: Transform3D) -> bool: return there.origin.distance_to(at.origin) < 0.05):
			continue
		var good := pallet.crates[i]
		var size := Goods.unit_size(good, Goods.unit(good))
		var box := AABB(Vector3(-size.x / 2, 0, -size.z / 2), size).grow(-IN_GOODS)
		var to := at.affine_inverse() * spot
		for x: float in [-0.45, 0.0, 0.45]:
			for y: float in [0.05, 0.5, 0.95]:
				for z: float in [-0.45, 0.0, 0.45]:
					if box.has_point(to * (mine * Vector3(x, y, z))):
						return true
	return false


func _watch_grip(member: CrewMember, last: Dictionary, spots: Array[Transform3D], delta: float) -> void:
	for spot in spots:
		var found := _inside(_crate, spot.translated_local(Vector3.UP * Goods.CRATE_SIZE.y / 2), Layers.WORLD | Layers.VEHICLE)
		_touch(member, "ware_fest", _name(found[0])[1] if found else "", not found.is_empty(), delta)
	_touch(member, "kiste_durch", "", spots.size() > 0 and _cuts_goods(member, spots[0]), delta)
	var good := member.held_good()
	var size: Vector3 = Packs.CATALOG[good].size if Goods.is_pack(good) else Goods.CRATE_SIZE
	for side: String in ["LHand", "RHand"]:
		if not last.bones.has(side):
			continue
		var least := INF
		for spot in spots:
			var local: Vector3 = spot.affine_inverse() * (last.bones[side] as Vector3)
			var box := AABB(Vector3(-size.x / 2, 0, -size.z / 2), size)
			least = minf(least, local.distance_to(local.clamp(box.position, box.end)))
		_touch(member, "hand_fern", side, least > HAND_OFF, delta)


## Abstand zur nächsten Kiste, die auf irgendeiner Palette steht.
## Abstand zu dem Platz, an dem die Kiste eben noch stand.
func _off_shelf(at: Vector3, shelf: Array) -> float:
	return shelf.reduce(func(least: float, spot: Vector3) -> float: return minf(least, spot.distance_to(at)), INF)


func _off_pallet(at: Vector3, pallet: Pallet) -> float:
	var least := INF
	for i in pallet.crates.size():
		least = minf(least, (pallet.global_transform * pallet._place_of(i)).origin.distance_to(at))
	return least


func _inside(shape: Shape3D, at: Transform3D, mask: int) -> Array:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = at.orthonormalized()
	query.collision_mask = mask
	return game.get_world_3d().direct_space_state.intersect_shape(query, 4).map(func(hit: Dictionary) -> Object: return hit.collider)


func _name(body: Object) -> Array:
	if body is Vehicle:
		var state := "besetzt" if body.driver else "fährt allein" if absf(body.speed) > 0.1 else "geparkt"
		return ["fahrzeug", "%s %s" % [body.title, state]]
	if body is Pallet:
		return ["palette", "Palette"]
	var node := body as Node
	return ["wand", str(node.get_parent().name if node.get_parent() else node.name)]


static func _flat(way: Vector3) -> float:
	return Vector2(way.x, way.z).length()


## Zählt eine Berührung einmal, solange sie dauert.
func _touch(member: CrewMember, kind: String, partner: String, on: bool, delta: float) -> void:
	if not on:
		return
	var key := "%s|%s|%s" % [member.nickname, kind, partner]
	var entry: Dictionary = _open.get(key, {"frames": 0, "time": 0.0})
	entry.frames += 1
	entry.time += delta
	entry.last = time
	_open[key] = entry
	if entry.frames == FRAMES:
		_note(member, kind, partner, member.global_position)
		seconds[kind] += entry.time
	elif entry.frames > FRAMES:
		seconds[kind] += delta


## Eine Lücke bis zu einer Viertelsekunde ist noch dieselbe Berührung.
func _close_old() -> void:
	for key: String in _open.keys():
		if time - _open[key].last > 0.25:
			_open.erase(key)


func _note(member: CrewMember, kind: String, partner: String, at: Vector3) -> void:
	counts[kind] += 1
	if events.size() < 4000:
		events.append({"t": snappedf(time, 0.01), "art": kind, "wer": member.nickname, "mit": partner, "ort": at.snappedf(0.1)})


func total(kinds := KINDS.keys()) -> int:
	var result := 0
	for kind: String in kinds:
		result += counts[kind]
	return result


## Tabelle: Art, Anzahl, Sekunden, je Person und Stunde.
func report() -> String:
	var lines := PackedStringArray(["%.0f s, %.0f Personensekunden, %.0f m gegangen, %.0f m gefahren, %d Kisten getragen, %d vorgepackt" % [time, members_time, walked, driven, carried, packed_before]])
	for kind: String in KINDS:
		lines.append("%-32s %6d %8.1f s %8.1f je Personenstunde" % [KINDS[kind], counts[kind], seconds[kind], counts[kind] * 3600.0 / maxf(members_time, 1.0)])
	return "\n".join(lines)
