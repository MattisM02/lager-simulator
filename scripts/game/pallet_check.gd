class_name PalletCheck
extends Object
## Zustand einer gepackten Palette für einen Auftrag als ein Ergebnis aus einfachen Werten. Abgabe und Lohn lesen nur hier;
## ob und zu welchem Preis sie so weggeht, entscheiden sie selbst.

## Stapelnote. Obst und leere Paletten stehen immer FIRM.
enum {SHAKY, FIRM, NEAT, BONDED}


## {complete: alles richtig, ordered: bestellte Packungen, right: davon da, missing: {Ware: fehlen}, extra: {bestellte Ware: zu viel},
## wrong: {nicht bestellte Ware: Anzahl}, broken: eingedrückte Packungen, grade: Stapelnote, risk: 0 fest bis 1 kippt}
static func of(order: Order, pallet: Pallet) -> Dictionary:
	var contents := pallet.contents() if pallet else {}
	var result := {"complete": false, "ordered": 0, "right": 0, "missing": {}, "extra": {}, "wrong": {}, "broken": 0, "grade": FIRM, "risk": 0.0}
	for good: StringName in order.lines:
		var wanted: int = order.lines[good]
		var there: int = contents.get(good, 0)
		result.ordered += wanted
		result.right += mini(there, wanted)
		if there < wanted:
			result.missing[good] = wanted - there
		elif there > wanted:
			result.extra[good] = there - wanted
	for good: StringName in contents:
		if not order.lines.has(good):
			result.wrong[good] = contents[good]
	result.complete = result.missing.is_empty() and result.extra.is_empty() and result.wrong.is_empty()
	if pallet and pallet.stack:
		var stack := pallet.stack
		result.broken = stack.hurt()
		result.risk = stack.risk()
		if result.risk >= 0.5:
			result.grade = SHAKY
		elif result.broken == 0 and stack.density() >= Balance.NEAT_DENSITY:
			result.grade = BONDED if stack.bond() >= Balance.BOND_SHARE else NEAT
	return result
