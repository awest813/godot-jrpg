## A soft round shadow on the ground below its parent. It works on every quality preset, and shows
## where a character stands even where real shadows are off.
class_name BlobShadow3D extends Node3D

const SHADER: Shader = preload("res://addons/godot_jrpg/resources/shaders/ps2/blob_shadow.gdshader")

@export var radius: float = 0.75
@export_range(0.0, 1.0, 0.01) var strength: float = 0.7
## The shadow fades until it is gone at this distance from the ground.
@export var max_distance: float = 3.0
@export_flags_3d_physics var collision_mask: int = 1

var mesh: MeshInstance3D

func _ready() -> void:
	mesh = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.0
	mesh.mesh = plane
	mesh.material_override = ShaderMaterial.new()
	mesh.material_override.shader = SHADER
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.top_level = true
	add_child(mesh)
	place()
	mesh.reset_physics_interpolation()

func _physics_process(_delta: float) -> void:
	place()

func place() -> void:
	var from := global_position + Vector3.UP * 0.5
	var query := PhysicsRayQueryParameters3D.create(from, global_position + Vector3.DOWN * max_distance, collision_mask)
	var body := get_parent() as CollisionObject3D
	if body:
		query.exclude = [body.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	mesh.visible = not hit.is_empty()
	if hit.is_empty():
		return

	var normal: Vector3 = hit.normal
	var side := normal.cross(Vector3.FORWARD).normalized() if absf(normal.z) < 0.99 else Vector3.RIGHT
	var height := maxf(global_position.y - hit.position.y, 0.0)
	var fade := 1.0 - clampf(height / max_distance, 0.0, 1.0)
	mesh.global_transform = Transform3D(Basis(side, normal, side.cross(normal)).scaled_local(Vector3.ONE * radius), hit.position + normal * 0.02)
	mesh.material_override.set_shader_parameter("strength", strength * fade)
