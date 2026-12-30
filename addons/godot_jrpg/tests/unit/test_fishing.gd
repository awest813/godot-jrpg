## Fish: which ones bite, the fight and the book.
extends TestCase

const ITEMS := "res://addons/godot_jrpg/demo/items/"

var trout: Fish = load(ITEMS + "silver_trout.tres")
var king: Fish = load(ITEMS + "old_king.tres")
var rng := RandomNumberGenerator.new()

func before_each() -> void:
	rng.seed = 3

func after_each() -> void:
	GameManager.start_new_game()

func make_catch(item: Item, weight: float, from_hour: int = -1, to_hour: int = 0) -> FishCatch:
	var entry := FishCatch.new()
	entry.item = item
	entry.weight = weight
	if from_hour >= 0:
		var condition := ConditionTime.new()
		condition.from_hour = from_hour
		condition.to_hour = to_hour
		entry.condition = condition
	return entry

func test_what_bites() -> void:
	var catches: Array[FishCatch] = [make_catch(trout, 1.0), make_catch(king, 1.0, 17, 22)]
	GameManager.clock.set_time(10.0)
	for i in 30:
		check_eq(FishCatch.draw(catches, rng).item, trout, "the king sleeps")
	GameManager.clock.set_time(18.0)
	var found := range(60).map(func(_i: int): return FishCatch.draw(catches, rng).item)
	check(found.has(king) and found.has(trout), "in the evening, both")
	GameManager.clock.set_time(10.0)
	check(FishCatch.draw([catches[1]], rng) == null, "nothing at this hour")

func test_sizes() -> void:
	var sizes := range(200).map(func(_i: int): return trout.draw_size(rng))
	check(sizes.min() >= trout.shortest and sizes.max() <= trout.longest, "within its limits")
	var middle := (trout.shortest + trout.longest) / 2.0
	check(sizes.filter(func(size: int): return size > middle).size() < 90, "the long ones are rare")

## Pulls while it is calm. Returns the seconds, or -1 if it is lost.
func catch(fight: FishingFight) -> float:
	var time := 0.0
	while fight.state == FishingFight.State.FIGHTING:
		fight.update(0.02, not fight.is_running and fight.tension < 0.75)
		time += 0.02
	return time if fight.state == FishingFight.State.CAUGHT else -1.0

func test_the_fight() -> void:
	var weak := 0.0
	var strong := 0.0
	for i in 20:
		rng.seed = i
		check(catch(FishingFight.new(trout.strength, 2, rng)) > 0.0, "who lets it run catches it")
		rng.seed = i
		weak += catch(FishingFight.new(king.strength, 2, rng))
		rng.seed = i
		strong += catch(FishingFight.new(king.strength, 4, rng))
	check(strong > 0.0 and strong < weak, "a better rod helps")

func test_pulling_all_the_time_breaks_the_line() -> void:
	var broken := 0
	for i in 20:
		rng.seed = i
		var fight := FishingFight.new(king.strength, 2, rng)
		while fight.state == FishingFight.State.FIGHTING:
			fight.update(0.02, true)
		broken += int(fight.state == FishingFight.State.BROKEN)
	check_eq(broken, 20, "it breaks")
	var fight := FishingFight.new(king.strength, 2, rng)
	while fight.state == FishingFight.State.FIGHTING:
		fight.update(0.02, false)
	check_eq(fight.state, FishingFight.State.ESCAPED, "and without pulling it leaves")

func test_the_best_rod() -> void:
	var inventory := Inventory.new()
	check(FishingRod.find_best(inventory) == null, "none")
	for file: String in ["fishing_rod", "ash_rod"]:
		inventory.add_item(load(ITEMS + file + ".tres"))
	check_eq(FishingRod.find_best(inventory).power, 4, "the strongest")

func test_the_book_is_saved() -> void:
	var fish: FishLog = GameManager.fish
	check(fish.add(trout, 30), "the first one is the longest")
	check(not fish.add(trout, 25) and fish.add(trout, 41), "a longer one")
	check_eq([fish.get_caught(trout), fish.get_longest("silver_trout"), fish.get_longest(king), fish.get_total()], [3, 41, 0, 3], "by the fish or its file")
	check_eq((load(ITEMS + "fish_book.tres") as FishBook).get_caught(fish), [trout] as Array[Fish], "the known pages")
	var save := SaveState.new()
	save.store_fish(fish)
	var restored := save.restore_fish()
	check_eq([restored.get_caught(trout), restored.get_longest(trout)], [3, 41], "it comes back")
