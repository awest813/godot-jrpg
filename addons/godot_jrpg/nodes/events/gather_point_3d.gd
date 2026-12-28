## Something to pick up on a map, like herbs. It grows again after the player walked for a while.
##
## It gives its things at once, without a text box. The commands, if it has any, run afterwards.
class_name GatherPoint3D extends MapEvent3D

const TEXT_TIME := 1.4

## One of these for each thing that is found. Their chances are compared with each other.
@export var finds: Array[Loot] = []
@export_range(1, 9) var amount_min: int = 1
@export_range(1, 9) var amount_max: int = 2
## How many metres the player has to walk before there is something again. 0 is never again.
@export var regrow_distance: int = 250
## Colours the plant.
@export var color: Color = Color.WHITE
## What disappears while there is nothing.
@export var plant: Node3D
@export var text: Label3D

func _ready() -> void:
	super()
	text.hide()
	if color != Color.WHITE:
		for mesh: MeshInstance3D in plant.find_children("*", "MeshInstance3D", true, false):
			var material := mesh.get_active_material(0).duplicate() as ShaderMaterial
			material.set_shader_parameter("albedo_color", color)
			mesh.material_override = material
	plant.visible = is_grown()

func _physics_process(delta: float) -> void:
	super(delta)
	if plant.visible != is_grown():
		plant.visible = is_grown()

## The variable with the name of this event has the distance when it is ready, or -1 for never.
func is_grown() -> bool:
	var ready_at := GameManager.get_variable(get_self_switch())
	return ready_at >= 0 and GameManager.steps_walked >= ready_at

func can_start() -> bool:
	return super() and is_grown() and not finds.is_empty()

func start(player: Node3D = null) -> void:
	if not can_start():
		return
	var found := draw()
	GameManager.set_variable(get_self_switch(), GameManager.steps_walked + regrow_distance if regrow_distance > 0 else -1)
	var lines: PackedStringArray = []
	for stuff in found:
		GameManager.party.inventory.add_item(stuff, found[stuff])
		lines.append("%s x%d" % [tr(stuff.display_name), found[stuff]])
	Audio.play_sfx(Audio.sounds.gather)
	show_text("\n".join(lines))
	GameManager.quests.check()
	if commands:
		super(player)

func draw() -> Dictionary[Stuff, int]:
	var found: Dictionary[Stuff, int] = {}
	var total: float = 0.0
	for find in finds:
		total += find.chance
	for i in randi_range(amount_min, maxi(amount_min, amount_max)):
		var roll := randf() * total
		for find in finds:
			roll -= find.chance
			if roll <= 0.0 or find == finds[-1]:
				found[find.item] = found.get(find.item, 0) + 1
				break
	return found

## The text goes up from the place and fades.
func show_text(content: String) -> void:
	text.text = content
	text.position.y = 1.2
	text.modulate.a = 1.0
	text.outline_modulate.a = 1.0
	text.show()
	var tween := text.create_tween()
	tween.tween_property(text, "position:y", 2.0, TEXT_TIME).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.parallel().tween_property(text, "modulate:a", 0.0, 0.4).set_delay(TEXT_TIME - 0.4)
	tween.parallel().tween_property(text, "outline_modulate:a", 0.0, 0.4).set_delay(TEXT_TIME - 0.4)
	tween.tween_callback(text.hide)
