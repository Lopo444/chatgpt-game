extends RefCounted
## A visual waypoint for the isolated, certified estate review.
## It never moves a pawn and never changes collision, occupancy or navigation.
const ESTATE := preload("res://src/tactical/generation/estate_live_entry.gd")

static func certified_point(profile, actor: TacticalUnit) -> Vector3:
	if not Engine.is_in_physics_frame() or not is_instance_valid(profile) 			or not is_instance_valid(actor) or not actor.is_inside_tree() or profile.retired 			or not is_instance_valid(profile.stock) or not is_instance_valid(profile.shell) 			or not profile.stock.global_transform.is_equal_approx(profile.certified_transform):
		return Vector3.INF
	var size: Vector3 = profile.profile_size()
	var local := Vector3(0.,0.,size.z*.5+1.24)
	var center: Vector3 = profile.stock.to_global(local)
	var omit: Array[RID] = [actor.get_rid(),profile.stock.get_rid()]
	var query := PhysicsRayQueryParameters3D.create(center+Vector3.UP*1.65,
			center-Vector3.UP*1.15,1|ESTATE.LAYER,omit)
	var hit := actor.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or hit.normal.y<.86 or not hit.position.is_finite():
		return Vector3.INF
	var surface := hit.collider as Node3D
	if not is_instance_valid(surface) or (surface!=profile.shell and not profile.shell.is_ancestor_of(surface) 			and surface.name!="HeightfieldTerrain"):
		return Vector3.INF
	return hit.position+Vector3.UP*.034

static func create() -> MeshInstance3D:
	var mark := MeshInstance3D.new()
	mark.name = "EstateReviewStagingMarker"
	var ring := TorusMesh.new()
	ring.inner_radius = .22
	ring.outer_radius = .265
	ring.rings = 16
	ring.ring_segments = 6
	mark.mesh = ring
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color("78cbbb")
	mark.material_override = material
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mark
