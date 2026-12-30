class_name Wardrobe
extends RefCounted
## Was die Spielfigur besitzt und trägt, und die Münzen für den Automaten. Münzen gibt es nur über Golden, also durchs Spielen:
## Mit echtem Geld hat hier nichts zu tun, und so bleibt es.

signal changed
signal won(id: StringName)

var coins := 0
## Gewonnene Teile in der Reihenfolge, in der sie kamen.
var owned: Array[StringName] = []
## Platz -> Teil, siehe Wearables.SLOTS.
var worn := {}
## Gesicht und Körper, siehe Looks.
var look := {}
## Gewonnen, aber am Spind noch nicht angesehen.
var fresh: Array[StringName] = []


func earn(amount: int) -> void:
	coins += amount
	changed.emit()


func has(id: StringName) -> bool:
	return id in owned


func missing(tier: int) -> Array[StringName]:
	return Wearables.of_tier(tier).filter(func(id: StringName) -> bool: return not has(id))


func missing_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	result.assign(Wearables.LIST.keys().filter(func(id: StringName) -> bool: return not has(id)))
	return result


func is_complete() -> bool:
	return Wearables.LIST.keys().all(has)


func can_pull() -> bool:
	return coins > 0 and not is_complete()


## Die Chance jeder Stufe beim nächsten Zug. Genau so wird gelost, und genau so steht es am Automaten.
func chances() -> Array[float]:
	var result: Array[float] = []
	var sum := 0.0
	for tier in Wearables.TIERS.size():
		result.append(Balance.WEAR_CHANCES[tier] if missing(tier) else 0.0)
		sum += result[tier]
	if sum > 0.0:
		for tier in result.size():
			result[tier] /= sum
	return result


## Eine Münze einwerfen und ziehen. Doppeltes gibt es nicht. Leer, wenn es nicht geht.
func pull(rng: RandomNumberGenerator) -> StringName:
	if not can_pull():
		return &""
	var odds := chances()
	var at := rng.randf()
	var tier := -1
	for i in odds.size():
		if odds[i] > 0.0:
			tier = i
			at -= odds[i]
			if at < 0.0:
				break
	var left := missing(tier)
	var id := left[rng.randi_range(0, left.size() - 1)]
	coins -= 1
	owned.append(id)
	fresh.append(id)
	won.emit(id)
	changed.emit()
	return id


func put_on(id: StringName) -> void:
	if not has(id):
		return
	worn[Wearables.LIST[id].slot] = id
	changed.emit()


func take_off(slot: StringName) -> void:
	if worn.erase(slot):
		changed.emit()


func is_worn(id: StringName) -> bool:
	return worn.get(Wearables.LIST[id].slot, &"") == id


func restyle(to: Dictionary) -> void:
	look = to
	changed.emit()


## Am Spind angesehen.
func note_seen() -> void:
	fresh.clear()


## Alles, was man von der Figur sieht: klein genug, um es Mitspielern zu schicken. Avatar.wear() versteht es.
func shown() -> Dictionary:
	return {"worn": worn.duplicate(), "look": look.duplicate()}


func to_save() -> Dictionary:
	return {"coins": coins, "owned": owned.duplicate(), "worn": worn.duplicate(), "fresh": fresh.duplicate(), "look": look.duplicate()}


## Kennt diese Fassung ein Teil nicht, bleibt es im Besitz und wird nur nicht getragen.
func from_save(data: Dictionary) -> void:
	coins = maxi(data.get("coins", 0), 0)
	owned.assign(data.get("owned", []))
	fresh.assign((data.get("fresh", []) as Array).filter(func(id: Variant) -> bool: return Wearables.LIST.has(id)))
	look = Looks.checked(data.get("look", {}))
	worn = {}
	var kept: Dictionary = data.get("worn", {})
	for slot: Variant in kept:
		if Wearables.LIST.has(kept[slot]) and has(kept[slot]) and Wearables.LIST[kept[slot]].slot == slot:
			worn[slot] = kept[slot]
