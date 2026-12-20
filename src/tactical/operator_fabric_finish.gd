extends RefCounted
## Material-only pilot. Exact local operator surfaces only; no new maps or passes.
const FLAG := "--operator-fabric-finish"
const FINISH := {
	"Body.001": Vector3(.93,.19,.79),
	"HeadGear.001": Vector3(.72,.32,.82),
}
static var cache: Dictionary = {}

static func from_source(source: StandardMaterial3D) -> StandardMaterial3D:
	if not is_instance_valid(source) or not source.normal_enabled or not source.normal_texture:
		return null
	var tuning: Vector3 = FINISH.get(source.resource_name,Vector3.INF)
	if not tuning.is_finite():
		return null
	if not cache.has(source):
		var finish := source.duplicate() as StandardMaterial3D
		if not finish:
			return null
		finish.roughness=tuning.x
		finish.metallic_specular=tuning.y
		finish.normal_scale=tuning.z
		finish.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		cache[source]=finish
	return cache[source]