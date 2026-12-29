## What the editor of a battle knows about its [BattleMoment]s, without needing the editor.
@tool
class_name JRPGMoments extends RefCounted

## As in [enum BattleMoment.When].
enum When {THERE, TURNS, HP, ALONE, FALLS}

const NAMES: Dictionary[When, String] = {
	When.THERE: "As soon as it is there",
	When.TURNS: "After some turns",
	When.HP: "When its HP is low",
	When.ALONE: "When it is alone",
	When.FALLS: "When it falls",
}

## [param settings] is a [BattleSettings]. With one kind of enemy, the moment is about it.
static func create(settings: Resource, when: When) -> Resource:
	var moment := JRPGLibrary.create(&"BattleMoment")
	moment.set("when", when)
	var enemies := get_enemies(settings)
	if enemies.size() == 1:
		moment.set("enemy", enemies[0])
	return moment

## The different enemies of a battle, with the ones that arrive later.
static func get_enemies(settings: Resource) -> Array[Resource]:
	var entries: Array = settings.get("enemies").duplicate()
	for moment: Resource in settings.get("moments"):
		if moment:
			entries.append_array(moment.get("arrivals"))
	var enemies: Array[Resource] = []
	for entry: Resource in entries:
		var enemy := entry.get("enemy") as Resource if entry else null
		if enemy and enemy not in enemies:
			enemies.append(enemy)
	return enemies

static func describe_when(moment: Resource) -> String:
	var enemy := moment.get("enemy") as Resource
	var who := JRPGLibrary.get_title(enemy) if enemy else "Any enemy"
	match moment.get("when"):
		When.THERE: return "%s is there" % who
		When.TURNS: return "%s, after %d turns" % [who, moment.get("turns")]
		When.HP: return "%s has %d%% of its HP" % [who, roundi(moment.get("hp") * 100.0)]
		When.ALONE: return "%s is alone" % who
	return "%s falls" % who

static func describe_what(moment: Resource) -> String:
	var parts: PackedStringArray = []
	var names := (moment.get("arrivals") as Array).filter(func(entry: Resource): return entry and entry.get("enemy")) \
			.map(func(entry: Resource): return JRPGLibrary.get_title(entry.get("enemy")))
	if names:
		parts.append("%s arrives" % names[0] if names.size() == 1 else "%s arrive" % " and ".join([", ".join(names.slice(0, -1)), names[-1]]))
	if moment.get("skill"):
		parts.append(JRPGLibrary.get_title(moment.get("skill")))
	if moment.get("music"):
		parts.append("other music")
	# The words are the longest part, so they go last.
	for line: Resource in moment.get("lines"):
		if line and line.get("text"):
			parts.append("\"%s\"" % (line.get("text") as String).replace("\n", " ").left(40))
			break
	return ", ".join(parts) if parts else "Nothing happens yet"

static func get_problems(settings: Resource, moment: Resource) -> PackedStringArray:
	var problems: PackedStringArray = []
	var enemy := moment.get("enemy") as Resource
	if enemy and enemy not in get_enemies(settings):
		problems.append("this enemy isn't in the battle")
	if (moment.get("arrivals") as Array).any(func(entry: Resource): return entry == null or entry.get("enemy") == null):
		problems.append("there is an empty place in who arrives")
	var has_lines := (moment.get("lines") as Array).any(func(line: Resource): return line and (line.get("speaker") or line.get("text")))
	if not has_lines and not moment.get("music") and not moment.get("skill") and (moment.get("arrivals") as Array).is_empty():
		problems.append("nothing happens")
	if moment.get("skill") and moment.get("when") == When.FALLS:
		problems.append("who fell can't use a skill")
	return problems

## The name that the enemy has among the speakers: "Bone King" for "The Bone King".
static func guess_speaker(enemy: Resource) -> String:
	var title: String = enemy.get("name")
	for speaker in JRPGTalk.find_speakers():
		if title.ends_with(speaker.name):
			return speaker.name
	return title
