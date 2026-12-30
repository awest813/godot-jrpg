## Shows a second of a [JRPGScenePlan] as the player would see it: the edited map through another camera, with copies
## of the characters. Nothing of the map changes, and nothing is saved.
@tool
extends AspectRatioContainer

## Only this camera sees the copies, and it doesn't see the originals. The editor has no use for the layers from 21 to 24.
const COPY_LAYER := 1 << 21
const ORIGINAL_LAYER := 1 << 19
const ALL_LAYERS := (1 << 20) - 1
const RATIO := 640.0 / 352.0

var viewport: SubViewport
var camera: Camera3D
var fade: ColorRect
var box: PanelContainer
var label: Label
var plan: JRPGScenePlan
## The bubbles over the heads.
var bubbles: Dictionary[JRPGScenePlan.Role, Sprite3D] = {}
## The meshes of the map that the camera doesn't see now.
var unseen: Array[VisualInstance3D] = []

func _ready() -> void:
	ratio = RATIO
	custom_minimum_size = Vector2(300, 165) * EditorInterface.get_editor_scale()
	var layers := Control.new()
	add_child(layers)
	var container := SubViewportContainer.new()
	container.stretch = true
	layers.add_child(container)
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	viewport = SubViewport.new()
	container.add_child(viewport)
	camera = Camera3D.new()
	camera.cull_mask = ALL_LAYERS & ~ORIGINAL_LAYER | COPY_LAYER
	viewport.add_child(camera)
	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	layers.add_child(fade)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.04, 0.1, 0.75)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(6)
	box.add_theme_stylebox_override("panel", style)
	layers.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 6)
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	label = Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.max_lines_visible = 3
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	box.add_child(label)

func _exit_tree() -> void:
	clear()

## Leaves the map as it was.
func clear() -> void:
	for mesh: Variant in unseen:
		if is_instance_valid(mesh):
			RenderingServer.instance_set_layer_mask(mesh.get_instance(), mesh.layers)
	unseen.clear()
	for bubble: Sprite3D in bubbles.values():
		bubble.queue_free()
	bubbles.clear()
	if plan:
		for key in plan.models:
			var model := plan.models[key]
			if is_instance_valid(model) and model.get_parent():
				model.get_parent().remove_child(model)
	plan = null

func show_plan(_plan: JRPGScenePlan, world: World3D) -> void:
	clear()
	plan = _plan
	viewport.world_3d = world
	for actor: JRPGScenePlan.Role in plan.actors.values():
		if actor.model == null:
			continue
		if actor.model.get_parent() != viewport:
			viewport.add_child(actor.model)
			for mesh: GeometryInstance3D in actor.model.find_children("*", "GeometryInstance3D", true, false):
				mesh.layers = COPY_LAYER
				# The editor would show it without anybody.
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if actor.node:
			hide_original(actor.node)

func hide_original(node: Node3D) -> void:
	for mesh: VisualInstance3D in node.find_children("*", "VisualInstance3D", true, false):
		unseen.append(mesh)
		# The property stays the same, so the scene has no change to save.
		RenderingServer.instance_set_layer_mask(mesh.get_instance(), ORIGINAL_LAYER)

func show_time(time: float) -> void:
	if plan == null:
		return
	for actor: JRPGScenePlan.Role in plan.actors.values():
		if actor.model:
			show_actor(actor, actor.get_state(time))
			show_emote(actor, plan.get_emote(actor, time))
	var shot := plan.get_camera(time)
	camera.global_transform = shot.view
	camera.fov = shot.fov
	var shake := plan.get_shake(time)
	camera.h_offset = shake.x
	camera.v_offset = shake.y
	fade.color = plan.get_fade(time)
	var line := plan.get_words(time)
	box.visible = not line.is_empty()
	if line:
		label.text = "%s: %s" % [line.speaker, line.text] if line.speaker else line.text

func show_actor(actor: JRPGScenePlan.Role, state: Dictionary) -> void:
	actor.model.global_position = get_ground(state.position)
	actor.model.global_rotation = Vector3(0, state.yaw, 0)
	var player := actor.get_player()
	var animation := actor.get_animation(state.animation)
	if player == null or animation == &"":
		return
	if player.assigned_animation != animation:
		player.play(animation)
		player.pause()
	var length := player.get_animation(animation).length
	var repeats: bool = player.get_animation(animation).loop_mode != Animation.LOOP_NONE or state.animation in [&"idle", &"walk", &"run"]
	player.seek(fposmod(state.moment, length) if repeats else minf(state.moment, length), true)

func show_emote(actor: JRPGScenePlan.Role, emote: StringName) -> void:
	var picture := JRPGTalk.get_emote_picture(emote)
	if picture and not bubbles.has(actor):
		var bubble := Sprite3D.new()
		bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		bubble.shaded = false
		bubble.no_depth_test = true
		bubble.layers = COPY_LAYER
		bubble.pixel_size = JRPGTalk.get_emote_size() / picture.get_width()
		bubble.offset.y = picture.get_height() / 2.0
		viewport.add_child(bubble)
		bubbles[actor] = bubble
	if bubbles.has(actor):
		bubbles[actor].visible = picture != null
		bubbles[actor].texture = picture
		bubbles[actor].global_position = actor.model.global_position + Vector3.UP * (actor.get_height() + 0.08)

## They walk in a straight line, but on the ground.
func get_ground(point: Vector3) -> Vector3:
	if plan.space == null:
		return point
	var hit := plan.space.intersect_ray(PhysicsRayQueryParameters3D.create(point + Vector3.UP, point + Vector3.DOWN * 2.0, 1))
	return hit.position if hit else point
