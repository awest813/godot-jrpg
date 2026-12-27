## A view of the battle being edited, where the enemies can be dragged to their places.
@tool
extends VBoxContainer

const DEFAULT_STAGE := "res://addons/godot_jrpg/nodes/battle/stage/battle_stage_3d.tscn"
const COLOR := Color(1.0, 0.85, 0.3)

## Something changed, and the database has to show it.
signal changed

var viewport: SubViewport
var view: SubViewportContainer
var camera: Camera3D
var world: Node3D
var marker: MeshInstance3D
var add_button: MenuButton
var remove_button: Button
var name_label: Label

var settings: Resource
var stage: Node3D
var models: Array[Node3D] = []
var enemy_paths: PackedStringArray = []
var selected: int = -1
var grab: Vector3
var before_drag: Vector3
var is_dragging: bool = false
## What is being shown, to rebuild it only when it changes.
var shown: Array = []

func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_stretch_ratio = 1.2
	var bar := HBoxContainer.new()
	add_child(bar)
	add_button = MenuButton.new()
	add_button.flat = false
	add_button.text = "Add enemy"
	add_button.icon = get_theme_icon("Add", "EditorIcons")
	add_button.about_to_popup.connect(fill_menu)
	add_button.get_popup().id_pressed.connect(func(id: int): add_enemy(enemy_paths[id]))
	bar.add_child(add_button)
	remove_button = Button.new()
	remove_button.text = "Remove"
	remove_button.icon = get_theme_icon("Remove", "EditorIcons")
	remove_button.pressed.connect(remove_selected)
	bar.add_child(remove_button)
	name_label = Label.new()
	bar.add_child(name_label)

	view = SubViewportContainer.new()
	view.stretch = true
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.gui_input.connect(_on_view_gui_input)
	add_child(view)
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	# The preview handles the mouse itself.
	viewport.handle_input_locally = false
	view.mouse_target = false
	view.add_child(viewport)
	world = Node3D.new()
	viewport.add_child(world)
	marker = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.62
	ring.outer_radius = 0.7
	var material := StandardMaterial3D.new()
	material.albedo_color = COLOR
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material = material
	marker.mesh = ring
	viewport.add_child(marker)
	camera = Camera3D.new()
	camera.fov = 45.0
	viewport.add_child(camera)

func edit(_settings: Resource) -> void:
	if settings != _settings:
		selected = -1
		is_dragging = false
	settings = _settings
	visible = settings != null
	refresh()

# --- Preview ---
func refresh() -> void:
	if settings == null:
		clear()
		return
	var wanted: Array = [settings.get("stage")]
	for entry in get_entries():
		var enemy := entry.get("enemy") as Resource if entry else null
		wanted.append(enemy.get("visual") if enemy else null)
	if wanted != shown or stage == null:
		rebuild(wanted)
	for i in models.size():
		if models[i]:
			var entry: Resource = get_entries()[i]
			models[i].transform = Transform3D(Basis(Vector3.UP, PI), get_slot(i) + entry.get("offset")) \
					.scaled_local(Vector3.ONE * float(entry.get("model_scale")))
	selected = selected if selected < models.size() else -1
	marker.visible = selected >= 0 and models[selected] != null
	if marker.visible:
		marker.global_position = models[selected].global_position + Vector3.UP * 0.03
	remove_button.disabled = selected < 0
	name_label.text = "Drag the enemies to their places." if selected < 0 else get_enemy_name(selected)

func clear() -> void:
	if stage:
		stage.free()
	stage = null
	models.clear()
	shown = []

func rebuild(wanted: Array) -> void:
	clear()
	shown = wanted
	var scene: PackedScene = wanted[0] if wanted[0] else load(DEFAULT_STAGE)
	stage = scene.instantiate() as Node3D
	world.add_child(stage)
	for i in range(1, wanted.size()):
		var visual: PackedScene = wanted[i] if wanted[i] else stage.get("fallback_visual")
		var model := visual.instantiate() as Node3D if visual else null
		models.append(model)
		if model:
			get_center(&"%EnemyCenter").add_child(model)
			play_idle(model)
	# From behind the party, high enough to see the depth of the formation.
	var party := get_center(&"%PartyCenter").global_position
	var enemies := get_center(&"%EnemyCenter").global_position
	camera.global_position = party + (party - enemies) * 0.35 + Vector3.UP * 5.5
	camera.look_at(enemies.lerp(party, 0.15) + Vector3.UP * 0.6)
	camera.make_current()

func play_idle(model: Node3D) -> void:
	var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var names: Variant = model.get("animation_names")
	var idle: StringName = names.get(&"idle", &"idle") if names is Dictionary else &"idle"
	if player and player.has_animation(idle):
		player.play(idle)

func get_center(node_name: StringName) -> Node3D:
	return stage.get_node(NodePath(node_name)) as Node3D

func get_entries() -> Array:
	return settings.get("enemies")

func get_slot(index: int) -> Vector3:
	return BattleFormation.get_enemy_slot(index, get_entries().size(), stage.get("spacing"), stage.get("curve"))

func get_enemy_name(index: int) -> String:
	var enemy := get_entries()[index].get("enemy") as Resource if get_entries()[index] else null
	return JRPGLibrary.get_title(enemy) if enemy else "Empty place"

# --- Changes ---
func fill_menu() -> void:
	enemy_paths = JRPGLibrary.find_resources(&"Enemy")
	var popup := add_button.get_popup()
	popup.clear()
	for path in enemy_paths:
		popup.add_item(JRPGLibrary.get_title(load(path)))

func add_enemy(path: String) -> void:
	var entry := JRPGLibrary.create(&"EnemySettings")
	entry.set("enemy", load(path))
	var entries := get_entries().duplicate()
	entries.append(entry)
	set_entries("Add an enemy", entries)
	selected = entries.size() - 1
	refresh()

func remove_selected() -> void:
	var entries := get_entries().duplicate()
	entries.remove_at(selected)
	selected = -1
	set_entries("Remove an enemy", entries)

func set_entries(title: String, entries: Array) -> void:
	var undo_redo := EditorInterface.get_editor_undo_redo()
	undo_redo.create_action(title, UndoRedo.MERGE_DISABLE, settings)
	undo_redo.add_do_property(settings, "enemies", entries)
	undo_redo.add_undo_property(settings, "enemies", get_entries())
	undo_redo.commit_action()
	refresh()
	changed.emit()

## The point of the floor below the mouse, seen from the middle of the enemies.
func get_floor_point(at: Vector2) -> Variant:
	var center := get_center(&"%EnemyCenter")
	var point: Variant = Plane(Vector3.UP, center.global_position.y).intersects_ray(
			camera.project_ray_origin(at), camera.project_ray_normal(at))
	return center.to_local(point) if point != null else null

func find_enemy(at: Vector2) -> int:
	var found: int = -1
	var nearest := 60.0 * EditorInterface.get_editor_scale()
	for i in models.size():
		if models[i]:
			var middle := camera.unproject_position(models[i].global_position + Vector3.UP * 0.8 * models[i].scale.y)
			if middle.distance_to(at) < nearest:
				nearest = middle.distance_to(at)
				found = i
	return found

func _on_view_gui_input(event: InputEvent) -> void:
	if settings == null or stage == null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			selected = find_enemy(event.position)
			var point: Variant = get_floor_point(event.position)
			is_dragging = selected >= 0 and get_entries()[selected] != null and point != null
			if is_dragging:
				before_drag = get_entries()[selected].get("offset")
				grab = before_drag - point
			refresh()
		elif is_dragging:
			finish_drag()
	elif event is InputEventMouseMotion and is_dragging:
		var point: Variant = get_floor_point(event.position)
		if point != null:
			var offset: Vector3 = (point + grab).snapped(Vector3.ONE * 0.05)
			get_entries()[selected].set("offset", Vector3(offset.x, before_drag.y, offset.z))
			refresh()

func finish_drag() -> void:
	is_dragging = false
	var entry := get_entries()[selected] as Resource
	var offset: Vector3 = entry.get("offset")
	if offset == before_drag:
		return
	var undo_redo := EditorInterface.get_editor_undo_redo()
	undo_redo.create_action("Move an enemy", UndoRedo.MERGE_DISABLE, settings)
	undo_redo.add_do_property(entry, "offset", offset)
	undo_redo.add_undo_property(entry, "offset", before_drag)
	undo_redo.commit_action()
	changed.emit()
