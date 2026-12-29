class_name VoiceMouth
extends AudioStreamPlayer3D
## Der Mund eines Mitspielers: Die Stimme kommt aus der Figur, wird mit der Entfernung leiser und hinter Wänden dumpf.
## Steht an der Figur und geht mit ihr.

const HEIGHT := 1.6

var voice := VoiceStream.new()
## Vom Hörer eingestellt, 0 bis 2.
var share := 1.0
## 0 freie Sicht, 1 hinter der Wand.
var wall := 0.0

var _wall_seen := 0.0
var _look := 0.0
var _idle := 0.0
var _room := 0
var _sign: GlyphSprite
## Zum Messen: Blöcke, die der Lautsprecher nahm und die er nicht nahm, und wie oft er mitten im Satz leerlief.
var given := 0
var refused := 0
var dry := 0
var _skips := 0


func _init() -> void:
	name = "Mouth"
	position.y = HEIGHT
	bus = &"Stimmen"
	var line := AudioStreamGenerator.new()
	line.mix_rate = VoiceCodec.RATE
	line.buffer_length = 0.2
	stream = line
	# Verlauf und Dämpfung rechnet db(), die Engine macht nur noch die Richtung.
	attenuation_model = ATTENUATION_DISABLED
	attenuation_filter_cutoff_hz = 20500
	process_mode = PROCESS_MODE_ALWAYS


func _ready() -> void:
	panning_strength = SoundMix.panning()
	_sign = GlyphSprite.new(0.26)
	_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sign.modulate = Ui.ACCENT
	_sign.layers = Layers.FLOATING
	_sign.visibility_range_end = NetRules.TAG_RANGE
	get_parent().add_child(_sign)


## Lautstärke in dB nach Entfernung und Wand; ab VOICE_RANGE ist Ruhe.
static func db(distance: float, behind: float) -> float:
	if distance >= NetRules.VOICE_RANGE:
		return -80.0
	var far := maxf(log(distance / NetRules.VOICE_NEAR) / log(2.0), 0.0) if distance > 0.0 else 0.0
	var end := smoothstep(NetRules.VOICE_RANGE, NetRules.VOICE_RANGE * NetRules.VOICE_FADE, distance)
	return NetRules.VOICE_DB - NetRules.VOICE_DROP * far + NetRules.VOICE_WALL_DB * behind + linear_to_db(maxf(end, 0.0001))


static func cut(distance: float, behind: float) -> float:
	return lerpf(lerpf(NetRules.VOICE_CUT_NEAR, NetRules.VOICE_CUT_FAR, clampf(distance / NetRules.VOICE_RANGE, 0.0, 1.0)), NetRules.VOICE_CUT_WALL, behind)


## 1 eine Wand (anderer Raum), VOICE_RACK ein Regal, 0 nichts dazwischen.
static func between(camera: Camera3D, at: Vector3) -> float:
	var ear := camera.global_position
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(ear, at, Layers.WORLD))
	if hit.is_empty():
		return 0.0
	return 1.0 if Noises.room_at(ear) != Noises.room_at(at) else NetRules.VOICE_RACK


func _physics_process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera and voice.speaking:
		_look -= delta
		if _look <= 0.0:
			_look = NetRules.VOICE_LOOK
			_wall_seen = between(camera, global_position)
		wall = move_toward(wall, _wall_seen, delta * 4.0)
		var distance := camera.global_position.distance_to(global_position)
		volume_db = db(distance, wall) + linear_to_db(maxf(share * share, 0.0001))
		voice.cutoff = cut(distance, wall)
	_feed(delta)
	_sign.id = &"ton" if voice.speaking else &""
	if voice.speaking:
		_sign.position.y = (get_parent() as RemotePlayer).tag_height() + 0.26
		_sign.scale = Vector3.ONE * (1.0 + minf(voice.loud * 2.0, 0.35))


func _feed(delta: float) -> void:
	if not voice.speaking and not voice.is_ready():
		_idle += delta
		if _idle > 1.0 and playing:
			stop()
		return
	_idle = 0.0
	if not playing:
		play()
	var line := get_stream_playback() as AudioStreamGeneratorPlayback
	if line == null:
		return
	# Wie viel hineinpasst, rundet die Engine auf; gleich nach dem Anfang ist alles frei.
	_room = maxi(_room, line.get_frames_available())
	if voice.speaking:
		dry += maxi(line.get_skips() - _skips, 0)
	_skips = line.get_skips()
	if not voice.speaking:
		# Der Vorrat am Lautsprecher beginnt mit Stille. Sonst holte er alles Bereitliegende auf einmal ab, und schon die
		# erste Schwankung hinterließe ein Loch.
		var silence := PackedVector2Array()
		silence.resize(maxi(int(VoiceCodec.RATE * NetRules.VOICE_LEAD) - VoiceCodec.BLOCK - (_room - line.get_frames_available()), 0))
		line.push_buffer(silence)
	while _room - line.get_frames_available() < VoiceCodec.RATE * NetRules.VOICE_LEAD:
		var block := voice.pull()
		if block.is_empty():
			return
		var frames := PackedVector2Array()
		frames.resize(block.size())
		for i in block.size():
			frames[i] = Vector2(block[i], block[i])
		if not line.push_buffer(frames):
			refused += 1
			return
		given += 1
