## Shows on the 3D view of the editor the ways of a person, and where everybody is at an hour. It is never saved.
@tool
extends Node3D

const ScenePreview := preload("res://addons/godot_jrpg/editor/scenes/scene_preview.gd")
const WIDTH := 0.09
const HEIGHT := 0.06
const ROUTE_COLOR := Color(0.35, 0.7, 1.0)
const WANDER_COLOR := Color(1.0, 0.7, 0.25)
const WAY_COLOR := Color(0.45, 0.95, 0.5)

var lines: MeshInstance3D
var labels: Array[Label3D] = []
var material: StandardMaterial3D
## What is seen now, to build it again only when it changes.
var shown: Array = []

func _init() -> void:
	name = "PeopleView"
	material = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.no_depth_test = true
	lines = MeshInstance3D.new()
	lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The preview of the scenes must not show the guides.
	lines.layers = ScenePreview.ORIGINAL_LAYER
	add_child(lines)

## [param paths] have [code]points[/code] and a [code]color[/code]. [param texts] have a [code]text[/code], a
## [code]point[/code] and a [code]color[/code].
func show_all(paths: Array, texts: Array) -> void:
	if shown == [paths, texts]:
		return
	shown = [paths, texts]
	var mesh := ImmediateMesh.new()
	for path: Dictionary in paths:
		add_path(mesh, path.points, path.color)
	lines.mesh = mesh if mesh.get_surface_count() else null
	while labels.size() < texts.size():
		labels.append(make_label())
	for i in labels.size():
		labels[i].visible = i < texts.size()
		if labels[i].visible:
			labels[i].text = texts[i].text
			labels[i].position = texts[i].point
			labels[i].modulate = texts[i].color

func make_label() -> Label3D:
	var label := Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.fixed_size = true
	label.pixel_size = 0.0011
	label.font_size = 30
	label.outline_size = 10
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	label.layers = ScenePreview.ORIGINAL_LAYER
	add_child(label)
	return label

## A band on the ground, with an arrow in the middle of each part.
func add_path(mesh: ImmediateMesh, points: Array, color: Color) -> void:
	for i in points.size() - 1:
		var from: Vector3 = points[i] + Vector3.UP * HEIGHT
		var to: Vector3 = points[i + 1] + Vector3.UP * HEIGHT
		var length := from.distance_to(to)
		if length < 0.01:
			continue
		var front := (to - from) / length
		var side := front.cross(Vector3.UP).normalized() * WIDTH * 0.5
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
		mesh.surface_set_color(color)
		for corner: Vector3 in [from - side, from + side, to + side, from - side, to + side, to - side]:
			mesh.surface_add_vertex(corner)
		if length > 1.0:
			var middle := (from + to) * 0.5
			for corner: Vector3 in [middle + front * 0.3, middle + side * 5.0, middle - side * 5.0]:
				mesh.surface_add_vertex(corner)
		mesh.surface_end()

static func make_circle(center: Vector3, radius: float) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for i in 33:
		points.append(center + Vector3(radius, 0, 0).rotated(Vector3.UP, TAU * i / 32.0))
	return points
