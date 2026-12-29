class_name VoiceSign
extends Control
## Unten links: das eigene Mikrofon. Durchgestrichen, wenn es aus oder stumm ist, still, wenn es bereit ist, und leuchtend
## gefüllt mit wachsendem Ring, solange andere einen hören. Nur in einer Runde zu sehen.

const SIDE := 46.0

var _glyph := Glyph.new(&"mikro_aus", 26)
var _level := 0.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(SIDE, SIDE)
	add_child(_glyph)
	_glyph.set_anchors_and_offsets_preset(PRESET_CENTER)
	hide()


func _process(delta: float) -> void:
	var net := NetSession.current
	visible = net != null and net.stage == NetSession.Stage.PLAY and net.world != null
	if not visible:
		return
	var voice := net.voice
	var ready := Voice.mode != Voice.Mode.OFF and not voice.muted and not voice._told
	_glyph.id = &"mikro" if ready else &"mikro_aus"
	_glyph.color = Ui.INK if voice.sending else Ui.TEXT if ready else Ui.MUTED
	var goal := clampf(inverse_lerp(-50.0, -10.0, voice.level), 0.0, 1.0) if voice.sending else 0.0
	_level = lerpf(_level, goal, 1.0 - exp(-14.0 * delta))
	queue_redraw()


func _draw() -> void:
	var sends := NetSession.current != null and NetSession.current.voice.sending
	if sends:
		draw_circle(size / 2, SIDE / 2 + 1 + 9.0 * _level, Color(Ui.ACCENT, 0.35), true, -1.0, true)
	draw_circle(size / 2, SIDE / 2, Ui.ACCENT if sends else Ui.GLASS, true, -1.0, true)
