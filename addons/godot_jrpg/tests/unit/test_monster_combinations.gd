## What the monsters of the player do together.
extends TestCase

const DEMO := "res://addons/godot_jrpg/demo/"
const T := BattleEvent.Type

var team: MonsterTeam

func before_each() -> void:
	team = MonsterTeam.new()

func recruit(names: Array[String]) -> void:
	for title in names:
		team.recruit(load(DEMO + "monsters/%s.tres" % title))

func get_titles(skills: Array[TeamSkill]) -> Array:
	return skills.map(func(skill: TeamSkill): return skill.display_name)

func test_it_depends_on_who_fights() -> void:
	recruit(["rattles"])
	check_eq(team.get_team_skills().size(), 0, "one skeleton isn't two")
	recruit(["biscuit"])
	check_eq(get_titles(team.get_team_skills()), ["Pile of Bones"], "two are")
	recruit(["gravel", "pickles", "mumbles"])
	check_eq(get_titles(team.get_team_skills()), ["Pile of Bones", "Grave Mistake"], "with a guard")
	team.fighters = []
	for title in ["pickles", "gravel", "mumbles"]:
		team.toggle(team.find(title))
	check_eq(get_titles(team.get_team_skills()), ["Midnight Choir", "Cutlery Storm"], "the one for three goes first, in any order")
	check_eq(get_titles(team.get_team_skills_of(team.find("rattles"))), ["Pile of Bones", "Grave Mistake"], "what one could do")

func start(is_called: bool) -> BattleEngine:
	var settings: BattleSettings = load(DEMO + "arena/hound_1.tres")
	var party := team.create_party()
	var engine: BattleEngine
	if is_called:
		GameManager.start_new_game()
		engine = BattleEngine.new(settings, GameManager.party, HeadlessPresenter.new(BrainDumb.new(), true), 2)
		engine.helpers = party.players
		engine.current_battler = engine.players[0]
		engine.call_helpers()
	else:
		engine = BattleEngine.new(settings, party, HeadlessPresenter.new(BrainDumb.new(), true), 2)
		engine.gives_rewards = false
	return engine

func find_combination(engine: BattleEngine, actor: Player) -> BattleActionTeam:
	for action in engine.make_request(actor).actions:
		if action is BattleActionTeam:
			return action
	return null

func test_two_of_the_same_kind_are_two() -> void:
	recruit(["rattles", "biscuit"])
	var engine := start(false)
	var action := find_combination(engine, engine.players[1])
	check_eq(action.members.size(), 2, "both take part")
	check(action.members[0] != action.members[1] and not action.can_use(), "in the arena they start without a charge")
	for player in engine.players:
		player.charge = Battler.MAX_CHARGE
	check(action.can_use(), "and get it by fighting")

func test_called_ones_do_it_at_once() -> void:
	recruit(["rattles", "biscuit", "pickles"])
	var engine := start(true)
	check(engine.players.all(func(player: Player): return player.charge == (Battler.MAX_CHARGE if player.team_skills else 0)), "the ones who need it are ready")
	while not engine.hosts.is_empty() and engine.result == BattleEngine.Result.NONE:
		await engine.take_turn()
	var done: Array = engine.presenter.events.filter(func(event: BattleEvent): return event.type == T.ACTION_STARTED and event.action is BattleActionTeam)
	check_eq(done.size(), 1, "once for each call")
	check_eq(engine.presenter.events.filter(func(event: BattleEvent): return event.type == T.JOINED_IN).size(), 1, "the other one helps")

func test_without_the_others_they_fight_as_always() -> void:
	recruit(["rattles", "biscuit"])
	var engine := start(true)
	engine.players[1].current_hp = 0
	engine.kill(engine.players[1])
	var action := await engine.players[0].controller.choose(engine.make_request(engine.players[0]))
	check(not action is BattleActionTeam, "one of them is down")

func test_every_one_of_the_demo_can_be_done() -> void:
	recruit(["rattles", "biscuit", "pickles", "mumbles", "gravel"])
	for file in JRPGLibrary.find_resources(&"TeamSkill"):
		var skill: TeamSkill = load(file)
		if skill.leader is Player:
			continue
		var knows := team.members.keys().any(func(monster: TeamMonster): return monster.team_skills.has(skill))
		check(knows and skill.get_members().size() <= MonsterTeam.SIZE, "%s has who does it" % file)

func test_the_check() -> void:
	var validator := JRPGValidator.new()
	var skill: TeamSkill = (load(DEMO + "skills/team/pile_of_bones.tres") as TeamSkill).duplicate(true)
	validator.check_team_skill(skill)
	check_eq(validator.problems.size(), 0, "the same enemy can be there twice")
	skill.leader = load(DEMO + "actors/knight.tres")
	validator.check_team_skill(skill)
	check_eq(validator.problems.size(), 1, "but not with someone of the party")
	var monster: TeamMonster = load(DEMO + "monsters/pickles.tres").duplicate()
	monster.team_skills = [load(DEMO + "skills/team/pile_of_bones.tres")]
	validator.check_team_monster(monster)
	check_eq(validator.problems.size(), 2, "a thief isn't a skeleton")
