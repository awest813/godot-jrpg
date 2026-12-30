## A place at the edge of the water where the player can fish. Its marker "Water" is where the bobber falls, and shadows
## swim there while there are fish. After some of them, the others hide until the player walked for a while.
class_name FishingSpot3D extends MapEvent3D

const SHADOWS := 3
const SHADOW_SPEED := 0.5

## What can bite here. See [FishCatch].
@export var catches: Array[FishCatch] = []
## How many can be caught before the others hide. The ones that escape count too.
@export_range(1, 50) var fish_count: int = 5
## How many metres the player has to walk before they are back.
@export var regrow_distance: int = 250
@export var water: Marker3D

var shadows: Array[MeshInstance3D] = []
var swum: float = 0.0
## Another [FishingScene3D] shows the fish.
var is_fishing: bool = false

func _ready() -> void:
	super()
	for i in SHADOWS:
		var shadow := FishingScene3D.make_shadow(0.7 + i * 0.15)
		water.add_child(shadow)
		shadows.append(shadow)

func _process(delta: float) -> void:
	swum += delta * SHADOW_SPEED
	var is_seen := has_fish() and not is_fishing
	for i in shadows.size():
		var shadow := shadows[i]
		shadow.visible = is_seen
		if is_seen:
			var angle := swum * (1.0 + i * 0.23) + i * TAU / shadows.size()
			var radius := 0.8 + 0.35 * i + 0.2 * sin(swum * 1.7 + i)
			shadow.global_position = get_water_point() + Vector3(cos(angle), FishingScene3D.SHADOW_HEIGHT, sin(angle)) * Vector3(radius, 1, radius)
			shadow.global_rotation = Vector3(0, -angle - PI / 2.0, 0)

## On the surface.
func get_water_point() -> Vector3:
	var point := water.global_position
	var player := get_tree().get_first_node_in_group("player") as FieldPlayer3D
	if player and player.ground and player.ground.has_water:
		point.y = player.ground.global_position.y + player.ground.water_level
	return point

# --- Fish ---
func get_count_variable() -> String:
	return get_self_switch() + "/caught"

func has_fish() -> bool:
	return get_left() > 0

func get_left() -> int:
	if GameManager.get_variable(get_count_variable()) < fish_count:
		return fish_count - GameManager.get_variable(get_count_variable())
	return fish_count if GameManager.steps_walked >= GameManager.get_variable(get_self_switch()) else 0

## One less.
func take_fish() -> void:
	if get_left() == fish_count:
		GameManager.set_variable(get_count_variable(), 0)
	GameManager.set_variable(get_count_variable(), GameManager.get_variable(get_count_variable()) + 1)
	if GameManager.get_variable(get_count_variable()) >= fish_count:
		GameManager.set_variable(get_self_switch(), GameManager.steps_walked + regrow_distance)

## Fishing goes first, and then the commands that it has.
func get_commands() -> CommandList:
	var list := CommandList.new()
	list.commands.append(CommandFish.new())
	if commands:
		list.commands.append_array(commands.commands)
	return list
