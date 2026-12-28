## A chest that opens once and gives what it has.
class_name Chest3D extends MapEvent3D

const OPEN_ANGLE := -110.0

@export var contents: Stuff
@export var amount: int = 1
@export var money: int = 0
## The part that opens. It turns around its own origin.
@export var lid: Node3D

func _ready() -> void:
	after = After.ONCE
	super()
	if is_done():
		lid.rotation_degrees.x = OPEN_ANGLE

func get_commands() -> CommandList:
	var list := CommandList.new()
	list.add_command(CommandGive.create(contents, amount, money))
	list.commands.append_array(super().commands)
	return list

func start(player: Node3D = null) -> void:
	if can_start():
		Audio.play_sfx(Audio.sounds.chest)
		create_tween().tween_property(lid, "rotation_degrees:x", OPEN_ANGLE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	super(player)
