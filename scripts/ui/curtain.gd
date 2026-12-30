class_name Curtain
extends CanvasLayer
## Startbild. Dahinter wird alles einmal gezeichnet, was später plötzlich ins Bild kommt: Die
## Grafikkarte übersetzt ihre Programme dann jetzt und nicht als Ruckler mitten im Spiel.

## Der Vorhang ist weg, das Spiel ist zu sehen.
signal lifted

const COLOR := Color(0.045, 0.06, 0.09)
const LOGO := preload("res://assets/logo.png")
const LOGO_HEIGHT := 112.0
## Blickpunkte: Planung, Regalgang, Tore, Hof, Straße. [von, nach]
const VIEWS := [
	[Vector3(0, 30, 24), Vector3(0, 0, 0)], [Vector3(6, 1.7, 9), Vector3(-14, 1.5, 4)],
	[Vector3(-14, 1.7, 0), Vector3(-15, 1.5, -20)], [Vector3(-4, 1.7, -40), Vector3(-12, 2, -28)],
	[Vector3(0, 1.7, -22), Vector3(12, 2, -60)],
]

@onready var _game: Game = get_parent()
var _loading: Label
var _place: Label


func _place_text() -> String:
	return tr("Standort %d · %s") % [Site.current + 1, Site.title()]


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _place:
		_place.text = _place_text()


func _ready() -> void:
	layer = 100
	var back := ColorRect.new()
	back.color = COLOR
	back.theme = Ui.theme()
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var picture := TextureRect.new()
	picture.texture = Site.picture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	# Abgedunkelt, damit die Schrift auf jedem Himmel zu lesen ist.
	picture.modulate = Color(0.5, 0.5, 0.55)
	back.add_child(picture)
	var rows := VBoxContainer.new()
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	rows.set_anchors_preset(Control.PRESET_FULL_RECT)
	# Im Himmel über der Halle, nicht auf den Lkw, und über der Zeile mit dem Spielstand im Menü.
	rows.anchor_bottom = 0.28
	back.add_child(rows)
	var logo := TextureRect.new()
	logo.texture = LOGO
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	logo.custom_minimum_size.y = LOGO_HEIGHT
	rows.add_child(logo)
	var place := Label.new()
	place.text = _place_text()
	_place = place
	place.add_theme_font_override("font", Ui.title_font())
	place.add_theme_font_size_override("font_size", Ui.TITLE)
	place.add_theme_color_override("font_color", Color(0.98, 0.7, 0.1))
	place.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(place)
	# Der erste Start dauert am längsten; ohne ein Wort sähe das Bild eingefroren aus.
	_loading = Ui.label(back, Ui.BODY, Ui.TEXT)
	_loading.text = "Lädt …"
	_loading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_loading.anchor_top = 0.4
	_loading.anchor_bottom = 0.4
	_warm_up(back)


func _warm_up(back: Control) -> void:
	var view := get_viewport()
	# Erst das Startbild allein zeigen: Das erste Bild der Halle kann Sekunden dauern.
	view.disable_3d = true
	for i in 2:
		await RenderingServer.frame_post_draw
	view.disable_3d = false
	_game.warm_up = true
	var eye := Camera3D.new()
	_game.add_child(eye)
	var before := view.get_camera_3d()
	eye.make_current()
	var samples: Node3D = (_game.get_node("Planner") as Planner).samples()
	eye.add_child(samples)
	samples.position = Vector3(0, -1.5, -9)
	var views := VIEWS.duplicate()
	var lifts: Array[Forklift] = []
	for vehicle in get_tree().get_nodes_in_group("vehicles"):
		if vehicle is Forklift:
			var lift: Forklift = vehicle
			lifts.append(lift)
			lift.warm_up = true
			var seat := lift.to_global(lift.seat + Vector3.UP * 0.8)
			views.append([seat, seat - lift.global_basis.z * 5.0 + Vector3.DOWN])
	await _build_vehicles(eye)
	_draw_letters(eye)
	for spot: Array in views:
		eye.look_at_from_position(spot[0], spot[1])
		for i in 2:
			await RenderingServer.frame_post_draw
	if eye.current and is_instance_valid(before):
		before.make_current()
	eye.queue_free()
	# Bliebe einer an, zeichnete er seine Spiegel das ganze Spiel über, auch ohne Fahrer.
	for lift in lifts:
		lift.warm_up = false
	_game.warm_up = false
	LodStore.save()
	for i in 2:
		await RenderingServer.frame_post_draw
	_loading.hide()
	# Die Ankunft an einem neuen Standort darf einen Moment wirken.
	if _game.arrived:
		await get_tree().create_timer(1.3).timeout
	elif _game._keeps_save() and not TitleMenu.skip:
		await _show_title(back)
	TitleMenu.skip = false
	var fade := create_tween()
	fade.tween_property(back, "modulate:a", 0.0, 0.35)
	fade.tween_callback(lifted.emit)
	fade.tween_callback(queue_free)


## Baut jedes Fahrzeug einmal, neu und abgenutzt. Die Netze teilen sich später alle seiner Art: Ohne das hielte der erste
## gekaufte Stapler das Spiel eine Viertelsekunde an.
func _build_vehicles(eye: Node3D) -> void:
	for kind: GDScript in [HandJack, PalletJack, LongJack, TwinJack, Forklift, Scrubber, Bicycle]:
		for worn in 2:
			var sample: Vehicle = kind.new()
			if sample.worn < 0:
				sample.worn = worn
			elif sample.worn != worn:
				sample.free()
				continue
			sample.process_mode = Node.PROCESS_MODE_DISABLED
			sample.position = Vector3(0, -2.0, -12)
			eye.add_child(sample)
			sample.remove_from_group("vehicles")
			await get_tree().process_frame


## Godot malt jeden Buchstaben erst, wenn er zum ersten Mal vorkommt. Bei „+24 Nektarinen“ über der Lieferung
## stünde das Bild dafür einen Augenblick.
static func _draw_letters(eye: Node3D) -> void:
	var letters := {}
	for letter in "0123456789+−.,!%×€ ABCDEFGHIJKLMNOPQRSTUVWXYZÄÖÜabcdefghijklmnopqrstuvwxyzäöüß" \
			+ "".join(Goods.all().keys().map(Goods.title)):
		letters[letter] = true
	var label := Geo.sign_text(eye, "".join(letters.keys()), Vector3(0, -2.0, -12), 0.16)
	label.outline_size = Game.RISE_OUTLINE


## Das Lager wartet hinter dem Titelbild und wird so lange auch nicht gezeichnet.
func _show_title(back: Control) -> void:
	process_mode = PROCESS_MODE_ALWAYS
	var view := get_viewport()
	var busy := _game.player.in_menu
	_game.player.in_menu = true
	get_tree().paused = true
	view.disable_3d = true
	var menu := TitleMenu.new(_game, _game.loaded)
	back.add_child(menu)
	menu.create_tween().tween_property(menu, "modulate:a", 1.0, 0.25).from(0.0)
	await menu.entered
	menu.queue_free()
	view.disable_3d = false
	# Der Druck, der hierher führte, soll im Lager nichts mehr auslösen.
	for i in 2:
		await get_tree().physics_frame
	await RenderingServer.frame_post_draw
	get_tree().paused = false
	_game.player.in_menu = busy
