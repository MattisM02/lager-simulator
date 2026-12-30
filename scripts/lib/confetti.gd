class_name Confetti
## Papierschnipsel, die von der Decke rieseln.

const COLORS: Array[Color] = [Color(1.0, 0.75, 0.15), Color(0.95, 0.25, 0.15), Color(0.2, 0.75, 0.35), Color(0.2, 0.5, 1.0),
	Color(0.95, 0.95, 0.95)]

static var _mesh: QuadMesh


## Rieselt aus der Höhe von at auf eine Fläche von size Metern Breite. grow macht die Schnipsel größer.
static func rain(parent: Node, at: Vector3, size: float, amount := 260, grow := 1.0) -> CPUParticles3D:
	var paper := CPUParticles3D.new()
	paper.name = "Confetti"
	paper.mesh = _quad()
	paper.amount = amount
	paper.one_shot = true
	paper.explosiveness = 0.55
	paper.lifetime = 4.2
	paper.randomness = 0.3
	paper.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	paper.emission_box_extents = Vector3(size / 2, 0.3, size / 2)
	paper.direction = Vector3.DOWN
	paper.spread = 60.0
	paper.initial_velocity_min = 0.3
	paper.initial_velocity_max = 1.6
	paper.gravity = Vector3(0, -1.6, 0)
	paper.damping_min = 0.3
	paper.damping_max = 0.8
	paper.angle_max = 360.0
	paper.angular_velocity_min = -420.0
	paper.angular_velocity_max = 420.0
	paper.scale_amount_min = 0.7 * grow
	paper.scale_amount_max = 1.3 * grow
	var tones := Gradient.new()
	tones.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	tones.offsets = PackedFloat32Array(range(COLORS.size()).map(func(i: int) -> float: return float(i) / COLORS.size()))
	tones.colors = PackedColorArray(COLORS)
	paper.color_initial_ramp = tones
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.85, 1.0])
	fade.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	paper.color_ramp = fade
	paper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	paper.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	paper.finished.connect(paper.queue_free)
	paper.position = at
	parent.add_child(paper)
	paper.emitting = true
	return paper


## Eine Kanone: schießt von at in Richtung way und lässt die Schnipsel dann herabschweben.
static func shoot(parent: Node, at: Vector3, way: Vector3, amount := 110) -> CPUParticles3D:
	var paper := rain(parent, at, 0.2, amount)
	paper.name = "Cannon"
	paper.explosiveness = 0.94
	paper.lifetime = 3.4
	paper.emission_box_extents = Vector3.ONE * 0.05
	paper.direction = way.normalized()
	paper.spread = 17.0
	paper.initial_velocity_min = 4.5
	paper.initial_velocity_max = 9.5
	paper.gravity = Vector3(0, -3.2, 0)
	paper.damping_min = 3.0
	paper.damping_max = 5.5
	return paper


static func _quad() -> QuadMesh:
	if _mesh == null:
		var look := StandardMaterial3D.new()
		look.vertex_color_use_as_albedo = true
		look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		# Sonst hängen noch nicht gestartete Schnipsel in voller Größe an der Quelle.
		look.billboard_keep_scale = true
		_mesh = QuadMesh.new()
		_mesh.size = Vector2(0.045, 0.075)
		_mesh.material = look
	return _mesh
