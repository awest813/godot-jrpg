## Something that happened in a battle, in the order it happened.
##
## The [BattleEngine] resolves the rules first and then gives the events to a [BattlePresenter]. By then
## the battlers may have changed again, so show the values kept here instead of reading the battler.
class_name BattleEvent extends RefCounted

enum Type {
	BATTLE_STARTED,
	MOMENT, ## See [member moment]. The battler is the enemy it is about.
	ARRIVED, ## An enemy joins the battle, as [member entry] says.
	TURN_STARTED, ## [member turn_order] has the turns that follow, when the presenter shows them.
	SWAPPED, ## The battler took the place of [member other], and it is its turn now.
	SIDE_CHANGED, ## [member arrived] fight in the place of [member left] from now on. [member amount] is for how many turns, or 0 for the party that comes back.
	TURN_SKIPPED, ## The battler can't act.
	ACTION_STARTED, ## See [member action].
	JOINED_IN, ## The battler does its part of what someone else started. See [member action] and [BattleActionTeam].
	COUNTERED, ## The battler strikes back. See [member action].
	REFLECTED, ## The battler sends the skill back to [member other].
	MISSED,
	DAMAGED, ## [member amount] is the damage.
	HEALED, ## [member amount] is the HP restored.
	MP_CHANGED, ## [member amount] is the difference.
	CHARGE_CHANGED, ## [member amount] is the difference. The charge that comes with damage has no event.
	FOCUS_CHANGED, ## [member amount] is the difference.
	STATUS_ADDED,
	STATUS_REMOVED,
	RESISTED, ## The battler didn't get [member status].
	WEAKENED, ## [member amount] is the HP that [member status] took, like poison. It can be empty.
	STAT_CHANGED, ## [member stat] changed by [member amount].
	TURN_DELAYED, ## [member amount] is 1 when the next turn moved away, and -1 when it got closer.
	DIED,
	ESCAPE_FAILED, ## The party tried to run away.
	BATTLE_ENDED, ## See [member result].
	MONEY_EARNED,
	XP_EARNED,
	LEVELED_UP, ## [member amount] is the new level.
	SKILL_POINTS_EARNED, ## [member amount] is how many, for the skill board.
	CLASS_LEVELED_UP, ## [member amount] is the new level of [member player_class], which taught [member skills].
	ITEM_FOUND, ## See [member stuff]. [member other] left it.
	STOLEN, ## [member other] took [member stuff] from the battler, who has [member amount] more things to steal.
	STEAL_FAILED, ## [member other] took nothing. [member amount] is 0 when there was nothing to take.
	GIVEN_BACK, ## The battler fell, and the party has its [member stuff] again.
}

var type: Type
## Who it happened to. Empty when it is about the whole battle.
var battler: Battler
## Who left, when someone takes their place, or who gets their own skill back.
var other: Battler
var amount: int = 0
var is_critical: bool = false
## What each element of a blow did: more than 1 is a weakness, and less is a resistance.
var affinities: Dictionary[Element, float] = {}
var action: BattleAction
var status: Status
var stat: Stat
var stuff: Stuff
var moment: BattleMoment
var entry: EnemySettings
var player_class: PlayerClass
var skills: Array[Skill] = []
## Everybody on the side of the party, when they all change at once.
var arrived: Array[Player] = []
var left: Array[Player] = []
## Of everybody who got XP.
var growths: Array[BattleGrowth] = []
## A value of [enum BattleEngine.Result].
var result: int = 0
## A value of [enum BattleEngine.Opening], when the battle starts.
var opening: int = 0
var turn_order: Array[Battler] = []

## The HP, MP, charge, focus and status of the battler right after the event.
var hp: int = 0
var mp: int = 0
var charge: int = 0
var focus: int = 0
var statuses: Array[Status] = []

func _init(_type: Type, _battler: Battler = null) -> void:
	type = _type
	battler = _battler
	if battler:
		hp = battler.current_hp
		mp = battler.current_mp
		charge = battler.charge
		focus = battler.focus
		statuses = battler.status.duplicate()

## All its elements together.
func get_affinity() -> float:
	return affinities.values().reduce(func(product: float, value: float): return product * value, 1.0)

## A line for logs. Two battles are the same when all their lines are.
func _to_string() -> String:
	var parts: PackedStringArray = [Type.find_key(type)]
	if battler:
		parts.append("%s hp=%d mp=%d charge=%d focus=%d %s" % [battler.name, hp, mp, charge, focus, statuses.map(func(s: Status): return s.name)])
	if other:
		parts.append("%s %s" % ["to" if type == Type.REFLECTED else "for", other.name])
	if action:
		parts.append("%s -> %s" % [action.get_label(), action.targets.map(func(target: Battler): return target.name)])
	if status:
		parts.append(status.name)
	if stat:
		parts.append(stat.display_name)
	if player_class:
		parts.append("%s %s" % [player_class.name, skills.map(func(skill: Skill): return skill.display_name)])
	if arrived:
		parts.append(str(arrived.map(func(player: Player): return player.name)))
	if stuff:
		parts.append(stuff.display_name)
	if amount != 0:
		parts.append(str(amount))
	if is_critical:
		parts.append("critical")
	if type == Type.BATTLE_ENDED:
		parts.append(str(result))
	return " | ".join(parts)
