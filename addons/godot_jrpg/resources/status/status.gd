## This class represents a status, like burning, poisoned, stunned, etc.
@tool
class_name Status extends Resource

## The status name.
@export var name: String
## Does this status restricts target actions?
enum ACTION_RESTRICTIONS {NOTHING, CANT_ACT, ATTACK_FOE, ATTACK_ALLY, ATTACK_BOTH}
## Does this status restricts target actions?
@export var action_restriction: ACTION_RESTRICTIONS
## The traits attached to this status.
@export var traits: TraitList
## The dead state is a special one. It restricts all actions, and don't go away with
## turns, damage or steps. You can set a different name for the state in the editor.
## You can also create a new state with this flag on, and create something like
## "Dead" by default, "Terminated" for a player and "Obliterated" for and enemy.
## You can also set the default execution status in the battler, i.e., which state
## will be used as the target's dead state. The resolution order is:
## [br][br]
## 1. Attacker execution status; [br]
## 2. Defender executed status; [br]
## 3. Default dead status;
## [br][br]
## The system automatically uses the pre-created state called "dead.tres" as the 
## default resource, and it is used when a battler dies.
@export var is_dead_state: bool = false
## Whether it disappears when the battle ends.
@export var is_battle_only: bool = false

## The icon for the status
@export var icon: Texture

## When a turn of the affected battler is counted.
enum CountdownMoment {
	TURN_END, ## It lasts for that number of the battler's own turns.
	TURN_START, ## With 1 turn, it lasts until the battler's next turn, like defending.
}

@export_group("Look")
## What the body does in a battle while it has this status.
enum BodyLook {
	NORMAL,
	TIRED, ## Bent, as with few HP.
	ASLEEP, ## The head hangs down, and the eyes see nothing.
}
## Covers the body, on and off. The alpha is how much. Transparent is nothing.
@export var look_color: Color = Color(1.0, 1.0, 1.0, 0.0)
@export var look_body: BodyLook = BodyLook.NORMAL
## How fast it moves while it waits. 0 is as hard as a stone.
@export_range(0.0, 3.0, 0.05) var look_speed: float = 1.0
## A small picture that floats over the head, like the ones in [code]resources/dialogue/emotes/[/code].
@export var look_mark: Texture2D
## Particles that go on around the body until it ends.
@export var look_particles: PackedScene

@export_group("End Conditions")
@export var countdown_moment: CountdownMoment = CountdownMoment.TURN_END
## When the status ends. If you select something else than "Nothing", you will be 
## able to define [member duration_min], [member duration_max] and 
## [member chance_to_end].
@export var end: bool = true:
	set(v):
		end = v
		notify_property_list_changed()
## The minimum number of turns to ends the status. Example:
## A value of 2 means the [i]status end check[/i] must starts in turn 2.
@export_range(1, 1000, 1) var duration_min: int = 1
## The maximum number of turns to ends the status. Example:
## a value of 3 means the status must end until turn 3.
@export_range(1, 1000, 1)  var duration_max: int = 1
## The chance to end the status in the period defined by [member duration_min] and [member
## duration_max].
@export_range(0.0, 1.0, 0.01) var chance_to_end: float = 0.5
## Whether a hard blow ends it, like waking up someone who sleeps.
@export var is_ended_by_damage: bool = false:
	set(v):
		is_ended_by_damage = v
		notify_property_list_changed()
## The part of the maximum HP that a single blow must take. With 0, any blow ends it.
@export_range(0.0, 100.0, 0.1) var damage_percentage: float = 0.0
## If the status is ended by the number of steps in the map.
@export var is_ended_by_steps: bool = false:
	set(v):
		is_ended_by_steps = v
		notify_property_list_changed()
## The number of steps to dissipate status. Only the ones that leave the battle with the player count them.
@export_range(0, 1000000, 1) var steps: int = 0

@export_group("Messages")
# The message when ally is affected.
@export var message_ally_affected: String
# The message when enemy is affected.
@export var message_enemy_affected: String
# The message when it takes HP from the ally, in each turn.
@export var message_continuous_effect_ally: String
# The message when it takes HP from the enemy, in each turn.
@export var message_continuous_effect_enemy: String
## The message when the status dissipates on ally.
@export var message_restore_ally: String
## The message when the status dissipitates on enemy.
@export var message_restore_enemy: String

## How many of the battler's own turns are left. -1 is forever.
var turns_left: int = -1
## How many steps on the map are left, if [member is_ended_by_steps].
var steps_left: int = 0
## Whether it was there when the current turn started. See [method Battler.begin_turn].
var is_counting: bool = false
## The path of the resource this status was copied from. See [method create_runtime_copy].
var definition_path: String = ""

## Returns a copy that counts its own turns.
func create_runtime_copy() -> Status:
	var copy: Status = duplicate()
	copy.definition_path = definition_path if definition_path else resource_path
	copy.turns_left = turns_left
	copy.steps_left = steps_left if definition_path else steps
	copy.is_counting = is_counting
	if turns_left == -1 and definition_path == "":
		copy.turns_left = get_longest_duration()
	return copy

## Decides how many turns it lasts. Knowing it from the start is what makes the turn order predictable.
func roll_duration(rng: RandomNumberGenerator = null) -> void:
	turns_left = get_longest_duration()
	if turns_left == -1:
		return
	turns_left = mini(duration_min, duration_max)
	while turns_left < duration_max and (rng.randf() if rng else randf()) >= chance_to_end:
		turns_left += 1

func get_longest_duration() -> int:
	return duration_max if end and not is_dead_state else -1

## Counts one turn and returns whether the status ended.
func count_turn() -> bool:
	if turns_left > 0:
		turns_left -= 1
	return turns_left == 0

## Used to show and hide things in the editor.
func _validate_property(property: Dictionary):
	if property.name in ["duration_min", "duration_max", "chance_to_end", "countdown_moment"]:
		if end == false:
			property.usage = PROPERTY_USAGE_NO_EDITOR
		
	if property.name == "damage_percentage":
		if not is_ended_by_damage:
			property.usage = PROPERTY_USAGE_NO_EDITOR
	
	if property.name == "steps":
		if not is_ended_by_steps:
			property.usage = PROPERTY_USAGE_NO_EDITOR
