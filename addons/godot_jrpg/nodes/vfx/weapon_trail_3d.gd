## The light that follows a blade. [CharacterVisual3D] adds one for each long thing in the hands of the model.
##
## It joins the last positions of the blade with a curve, so a fast swing is round even at 30 fps. The idea is
## from https://github.com/celyk/GPUTrail (MIT), but this one is a small mesh without particles.
class_name WeaponTrail3D extends MeshInstance3D

## In seconds.
const LIFETIME := 0.16
## The pieces between two positions.
const STEPS := 3
## In metres per second. A slower blade leaves nothing.
const FULL_SPEED := 9.0
const COLOR := Color(0.85, 0.93, 1.0, 0.75)
## The part of the blade, from the hand, that leaves no light.
const GRIP := 0.4

var weapon: MeshInstance3D
var tip: Vector3
var is_on: bool = false:
	set = set_on
var starts: PackedVector3Array = []
var ends: PackedVector3Array = []
var ages: PackedFloat32Array = []
var strengths: PackedFloat32Array = []

## The end of a mesh that is held near the other end, seen from the hand. Zero for a shield and other things.
static func find_tip(box: AABB) -> Vector3:
	var axis := box.get_longest_axis_index()
	var end := box.end[axis] if absf(box.end[axis]) > absf(box.position[axis]) else box.position[axis]
	var tip_found := Vector3.ZERO
	if box.size[axis] > 0.3 and absf(end) > box.size[axis] * 0.55:
		tip_found[axis] = end
	return tip_found

func _init(_weapon: MeshInstance3D = null) -> void:
	weapon = _weapon
	if weapon:
		tip = find_tip(weapon.get_aabb())
	mesh = ImmediateMesh.new()
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.vertex_color_use_as_albedo = true
	material_override = material

func _ready() -> void:
	global_transform = Transform3D.IDENTITY
	set_process(false)

func set_on(value: bool) -> void:
	is_on = value
	if is_on:
		starts.clear()
		ends.clear()
		ages.clear()
		strengths.clear()
		set_process(true)

func _process(delta: float) -> void:
	for i in ages.size():
		ages[i] += delta
	while ages and ages[0] > LIFETIME:
		starts.remove_at(0)
		ends.remove_at(0)
		ages.remove_at(0)
		strengths.remove_at(0)
	if is_on:
		var end := weapon.to_global(tip)
		var speed := ends[-1].distance_to(end) / maxf(delta, 0.001) if ends else 0.0
		starts.append(weapon.to_global(tip * GRIP))
		ends.append(end)
		ages.append(0.0)
		strengths.append(clampf(speed / FULL_SPEED, 0.0, 1.0))
	draw()
	if not is_on and ages.is_empty():
		set_process(false)

func draw() -> void:
	var strip := mesh as ImmediateMesh
	strip.clear_surfaces()
	if ages.size() < 2:
		return
	strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in ages.size() - 1:
		for step in STEPS + (1 if i == ages.size() - 2 else 0):
			var weight := float(step) / STEPS
			var life := 1.0 - lerpf(ages[i], ages[i + 1], weight) / LIFETIME
			var alpha := COLOR.a * clampf(life, 0.0, 1.0) * lerpf(strengths[i], strengths[i + 1], weight)
			strip.surface_set_color(Color(COLOR, 0.0))
			strip.surface_add_vertex(get_point(starts, i, weight))
			strip.surface_set_color(Color(COLOR, alpha))
			strip.surface_add_vertex(get_point(ends, i, weight))
	strip.surface_end()

func get_point(points: PackedVector3Array, i: int, weight: float) -> Vector3:
	return points[i].cubic_interpolate(points[i + 1], points[maxi(i - 1, 0)], points[mini(i + 2, points.size() - 1)], weight)
