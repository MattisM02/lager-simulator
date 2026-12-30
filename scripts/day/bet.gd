class_name Bet
extends RefCounted
## Die Wette an der Pinnwand: Jeden Morgen hängt eine da, wer will, nimmt sie vor dem Stempeln an.
## Abgerechnet wird abends vom Verdienst des Tages. Vorher kostet sie nichts, und mehr als einen Teil davon kann
## niemand verlieren: So bleibt immer Geld für die nächste Palette.

## text: So steht sie am Brett. unit: so in der Bilanz. lost: Meldung im Moment, in dem sie platzt; ohne lost zählt
## stat und muss abends genug sein.
const LIST := {
	&"sanft": {"text": "Heute ohne Anstoßen", "lost": "Angestoßen: Wette verloren"},
	&"heil": {"text": "Heute kippt nichts um", "lost": "Umgekippt: Wette verloren"},
	&"fleiss": {"text": "Heute %d Aufträge selbst", "stat": &"own"},
}

## Was heute am Brett hängt, leer am ersten Tag. target: so viel muss es werden, sonst 0.
var id := &""
var target := 0
var taken := false
var broken := false


## Neuer Tag, neue Wette. own: so viele Aufträge hat man gestern selbst verladen.
func offer(day: int, own: int) -> void:
	id = LIST.keys()[day % LIST.size()] if day >= Balance.BET_FROM else &""
	target = maxi(own + 1, Balance.BET_OWN) if id != &"" and LIST[id].has("stat") else 0
	taken = false
	broken = false


func text() -> String:
	return Words.of(LIST[id].text) % target if target else Words.of(LIST[id].text)


## Etwas ist passiert. Wahr, wenn die Wette damit gerade geplatzt ist.
func breaks(what: StringName) -> bool:
	if not taken or broken or what != id:
		return false
	broken = true
	return true


## done: so viel vom Gezählten hat man heute geschafft.
func is_won(done: int) -> bool:
	return not broken and done >= target


## Was sie abends bringt oder kostet.
func pay(earned: int, done: int) -> int:
	return roundi(maxi(earned, 0) * (Balance.BET_WIN if is_won(done) else -Balance.BET_LOSS))


func to_save() -> Dictionary:
	return {"id": id, "target": target, "taken": taken, "broken": broken}


func from_save(data: Dictionary) -> void:
	id = data.get("id", &"")
	if not LIST.has(id):
		id = &""
	target = data.get("target", 0)
	taken = data.get("taken", false) and id != &""
	broken = data.get("broken", false)
