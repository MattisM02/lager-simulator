class_name SkillSearch
## Findet Ausbauten nach Name, Bereich und Suchwörtern, deutsch und englisch zugleich, und verzeiht kleine Tippfehler.


## Klein geschrieben, Umlaute als Grundbuchstabe, nur Buchstaben, Ziffern und einzelne Leerzeichen.
static func fold(text: String) -> String:
	var plain := text.to_lower()
	for pair: Array in [["\u00e4", "a"], ["\u00f6", "o"], ["\u00fc", "u"], ["\u00df", "ss"], ["ae", "a"], ["oe", "o"], ["ue", "u"]]:
		plain = plain.replace(pair[0], pair[1])
	var kept := ""
	for letter in plain:
		kept += letter if letter in "abcdefghijklmnopqrstuvwxyz0123456789" else " "
	return " ".join(kept.split(" ", false))


## Alle Treffer, den besten zuerst. Jedes Wort der Eingabe muss passen.
static func find(text: String, areas: Dictionary, nodes: Dictionary) -> Array[StringName]:
	var asked := fold(text).split(" ", false)
	var marks := {}
	for id: StringName in nodes:
		var data: Dictionary = nodes[id]
		var area: Dictionary = areas[data.area]
		# Der Name zählt mehr als die Suchwörter, die mehr als der Bereich.
		var fields := [[_both(data.name), 3.0], [data.get("words", ""), 2.0], [_both(area.name) + " " + area.get("words", ""), 1.5]]
		var sum := 0.0
		for word: String in asked:
			var best := 0.0
			for field: Array in fields:
				for there: String in fold(field[0]).split(" ", false):
					best = maxf(best, _match(word, there) * field[1])
			if best == 0.0:
				sum = 0.0
				break
			sum += best
		if sum > 0.0:
			marks[id] = sum
	var order := nodes.keys()
	var hits: Array[StringName] = []
	hits.assign(marks.keys())
	hits.sort_custom(func(a: StringName, b: StringName) -> bool:
		return marks[a] > marks[b] or marks[a] == marks[b] and order.find(a) < order.find(b))
	return hits


static func _both(name: String) -> String:
	return name + " " + Words.in_english(name)


## 0 = passt nicht, sonst umso mehr, je genauer.
static func _match(asked: String, there: String) -> float:
	if there == asked:
		return 1.0
	if there.begins_with(asked):
		return 0.9
	if asked.length() >= 2 and there.contains(asked):
		return 0.7
	var slips := 0 if asked.length() < 4 else 1 if asked.length() < 7 else 2
	# Auch der Anfang eines längeren Worts darf vertippt sein.
	if slips > 0 and there.length() >= asked.length() - slips:
		for longer in range(-slips, slips + 1):
			if _distance(asked, there.left(asked.length() + longer)) <= slips:
				return 0.4
	return 0.0


## So viele Buchstaben muss man ändern, einfügen, weglassen oder mit dem Nachbarn tauschen.
static func _distance(a: String, b: String) -> int:
	var before: Array = []
	var last: Array = range(b.length() + 1)
	for i in range(1, a.length() + 1):
		var now := [i]
		for k in range(1, b.length() + 1):
			var cost := 0 if a[i - 1] == b[k - 1] else 1
			var least: int = mini(mini(last[k] + 1, now[k - 1] + 1), last[k - 1] + cost)
			if i > 1 and k > 1 and a[i - 1] == b[k - 2] and a[i - 2] == b[k - 1]:
				least = mini(least, before[k - 2] + 1)
			now.append(least)
		before = last
		last = now
	return last[-1]
