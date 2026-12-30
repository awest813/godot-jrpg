## How hard the battles are: starts the game without a window to try them many times, and reads and explains what it
## found. The numbers are in a file of this computer, so they are still there tomorrow. See [code]test_battle.gd[/code],
## which plays them.
@tool
class_name JRPGBalance extends RefCounted

const SCENE := "res://addons/godot_jrpg/editor/battle_test/test_battle.tscn"
const REQUEST_PATH := "res://.godot/godot_jrpg_balance_request.json"
const RESULTS_PATH := "res://.godot/godot_jrpg_balance.json"
## What the game is started with.
const ARGUMENT := "--balance"
const DEFAULT_RULES := "res://addons/godot_jrpg/resources/battle/rules/default_battle_rules.tres"

## How hard a battle can be: what it is called, what that means, and its colour in the theme of the editor.
const VERDICTS: Dictionary[String, Dictionary] = {
	"easy": {title = "Easy", about = "Attacking is enough. Good for the battles on the way.", color = "success_color"},
	"fair": {title = "Fair", about = "It asks for some thought. Good for what guards something.", color = "accent_color"},
	"hard": {title = "Hard", about = "A party that plays well loses sometimes too. Good for a boss.", color = "warning_color"},
	"too_hard": {title = "Too hard", about = "Most parties lose, also when they play well.", color = "error_color"},
}
## The ways to play, in the order of the results. The last one plays well too, and starts with everybody's charge full and
## with every team attack that the party could learn.
const STYLES: PackedStringArray = ["Only attacking", "Playing well", "Fully charged"]
enum Style {ATTACKING, PLAYING_WELL, CHARGED}
## The percentages of battles won that divide the verdicts.
const EASY_WINS := 95
const FAIR_WINS := 90
const HARD_WINS := 50
## More turns than these feel long in a battle that isn't hard.
const LONG := 18
## The part of the harm that makes an enemy the one to look at.
const MOST_HARM := 0.5
## The part of the battles that end in the first turn of a charged party that makes it worth a warning.
const MANY_QUICK := 0.5

# --- Trying ---
## Starts the game in the background. [param requests] have a [code]path[/code] and a [code]level[/code] each, and
## [param is_wide] tries the levels around too. [param team_skills] are the files of the team attacks of the game. Returns
## its process, or -1.
static func start(requests: Array, is_wide: bool, team_skills: PackedStringArray = []) -> int:
	if not write_json(REQUEST_PATH, {requests = requests, is_wide = is_wide, team_skills = team_skills}):
		return -1
	return OS.create_process(OS.get_executable_path(), get_arguments())

static func get_arguments() -> PackedStringArray:
	return ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--scene", SCENE, "--", ARGUMENT]

## The place of a result: a battle can be tried at the level of an area with random battles too.
static func get_key(battle: Resource, level: int) -> String:
	return battle.resource_path if battle.get("expected_level") == level else "%s@%d" % [battle.resource_path, level]

static func make_request(battle: Resource, level: int) -> Dictionary:
	return {key = get_key(battle, level), path = battle.resource_path, level = level}

## Why a battle can't be tried, or empty.
static func get_problem(settings: Resource) -> String:
	var enemies: Array = settings.get("enemies") if settings else []
	if enemies.is_empty():
		return "There are no enemies yet."
	if enemies.any(func(entry: Resource): return entry == null or entry.get("enemy") == null):
		return "There is an empty place in the list of enemies."
	return ""

# --- Files ---
## By [method get_key].
static func read_results() -> Dictionary:
	return read_json(RESULTS_PATH)

static func store_result(key: String, result: Dictionary) -> void:
	var results := read_results()
	results[key] = result
	write_json(RESULTS_PATH, results)

static func read_json(path: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return data if data is Dictionary else {}

## Through another file, so whoever reads it meanwhile never finds half of it.
static func write_json(path: String, data: Dictionary) -> bool:
	var file := FileAccess.open(path + ".new", FileAccess.WRITE)
	if file == null:
		push_error("[JRPGBalance] Can't write %s: %s" % [path, error_string(FileAccess.get_open_error())])
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	return DirAccess.rename_absolute(path + ".new", path) == OK

## Whether the battle, an enemy, a skill, the party... or anything else it uses changed after it was tried.
## [param times] keeps what was read already: give the same one for many battles.
static func is_old(path: String, level: int, result: Dictionary, times: Dictionary = {}) -> bool:
	# One of before there was another way to play has too few rows.
	if int(result.get("level", 0)) != level or get_rows(result).is_empty():
		return true
	var party := ProjectOptions.get_text(ProjectOptions.STARTING_PARTY)
	var orders := ProjectOptions.get_text(ProjectOptions.ORDERS)
	var newest := 0
	for used: String in [path, DEFAULT_RULES, party, orders] + result.get("team_skills", []):
		if used:
			newest = maxi(newest, get_change_time(ResourceUID.ensure_path(used), times))
	return newest > int(result.get("time", 0))

## When a resource or something inside of it was saved last.
static func get_change_time(path: String, times: Dictionary = {}) -> int:
	if times.has(path):
		return times[path]
	# Two files that use each other end here.
	times[path] = 0
	if path.get_extension() != "tres" or not FileAccess.file_exists(path):
		return 0
	var newest := int(FileAccess.get_modified_time(path))
	for dependency in ResourceLoader.get_dependencies(path):
		# The id goes first and the path last.
		var used := dependency.get_slice("::", 0)
		used = ResourceUID.ensure_path(used) if used.begins_with("uid://") else used
		newest = maxi(newest, get_change_time(used if used.begins_with("res://") else dependency.get_slice("::", 2), times))
	times[path] = newest
	return newest

# --- Explaining ---
static func get_win_rate(row: Dictionary) -> int:
	return roundi(100.0 * row.wins / maxf(row.count, 1.0))

## The rows of the level that was asked, in the order of [constant STYLES]. Empty if there are none.
static func get_rows(result: Dictionary) -> Array:
	var rows: Array = result.get("rows", []).filter(func(row: Dictionary): return int(row.level) == int(result.level))
	return rows if rows.size() == STYLES.size() else []

## One of [constant VERDICTS], or empty.
static func get_verdict(result: Dictionary) -> String:
	var rows := get_rows(result)
	if rows.is_empty():
		return ""
	if get_win_rate(rows[Style.ATTACKING]) >= EASY_WINS:
		return "easy"
	if get_win_rate(rows[Style.PLAYING_WELL]) >= FAIR_WINS:
		return "fair"
	return "hard" if get_win_rate(rows[Style.PLAYING_WELL]) >= HARD_WINS else "too_hard"

## Whether a charged party ends it before the enemies do anything.
static func is_quick(result: Dictionary) -> bool:
	var rows := get_rows(result)
	return not rows.is_empty() and rows[Style.CHARGED].get("quick", 0.0) >= MANY_QUICK

## What the page shows of a battle, or an empty dictionary if it wasn't tried.
static func get_numbers(result: Dictionary) -> Dictionary:
	var rows := get_rows(result)
	if rows.is_empty():
		return {}
	var charged: Dictionary = rows[Style.CHARGED]
	return {verdict = get_verdict(result), attacking = get_win_rate(rows[Style.ATTACKING]), playing_well = get_win_rate(rows[Style.PLAYING_WELL]),
			turns = rows[Style.PLAYING_WELL].turns, charged = charged.turns, worst_hp = rows[Style.PLAYING_WELL].worst_hp,
			xp = result.get("xp", 0), needed_xp = result.get("needed_xp", 0), finisher = charged.get("finisher", "") if is_quick(result) else ""}

# --- Random battles ---
## The battles of an [EncounterTable] that can be tried, with how often each one comes out, from 0 to 1, when all of
## them can happen.
static func get_area_battles(table: Resource) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var total := 0.0
	for entry: Resource in table.get("entries"):
		var battle: Resource = entry.get("battle") if entry else null
		if battle == null or entry.get("weight") <= 0.0 or battle.resource_path.contains("::") or get_problem(battle):
			continue
		total += entry.get("weight")
		found.append({battle = battle, share = entry.get("weight"), condition = entry.get("condition")})
	for part in found:
		part.share /= total
	return found

## An area is as hard as its hardest battle, and the rest is what happens there on average. [param numbers] are the ones
## of its battles, in their order, from [method get_numbers]. Empty if one of them wasn't tried.
static func sum_up(battles: Array[Dictionary], numbers: Array[Dictionary]) -> Dictionary:
	if battles.is_empty() or numbers.any(func(one: Dictionary): return one.is_empty()):
		return {}
	var sum := {verdict = "easy", hardest = 0, attacking = 0.0, playing_well = 0.0, turns = 0.0, charged = 0.0, worst_hp = 1.0, xp = 0.0,
			needed_xp = numbers[0].needed_xp, finisher = ""}
	var order := VERDICTS.keys()
	for i in numbers.size():
		for value: String in ["attacking", "playing_well", "turns", "charged", "xp"]:
			sum[value] += battles[i].share * numbers[i][value]
		sum.worst_hp = minf(sum.worst_hp, numbers[i].worst_hp)
		var harder: int = order.find(numbers[i].verdict) - order.find(numbers[sum.hardest].verdict)
		if harder > 0 or harder == 0 and numbers[i].attacking + numbers[i].worst_hp < numbers[sum.hardest].attacking + numbers[sum.hardest].worst_hp:
			sum.hardest = i
	sum.verdict = numbers[sum.hardest].verdict
	return sum

## What to look at, in whole sentences.
static func get_advice(result: Dictionary) -> PackedStringArray:
	var advice: PackedStringArray = []
	var rows := get_rows(result)
	if rows.is_empty():
		return advice
	var verdict := get_verdict(result)
	var harm: Dictionary = result.get("harm", {})
	var worst := get_worst(harm)
	if verdict == "too_hard":
		advice.append("Lower the attack or the HP of %s, or let the party come with a higher level." % (worst if worst else "the enemies"))
	if worst and harm.size() > 1 and harm[worst] >= MOST_HARM:
		advice.append("%s does %d%% of the harm." % [worst, roundi(harm[worst] * 100.0)])
	if verdict in ["easy", "fair"] and rows[Style.PLAYING_WELL].turns > LONG:
		advice.append("It is long for how hard it is. With less HP or defense it would be quicker.")
	if verdict == "easy" and rows[Style.PLAYING_WELL].worst_hp > 0.97:
		advice.append("The party is hardly hurt. Right for the first battles, and dull later.")
	if verdict != "too_hard" and rows[Style.PLAYING_WELL].fallen >= 1.0:
		advice.append("Someone falls in most of the battles that the party wins.")
	if is_quick(result):
		advice.append("Fully charged, the party wins in one turn in %d%% of the battles, mostly with %s. %s" % [
				roundi(rows[Style.CHARGED].quick * 100.0), rows[Style.CHARGED].finisher,
				"That is fine on the way, but not for what guards something." if verdict == "easy"
				else "Make it weaker, or give the enemies more HP."])
	var battles := get_battles_for_level(result)
	if battles > 0:
		advice.append("%s like this one %s a level." % ["One battle" if battles == 1 else "%d battles" % battles, "gives" if battles == 1 else "give"])
	return advice

## How many times it has to be won to go from its level to the next one. 0 if it gives no XP.
static func get_battles_for_level(result: Dictionary) -> int:
	return ceili(result.get("needed_xp", 0) / float(result.xp)) if result.get("xp", 0) > 0 else 0

static func get_worst(harm: Dictionary) -> String:
	var worst := ""
	for enemy: String in harm:
		if worst == "" or harm[enemy] > harm[worst]:
			worst = enemy
	return worst
