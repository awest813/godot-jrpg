## Three reels, and up to five lines to bet on. Where the reels stop is only luck, and is known from the start.
class_name SlotMachine extends HallGame

const REELS := 3
const ROWS := 3
## The row of each reel. The first is the middle one, and the last two go across.
const LINES: Array[Array] = [[1, 1, 1], [0, 0, 0], [2, 2, 2], [0, 1, 2], [2, 1, 0]]
## How many of them the player can choose.
const LINE_CHOICES: Array[int] = [1, 3, 5]

## The tokens for each line.
@export_range(1, 1000) var line_bet: int = 1
@export var symbols: Array[SlotSymbol] = []

class Spin:
	## The place of each reel that is in the top row.
	var stops: PackedInt32Array = []
	## The numbers of the lines that won.
	var lines: Array[int] = []
	var prize: int = 0

func get_menu() -> String:
	return "res://addons/godot_jrpg/nodes/ui/menu/games/menu_slots.tscn"

func get_lowest_bet() -> int:
	return line_bet

func get_price(lines: int) -> int:
	return line_bet * lines

## The symbols of a reel, as their places in [member symbols]. It is always the same one.
func make_reel(reel: int) -> PackedInt32Array:
	var found: Array[int] = []
	for i in symbols.size():
		for j in symbols[i].count:
			found.append(i)
	var rng := RandomNumberGenerator.new()
	rng.seed = reel + 1
	for i in range(found.size() - 1, 0, -1):
		var other := rng.randi_range(0, i)
		var kept := found[i]
		found[i] = found[other]
		found[other] = kept
	return PackedInt32Array(found)

func spin(rng: RandomNumberGenerator, line_count: int) -> Spin:
	var result := Spin.new()
	var reels: Array[PackedInt32Array] = []
	for i in REELS:
		reels.append(make_reel(i))
		result.stops.append(rng.randi_range(0, reels[i].size() - 1))
	for i in mini(line_count, LINES.size()):
		var seen: Array[int] = []
		for reel in REELS:
			seen.append(reels[reel][(result.stops[reel] + LINES[i][reel]) % reels[reel].size()])
		var prize := get_prize(seen)
		if prize > 0:
			result.lines.append(i)
			result.prize += prize
	return result

## Of one line, from the left.
func get_prize(seen: Array[int]) -> int:
	if seen[0] != seen[1]:
		return 0
	var symbol := symbols[seen[0]]
	return (symbol.three if seen[1] == seen[2] else symbol.two) * line_bet

func is_jackpot(prize: int) -> bool:
	var best := 0
	for symbol in symbols:
		best = maxi(best, symbol.three)
	return best > 0 and prize >= best * line_bet

## Exact, because every place of a reel comes as often as the others.
func get_return_rate() -> float:
	var total := 0.0
	for symbol in symbols:
		total += symbol.count if symbol else 0
	var rate := 0.0
	for symbol in symbols:
		if symbol:
			var chance := symbol.count / total
			rate += pow(chance, 3) * symbol.three + chance * chance * (1.0 - chance) * symbol.two
	return rate
