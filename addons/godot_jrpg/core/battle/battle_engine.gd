## The rules of a battle, from the first turn to the rewards. It shows nothing and reads no input: it
## gives [BattleEvent]s to a [BattlePresenter] and asks the battlers' controllers what to do.
## [codeblock]
## var engine := BattleEngine.new(settings, GameManager.party, presenter)
## var result: BattleEngine.Result = await engine.run()
## [/codeblock]
## One battler acts at a time, in the order given by a [TurnScheduler].
class_name BattleEngine extends RefCounted

enum Result {
	NONE, ## The battle is not over.
	VICTORY,
	DEFEAT,
	DRAW, ## It reached [member max_turns].
	ESCAPED, ## The party ran away.
}

## Who acts first.
enum Opening {
	NORMAL,
	PARTY_FIRST, ## The enemies didn't see the party.
	ENEMIES_FIRST, ## The party was surprised.
}

const DEFAULT_RULES := "uid://dysr5rfco1clh"

var rules: BattleRules
var presenter: BattlePresenter
var scheduler: TurnScheduler
## The only source of chance in a battle. The same seed and the same choices give the same battle.
var rng := RandomNumberGenerator.new()

var party: Party
## Null changes nothing.
var difficulty: Difficulty
var players: Array[Player] = []
var enemies: Array[Enemy] = []
var battlers: Array[Battler] = []

var current_battler: Battler
var turn_number: int = 0
var can_escape: bool = true
## Without them there is no XP, money or things to win, or to steal, like when a [MonsterTeam] fights.
var gives_rewards: bool = true
## Set it before [method run].
var opening: Opening = Opening.NORMAL
var failed_escapes: int = 0
## What can still happen. See [BattleMoment].
var moments: Array[BattleMoment] = []
## The file that each enemy came from.
var files: Dictionary[Enemy, Enemy] = {}
## The moments of who has just fallen: what follows their words happens after the action.
var last_words: Array[BattleEvent] = []
## Everyone who was in the battle, also the ones who left their place. They get all the XP.
var fought: Array[Player] = []
var has_swapped: bool = false
## The monsters that the party can call. Set them before [method run]. See [BattleActionCallTeam].
var helpers: Array[Player] = []
## The party, while the helpers fight in its place.
var hosts: Array[Player] = []
## What each battler did.
var history: Dictionary[Battler, Array] = {}
var result: Result = Result.NONE
## Ends the battle in a draw after this many turns. 0 means never. Useful for simulations.
var max_turns: int = 0
## What happened since the last time the presenter was called.
var events: Array[BattleEvent] = []
## Whether the last roll of a critical hit succeeded. The damage calculation rolls it.
var is_last_hit_critical: bool = false
## What the elements of the last blow did to its target. See [method DamageCalculator.get_affinities].
var last_affinities: Dictionary[Element, float] = {}
## What focusing multiplies the current action by. See [method use_power].
var power: float = 1.0
var is_power_used: bool = false

## [param rng_seed] makes the battle repeatable. A negative one picks a random seed.
func _init(settings: BattleSettings, _party: Party, _presenter: BattlePresenter, rng_seed: int = -1, _difficulty: Difficulty = null) -> void:
	difficulty = _difficulty
	party = _party
	presenter = _presenter
	rules = settings.rules if settings.rules else load(DEFAULT_RULES)
	if rng_seed < 0:
		rng.randomize()
	else:
		rng.seed = rng_seed

	can_escape = settings.can_escape and rules.escape_chance_formula != null
	players.assign(party.players)
	fought.assign(party.players)
	for member in party.get_members():
		member.team_skills = party.get_team_skills(member)
	moments.assign(settings.moments.filter(func(moment: BattleMoment): return moment != null))
	for entry in settings.enemies:
		enemies.append(create_enemy(entry))
	name_enemies()
	battlers.append_array(players)
	battlers.append_array(enemies)
	scheduler = CTBScheduler.new(battlers, rules)

func create_enemy(entry: EnemySettings) -> Enemy:
	var enemy: Enemy = entry.enemy.create_runtime_copy()
	if entry.nickname:
		enemy.name = entry.nickname
	if difficulty and difficulty.enemy_traits:
		enemy.added_traits.append(difficulty.enemy_traits)
		enemy.refresh_traits()
	enemy.fill_up()
	for status in enemy.status:
		status.roll_duration(rng)
	enemy.fill_pockets(entry.enemy.stealable)
	files[enemy] = entry.enemy
	return enemy

## Tells apart enemies with the same name: Ghost A, Ghost B.
func name_enemies() -> void:
	var names := enemies.map(func(enemy: Enemy): return enemy.name)
	var used := {}
	for enemy in enemies:
		var base_name := enemy.name
		if names.count(base_name) > 1:
			enemy.name = "%s %s" % [base_name, String.chr("A".unicode_at(0) + used.get(base_name, 0))]
			used[base_name] = used.get(base_name, 0) + 1

# --- Flow ---
## Plays the whole battle, gives the rewards and returns how it ended.
func run() -> Result:
	if not gives_rewards:
		for enemy in enemies:
			enemy.pockets.clear()
	for battler in battlers:
		if battler.current_hp <= 0 and battler.is_alive():
			battler.die()
	scheduler.refresh()
	if opening == Opening.PARTY_FIRST:
		scheduler.give_first_turns(battlers.filter(func(battler: Battler): return battler is Player))
	elif opening == Opening.ENEMIES_FIRST:
		scheduler.give_first_turns(battlers.filter(func(battler: Battler): return battler is Enemy))
	add_event(BattleEvent.Type.BATTLE_STARTED).opening = opening
	await present()
	await play_moments()
	check_result()
	while result == Result.NONE:
		await take_turn()
	# The party celebrates, and not only its monsters.
	call_party_back()
	await present()
	finish()
	await present()
	return result

func take_turn() -> void:
	current_battler = scheduler.advance()
	turn_number += 1
	has_swapped = false
	for status in current_battler.begin_turn():
		add_event(BattleEvent.Type.STATUS_REMOVED, current_battler).status = status
	scheduler.refresh()
	var event := add_event(BattleEvent.Type.TURN_STARTED, current_battler)
	event.turn_order = scheduler.preview(presenter.get_turn_order_size())
	await present()

	var rank := rules.default_rank
	var action := await choose_action()
	while action is BattleActionSwap:
		action.perform(self)
		await present()
		action = await choose_action()
	if action:
		rank = action.get_rank(rules)
		add_event(BattleEvent.Type.ACTION_STARTED, current_battler).action = action
		perform(action)
		history.get_or_add(current_battler, []).append(action)
	else:
		add_event(BattleEvent.Type.TURN_SKIPPED, current_battler)
	# What follows happens when the actor is back in its place.
	await present()
	await play_moments()
	check_result()

	# Who called the helpers isn't there anymore.
	if result == Result.NONE and current_battler.is_alive() and current_battler in battlers:
		regenerate(current_battler)
	scheduler.refresh()
	if current_battler.is_alive() and current_battler in battlers:
		for status in current_battler.end_turn():
			add_event(BattleEvent.Type.STATUS_REMOVED, current_battler).status = status
	scheduler.end_turn(rank)
	if not scheduler.is_visited():
		call_party_back()
	await present()
	if result == Result.NONE:
		await play_moments()
		check_result()

# --- Moments ---
## What the [BattleMoment]s wait for may have happened. Nothing does once the party has lost.
func play_moments() -> void:
	replace_fallen_helpers()
	while last_words:
		var event := last_words.pop_front() as BattleEvent
		await follow_moment(event.moment, event.battler)
	for moment: BattleMoment in moments.duplicate():
		var left := enemies.filter(func(enemy: Enemy): return enemy.is_alive())
		if not has_party_left():
			return
		for enemy: Enemy in left:
			if moment.is_about(enemy, files[enemy]) and moment.is_now(enemy, history.get(enemy, []).size(), left.size()):
				moments.erase(moment)
				add_event(BattleEvent.Type.MOMENT, enemy).moment = moment
				await present()
				await follow_moment(moment, enemy)
				break

func has_party_left() -> bool:
	return players.any(func(player: Player): return player.is_alive())

## What happens after the lines.
func follow_moment(moment: BattleMoment, enemy: Enemy) -> void:
	replace_fallen_helpers()
	if not has_party_left():
		return
	for entry in moment.arrivals:
		if entry and entry.enemy:
			add_enemy(entry)
	await present()
	if moment.skill == null or not enemy.is_alive():
		return
	var action := BattleActionSkill.new(enemy, moment.skill)
	var groups := make_request(enemy).get_target_groups(action)
	if groups:
		var targets: Array[Battler] = groups[rng.randi_range(0, groups.size() - 1)]
		add_event(BattleEvent.Type.ACTION_STARTED, enemy).action = action.with_targets(targets)
		perform(action)
		await present()

func add_enemy(entry: EnemySettings) -> void:
	var enemy := create_enemy(entry)
	if not gives_rewards:
		enemy.pockets.clear()
	var twins := enemies.filter(func(other: Enemy): return not entry.nickname and files[other].name == enemy.name).size()
	if twins > 0:
		enemy.name = "%s %s" % [enemy.name, String.chr("A".unicode_at(0) + twins)]
	enemies.append(enemy)
	battlers.append(enemy)
	scheduler.refresh()
	add_event(BattleEvent.Type.ARRIVED, enemy).entry = entry

func perform(action: BattleAction) -> void:
	var actor := action.actor
	power = rules.get_focus_multiplier(actor.focus) if action.uses_focus() else 1.0
	is_power_used = false
	action.perform(self)
	if is_power_used and actor.focus > 0:
		change_focus(actor, -actor.focus)
	power = 1.0
	if actor.is_alive():
		change_charge(actor, get_charge_gain(actor, action.get_charge(rules)))
	if action.is_close():
		for target in action.targets:
			counter(target, actor)

## Strikes back, by chance, at who came to attack. Nobody strikes back at that.
func counter(battler: Battler, attacker: Battler) -> void:
	if not battler.is_alive() or not attacker.is_alive() or is_ally(battler, attacker) or battler.is_stunned() \
			or not roll_percentage(battler.get_counter_attack()):
		return
	var targets: Array[Battler] = [attacker]
	add_event(BattleEvent.Type.COUNTERED, battler).action = BattleActionAttack.new(battler).with_targets(targets)
	attack(battler, attacker)

## Whether [param target] sends a skill of the other side back to its user.
func reflect(target: Battler, user: Battler) -> bool:
	if is_ally(target, user) or not roll_percentage(target.get_reflection()):
		return false
	add_event(BattleEvent.Type.REFLECTED, target).other = user
	return true

func is_ally(battler: Battler, other: Battler) -> bool:
	return (battler is Player) == (other is Player)

## What the battler gets back in each turn, or loses, like with poison. See [method Battler.get_hp_regen].
func regenerate(battler: Battler) -> void:
	var mp := get_part(battler.get_mp_regen(), battler.get_max_mp())
	var mp_before := battler.current_mp
	battler.current_mp += mp
	if battler.current_mp != mp_before:
		add_event(BattleEvent.Type.MP_CHANGED, battler).amount = battler.current_mp - mp_before
	var hp := get_part(battler.get_hp_regen(), battler.get_max_hp())
	var hp_before := battler.current_hp
	if hp > 0 and hp_before < battler.get_max_hp():
		battler.current_hp += hp
		add_event(BattleEvent.Type.HEALED, battler).amount = battler.current_hp - hp_before
	elif hp < 0:
		battler.take_damage(-hp)
		var event := add_event(BattleEvent.Type.WEAKENED, battler)
		event.amount = -hp
		event.status = battler.find_harmful_status()
		if battler.current_hp <= 0:
			kill(battler)

## A percentage of a maximum: at least 1, unless it is 0.
func get_part(percentage: int, maximum: int) -> int:
	percentage = clampi(percentage, -100, 100)
	return signi(percentage) * maxi(roundi(maximum * absi(percentage) / 100.0), 1)

## Returns what the current battler does, or null when it can't act.
func choose_action() -> BattleAction:
	if current_battler.is_stunned():
		return null
	var request := make_request(current_battler)
	var restriction := current_battler.get_attack_restriction()
	if restriction != Status.ACTION_RESTRICTIONS.NOTHING:
		return choose_uncontrolled_attack(request, restriction)
	var action: BattleAction = null
	if current_battler.controller:
		action = await current_battler.controller.choose(request)
	if not request.is_legal(action):
		push_error("[BattleEngine] %s chose something it can't do." % current_battler.name)
		return BattleActionDefend.new(current_battler)
	return action

func choose_uncontrolled_attack(request: BattleRequest, restriction: Status.ACTION_RESTRICTIONS) -> BattleAction:
	var options: Array[Battler] = []
	if restriction != Status.ACTION_RESTRICTIONS.ATTACK_ALLY:
		options.append_array(request.get_alive(request.foes))
	if restriction != Status.ACTION_RESTRICTIONS.ATTACK_FOE:
		options.append_array(request.get_alive(request.allies))
		options.erase(current_battler)
	if options.is_empty():
		return null
	var targets: Array[Battler] = [options[rng.randi_range(0, options.size() - 1)]]
	return BattleActionAttack.new(current_battler).with_targets(targets)

func make_request(actor: Battler) -> BattleRequest:
	var request := BattleRequest.new()
	request.actor = actor
	if actor is Player:
		request.allies.assign(players)
		request.foes.assign(enemies)
	else:
		request.allies.assign(enemies)
		request.foes.assign(players)
	request.turn_number = turn_number
	request.rng = rng
	request.presenter = presenter
	request.history.assign(history.get(actor, []))
	request.scheduler = scheduler
	request.rules = rules

	request.actions = [BattleActionAttack.new(actor), BattleActionDefend.new(actor)]
	if not rules.focus_multipliers.is_empty():
		request.actions.append(BattleActionFocus.new(actor, rules.focus_multipliers))
	for skill in actor.get_skills():
		if skill.used_on != Skill.USED_ON.MAP:
			request.actions.append(BattleActionSkill.new(actor, skill))
	if actor is Player:
		for skill: TeamSkill in actor.team_skills:
			var members: Array[Battler] = skill.find_members(party, players)
			if members:
				request.actions.append(BattleActionTeam.new(actor, skill, members))
	# The helpers only fight.
	if actor is Player and hosts.is_empty():
		for item: Item in party.inventory.items:
			if item.used_on != Item.USED_ON.MAP:
				request.actions.append(BattleActionItem.new(actor, item, party.inventory))
		if can_escape:
			request.actions.append(BattleActionEscape.new(actor))
		if not has_swapped:
			for member in party.get_members():
				if member not in players and member.is_alive():
					request.actions.append(BattleActionSwap.new(actor, member))
		if helpers:
			request.actions.append(BattleActionCallTeam.new(actor, helpers))
	return request

func check_result() -> void:
	replace_fallen_helpers()
	if not players.any(func(player: Player): return player.is_alive()):
		result = Result.DEFEAT
	elif not enemies.any(func(enemy: Enemy): return enemy.is_alive()):
		result = Result.VICTORY
	elif result == Result.NONE and max_turns > 0 and turn_number >= max_turns:
		result = Result.DRAW

func finish() -> void:
	add_event(BattleEvent.Type.BATTLE_ENDED).result = result
	for player in fought:
		player.end_battle()
	if result == Result.VICTORY and gives_rewards:
		give_rewards()
	if rules.fallen_recover and result in [Result.VICTORY, Result.ESCAPED]:
		for player in fought:
			player.recover()

func give_rewards() -> void:
	var xp: int = 0
	var class_points: int = 0
	var money: int = 0
	var found: Array[Loot] = []
	var owners: Array[Enemy] = []
	var earned: BattleEvent = null
	for enemy in enemies:
		xp += enemy.xp
		class_points += enemy.class_points
		money += enemy.money
		for loot in enemy.loot:
			if rng.randf() <= loot.chance:
				found.append(loot)
				owners.append(enemy)
	if difficulty:
		xp = roundi(xp * difficulty.xp_rate)
		money = roundi(money * difficulty.money_rate)

	if money > 0:
		party.add_money(money)
		add_event(BattleEvent.Type.MONEY_EARNED).amount = money
	if xp > 0:
		earned = add_event(BattleEvent.Type.XP_EARNED)
		earned.amount = xp
		for player in fought:
			if player.trait_aggregator.has_trait_no_xp():
				continue
			var old_level := player.level
			earned.growths.append(BattleGrowth.give(player, xp))
			if player.level > old_level:
				add_event(BattleEvent.Type.LEVELED_UP, player).amount = player.level
				if player.skill_board and player.skill_board.points_per_level and player.get_learned_panels().size() < player.skill_board.panels.size():
					add_event(BattleEvent.Type.SKILL_POINTS_EARNED, player).amount = (player.level - old_level) * player.skill_board.points_per_level
	for player in party.get_members():
		if player not in fought and not player.trait_aggregator.has_trait_no_xp():
			var share := roundi(xp * rules.reserve_xp_rate)
			if share > 0:
				earned.growths.append(BattleGrowth.give(player, share))
	give_class_points(class_points)
	for i in found.size():
		party.inventory.add_item(found[i].item)
		var event := add_event(BattleEvent.Type.ITEM_FOUND)
		event.stuff = found[i].item
		event.other = owners[i]

func give_class_points(amount: int) -> void:
	for player in party.get_members():
		if player.trait_aggregator.has_trait_no_xp():
			continue
		var known := player.get_skills()
		var did_fight := player in fought
		if player.add_class_points(amount if did_fight else roundi(amount * rules.reserve_xp_rate)) and did_fight:
			var event := add_event(BattleEvent.Type.CLASS_LEVELED_UP, player)
			event.amount = player.get_class_level(player.player_class)
			event.player_class = player.player_class
			event.skills = player.get_skills().filter(func(skill: Skill): return not known.has(skill))

# --- Events ---
func add_event(type: BattleEvent.Type, battler: Battler = null) -> BattleEvent:
	var event := BattleEvent.new(type, battler)
	events.append(event)
	return event

func present() -> void:
	var batch := events
	events = []
	if not batch.is_empty():
		await presenter.play(batch)

# --- What actions and effects do ---
func attack(attacker: Battler, target: Battler) -> void:
	if not target.is_alive() or not attacker.is_alive():
		return
	if is_attack_missed(attacker, target):
		add_event(BattleEvent.Type.MISSED, target)
		return
	is_last_hit_critical = false
	damage(target, rules.damage_calculator.calculate_physical_damage(attacker, target, self))
	add_status_by_chance(attacker.trait_aggregator.get_status_chance_on_attack(), target)
	add_status_by_chance(target.trait_aggregator.get_status_chance_on_defend(), attacker)

## The chances go from 0 to 100.
func add_status_by_chance(chances: Dictionary[Status, float], target: Battler) -> void:
	for status in chances:
		# Nobody tried to do it, so nothing tells that it failed.
		if target.is_alive() and not target.is_immune_to(status) and roll(chances[status] / 100.0):
			add_status(target, status)

## Tries to give a status. [param chance] goes from 0 to 100.
func add_status(target: Battler, status: Status, chance: float = 100.0) -> void:
	if target.is_immune_to(status) or chance < 100.0 and not roll(chance / 100.0):
		add_event(BattleEvent.Type.RESISTED, target).status = status
	elif status.is_dead_state:
		target.current_hp = 0
		kill(target, status)
	else:
		add_event(BattleEvent.Type.STATUS_ADDED, target).status = target.add_status(status, rng)

func damage(target: Battler, amount: int) -> void:
	var lost := mini(amount, target.current_hp)
	target.take_damage(amount)
	if target.current_hp > 0:
		target.charge += get_charge_gain(target, float(rules.charge_on_damage) * lost / target.get_max_hp())
	var event := add_event(BattleEvent.Type.DAMAGED, target)
	event.amount = amount
	event.is_critical = is_last_hit_critical
	event.affinities = last_affinities
	is_last_hit_critical = false
	last_affinities = {}
	if target.current_hp <= 0:
		kill(target)
	else:
		end_status_by_damage(target, 100.0 * lost / target.get_max_hp())

func kill(battler: Battler, dead_status: Status = null) -> void:
	battler.die(dead_status)
	if battler is Enemy:
		for moment: BattleMoment in moments.duplicate():
			if moment.when == BattleMoment.When.FALLS and moment.is_about(battler, files[battler as Enemy]):
				moments.erase(moment)
				last_words.append(add_event(BattleEvent.Type.MOMENT, battler))
				last_words.back().moment = moment
	add_event(BattleEvent.Type.DIED, battler)
	if battler is Enemy:
		for stuff: Stuff in battler.stolen:
			party.inventory.add_item(stuff)
			add_event(BattleEvent.Type.GIVEN_BACK, battler).stuff = stuff
		battler.stolen.clear()

## A blow wakes up who sleeps. [param percentage] is the part of the HP that it took.
func end_status_by_damage(battler: Battler, percentage: float) -> void:
	for status: Status in battler.status.duplicate():
		if status.is_ended_by_damage and percentage > 0.0 and percentage >= status.damage_percentage:
			battler.remove_status(status)
			add_event(BattleEvent.Type.STATUS_REMOVED, battler).status = status

## The multiplier for a blow or a cure of the current action. What was gathered by focusing is spent when the
## action ends, but only if something used it.
func use_power() -> float:
	is_power_used = true
	return power

## What a blow is multiplied by, by chance.
func get_spread() -> float:
	return rng.randf_range(1.0 - rules.damage_spread, 1.0 + rules.damage_spread) if rules.damage_spread > 0.0 else 1.0

## Someone without strong moves charges nothing.
func get_charge_gain(battler: Battler, amount: float) -> int:
	return roundi(amount * battler.trait_aggregator.get_charge_rate()) if amount > 0.0 and battler.has_strong_move() else 0

func change_charge(battler: Battler, amount: int) -> void:
	var before := battler.charge
	battler.charge += amount
	if battler.charge != before:
		add_event(BattleEvent.Type.CHARGE_CHANGED, battler).amount = battler.charge - before

func change_focus(battler: Battler, amount: int) -> void:
	var before := battler.focus
	battler.focus = clampi(before + amount, 0, rules.focus_multipliers.size())
	if battler.focus != before:
		add_event(BattleEvent.Type.FOCUS_CHANGED, battler).amount = battler.focus - before

## [param member] takes the place of the current battler. The party on the map stays as it was.
func swap(member: Player) -> void:
	var old := current_battler as Player
	has_swapped = true
	players[players.find(old)] = member
	if member not in fought:
		fought.append(member)
	scheduler.replace(old, member)
	current_battler = member
	var event := add_event(BattleEvent.Type.SWAPPED, member)
	event.other = old
	for status in member.begin_turn():
		add_event(BattleEvent.Type.STATUS_REMOVED, member).status = status
	scheduler.refresh()
	event.turn_order = scheduler.preview(presenter.get_turn_order_size())

## The helpers take the place of the whole party, which waits outside as it is.
func call_helpers() -> void:
	var action := BattleActionCallTeam.new(current_battler, helpers)
	action.forecast(scheduler, [])
	hosts = players
	players = helpers
	helpers = []
	# They don't stay long enough to charge what they do together.
	for player in players:
		if player.has_strong_move():
			player.charge = Battler.MAX_CHARGE
	add_side_event(hosts, action.get_turns(rules))

## Does nothing if the party is there.
func call_party_back() -> void:
	if hosts.is_empty():
		return
	scheduler.end_visit()
	var old := players
	players = hosts
	hosts = []
	add_side_event(old)
	if result != Result.NONE:
		return
	for player in players:
		var hp_before := player.current_hp
		if player.is_alive():
			player.current_hp += roundi(player.get_max_hp() * rules.helper_rest)
		if player.current_hp > hp_before:
			add_event(BattleEvent.Type.HEALED, player).amount = player.current_hp - hp_before

func add_side_event(old: Array[Player], turns: int = 0) -> void:
	var event := add_event(BattleEvent.Type.SIDE_CHANGED)
	event.arrived = players.duplicate()
	event.left = old.duplicate()
	event.amount = turns

## When all of them are down, the battle isn't lost.
func replace_fallen_helpers() -> void:
	if hosts and not has_party_left():
		call_party_back()

func try_to_escape() -> void:
	var param := FormulaEscapeChanceParameter.new()
	param.players.assign(players.filter(func(player: Player): return player.is_alive()))
	param.enemies.assign(enemies.filter(func(enemy: Enemy): return enemy.is_alive()))
	param.failed_attempts = failed_escapes
	if roll(rules.escape_chance_formula.calculate(param)):
		result = Result.ESCAPED
	else:
		failed_escapes += 1
		add_event(BattleEvent.Type.ESCAPE_FAILED)

## Tries to take something from the other side. [param rate] multiplies the chances.
func steal(thief: Battler, target: Battler, rate: float = 1.0) -> void:
	if thief == null or is_ally(thief, target) or not target.is_alive():
		return
	rate *= thief.trait_aggregator.get_steal_rate() * (rules.helpless_steal_rate if target.is_stunned() else 1.0)
	var taken := take_from_enemy(target as Enemy, rate) if target is Enemy else take_from_party(rate)
	if taken:
		if thief is Player:
			party.inventory.add_item(taken)
		else:
			(thief as Enemy).stolen.append(taken)
	var event := add_event(BattleEvent.Type.STOLEN if taken else BattleEvent.Type.STEAL_FAILED, target)
	event.other = thief
	event.stuff = taken
	event.amount = (target as Enemy).pockets.size() if target is Enemy else get_things_to_lose().size()

func take_from_enemy(enemy: Enemy, rate: float) -> Stuff:
	for loot: Loot in enemy.pockets:
		if roll(loot.chance * rate):
			enemy.pockets.erase(loot)
			return loot.item
	return null

func take_from_party(rate: float) -> Stuff:
	var things := get_things_to_lose()
	if things.is_empty() or not roll(rules.enemy_steal_chance * rate):
		return null
	var item := things[rng.randi_range(0, things.size() - 1)]
	party.inventory.remove_item(item)
	return item

## Nobody loses what the story needs, or what doesn't run out.
func get_things_to_lose() -> Array[Item]:
	return party.inventory.items.keys().filter(func(item: Item): return not item.is_key and item.is_consumable)

## Moves the battler's next turn by a number of ranks. See [method TurnScheduler.push_back].
func delay_turn(target: Battler, ranks: float) -> void:
	scheduler.push_back(target, ranks)
	add_event(BattleEvent.Type.TURN_DELAYED, target).amount = int(signf(ranks))

# --- Chances ---
func roll(chance: float) -> bool:
	return rng.randf() < chance

## From 0 to 100. What can't happen doesn't use up a random number.
func roll_percentage(chance: int) -> bool:
	return chance > 0 and roll(chance / 100.0)

func is_attack_critical(attacker: Battler, defender: Battler) -> bool:
	var param := FormulaCriticalChanceParameter.new()
	param.attacker = attacker
	param.defender = defender
	is_last_hit_critical = roll(rules.critical_chance_formula.calculate(param))
	return is_last_hit_critical

func is_attack_missed(attacker: Battler, defender: Battler) -> bool:
	var param := FormulaHitChanceParameter.new()
	param.attacker = attacker
	param.defender = defender
	return not roll(rules.hit_chance_formula.calculate(param))

func is_effect_missed(effect: EffectDamage, attacker: Battler, defender: Battler) -> bool:
	var param := FormulaEffectChanceParameter.new()
	param.attacker = attacker
	param.defender = defender
	return not roll(effect.chance_formula.calculate(param))

func is_effect_critical(effect: EffectDamage, attacker: Battler, defender: Battler) -> bool:
	var param := FormulaEffectCriticalChanceParameter.new()
	param.attacker = attacker
	param.defender = defender
	is_last_hit_critical = roll(effect.critical_chance_formula.calculate(param))
	return is_last_hit_critical
