extends TestCase
## Der alte Spielstand überlebt ein missglücktes Laden und jede neue Fassung.

const PATH := "user://test_schutz.dat"


func clean_up() -> void:
	SaveGuard.copy = DirAccess.copy_absolute
	for file in DirAccess.get_files_at("user://"):
		if file.begins_with(PATH.get_file()):
			DirAccess.remove_absolute("user://" + file)
	await super()


## Ein Spiel, das diesen Stand lädt wie beim Start.
func _load(data: Dictionary, backed_up := true) -> Game:
	var game: Game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game._saved = data
	game._backed_up = backed_up
	add_child(game)
	return game


func _read(path: String) -> Dictionary:
	return FileAccess.open(path, FileAccess.READ).get_var()


func test_a_whole_save_may_be_replaced() -> void:
	var first: Game = add_scene("res://scenes/main.tscn")
	await physics_frames(5)
	var save := first.to_save()
	first.free()
	check(save.edition == SaveGuard.edition() and save.edition != "", "Fassung fehlt im Spielstand")
	var game := _load(save)
	await physics_frames(5)
	check(game.may_save, "Ganzer Stand gesperrt: %s" % SaveGuard.missing(save, game.to_save()))
	game._write_save(game.to_save(), PATH)
	check(FileAccess.file_exists(PATH), "Nichts gesichert")


func test_an_unfinished_load_never_touches_the_old_save() -> void:
	var game: Game = add_scene("res://scenes/main.tscn")
	await physics_frames(5)
	var save := game.to_save()
	Game._write_file(save, PATH)
	# So sieht das Spiel aus, wenn das Laden abbricht: Halle leer.
	var empty := save.duplicate(true)
	empty.racks = []
	empty.floors = []
	check(SaveGuard.missing(save, empty) == &"stores", "Leere Halle fällt nicht auf")
	empty = save.duplicate(true)
	empty.floors[0][1].fill(null)
	check(SaveGuard.missing(save, empty) == &"pallets", "Fehlende Ware fällt nicht auf")
	check(SaveGuard.missing(save, save) == &"", "Ganzer Stand fällt auf")
	game.may_save = false
	game._write_save(empty, PATH)
	game._save_aside(empty, PATH)
	game._finish_saving()
	check(_read(PATH).floors == save.floors, "Alter Stand überschrieben")


func test_errors_while_loading_are_noticed() -> void:
	var guard := SaveGuard.new()
	guard._log_error("", "", 0, "", "", false, Logger.ERROR_TYPE_WARNING, [])
	check(not guard.has_slipped(), "Eine Warnung sperrt")
	guard._log_error("", "", 0, "", "", false, Logger.ERROR_TYPE_SCRIPT, [])
	check(guard.has_slipped(), "Abbruch bleibt unbemerkt")


## Wird nicht gesichert, steht das bleibend da, auch über der Pause, in beiden Sprachen.
func test_the_player_sees_that_nothing_is_saved() -> void:
	var game: Game = add_scene("res://scenes/main.tscn")
	var hud: Hud = game.get_node("Hud")
	await physics_frames(5)
	check(game.may_save and not hud._save_warning.visible, "Warnt ohne Grund: %s" % game.save_trouble())
	game.may_save = false
	await physics_frames(60 * 6)
	check(hud._save_warning.is_visible_in_tree() and hud._save_warning._text.text == game.save_trouble(), "Gesperrt, aber keine Warnung")
	hud._pause.open()
	await physics_frames(5)
	check(hud._save_warning.is_visible_in_tree(), "Pause verdeckt die Warnung")
	hud._pause.close()
	game.may_save = true
	await physics_frames(5)
	check(not hud._save_warning.visible, "Warnung bleibt stehen")
	var english: Translation = load("res://translations/en/oberflaeche.po")
	# Dort liegt ein Ordner: Die fertige Datei lässt sich nicht an ihren Platz schieben.
	DirAccess.make_dir_absolute(PATH)
	Game._write_file({"money": 1}, PATH)
	DirAccess.remove_absolute(PATH)
	await physics_frames(5)
	check(hud._save_warning.is_visible_in_tree(), "Schreiben schlägt fehl, aber keine Warnung")
	check(english.get_message(game.save_trouble()) != &"", "Fehlgeschlagen: nicht übersetzt")
	game.may_save = false
	check(english.get_message(game.save_trouble()) != &"", "Gesperrt: nicht übersetzt")
	Game._write_file({"money": 1}, PATH)
	check(not Game.write_failed, "Gelungenes Schreiben zählt nicht")


func test_a_new_edition_keeps_a_copy_of_the_old_save() -> void:
	var old := {"version": Game.SAVE_VERSION, "money": 1234}
	Game._write_file(old, PATH)
	check(SaveGuard.back_up(PATH, old) and _read(PATH + ".sicherung").money == 1234, "Keine Kopie")
	old.money = 99
	Game._write_file(old, PATH)
	check(SaveGuard.back_up(PATH, old) and _read(PATH + ".sicherung").money == 1234 and _read(PATH + ".sicherung2").money == 99, "Ältere Kopie überschrieben")
	old.edition = SaveGuard.edition()
	check(SaveGuard.back_up(PATH, old) and not FileAccess.file_exists(PATH + ".sicherung3"), "Kopie ohne neue Fassung")


func test_without_a_copy_nothing_is_saved() -> void:
	var first: Game = add_scene("res://scenes/main.tscn")
	await physics_frames(5)
	var old := first.to_save()
	first.free()
	old.edition = "alt"
	Game._write_file(old, PATH)
	SaveGuard.copy = func(_from: String, _to: String) -> Error: return ERR_CANT_CREATE
	var copied := SaveGuard.back_up(PATH, old)
	check(not copied and not FileAccess.file_exists(PATH + ".sicherung"), "Misslungene Kopie fällt nicht auf")
	var game := _load(old.duplicate(true), copied)
	await physics_frames(5)
	check(not game.may_save, "Ohne Kopie darf gesichert werden")
	game.money += 500
	game._write_save(game.to_save(), PATH)
	game._save_aside(game.to_save(), PATH)
	game._finish_saving()
	check(_read(PATH) == old, "Alter Stand verändert")
