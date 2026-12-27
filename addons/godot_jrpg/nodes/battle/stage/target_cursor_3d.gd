## The arrow that floats above a target while the player chooses.
class_name TargetCursor3D extends MeshInstance3D

const COLOR := Color(1.0, 0.86, 0.35)

var view: BattlerView3D
var time: float = 0.0

func _init() -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.2
	cone.bottom_radius = 0.0
	cone.height = 0.36
	cone.radial_segments = 4
	cone.rings = 1
	mesh = cone
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	material.disable_fog = true
	material.albedo_color = COLOR
	material.emission_enabled = true
	material.emission = COLOR * 0.7
	material.no_depth_test = true
	material.render_priority = 10
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _process(delta: float) -> void:
	time += delta
	if is_instance_valid(view):
		global_position = view.get_top_position() + Vector3.UP * (0.45 + sin(time * 6.0) * 0.08)
	rotation.y = time * 2.5
