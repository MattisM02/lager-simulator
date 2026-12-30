class_name SaveWarning
extends PanelContainer
## Oben in der Bildmitte, solange nichts gesichert wird: Niemand soll still Fortschritt verlieren. Verschwindet erst, wenn
## wieder gesichert wird, und bleibt auch über der Pause stehen.

const WIDTH := 600.0

var _game: Game
var _text: Label


func _init(game: Game) -> void:
	_game = game
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 50
	add_theme_stylebox_override("panel", Ui.glass(12, Ui.BAD))
	_text = Ui.label(self, Ui.BODY, Ui.BAD, 600)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.custom_minimum_size.x = WIDTH - 24
	refresh()


func _process(_delta: float) -> void:
	refresh()


func refresh() -> void:
	var trouble := _game.save_trouble()
	visible = trouble != ""
	if _text.text != trouble:
		_text.text = trouble
