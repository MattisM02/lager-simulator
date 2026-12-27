class_name Dust
## Staub, der beim Aufsetzen schwerer Dinge kurz am Boden aufwirbelt.

static var _mesh: QuadMesh


## Wolke rund um eine Fläche am Boden, size in Metern entlang der Achsen von parent.
static func puff(parent: Node, at: Vector3, size: Vector2, turn := 0.0) -> void:
	var cloud := CPUParticles3D.new()
	cloud.name = "Dust"
	cloud.mesh = _quad()
	cloud.amount = clampi(roundi((size.x + size.y) * 6.0), 12, 120)
	cloud.one_shot = true
	cloud.explosiveness = 0.95
	cloud.lifetime = 1.1
	cloud.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	cloud.emission_box_extents = Vector3(size.x / 2, 0.05, size.y / 2)
	cloud.direction = Vector3.UP
	cloud.spread = 80.0
	cloud.initial_velocity_min = 0.5
	cloud.initial_velocity_max = 1.5
	cloud.damping_min = 1.2
	cloud.damping_max = 2.0
	cloud.gravity = Vector3(0, 0.1, 0)
	cloud.scale_amount_min = 0.5
	cloud.scale_amount_max = 1.2
	cloud.angle_max = 360.0
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 1))
	cloud.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(0.72, 0.69, 0.64, 0.34))
	fade.set_color(1, Color(0.72, 0.69, 0.64, 0.0))
	cloud.color_ramp = fade
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cloud.finished.connect(cloud.queue_free)
	cloud.position = at + Vector3.UP * 0.1
	cloud.rotation.y = turn
	parent.add_child(cloud)
	cloud.emitting = true


static func _quad() -> QuadMesh:
	if _mesh == null:
		var soft := GradientTexture2D.new()
		soft.width = 64
		soft.height = 64
		soft.fill = GradientTexture2D.FILL_RADIAL
		soft.fill_from = Vector2(0.5, 0.5)
		soft.fill_to = Vector2(1.0, 0.5)
		soft.gradient = Gradient.new()
		soft.gradient.set_color(0, Color.WHITE)
		soft.gradient.set_color(1, Color(1, 1, 1, 0))
		var look := StandardMaterial3D.new()
		look.albedo_texture = soft
		look.vertex_color_use_as_albedo = true
		look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		look.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_mesh = QuadMesh.new()
		_mesh.material = look
	return _mesh
