class_name Dust
## Staub, der beim Aufsetzen schwerer Dinge kurz am Boden aufwirbelt.

static var _mesh: QuadMesh


## Wolke rund um eine Fläche am Boden, size in Metern entlang der Achsen von parent.
## strength unter 1: kleiner, langsamer und durchsichtiger.
static func puff(parent: Node, at: Vector3, size: Vector2, turn := 0.0, strength := 1.0) -> void:
	var cloud := CPUParticles3D.new()
	cloud.name = "Dust"
	cloud.mesh = quad()
	cloud.amount = clampi(roundi((size.x + size.y) * 6.0), 28, 120)
	cloud.one_shot = true
	cloud.explosiveness = 0.95
	cloud.lifetime = 1.1
	cloud.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	cloud.emission_box_extents = Vector3(size.x / 2, 0.05, size.y / 2)
	cloud.direction = Vector3.UP
	cloud.spread = 80.0
	cloud.initial_velocity_min = 0.5 * strength
	cloud.initial_velocity_max = 1.5 * strength
	cloud.damping_min = 1.2
	cloud.damping_max = 2.0
	cloud.gravity = Vector3(0, 0.1, 0)
	cloud.scale_amount_min = 0.5 * strength
	cloud.scale_amount_max = 1.2 * strength
	cloud.angle_max = 360.0
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 1))
	cloud.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(0.7, 0.68, 0.65, 0.6 * lerpf(0.5, 1.0, strength)))
	fade.set_color(1, Color(0.7, 0.68, 0.65, 0.0))
	cloud.color_ramp = fade
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cloud.finished.connect(cloud.queue_free)
	cloud.position = at + Vector3.UP * 0.1
	cloud.rotation.y = turn
	parent.add_child(cloud)
	cloud.emitting = true


## Weicher Fleck, der sich zur Kamera dreht; auch für Rauch.
static func quad() -> QuadMesh:
	if _mesh == null:
		var look := StandardMaterial3D.new()
		look.albedo_texture = _soft_cloud()
		look.vertex_color_use_as_albedo = true
		look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		# Ohne Licht: Die Abendsonne schiene sonst durch die Hallenwand auf den Staub.
		look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		# Wo der Staub den Boden schneidet, läuft er weich aus.
		look.proximity_fade_enabled = true
		look.proximity_fade_distance = 0.3
		_mesh = QuadMesh.new()
		_mesh.material = look
	return _mesh


## Weicher Fleck mit zerfransten Rändern, damit man keine einzelnen Kugeln sieht.
static func _soft_cloud() -> ImageTexture:
	const SIZE := 64
	var noise := FastNoiseLite.new()
	noise.seed = 3
	noise.frequency = 0.045
	var image := Image.create(SIZE, SIZE, true, Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			var out := Vector2(x + 0.5, y + 0.5).distance_to(Vector2.ONE * SIZE / 2.0) / (SIZE / 2.0)
			var ragged := smoothstep(1.0, 0.0, out) * clampf(0.55 + noise.get_noise_2d(x, y) * 1.3, 0.0, 1.0)
			image.set_pixel(x, y, Color(1, 1, 1, ragged))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
