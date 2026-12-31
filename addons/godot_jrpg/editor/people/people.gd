## What the editor knows about the people of a map, without needing the editor. The game scripts don't run here,
## so it only reads and writes their properties. See [NPC3D].
@tool
class_name JRPGPeople extends RefCounted

const MOVEMENTS: PackedStringArray = ["Stays in place", "Walks around", "Follows the route"]
const ROUTE := 2
const WANDER := 1
const PLACES := "Places"
const HOURS := 24
## Someone near a marker while drawing means that marker, in metres.
const NEAR := 0.5

static func find_all(map: Node) -> Array[Node]:
	var people: Array[Node] = []
	if map:
		for node in map.find_children("*", "Area3D", true, false):
			if JRPGLibrary.is_a(node, &"NPC3D"):
				people.append(node)
	return people

static func get_visual(person: Node) -> Node3D:
	for child in person.get_children():
		if JRPGLibrary.is_a(child, &"CharacterVisual3D"):
			return child
	return null

## The animations that make sense as a gesture, with the names that the game uses.
static func get_gestures(visual: Node) -> Array[StringName]:
	var gestures: Array[StringName] = []
	var player := visual.find_child("AnimationPlayer", true, false) as AnimationPlayer if visual else null
	if player:
		for animation in player.get_animation_list():
			if animation not in [&"RESET", &"idle", &"walk", &"run"] and not animation.contains("/"):
				gestures.append(animation)
	return gestures

# --- The day ---
## The indexes of the routines, from the first hour to the last. The empty ones are not there.
static func get_order(routines: Array) -> Array[int]:
	var order: Array[int] = []
	for i in routines.size():
		if routines[i]:
			order.append(i)
	order.sort_custom(func(a: int, b: int): return routines[a].get("from_hour") < routines[b].get("from_hour"))
	return order

## Which routine goes on at this hour, or -1 for someone without any. The same rule as [method NPC3D.get_routine].
static func get_index_at(routines: Array, hour: float) -> int:
	var order := get_order(routines)
	if order.is_empty():
		return -1
	var found: int = order[-1]
	for index in order:
		if routines[index].get("from_hour") <= hour:
			found = index
	return found

## The parts of the day: the routine and its hours. The one that goes through midnight has two.
static func get_blocks(routines: Array) -> Array[Dictionary]:
	var blocks: Array[Dictionary] = []
	var order := get_order(routines)
	for i in order.size():
		var from: int = routines[order[i]].get("from_hour")
		if i == 0 and from > 0:
			blocks.append({index = order[-1], from = 0, to = from, is_start = false})
		var to: int = routines[order[i + 1]].get("from_hour") if i + 1 < order.size() else HOURS
		if to > from:
			blocks.append({index = order[i], from = from, to = to, is_start = true})
	return blocks

## The hour when a routine can start without passing over the others.
static func clamp_hour(routines: Array, index: int, hour: int) -> int:
	var order := get_order(routines)
	var at := order.find(index)
	var from: int = routines[order[at - 1]].get("from_hour") + 1 if at > 0 else 0
	var to: int = routines[order[at + 1]].get("from_hour") - 1 if at + 1 < order.size() else HOURS - 1
	return clampi(hour, from, maxi(from, to))

## An hour that nobody uses yet: this one, or the next that is free. -1 if there is none.
static func get_free_hour(routines: Array, wanted: int) -> int:
	for i in HOURS:
		var hour := posmod(wanted + i, HOURS)
		if not routines.any(func(routine: Resource): return routine and routine.get("from_hour") == hour):
			return hour
	return -1

static func make_routine(hour: int, is_inside: bool = false) -> Resource:
	var routine := JRPGLibrary.create(&"NPCRoutine")
	routine.set("from_hour", hour)
	routine.set("is_inside", is_inside)
	return routine

## A copy of the routines with something changed in one of them. A person who was duplicated shares the originals.
static func with_change(routines: Array, index: int, property: StringName, value: Variant) -> Array:
	var changed := routines.duplicate()
	changed[index] = JRPGLibrary.duplicate_resource(routines[index])
	changed[index].set(property, value)
	return changed

static func make_routines(list: Array) -> Array:
	return Array(list, TYPE_OBJECT, &"Resource", JRPGLibrary.get_script_of(&"NPCRoutine"))

## A few words about where they are.
static func describe_routine(person: Node, routine: Resource) -> String:
	var way: Array = routine.get("way")
	var place := String(way[-1]) if way else "Own place"
	if routine.get("is_inside"):
		return "Inside%s" % (", " + place if way else "")
	var movement: int = routine.get("movement")
	if movement == ROUTE:
		return "On the route"
	return "Around %s" % (place if way else "own place") if movement == WANDER else place

# --- Places ---
static func get_map(person: Node) -> Node:
	return person.owner if person.owner else person.get_parent()

static func find_marker(map: Node, title: String) -> Node3D:
	return map.find_child(title, true, false) as Node3D if map and title else null

static func get_way(person: Node3D, routine: Resource) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for title: String in routine.get("way"):
		var marker := find_marker(get_map(person), title)
		if marker:
			points.append(marker.global_position)
	return points

static func get_place(person: Node3D, routine: Resource) -> Vector3:
	if routine:
		var way := get_way(person, routine)
		if way:
			return way[-1]
	return person.global_position

static func get_route(person: Node) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for marker: Variant in person.get("route"):
		if is_instance_valid(marker) and marker is Node3D:
			points.append(marker.global_position)
	return points

## The marker of the map that is at this point.
static func find_near_marker(map: Node, point: Vector3) -> Marker3D:
	var places := map.get_node_or_null(PLACES)
	var nearest: Marker3D = null
	for marker in places.get_children() if places else []:
		if marker is Marker3D and marker.global_position.distance_to(point) < NEAR:
			if nearest == null or marker.global_position.distance_to(point) < nearest.global_position.distance_to(point):
				nearest = marker
	return nearest

## A name that no node of the map has, because the routines look for names in all of it.
static func get_free_name(map: Node, base: String) -> String:
	var number: int = 1
	while map.name == base + str(number) or map.find_child(base + str(number), true, false):
		number += 1
	return base + str(number)

# --- Jobs ---
static func make_list(commands: Array) -> Resource:
	var list := JRPGLibrary.create(&"CommandList")
	list.set("commands", Array(commands, TYPE_OBJECT, &"Resource", load("res://addons/godot_jrpg/resources/events/commands/command.gd")))
	return list

static func make(type: StringName, values: Dictionary) -> Resource:
	var resource := JRPGLibrary.create(type)
	for property: String in values:
		resource.set(property, values[property])
	return resource

static func make_message(text: String) -> Resource:
	return make(&"CommandTalk", {lines = JRPGTalk.make_lines([JRPGTalk.make_line("", text)])})

static func make_quest_condition(quest: Resource, state: String) -> Resource:
	var states: Dictionary = JRPGLibrary.get_constant(JRPGLibrary.get_script_of(&"QuestLog"), "State")
	return make(&"ConditionQuest", {quest = quest, state = states[state]})

static func make_shopkeeper(shop: Resource) -> Array:
	return [make_message("Welcome! Take a look."), make(&"CommandOpenShop", {shop = shop})]

static func make_arena_master(arena: Resource) -> Array:
	return [make(&"CommandOpenArena", {arena = arena})]

## A battle against this monster alone, on the map where it lives. It joins the player after that.
static func make_monster_battle(monster: Resource) -> Resource:
	var entry := make(&"EnemySettings", {enemy = monster.get("enemy"), nickname = monster.get("display_name")})
	return make(&"BattleSettings", {enemies = Array([entry], TYPE_OBJECT, &"Resource", JRPGLibrary.get_script_of(&"EnemySettings"))})

static func make_innkeeper() -> Array:
	return [make(&"CommandStayAtInn", {wakes_at = 7})]

## Gives the quest, asks how it goes, and says thanks when it is done.
static func make_quest_giver(quest: Resource) -> Array:
	var later := make(&"CommandIf", {
		condition = make_quest_condition(quest, "DONE"),
		then = make_list([make_message("Thank you for everything!")]),
		otherwise = make_list([make_message("How is it going?")]),
	})
	return [make(&"CommandIf", {
		condition = make_quest_condition(quest, "UNKNOWN"),
		then = make_list([
			make_message(quest.get("description") if quest.get("description") else "Can you help me?"),
			make(&"CommandQuest", {quest = quest}),
		]),
		otherwise = make_list([later]),
	})]
