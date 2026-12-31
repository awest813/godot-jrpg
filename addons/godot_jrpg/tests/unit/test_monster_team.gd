## The monsters that join the player, and the battles that they fight alone.
extends TestCase

const DEMO := "res://addons/godot_jrpg/demo/"

var team: MonsterTeam
var rattles: TeamMonster
var gravel: TeamMonster

func before_each() -> void:
	GameManager.start_new_game()
	team = GameManager.monster_team
	rattles = load(DEMO + "monsters/rattles.tres")
	gravel = load(DEMO + "monsters/gravel.tres")

func after_each() -> void:
	GameManager.start_new_game()

func recruit(names: Array[String]) -> void:
	for title in names:
		team.recruit(load(DEMO + "monsters/%s.tres" % title))

func test_only_three_fight() -> void:
	recruit(["rattles", "pickles", "mumbles", "gravel"])
	check_eq([team.get_count(), team.fighters.size(), team.fighters.has(gravel)], [4, 3, false], "the fourth one waits")
	check(not team.recruit(rattles), "nobody joins twice")
	check(not team.toggle(gravel), "there is no place")
	check(team.toggle(rattles) and team.toggle(gravel), "one goes out and the other one in")
	check_eq(team.fighters.map(func(monster: TeamMonster): return monster.display_name), ["Pickles", "Mumbles", "Gravel"], "the new team")
	check(team.has("rattles") and not team.has("biscuit"), "by name, for the dialogues")
	check(not MonsterTeam.new().toggle(rattles), "who didn't join can't fight")

func test_victories_give_levels() -> void:
	check_eq([1, 2, 3, 4].map(TeamMonster.get_wins_for), [0, 1, 3, 6], "each level needs one more")
	recruit(["rattles", "gravel"])
	team.toggle(gravel)
	check_eq(team.add_victory(), [rattles], "the first victory")
	check_eq(team.add_victory(), [], "not the second")
	check_eq([team.get_level(rattles), team.get_wins_left(rattles), team.get_level(gravel)], [2, 1, 1], "who waits learns nothing")
	team.members[rattles] = 9999
	check_eq([team.get_level(rattles), team.get_wins_left(rattles)], [rattles.max_level, 0], "there is a highest level")

func test_a_fighter_is_like_its_kind() -> void:
	var enemy := gravel.enemy
	var hp := enemy.stats.hp.get_value()
	var fighter := gravel.create_fighter(1)
	check_eq([fighter.name, fighter.get_max_hp(), fighter.current_hp, fighter.get_attack()], ["Gravel", hp, hp, enemy.stats.attack.get_value()], "at level 1")
	var strong := gravel.create_fighter(6)
	check(strong.get_max_hp() > hp * 1.3 and strong.get_attack() > fighter.get_attack(), "at level 6")
	check_eq([enemy.stats.hp.get_value(), enemy.name], [hp, "Grave Guard"], "the enemy stays the same")

func test_they_fight_alone_and_earn_nothing() -> void:
	recruit(["rattles", "pickles", "gravel"])
	for monster in team.members:
		team.members[monster] = 45
	var party := team.create_party()
	var engine := BattleEngine.new(load(DEMO + "arena/pup_1.tres"), party, HeadlessPresenter.new(null), 3)
	engine.gives_rewards = false
	check_eq(await engine.run(), BattleEngine.Result.VICTORY, "they win")
	check_eq([party.money, party.inventory.items.size(), party.players[0].xp], [0, 0, 0], "and nothing else")
	check_eq(engine.events.size(), 0, "everything was shown")

func test_mages_heal_their_own() -> void:
	recruit(["mumbles", "gravel"])
	var party := team.create_party()
	party.players[1].current_hp = 20
	var engine := BattleEngine.new(load(DEMO + "arena/pup_1.tres"), party, HeadlessPresenter.new(null), 1)
	for i in 30:
		engine.rng.seed = i
		var action := await party.players[0].controller.choose(engine.make_request(party.players[0]))
		for target in action.targets:
			var skill: Skill = action.skill if action is BattleActionSkill else null
			var helps := skill != null and skill.resource_path.ends_with("knit_bones.tres")
			check_eq(target is Player, helps, "%s goes to %s" % [action.get_label(), target.name])

func test_saves_remember_them() -> void:
	recruit(["rattles", "pickles", "mumbles", "gravel"])
	team.add_victory()
	team.toggle(rattles)
	var save := SaveState.new()
	save.store_monster_team(team)
	var loaded := save.restore_monster_team()
	check_eq([loaded.members, loaded.fighters], [team.members, team.fighters], "the same ones")
	check_eq(SaveState.new().restore_monster_team().get_count(), 0, "an old save has none")

func test_the_condition_counts() -> void:
	var condition := ConditionMonsterTeam.new()
	condition.amount = 2
	recruit(["rattles"])
	check_eq([condition.is_met(), condition.get_progress()], [false, Vector2i(1, 2)], "one of two")
	recruit(["gravel"])
	check(condition.is_met(), "two")
	condition.monster = load(DEMO + "monsters/pickles.tres")
	check_eq([condition.is_met(), condition.get_progress()], [false, Vector2i(0, 1)], "but not that one")

func test_an_arena_for_monsters() -> void:
	var arena: Arena = load(DEMO + "arena/bone_league.tres")
	var party: Party = GameManager.party
	party.money = 1000
	check(not arena.can_enter(arena.ranks[0], party), "nobody would fight")
	recruit(["rattles"])
	check(arena.can_enter(arena.ranks[0], party), "one is enough")
	check((arena.ranks[2].get_enemy_text(2) as String).begins_with("Quickstep, Crusher"), "their own names")

func test_the_check() -> void:
	var validator := JRPGValidator.new()
	validator.check_team_monster(TeamMonster.new())
	check_eq(validator.problems.size(), 1, "a monster without a body")
	validator.check_team_monster(rattles)
	check_eq(validator.problems.size(), 1, "a good one")

func test_a_new_monster_on_a_map() -> void:
	var settings := JRPGPeople.make_monster_battle(gravel) as BattleSettings
	var engine := BattleEngine.new(settings, GameManager.party, HeadlessPresenter.new(null), 1)
	check_eq([engine.enemies.size(), engine.enemies[0].name, engine.files[engine.enemies[0]]], [1, "Gravel", gravel.enemy], "it fights with its name")
