## The choices of a game that are saved in the project settings, below "Godot Jrpg". This way a game
## doesn't have to change the scenes of the addon. An empty one uses the demo.
@tool
class_name ProjectOptions extends RefCounted

const STARTING_PARTY := "godot_jrpg/game/starting_party"
const FIRST_MAP := "godot_jrpg/game/first_map"
const TITLE := "godot_jrpg/game/title"
const CAST := "godot_jrpg/game/cast"
## A [PartyTalkList].
const PARTY_TALKS := "godot_jrpg/game/party_talks"
## A [SystemSounds].
const SOUNDS := "godot_jrpg/game/sounds"
## A [BattleTransition].
const BATTLE_TRANSITION := "godot_jrpg/game/battle_transition"
## A [PartyOrderList].
const ORDERS := "godot_jrpg/game/orders"
## A [WorldMap].
const WORLD_MAP := "godot_jrpg/game/world_map"
## A [MonsterBook].
const MONSTER_BOOK := "godot_jrpg/game/monster_book"
## A [BondBook].
const FISH_BOOK := "godot_jrpg/game/fish_book"
const BONDS := "godot_jrpg/game/bonds"
## A [DifficultyList].
const DIFFICULTIES := "godot_jrpg/game/difficulties"
## From 0 to 24. See [GameClock].
const START_HOUR := "godot_jrpg/game/start_hour"

static func get_text(option: String) -> String:
	return ProjectSettings.get_setting(option, "")

static func get_number(option: String, default: float) -> float:
	return ProjectSettings.get_setting(option, default)

## The resource of an option with a path, or [param default] when it is empty or can't be loaded.
static func get_resource(option: String, default: Resource) -> Resource:
	var path := get_text(option)
	if path == "":
		return default
	var resource := load(path)
	return resource if resource else default
