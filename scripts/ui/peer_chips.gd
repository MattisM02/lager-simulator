class_name PeerChips
extends HBoxContainer
## Kleine Schilder mit Namen in Spielerfarbe, etwa wer sich eine Karte wünscht oder etwas vorschlägt.

var _shown: Array = []


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	alignment = ALIGNMENT_CENTER
	add_theme_constant_override("separation", 4)


## Nur in einer Runde; allein bleibt es leer.
func show_peers(peers: Array) -> void:
	var net := NetSession.current
	var now := peers.filter(func(peer: int) -> bool: return net != null and net.people.has(peer))
	if now == _shown:
		return
	_shown = now
	for chip in get_children():
		remove_child(chip)
		chip.queue_free()
	for peer: int in now:
		var color: Color = PlayerLook.of(peer).vest
		var chip := Ui.panel(self, Ui.box(color.darkened(0.45), 6, 3))
		chip.mouse_filter = MOUSE_FILTER_IGNORE
		var text := Ui.label(chip, Ui.SMALL, Color.WHITE, Ui.BOLD)
		text.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		text.text = net.people[peer]
