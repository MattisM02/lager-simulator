class_name TestCase
extends Node
## Basis aller Tests. Der Runner hängt sie in den Baum und ruft jede Methode test_* auf;
## Tests dürfen await benutzen.

var _failures: PackedStringArray = []


func check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


## Instanziiert eine Szene unter dem Test. Sie wird nach dem Test wieder entfernt.
func add_scene(path: String) -> Node:
	var node: Node = (load(path) as PackedScene).instantiate()
	add_child(node)
	if node is Game and not starts_new:
		_hand_out_jack(node)
	return node


## Das Spiel beginnt mit der Hand-Ameise. Die meisten Tests handeln von später: Dort steht an ihrer Stelle die Ameise.
var starts_new := false


func _hand_out_jack(game: Game) -> void:
	game.hall.open_zone(&"gang_1")
	game.hall.open_zone(&"obst")
	for old in get_tree().get_nodes_in_group("vehicles"):
		if old is HandJack and game.is_ancestor_of(old):
			var jack := game.add_vehicle(PalletJack.new(), old.global_position, old.global_rotation.y)
			old.get_parent().move_child(jack, old.get_index())
			old.free()
			game.fit_out_aisle(true)


func physics_frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func take_failures() -> PackedStringArray:
	var result := _failures.duplicate()
	_failures.clear()
	return result


func clean_up() -> void:
	# Was ein Test einstellt, gilt nicht für den nächsten.
	Settings.close()
	Goods.shelved = true
	for child in get_children():
		child.queue_free()
	await get_tree().process_frame


## Was wirklich zu lesen ist: übersetzt und, wo eingestellt, in Großbuchstaben.
func seen(part: Node) -> String:
	var text: String = part.atr(part.text)
	return text.to_upper() if part.get("uppercase") else text


## Kein Text läuft über seinen Rahmen, nichts ragt aus dem Bild.
func check_fits(part: Control) -> void:
	var screen := part.get_viewport_rect().grow(1)
	var labels := part.find_children("*", "Label", true, false)
	check(not labels.is_empty(), "%s ohne Text" % part)
	for label: Label in labels:
		if not label.is_visible_in_tree() or label.text == "":
			continue
		if _is_beside_the_tree(label):
			continue
		var rect := label.get_global_rect()
		var wide := label.get_theme_font("font").get_string_size(seen(label), HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
		wide += label.get_theme_stylebox("normal").get_minimum_size().x
		check(label.autowrap_mode != TextServer.AUTOWRAP_OFF or wide <= label.size.x + 1.0,
				"„%s“ ist %d breit, hat aber nur %d" % [seen(label), wide, label.size.x])
		if not _rolls_out(label):
			check(screen.encloses(rect), "„%s“ ragt aus dem Bild: %s" % [seen(label), rect])
		var frame := label.get_parent_control()
		while frame and not (frame is PanelContainer or frame is Button):
			frame = frame.get_parent_control()
		if frame:
			check(frame.get_global_rect().grow(1).encloses(rect), "„%s“ ragt aus seinem Rahmen: %s in %s" % [seen(label), rect, frame.get_global_rect()])


## Zeigt der Baum der Ausbauten nur einen Bereich, liegen die anderen daneben und lassen sich heranschieben.
func _is_beside_the_tree(part: Control) -> bool:
	var above := part.get_parent()
	while above and not above is SkillTree:
		above = above.get_parent()
	return above is SkillTree and not (above as SkillTree).shows_all() and not (above as SkillTree).get_global_rect().encloses(part.get_global_rect())


## Was in einer Rollfläche gerade außerhalb liegt, ist nicht zu sehen und lässt sich herbeirollen.
func _rolls_out(part: Control) -> bool:
	var above := part.get_parent()
	while above is Control:
		if above is ScrollContainer:
			return not (above as Control).get_global_rect().encloses(part.get_global_rect())
		above = above.get_parent()
	return false


## Aller sichtbare Text eines Teils der Anzeige.
func texts_of(part: Control) -> String:
	var result: PackedStringArray = []
	for label: Label in part.find_children("*", "Label", true, false):
		if label.is_visible_in_tree():
			result.append(seen(label))
	for button: Button in part.find_children("*", "Button", true, false):
		if button.is_visible_in_tree():
			result.append(seen(button))
	for cap: KeyCap in part.find_children("*", "KeyCap", true, false):
		if cap.is_visible_in_tree():
			result.append(cap.text)
	return "\n".join(result)
