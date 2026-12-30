## The party flies away, or comes down from the sky. It shows copies of whoever is seen now, and the real ones are hidden
## until it is freed. [SceneFlow] uses it: see [method SceneFlow.fly].
class_name PartyFlight3D extends Node3D

const LIGHT := Color(0.55, 0.8, 1.0)
const CAMERA_DISTANCE := 5.5
const CAMERA_TIME := 0.35
## The light gathers around them, in seconds.
const GATHER_TIME := 0.7
const RISE_TIME := 0.9
const FALL_TIME := 0.75
const LAND_TIME := 0.45
## How high they go, in metres.
const HEIGHT := 34.0
## Below a roof they only float, and the light takes them.
const HEIGHT_INSIDE := 1.3
const ROOF_REACH := 14.0
const TURNS := 2.0
const PILLAR_HEIGHT := 9.0

class Traveler:
	var visual: CharacterVisual3D
	## Who it is a copy of. Its place can still change.
	var original: Node3D
	var streak: MeshInstance3D

var map: Map3D
var travelers: Array[Traveler] = []
var pillar: MeshInstance3D
## Where the camera is. It stays there, and only looks up and down.
var eye: Vector3
var is_inside: bool = false

func _init(_map: Map3D) -> void:
	map = _map
	name = "PartyFlight"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

func _ready() -> void:
	is_inside = not map.allows_travel or has_roof()
	add_traveler(map.player.model, map.player.leader)
	if map.followers:
		for follower in map.followers.followers:
			add_traveler(follower.visual, follower.member)
		map.followers.hide()
	map.player.hide()
	pillar = make_light(1.9, 1.9)
	pillar.hide()

func _exit_tree() -> void:
	map.player.show()
	if map.followers:
		map.followers.show()

func add_traveler(original: Node3D, member: Player) -> void:
	if member == null or member.visual == null:
		return
	var traveler := Traveler.new()
	traveler.original = original
	traveler.visual = member.visual.instantiate()
	add_child(traveler.visual)
	traveler.visual.show_equipment(member.equip)
	traveler.visual.add_child(BlobShadow3D.new())
	traveler.streak = make_light(0.34, 0.02)
	traveler.streak.hide()
	travelers.append(traveler)
	place(traveler, 0.0, 0.0)

func has_roof() -> bool:
	var from := map.player.global_position + Vector3.UP
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * ROOF_REACH, 1)
	return not map.get_world_3d().direct_space_state.intersect_ray(query).is_empty()

# --- The two parts ---
## They cast it and go up. It returns while they are still going, when the screen has to fade.
func leave() -> void:
	var view := get_view()
	eye = view.origin
	map.scene_camera.show_view(view, CAMERA_TIME)
	pillar.show()
	pillar.global_position = map.player.global_position
	Audio.play_sfx(Audio.sounds.fly)
	for traveler in travelers:
		traveler.visual.play_once(CharacterVisual3D.CAST)
	var tween := create_tween()
	tween.tween_method(show_pillar, 0.0, 1.0, GATHER_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tween.finished
	var up := create_tween()
	up.tween_method(rise, 0.0, 1.0, RISE_TIME)
	await get_tree().create_timer(RISE_TIME * 0.6).timeout

func rise(weight: float) -> void:
	if is_inside:
		for traveler in travelers:
			place(traveler, ease(weight, 0.5) * HEIGHT_INSIDE, weight)
			traveler.visual.scale = Vector3(1.0 - weight * 0.9, 1.0 + weight * 0.8, 1.0 - weight * 0.9)
		return
	for i in travelers.size():
		# One after the other.
		var own := clampf(weight * 1.25 - i * 0.07, 0.0, 1.0)
		place(travelers[i], pow(own, 2.4) * HEIGHT, own)
	look_at_height(pow(weight, 2.4) * HEIGHT)
	show_pillar(1.0 - weight * 0.6)

## They come down where the player is, and the camera goes back to the player.
func arrive() -> void:
	is_inside = false
	eye = get_view().origin
	fall(0.0)
	Audio.play_sfx(Audio.sounds.land)
	var tween := create_tween()
	tween.tween_method(fall, 0.0, 1.0, FALL_TIME)
	await tween.finished
	for traveler in travelers:
		traveler.streak.hide()
	pillar.show()
	pillar.global_position = map.player.global_position
	tween = create_tween()
	tween.tween_method(land, 0.0, 1.0, LAND_TIME)
	await tween.finished
	map.scene_camera.release(0.4)
	if map.followers:
		for follower in map.followers.followers:
			map.followers.show_faded(follower, map.followers.get_fade(follower, INF))

func fall(weight: float) -> void:
	for i in travelers.size():
		var own := clampf(weight * 1.25 - i * 0.07, 0.0, 1.0)
		place(travelers[i], (1.0 - own) * HEIGHT, 1.0 - own)
	look_at_height((1.0 - minf(weight * 1.25, 1.0)) * HEIGHT)

## The knees bend, and the light goes away.
func land(weight: float) -> void:
	var bend := sin(minf(weight * 1.6, 1.0) * PI) * 0.16
	for traveler in travelers:
		place(traveler, 0.0, 0.0)
		traveler.visual.scale = Vector3(1.0 + bend * 0.5, 1.0 - bend, 1.0 + bend * 0.5)
	show_pillar((1.0 - weight) * 0.6)

# --- What is seen ---
## [param height] is over its place on the ground, and [param speed] is from 0 to 1.
func place(traveler: Traveler, height: float, speed: float) -> void:
	traveler.visual.global_position = traveler.original.global_position + Vector3.UP * height
	traveler.visual.global_rotation = Vector3(0.0, traveler.original.global_rotation.y + speed * TURNS * TAU, 0.0)
	if is_inside or height < 0.1:
		traveler.streak.hide()
		return
	var length := minf(height, 7.0)
	traveler.streak.show()
	traveler.streak.scale = Vector3(1.0, length, 1.0)
	traveler.streak.global_position = traveler.visual.global_position + Vector3.UP * (0.6 - length / 2.0)

func show_pillar(weight: float) -> void:
	pillar.scale = Vector3(1.6 - weight * 0.6, maxf(weight, 0.01) * PILLAR_HEIGHT, 1.6 - weight * 0.6)
	pillar.global_position.y = map.player.global_position.y + pillar.scale.y / 2.0
	(pillar.material_override as StandardMaterial3D).albedo_color = Color(LIGHT, weight * 0.26)

## From where the player sees them now, so nothing turns.
func get_view() -> Transform3D:
	var camera := map.get_viewport().get_camera_3d()
	var back := camera.global_basis.z if camera else Vector3.BACK
	back.y = 0.0
	return map.scene_camera.get_view(get_center(), back.normalized() + Vector3.UP * 0.16, CAMERA_DISTANCE)

func get_center() -> Vector3:
	return map.player.global_position + Vector3.UP * 0.9

func look_at_height(height: float) -> void:
	# Never straight up, where a camera has no way to turn.
	var goal := get_center() + Vector3.UP * minf(height, CAMERA_DISTANCE * 3.0)
	map.scene_camera.show_view(Transform3D(Basis.IDENTITY, eye).looking_at(goal), 0.0)

## A tube of light, one metre high, that is clear at its ends.
func make_light(top: float, bottom: float) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius = top
	shape.bottom_radius = bottom
	shape.height = 1.0
	shape.radial_segments = 14
	shape.rings = 1
	shape.cap_top = false
	shape.cap_bottom = false
	var gradient := Gradient.new()
	gradient.colors = [Color(1, 1, 1, 0.0), Color.WHITE, Color(1, 1, 1, 0.0)]
	gradient.offsets = [0.0, 0.3 if top != bottom else 0.4, 0.5]
	var picture := GradientTexture2D.new()
	picture.gradient = gradient
	picture.fill_to = Vector2(0, 1)
	picture.width = 4
	picture.height = 64
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_texture = picture
	material.albedo_color = Color(LIGHT, 0.6)
	material.disable_fog = true
	var light := MeshInstance3D.new()
	light.mesh = shape
	light.material_override = material
	light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(light)
	return light
