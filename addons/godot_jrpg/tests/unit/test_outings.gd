## Going out together: when, how it goes and what is remembered.
extends TestCase

const BONDS := "res://addons/godot_jrpg/demo/bonds/"

var lyra: Bond = load(BONDS + "lyra.tres")
var bonds: BondLog

func before_each() -> void:
	GameManager.start_new_game()
	bonds = GameManager.bonds
	bonds.meet(lyra)

func after_each() -> void:
	GameManager.start_new_game()

func test_where_they_can_go() -> void:
	check(bonds.get_outings(lyra).is_empty(), "they hardly know each other")
	bonds.raise(lyra)
	check(bonds.get_outings(lyra).is_empty(), "nobody knows the road")
	GameManager.set_switch("road/visited")
	GameManager.set_switch("kingdom/visited")
	check_eq(bonds.get_outings(lyra).size(), 1, "friends")
	bonds.set_sweetheart(lyra)
	check_eq(bonds.get_outings(lyra).size(), 2, "sweethearts")

func test_how_it_went() -> void:
	var outing := lyra.outings[1]
	check_eq([-1, 0, 1, 2, 3, 6].map(func(mood: int): return outing.get_success(mood)),
			[0, 0, 1, 1, 2, 2].map(func(value: int): return value as Outing.Success), "from the mood")
	var points := bonds.find(lyra).points
	check(bonds.add_outing(lyra, outing, Outing.Success.NICE, 2), "better than before")
	check_eq(bonds.find(lyra).points, points + outing.nice_points, "points")
	check(not bonds.can_go_out(lyra, 2) and bonds.can_go_out(lyra, 3), "once a day")
	check(bonds.has_gone(lyra, outing) and not bonds.has_gone(lyra, lyra.outings[0]), "where they were")
	check(not bonds.add_outing(lyra, outing, Outing.Success.AWKWARD, 3), "a worse day")
	check(bonds.add_outing(lyra, outing, Outing.Success.WONDERFUL, 4), "the best one")
	var save := SaveState.new()
	save.store_bonds(bonds)
	var restored := save.restore_bonds(bonds.book)
	check(not restored.can_go_out(lyra, 4), "the day is saved")
	check(not restored.add_outing(lyra, outing, Outing.Success.WONDERFUL, 5), "and how it went")

## A keepsake is for the best answers, and every date can be wonderful.
func test_every_outing_of_the_demo_can_be_wonderful() -> void:
	for file: String in ["lyra", "brandt", "wren"]:
		for outing in (load(BONDS + file + ".tres") as Bond).outings:
			var best := 0
			for command in outing.scene.commands:
				if command is CommandShowChoices:
					best += command.choices.map(func(choice: Choice):
						return choice.commands.commands.reduce(func(sum: int, part: Command): return sum + (part.amount if part is CommandDateMood else 0), 0)).max()
			check(best >= outing.wonderful_mood, outing.display_name)
