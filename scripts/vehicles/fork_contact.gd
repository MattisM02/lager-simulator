class_name ForkContact
extends RefCounted
## Was ein Fahrzeug mit Paletten macht: Die Gabel fährt nur gerade in die Öffnungen an der kurzen Seite, alles andere
## schiebt oder rempelt. Gerechnet wird mit Rechtecken von oben gesehen. Geschoben wird allein hier und in Shoving,
## später nur beim Host. Alle Werte in Balance (PUSH_*, FORK_*).

## In diesen Paletten steckt die Gabel.
var inside: Array[Pallet] = []
## Diese Palette schiebt das Fahrzeug gerade, sonst null.
var pushes: Pallet
## Woran der Körper im letzten Schritt hängen blieb, siehe Shoving.overlap; leer, wenn er frei ist oder nur die Gabel ansteht.
var stuck := {}
var _vehicle: Vehicle
## So lange klingt derselbe Anstoß nicht noch einmal (s).
var _silent := 0.0


func _init(vehicle: Vehicle) -> void:
	_vehicle = vehicle


## Ein Schritt nach next: Rückt weg, was sich schieben lässt. false = es geht nicht weiter.
func step(next: Transform3D, delta: float) -> bool:
	var now := _vehicle.global_transform
	var before := pushes
	pushes = null
	stuck = {}
	_silent = maxf(_silent - delta, 0.0)
	var free := true
	var from_boxes := _boxes(now)
	var to_boxes := _boxes(next)
	for pallet in _near():
		for i in to_boxes.size():
			var box: Dictionary = to_boxes[i]
			var hit := _meets(box, pallet)
			if hit.is_empty() or _was_deeper(from_boxes[i].rect, pallet, hit):
				continue
			# Dreht sie sich weg, bleibt von der Berührung ein Rest.
			for turn in 3:
				if not _shove(pallet, hit, delta):
					free = false
					stuck = hit
					break
				hit = Shoving.overlap(box.rect, Shoving.rect_of(pallet))
				if hit.is_empty():
					break
		if _vehicle.has_fork and not _thread(pallet, now, next, delta):
			free = false
	if _vehicle.has_fork and _vehicle.fork_height < Pallet.SIZE.y * 3 and not _enters_stacks(now, next):
		free = false
	for i in range(inside.size() - 1, -1, -1):
		if not is_instance_valid(inside[i]) or inside[i].collision_layer == 0:
			inside.remove_at(i)
	if pushes and before:
		_silent = maxf(_silent, 0.3)
	return free


## Weicht von next aus so weit zurück, bis nichts mehr übersteht, ohne etwas zu schieben. Klappt das nicht, kommt null.
func ease_out(next: Transform3D, most: float) -> Variant:
	var now := _vehicle.global_transform
	var from_boxes := _boxes(now)
	var near := _near()
	for turn in 4:
		var out := Vector3.ZERO
		var boxes := _boxes(next)
		for pallet in near:
			for i in boxes.size():
				var hit := _meets(boxes[i], pallet)
				if not hit.is_empty() and not _was_deeper(from_boxes[i].rect, pallet, hit) and hit.depth > out.length():
					out = -hit.way * (hit.depth + 0.001)
		if out == Vector3.ZERO:
			return next
		next.origin += out
		if next.origin.distance_to(now.origin) > most + 0.02:
			return null
	return null


## Berührung eines Kastens aus _boxes mit dieser Palette, siehe Shoving.overlap. Die Stapelhöhe zuletzt:
## Bei gemischten Stapeln ist sie teuer, und fast immer steht die Palette ohnehin daneben.
func _meets(box: Dictionary, pallet: Pallet) -> Dictionary:
	if box.high < pallet.global_position.y + 0.02:
		return {}
	var hit := Shoving.overlap(box.rect, Shoving.rect_of(pallet))
	return {} if hit.is_empty() or box.low > pallet.global_position.y + pallet.height() - 0.02 else hit


## Leere Stapel geben nicht nach: Die Gabel kommt nur von vorn hinein.
func _enters_stacks(now: Transform3D, next: Transform3D) -> bool:
	for stack in _vehicle.empty_stacks():
		var there := Shoving.rect(stack, Vector2(Pallet.SIZE.x, Pallet.SIZE.z))
		var hit := Shoving.overlap(_fork_rect(next), there)
		if hit.is_empty() or absf((next.affine_inverse() * stack.origin).x) < Balance.FORK_SIDE and absf(askew(stack, next)) < Balance.FORK_ANGLE:
			continue
		var before := Shoving.overlap(_fork_rect(now), there)
		if before.is_empty() or before.depth < hit.depth - 0.0005:
			return false
	return true


## Offene Paletten ringsum, ohne die eigenen.
func _near() -> Array[Pallet]:
	var middle := _vehicle.global_transform * Vector3(0, 0, _vehicle.fork_tip / 2.0)
	return Pallet.near(_vehicle.get_tree(), middle, Balance.PUSH_LOOK + absf(_vehicle.fork_tip) / 2.0).filter(
			func(pallet: Pallet) -> bool: return pallet.collision_layer != 0 and pallet.is_inside_tree())


## Steckte schon vorher so tief darin (alter Spielstand): Heraus darf man immer.
func _was_deeper(from: Dictionary, pallet: Pallet, hit: Dictionary) -> bool:
	var before := Shoving.overlap(from, Shoving.rect_of(pallet))
	return not before.is_empty() and before.depth >= hit.depth - 0.0005


## Gabel und Palette. false = die Gabel stößt an und die Palette gibt nicht nach.
func _thread(pallet: Pallet, now: Transform3D, next: Transform3D, delta: float) -> bool:
	var rise := next.origin.y + _vehicle.fork_height - pallet.global_position.y
	var hit := Shoving.overlap(_fork_rect(next), Shoving.rect_of(pallet))
	if hit.is_empty() or rise > pallet.height() - 0.05 or rise < -Balance.FORK_THICK:
		inside.erase(pallet)
		return true
	var side := (next.affine_inverse() * pallet.global_position).x
	var turned := askew(pallet.global_transform, next)
	if pallet in inside:
		# Drinnen führt die Gabel die Palette mit: Wer lenkt, dreht sie.
		var back := clampf(side, -Balance.FORK_SIDE, Balance.FORK_SIDE) - side
		var turn := clampf(turned, -Balance.FORK_ANGLE, Balance.FORK_ANGLE) - turned
		if absf(back) < 0.001 and absf(turn) < 0.002:
			return true
		pushes = pallet
		if Shoving.move(pallet, next.basis.x * back, turn, [_vehicle.get_rid()]):
			return true
		# Sie sitzt fest: Nur wer sie nicht noch schiefer stellt, kommt weiter.
		return absf(turned) <= absf(askew(pallet.global_transform, now)) + 0.0001 and absf(side) <= absf((now.affine_inverse() * pallet.global_position).x) + 0.0001
	if opens(rise) and absf(side) < Balance.FORK_SIDE and absf(turned) < Balance.FORK_ANGLE:
		inside.append(pallet)
		PalletNoises.enter(pallet, next * Vector3(side, _vehicle.fork_height, _vehicle.fork_tip), absf(_vehicle.speed))
		return true
	return _was_deeper(_fork_rect(now), pallet, hit) or _shove(pallet, hit, delta)


## Passt die Gabel in dieser Höhe über dem Boden der Palette in ihre Öffnungen?
static func opens(rise: float) -> bool:
	return rise < Balance.FORK_OPENING and rise > -0.03


## Schiebt sie aus dem Weg und nimmt dabei Tempo weg. Schnell getroffen rutscht und kippt, was darauf steht.
func _shove(pallet: Pallet, hit: Dictionary, delta: float) -> bool:
	var pace := Shoving.pace(pallet)
	var fast := absf(_vehicle.speed)
	if fast > Balance.PUSH_RAM:
		ram(pallet, fast)
		PalletNoises.ram(pallet, hit.at + Vector3.UP * 0.2, fast)
		_silent = 0.3
		_vehicle.jolted.emit(fast)
		_vehicle.speed = signf(_vehicle.speed) * pace * 0.5
	elif _silent <= 0.0:
		PalletNoises.bump(pallet, hit.at + Vector3.UP * 0.1, fast)
		_silent = 0.3
	if fast > pace and fast <= Balance.PUSH_RAM:
		_vehicle.speed = move_toward(_vehicle.speed, signf(_vehicle.speed) * pace, _vehicle.braking * 3.0 * delta)
	if not Shoving.shove(pallet, hit.way * (hit.depth + 0.003), hit.at, [_vehicle.get_rid()]):
		return false
	pushes = pallet
	return true


## Was ein Rempler mit der Ware macht. Eigene Funktion, weil das später allein der Host entscheidet; geschoben wird in _shove.
static func ram(pallet: Pallet, pace: float) -> void:
	pallet.shake(pace * Balance.PUSH_SHAKE)


## Kann die Gabel auf diese Höhe, oder steckt sie in Ware und Holz?
func fork_free(height: float) -> bool:
	var fork := _fork_rect(_vehicle.global_transform)
	for pallet in _near():
		if Shoving.overlap(fork, Shoving.rect_of(pallet)).is_empty():
			continue
		var was := _vehicle.fork_height - pallet.global_position.y
		var rise := height - pallet.global_position.y
		var top := pallet.height() - 0.05
		if rise > was and (was < Balance.FORK_OPENING and was > -Balance.FORK_THICK and rise >= Balance.FORK_OPENING
				or was <= -Balance.FORK_THICK and rise > -Balance.FORK_THICK and pallet not in inside):
			return false
		if rise < was and was >= top and rise < top:
			return false
	return true


## Die Gabel steckt unter dieser Palette, aber nicht weit genug zum Heben.
func shallow() -> Pallet:
	for pallet in inside:
		if is_instance_valid(pallet) and pallet.collision_layer != 0 and not _vehicle.holds_up(pallet.global_transform):
			return pallet
	return null


## Wie schief die Palette zur Gabel steht (Bogenmaß); vorn und hinten sind gleich.
static func askew(pallet: Transform3D, at: Transform3D) -> float:
	return wrapf(pallet.basis.get_euler().y - at.basis.get_euler().y + PI / 2, 0.0, PI) - PI / 2


func _boxes(at: Transform3D) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for shape in _vehicle._shapes:
		var box := shape.shape as BoxShape3D
		if shape.disabled or box == null:
			continue
		var there := at * shape.transform
		result.append({"rect": Shoving.rect(there, Vector2(box.size.x, box.size.z)),
				"low": there.origin.y - box.size.y / 2, "high": there.origin.y + box.size.y / 2})
	return result


func _fork_rect(at: Transform3D) -> Dictionary:
	var tip := _vehicle.fork_tip
	var root := _vehicle.load_z - signf(tip) * Pallet.SIZE.z / 2
	return Shoving.rect(at.translated_local(Vector3(0, 0, (tip + root) / 2)), Vector2(Balance.FORK_WIDE, absf(tip - root)))
