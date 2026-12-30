## What the player learned about each enemy: how many they beat, where, what it is weak to and what it left.
## [code]GameManager.monsters[/code] is the one of the game being played, and [MonsterBook] shows it.
##
## Where an enemy is expected, the name of its file works too. This is for the dialogues:
## [code]if GameManager.monsters.get_beaten("skeleton") >= 5[/code]
class_name MonsterLog extends RefCounted

class Entry:
	var beaten: int = 0
	## The names of the places where the party met it, as in their maps.
	var places: Array[String] = []
	## By the file of the [Element]: 1 is a weakness and -1 is a resistance.
	var affinities: Dictionary[String, int] = {}
	## The files of the [Status] that it never gets.
	var immunities: Array[String] = []
	## The files of the [Stuff] that it left.
	var found: Array[String] = []
	## And the ones that someone stole from it.
	var stolen: Array[String] = []
	## The player already saw its page.
	var is_read: bool = false

## By the file of the [Enemy], because battles use copies of it.
var entries: Dictionary[String, Entry] = {}

# --- Questions ---
static func get_file(resource: Resource) -> String:
	if resource == null:
		return ""
	var definition: Variant = resource.get("definition_path")
	return definition if definition else resource.resource_path

## Null if they never met it.
func find(enemy: Variant) -> Entry:
	if enemy is Resource:
		return entries.get(get_file(enemy))
	for path in entries:
		if path.get_file().get_basename() == str(enemy):
			return entries[path]
	return null

func is_known(enemy: Variant) -> bool:
	return find(enemy) != null

func get_beaten(enemy: Variant) -> int:
	var entry := find(enemy)
	return entry.beaten if entry else 0

## 1 if they know that it is weak to the element, -1 if it resists it, and 0 if they don't know.
func get_affinity(enemy: Enemy, element: Element) -> int:
	var entry := find(enemy)
	return entry.affinities.get(get_file(element), 0) if entry else 0

func has_found(enemy: Enemy, stuff: Stuff) -> bool:
	var entry := find(enemy)
	return entry != null and entry.found.has(get_file(stuff))

func has_stolen(enemy: Enemy, stuff: Stuff) -> bool:
	var entry := find(enemy)
	return entry != null and entry.stolen.has(get_file(stuff))

# --- Changes ---
## The page of an enemy, which is new if they didn't know it. One that has no file has none, so it is forgotten.
func meet(enemy: Enemy) -> Entry:
	var path := get_file(enemy)
	return entries.get_or_add(path, Entry.new()) if path else Entry.new()

## After a battle, with everybody who was in it.
func add_battle(enemies: Array[Enemy], place: String, is_won: bool) -> void:
	for enemy in enemies:
		var entry := meet(enemy)
		if place and not entry.places.has(place):
			entry.places.append(place)
		if is_won:
			entry.beaten += 1

func learn_affinity(enemy: Enemy, element: Element, value: int) -> void:
	if get_file(element):
		meet(enemy).affinities[get_file(element)] = value

func learn_immunity(enemy: Enemy, status: Status) -> void:
	add_once(meet(enemy).immunities, get_file(status))

func learn_loot(enemy: Enemy, stuff: Stuff) -> void:
	add_once(meet(enemy).found, get_file(stuff))

func learn_stolen(enemy: Enemy, stuff: Stuff) -> void:
	add_once(meet(enemy).stolen, get_file(stuff))

func add_once(list: Array[String], path: String) -> void:
	if path and not list.has(path):
		list.append(path)
