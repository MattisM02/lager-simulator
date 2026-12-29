class_name LandNoises
## Aufkommen nach Sprung oder Fall: nach Tempo, Untergrund und Ware auf den Armen.

## Bis hierhin (m/s) ist es nur ein Schritt, ab hier geht das ganze Gewicht in die Knie, mehr macht nicht lauter.
const QUIET := 1.5
const HEAVY := 5.0
const HARD := 8.0


## fall ist das Tempo nach unten kurz vor dem Boden, load die Zahl der getragenen Kisten.
static func land(who: CollisionObject3D, fall: float, load := 0) -> void:
	fall = absf(fall)
	if fall < QUIET:
		return
	var at := who.global_position
	var force := clampf((fall - QUIET) / (HARD - QUIET), 0.0, 1.0)
	Noises.play(who, ground(who), at, lerpf(-10.0, 4.0, sqrt(force)), lerpf(1.08, 0.88, force))
	if Spills.is_wet(at):
		Noises.play(who, &"step_spill", at, lerpf(-4.0, 3.0, force))
	if fall > HEAVY:
		Noises.play(who, &"land_heavy", at, lerpf(-9.0, 2.0, (minf(fall, HARD) - HEAVY) / (HARD - HEAVY)))
	if load > 0:
		Noises.play(who, &"land_load", at + Vector3.UP, lerpf(-12.0, 1.0, sqrt(force)) + minf(load, 6) * 0.5, lerpf(1.06, 0.92, force))


## Palette = Holz, Fahrzeug und Bürotreppe = Stahl, sonst Beton.
static func ground(who: CollisionObject3D) -> StringName:
	var at := who.global_position
	if Office.on_stairs(at):
		return &"land_metal"
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.3, at + Vector3.DOWN * 0.3, Layers.SOLID, [who.get_rid()])
	var hit := who.get_world_3d().direct_space_state.intersect_ray(query)
	var under: Node = hit.collider if hit else null
	while under:
		if under is Pallet:
			return &"land_wood"
		if under is Vehicle:
			return &"land_metal"
		under = under.get_parent()
	return &"land"
