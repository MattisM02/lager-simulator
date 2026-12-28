extends SceneTree
## Startet die Vermittlung für Codes. Nur für diesen Rechner, solange nicht „offen“ dabeisteht:
##   godot --headless --path . -s res://tools/matchmaker.gd -- [port=47820] [offen]

var _maker := Matchmaker.new()


func _initialize() -> void:
	Engine.max_fps = 60
	var port := NetRules.MATCHMAKER_PORT
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("port="):
			port = int(arg.get_slice("=", 1))
	if not _maker.open(port, "offen" not in args):
		printerr("Anschluss %d ist belegt" % port)
		quit(1)
		return
	print("Vermittlung auf %s:%d" % ["*" if "offen" in args else "127.0.0.1", _maker.port])


func _process(delta: float) -> bool:
	_maker.poll(delta)
	return false
