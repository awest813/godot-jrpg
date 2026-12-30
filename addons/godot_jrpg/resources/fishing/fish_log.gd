## The fish that the player caught. [code]GameManager.fish[/code] is the one of the game being played.
##
## The name of the file works too, for the dialogues: [code]if GameManager.fish.get_longest("river_king") >= 90[/code]
class_name FishLog extends RefCounted

class Entry:
	var caught: int = 0
	## In centimetres.
	var longest: int = 0

## By the file of the [Fish].
var entries: Dictionary[String, Entry] = {}

func find(kind: Variant) -> Entry:
	if kind is Fish:
		return entries.get(kind.resource_path)
	for path in entries:
		if path.get_file().get_basename() == str(kind):
			return entries[path]
	return null

func get_caught(kind: Variant) -> int:
	var entry := find(kind)
	return entry.caught if entry else 0

func get_longest(kind: Variant) -> int:
	var entry := find(kind)
	return entry.longest if entry else 0

func get_total() -> int:
	return entries.values().reduce(func(sum: int, entry: Entry): return sum + entry.caught, 0)

## Returns whether it is the longest one until now.
func add(kind: Fish, size: int, amount: int = 1) -> bool:
	var entry: Entry = entries.get_or_add(kind.resource_path, Entry.new())
	entry.caught += amount
	if size <= entry.longest:
		return false
	entry.longest = size
	return true
