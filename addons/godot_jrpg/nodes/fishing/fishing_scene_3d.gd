## What is seen while the player fishes: the rod in their hand, the line, the bobber and the shadow of the fish.
## [MenuFishing] tells it what to show. Freeing it puts everything back.
class_name FishingScene3D extends Node3D

const SHADOW_TEXTURE := preload("res://addons/godot_jrpg/assets/sprites/vfx/soft_dot.png")
const CAST_TIME := 0.6
const CAST_HEIGHT := 2.2
const CAMERA_TIME := 0.7
const BOB_HEIGHT := 0.04
## Over the water, so its waves don't hide it.
const SHADOW_HEIGHT := 0.05
const LINE_COLOR := Color(0.92, 0.94, 1.0, 0.8)
## From the player, where a caught fish arrives.
const SHORE := 1.6

var map: Map3D
var spot: FishingSpot3D
var rod: FishingRod
var visual: CharacterVisual3D
var bobber: MeshInstance3D
var line: MeshInstance3D
var shadow: MeshInstance3D
var picture: Sprite3D
## What moves the shadow, until the fish is on the line.
var swim: Tween
var time: float = 0.0
## How deep the bobber is, in metres.
var depth: float = 0.0
## Where the bobber is, without its small moves.
var place: Vector3
## Since the fish took the hook, from 0 at the shore to 1 where it bit.
var fight: float = -1.0

func _init(_map: Map3D, _spot: FishingSpot3D, _rod: FishingRod) -> void:
	map = _map
	spot = _spot
	rod = _rod
	name = "FishingScene"

func _ready() -> void:
	spot.is_fishing = true
	visual = map.player.model as CharacterVisual3D
	CharacterMover.set_acting(map.player, true)
	map.player.look_towards(spot.get_water_point() - map.player.global_position)
	if visual:
		visual.hold(visual.shield_bone, null, null)
		visual.hold(visual.weapon_bone, null, rod.model)
		visual.play(CharacterVisual3D.IDLE)
	bobber = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.12
	ball.height = 0.24
	ball.radial_segments = 8
	ball.rings = 4
	ball.material = make_material(Color(0.95, 0.25, 0.2))
	bobber.mesh = ball
	bobber.hide()
	add_child(bobber)
	line = MeshInstance3D.new()
	line.mesh = ImmediateMesh.new()
	var string := make_material(LINE_COLOR)
	string.render_priority = 2
	line.material_override = string
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(line)
	shadow = make_shadow(1.0)
	shadow.hide()
	add_child(shadow)
	picture = Sprite3D.new()
	picture.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	picture.pixel_size = 0.0075
	picture.no_depth_test = true
	picture.hide()
	add_child(picture)
	map.scene_camera.show_view(get_view(), CAMERA_TIME)

func _exit_tree() -> void:
	spot.is_fishing = false
	CharacterMover.set_acting(map.player, false)
	map.player.show_equipment()
	if map.is_inside_tree():
		map.scene_camera.release(CAMERA_TIME)

static func make_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	if color.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material

## It looks to its +Z. [param length] is in metres.
static func make_shadow(length: float) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	# The picture fades to its edge.
	plane.size = Vector2(length * 0.9, length * 1.7)
	var material := make_material(Color(0.01, 0.03, 0.09, 0.9))
	material.albedo_texture = SHADOW_TEXTURE
	# Over the water, which is transparent too.
	material.render_priority = 1
	plane.material = material
	instance.mesh = plane
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance

## Over the shoulder.
func get_view() -> Transform3D:
	var from := map.player.global_position
	var to := spot.get_water_point()
	var way := Vector3(to.x - from.x, 0.0, to.z - from.z).normalized()
	var side := way.cross(Vector3.UP)
	var eye := from - way * 2.3 + side * 3.0 + Vector3.UP * 3.6
	var ground := map.player.ground
	if ground:
		eye.y = maxf(eye.y, ground.to_global(Vector3(0, ground.get_height(ground.to_local(eye)), 0)).y + 0.6)
	return Transform3D(Basis.IDENTITY, eye).looking_at(from.lerp(to, 0.5) + Vector3.UP * 0.4)

func get_tip() -> Vector3:
	var tip := visual.find_child("Tip", true, false) as Node3D if visual else null
	return tip.global_position if tip else map.player.global_position + Vector3.UP * 2.0

func _process(delta: float) -> void:
	time += delta
	if fight >= 0.0:
		if swim:
			swim.kill()
		var to := spot.get_water_point()
		var from := map.player.global_position
		var way := Vector3(to.x - from.x, 0.0, to.z - from.z)
		var side := way.normalized().cross(Vector3.UP) * sin(time * 1.9) * (0.3 + 0.6 * minf(fight, 1.0))
		place = Vector3(from.x, to.y, from.z) + way.normalized() * lerpf(SHORE, way.length(), minf(fight, 1.5)) + side
		shadow.global_position = place + Vector3.UP * SHADOW_HEIGHT
		shadow.rotation.y = atan2(way.x, way.z) + sin(time * 5.0) * 0.4
	bobber.global_position = place + Vector3.UP * (sin(time * 2.6) * BOB_HEIGHT - depth)
	draw_line_to(bobber.global_position if bobber.visible else get_tip())

func draw_line_to(end: Vector3) -> void:
	var mesh := line.mesh as ImmediateMesh
	mesh.clear_surfaces()
	if not bobber.visible:
		return
	var from := get_tip()
	mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in 9:
		var weight := i / 8.0
		# It hangs a little, but not with a fish on it.
		var sag := 0.0 if fight >= 0.0 else sin(weight * PI) * 0.35
		mesh.surface_add_vertex(from.lerp(end, weight) + Vector3.DOWN * sag)
	mesh.surface_end()

# --- What happens ---
## Returns when the bobber is in the water.
func throw() -> void:
	fight = -1.0
	depth = 0.0
	picture.hide()
	shadow.hide()
	bobber.hide()
	if visual:
		visual.play_once(CharacterVisual3D.ATTACK)
		await get_tree().create_timer(visual.get_moment(CharacterVisual3D.ATTACK)).timeout
	bobber.show()
	var from := get_tip()
	var to := spot.get_water_point() + Vector3(randf_range(-0.4, 0.4), 0.0, randf_range(-0.4, 0.4))
	var tween := create_tween()
	tween.tween_method(func(weight: float): place = from.lerp(to, weight) + Vector3.UP * sin(weight * PI) * CAST_HEIGHT * (1.0 - weight * 0.5), 0.0, 1.0, CAST_TIME)
	await tween.finished
	place = to
	Audio.play_sfx(Audio.sounds.splash)

## The fish comes near, which takes [param seconds].
func bring_fish(length: float, seconds: float) -> void:
	shadow.scale = Vector3.ONE * length
	shadow.show()
	var angle := randf() * TAU
	var start := place + Vector3(sin(angle), 0.0, cos(angle)) * 3.0
	shadow.global_position = start + Vector3.UP * SHADOW_HEIGHT
	shadow.rotation.y = angle + PI
	swim = create_tween()
	swim.tween_property(shadow, "global_position", place + Vector3(sin(angle), 0.0, cos(angle)) * length * 0.5 + Vector3.UP * SHADOW_HEIGHT, seconds)

## It touches the bobber, or takes it.
func dip(amount: float, stays: bool) -> void:
	var tween := create_tween()
	tween.tween_property(self, "depth", amount, 0.08)
	if not stays:
		tween.tween_property(self, "depth", 0.0, 0.2)

## The line is empty again.
func lose() -> void:
	fight = -1.0
	bobber.hide()
	create_tween().tween_property(shadow, "global_position", spot.get_water_point() + (spot.get_water_point() - map.player.global_position).normalized() * 4.0, 0.8)
	get_tree().create_timer(0.8).timeout.connect(shadow.hide)

func show_catch(item: Item) -> void:
	fight = -1.0
	bobber.hide()
	shadow.hide()
	picture.texture = item.icon
	picture.global_position = map.player.global_position + Vector3.UP * (visual.height + 0.45 if visual else 2.5)
	picture.scale = Vector3.ZERO
	picture.show()
	create_tween().tween_property(picture, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if visual:
		visual.play_once(CharacterVisual3D.ITEM)
