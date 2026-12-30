## What the XP of a battle did to a player. The screen shows it from here, because the player already changed.
class_name BattleGrowth extends RefCounted

## The getters of the player without "get_".
const STATS: Array[String] = ["max_hp", "max_mp", "attack", "defense", "intelligence", "speed", "accuracy", "evasion", "luck"]

var player: Player
var xp: int = 0
var old_level: int = 0
var level: int = 0
## How much of a level they had, and have, from 0 to 1.
var old_progress: float = 0.0
var progress: float = 0.0
var old_stats: Dictionary[String, int] = {}
var stats: Dictionary[String, int] = {}

## Gives the XP, and remembers how it was before.
static func give(_player: Player, amount: int) -> BattleGrowth:
	var growth := BattleGrowth.new()
	growth.player = _player
	growth.xp = amount
	growth.old_level = _player.level
	growth.old_progress = get_progress(_player)
	growth.old_stats = read_stats(_player)
	_player.add_xp(amount)
	growth.level = _player.level
	growth.progress = get_progress(_player)
	growth.stats = read_stats(_player)
	return growth

static func get_progress(_player: Player) -> float:
	return float(_player.xp) / _player.get_required_xp()

static func read_stats(_player: Player) -> Dictionary[String, int]:
	var result: Dictionary[String, int] = {}
	for stat in STATS:
		result[stat] = _player.call("get_" + stat)
	return result
