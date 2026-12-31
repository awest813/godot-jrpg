## Conditional turns, as in Final Fantasy X. Each battler has a counter, and the lowest one acts next.
##
## After acting, the counter becomes the battler's delay times the rank of its action, so fast battlers and
## light actions come back sooner. The delay comes from [member BattleRules.turn_delay_formula] and from
## [TraitTurnDelay], used by haste and slow. A change in speed also moves the turn that is already waiting.
class_name CTBScheduler extends TurnScheduler

## Those who come in all at once wait this many ranks for their first turn: less than normal, or the others would have several.
const VISIT_RANK := 1

var rules: BattleRules
## In the order that breaks ties: the party first, then the enemies.
var battlers: Array[Battler] = []
## The time until the next turn of each battler that is alive.
var counters: Dictionary[Battler, int] = {}
## The delay used in each counter, to notice when it changes.
var delays: Dictionary[Battler, int] = {}
## Who waits outside while [member guests] fight in their place, and the turns that these still have between all of them.
var hosts: Array[Battler] = []
var guests: Array[Battler] = []
var guest_turns: int = 0
## The battler taking its turn, or null between turns.
var current: Battler
var delay_param := FormulaTurnDelayParameter.new()
## Used only in previews: copies of the battlers that change during it.
var drafts: Dictionary[Battler, Battler] = {}

func _init(_battlers: Array[Battler], _rules: BattleRules) -> void:
	battlers = _battlers
	rules = _rules
	refresh()

func advance() -> Battler:
	var next: Battler = null
	for battler in battlers:
		if counters.has(battler) and (next == null or acts_before(battler, next)):
			next = battler
	if next:
		var time := counters[next]
		for battler in counters:
			counters[battler] -= time
	current = next
	return next

## On a tie the fastest acts first, and then the one that comes first in [member battlers].
func acts_before(battler: Battler, other: Battler) -> bool:
	if counters[battler] != counters[other]:
		return counters[battler] < counters[other]
	return read(battler).get_speed() > read(other).get_speed()

func end_turn(rank: int) -> void:
	if counters.has(current):
		delays[current] = get_delay(current)
		counters[current] += delays[current] * rank
	var is_guest := current in guests
	current = null
	if is_guest:
		guest_turns -= 1
		if guest_turns <= 0:
			end_visit()

func replace(old: Battler, new: Battler) -> void:
	battlers[battlers.find(old)] = new
	counters[new] = counters[old]
	delays[new] = get_delay(new)
	counters.erase(old)
	delays.erase(old)
	if current == old:
		current = new

func start_visit(_hosts: Array[Battler], _guests: Array[Battler], turns: int) -> void:
	hosts = _hosts
	guests = _guests
	guest_turns = turns
	replace_all(hosts, guests)

func end_visit() -> void:
	if is_visited():
		replace_all(guests, hosts)
		hosts = []
		guests = []

func is_visited() -> bool:
	return not guests.is_empty()

func get_battlers() -> Array[Battler]:
	return battlers

func get_rules() -> BattleRules:
	return rules

## The new ones go first, where the party is.
func replace_all(old: Array[Battler], new: Array[Battler]) -> void:
	for battler in old:
		battlers.erase(battler)
		counters.erase(battler)
		delays.erase(battler)
	for i in new.size():
		battlers.insert(i, new[i])
		if read(new[i]).is_alive():
			delays[new[i]] = get_delay(new[i])
			counters[new[i]] = delays[new[i]] * VISIT_RANK

func refresh() -> void:
	for battler in battlers:
		if not read(battler).is_alive():
			counters.erase(battler)
			delays.erase(battler)
			continue
		var delay := get_delay(battler)
		if not counters.has(battler):
			counters[battler] = delay * rules.default_rank
		elif delay != delays[battler]:
			@warning_ignore("integer_division")
			counters[battler] = counters[battler] * delay / delays[battler]
		delays[battler] = delay

func push_back(battler: Battler, ranks: float) -> void:
	if counters.has(battler):
		counters[battler] = maxi(counters[battler] + roundi(delays[battler] * ranks), 0)

func give_first_turns(first: Array[Battler]) -> void:
	var order := battlers.filter(func(battler: Battler): return counters.has(battler) and battler in first)
	order.sort_custom(acts_before)
	var earliest: int = -1
	for battler in counters:
		if battler not in first and (earliest < 0 or counters[battler] < earliest):
			earliest = counters[battler]
	# One turn each at once, and the others go on right after it, as far from each other as they were.
	for battler in counters:
		if battler not in first:
			counters[battler] += order.size() - earliest
	for i in order.size():
		counters[order[i]] = i

## The time a battler waits for each point of rank.
func get_delay(battler: Battler) -> int:
	delay_param.battler = read(battler)
	var delay := rules.turn_delay_formula.calculate(delay_param)
	return maxi(delay_param.battler.trait_aggregator.get_turn_delay_modified(delay), 1)

# --- Preview ---
func preview(count: int, action: BattleAction = null, targets: Array[Battler] = []) -> Array[Battler]:
	var order: Array[Battler] = []
	if count <= 0:
		return order
	# The preview runs the same methods as the battle, on copies.
	var fork := CTBScheduler.new([], rules)
	fork.battlers = battlers.duplicate()
	fork.counters = counters.duplicate()
	fork.delays = delays.duplicate()
	fork.current = current
	fork.hosts = hosts
	fork.guests = guests
	fork.guest_turns = guest_turns
	for battler: Battler in counters.keys() + hosts:
		if battler.has_temporary_changes():
			fork.get_draft(battler)

	if current:
		if action:
			action.forecast(fork, targets)
			fork.refresh()
		fork.finish_draft_turn(action.get_rank(rules) if action else rules.default_rank)
	while order.size() < count:
		var next := fork.advance()
		if next == null:
			break
		order.append(next)
		if fork.drafts.has(next):
			fork.drafts[next].begin_turn()
			fork.refresh()
		fork.finish_draft_turn(rules.default_rank)
	return order

func finish_draft_turn(rank: int) -> void:
	# Who left in its own turn doesn't end it.
	if drafts.has(current) and counters.has(current):
		drafts[current].end_turn()
	end_turn(rank)

func read(battler: Battler) -> Battler:
	return drafts.get(battler, battler)

func get_draft(battler: Battler) -> Battler:
	if not drafts.has(battler):
		drafts[battler] = battler.create_draft()
	return drafts[battler]
