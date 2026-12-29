class_name StackSigns
extends HBoxContainer
## Unten rechts, solange man zu Fuß Regalware stapelt: was als Nächstes kommt, wie hoch die Palette ist und wie fest sie steht.

var _game: Game
var _pictures: Dictionary
var _next := PackSigns.Next.new()
var _height := PackSigns.Height.new()
var _stand := PackSigns.Stand.new()
var _shown := []


func _init(game: Game, pictures: Dictionary) -> void:
	_game = game
	_pictures = pictures
	mouse_filter = MOUSE_FILTER_IGNORE
	alignment = ALIGNMENT_END
	add_theme_constant_override("separation", 8)
	for part: Control in [_next, _height, _stand]:
		part.size_flags_vertical = SIZE_SHRINK_END
		add_child(part)
	hide()


func refresh(wanted: bool) -> void:
	var pallet := _game.player.stack_at_hand() if wanted and not _game.player.vehicle else null
	var order := Order.best_for(_game.orders, pallet, _game.player.carried) if pallet else null
	visible = order != null and order.is_stacked()
	if not visible:
		return
	var stack := pallet.stack
	_height.show_height(Pallet.SIZE.y + (stack.height() if stack else 0.0))
	_stand.show_state(state_of(pallet))
	var now := [order, pallet.crates.size()]
	if now == _shown:
		return
	_shown = now
	var there := pallet.contents()
	var left := {}
	for good: StringName in order.lines:
		if order.lines[good] > there.get(good, 0):
			left[good] = order.lines[good] - there.get(good, 0)
	var grips := Stack.grips_of(left)
	_next.visible = not grips.is_empty()
	_next.show_packs(grips.slice(0, 3).map(func(grip: Array) -> Dictionary:
		return {"picture": _pictures.get(grip[0]), "count": grip[1], "fragile": Breakage.can_break(grip[0])}))


## Knarzt es schon, steht die Plakette auf „kippt“.
static func state_of(pallet: Pallet) -> int:
	if pallet.is_warning():
		return Stack.BAD
	return Stack.SHAKY if pallet.stack and (pallet.stack.tilt() >= 0.5 or pallet.stack.pieces.any(func(piece: Stack.Piece) -> bool: return piece.risk >= 0.5)) else Stack.GOOD
