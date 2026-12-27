## Base class for automated tests. Every method whose name starts with "test_" is run on a fresh
## instance by [TestRunner]. Tests can use await.
class_name TestCase extends Node

const ENEMY: Enemy = preload("uid://boliaxia5nxax")
const PARTY: Party = preload("uid://v6gnmntcrn3t")

var failures: PackedStringArray = []
var expected_errors: PackedStringArray = []
## Set by [TestRunner].
var is_finished: bool = false

## Called before each test.
func before_each() -> void:
	pass

## Called after each test, even when it failed.
func after_each() -> void:
	pass

func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

## Allows the errors that contain [param text]. The test fails if none was raised.
func expect_errors(text: String) -> void:
	expected_errors.append(text)

func check_eq(actual: Variant, expected: Variant, message: String) -> void:
	if actual != expected:
		failures.append("%s: expected %s, got %s" % [message, expected, actual])

func check_near(actual: float, expected: float, message: String, tolerance: float = 0.0001) -> void:
	if absf(actual - expected) > tolerance:
		failures.append("%s: expected %s, got %s" % [message, expected, actual])

## Waits until [param condition] returns true. Returns false when it takes more than
## [param seconds] of real time.
func wait_until(condition: Callable, seconds: float = 10.0) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not condition.call():
		if Time.get_ticks_msec() > deadline:
			return false
		await get_tree().create_timer(0.02, true, false, true).timeout
	return true

## A player and an enemy that can be changed without touching the project's resources. The player wears
## nothing, so only its own stats count.
func make_player() -> Player:
	var player := PARTY.players[0].create_runtime_copy() as Player
	unequip(player)
	return player

func unequip(player: Player) -> void:
	for slot in [WeaponSlot.new(), ArmorSlot.new(), AccessorySlot.new(), HeadSlot.new(), ShieldSlot.new()]:
		player.change_equipment(slot, null)

func make_enemy() -> Enemy:
	return ENEMY.create_runtime_copy() as Enemy

func make_stat_trait(stat: Stat, sum: int) -> TraitList:
	var entry := TraitStat.new()
	entry.stat = stat
	entry.sum = sum
	entry.multiplier = 1.0
	var list := TraitList.new()
	list.entries.append(entry)
	return list
