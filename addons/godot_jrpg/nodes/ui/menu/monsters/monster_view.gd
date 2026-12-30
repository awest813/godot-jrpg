## The body of an enemy, or of a member of the party, in a menu, in a small world of its own. Left and right, or the mouse, turn it.
class_name MonsterView extends SubViewportContainer

## In radians for each second, and for each pixel of the mouse.
const TURN_SPEED := 3.0
const DRAG_SPEED := 0.012
## A bit from the side, so its shape is seen.
const FIRST_ANGLE := -0.35
## What it does when the player asks, one after the other.
const GESTURES: Array[StringName] = [CharacterVisual3D.ATTACK, CharacterVisual3D.TAUNT, CharacterVisual3D.CAST, CharacterVisual3D.ATTACK_2,
	CharacterVisual3D.HIT]

@onready var viewport: SubViewport = $Viewport
@onready var stand: Node3D = $Viewport/Stand
@onready var camera: Camera3D = $Viewport/Camera

var visual: CharacterVisual3D
var gesture: int = -1

func show_enemy(enemy: Enemy) -> void:
	show_body(enemy.visual if enemy else null)

## With what they wear.
func show_player(player: Player) -> void:
	show_body(player.visual)
	if visual:
		visual.show_equipment(player.equip)

func show_body(scene: PackedScene) -> void:
	if visual:
		visual.queue_free()
		visual = null
	gesture = -1
	stand.rotation.y = FIRST_ANGLE
	if scene == null:
		return
	visual = scene.instantiate() as CharacterVisual3D
	stand.add_child(visual)
	stand_up()
	# The whole body, with its weapon and a bit of the floor.
	var height := maxf(visual.height * visual.scale.y, visual.radius * 2.0)
	var distance := height * 0.96 / tan(deg_to_rad(camera.fov / 2.0))
	camera.position = Vector3(0, height * 0.75, distance)
	camera.look_at(Vector3(0, height * 0.47, 0))
	($Viewport/Stand/Floor as Node3D).scale = Vector3.ONE * height * 0.62

func stand_up() -> void:
	visual.play(CharacterVisual3D.BATTLE_IDLE if visual.has(CharacterVisual3D.BATTLE_IDLE) else CharacterVisual3D.IDLE)

func play_gesture() -> void:
	if visual == null:
		return
	for i in GESTURES.size():
		gesture = (gesture + 1) % GESTURES.size()
		if visual.has(GESTURES[gesture]):
			visual.play_once(GESTURES[gesture], CharacterVisual3D.BATTLE_IDLE if visual.has(CharacterVisual3D.BATTLE_IDLE) else CharacterVisual3D.IDLE)
			return

func _process(delta: float) -> void:
	if not UI.is_locked:
		stand.rotation.y += Input.get_axis("ui_left", "ui_right") * TURN_SPEED * delta

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		stand.rotation.y += event.relative.x * DRAG_SPEED
