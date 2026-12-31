## The screen of a battle. It plays the events on the [BattleStage3D] and lets the player choose actions.
##
## It never changes a battler. Everything it shows comes from [BattleEvent]s, and everything the player
## can do comes from a [BattleRequest].
class_name BattleUI extends Control

## The menus where the player chooses an action.
enum Step {FIGHT, SKILLS, ITEMS, PARTY, ORDERS}

## Between the targets of the same action, in seconds.
const STAGGER := 0.12
## Between the blows that the same target gets, in seconds.
const NEXT_BLOW := 0.2
## How strong a blow feels: a critical one, and one of an element that the target is weak to. See [method BattleStage3D.play_impact].
const CRITICAL_STRENGTH := 2.5
const WEAKNESS_STRENGTH := 1.7
## An element that changes the damage less than this is not worth telling.
const AFFINITY := 0.1
## The numbers stay below the messages.
const LABEL_TOP := 150.0
## The numbers of the blows of the same attack go to both sides.
const LABEL_SIDES: Array[float] = [0.0, 60.0, -60.0]
## Longer than any message, in seconds.
const LONGEST := 100.0
## The party celebrates for a moment before the rewards, in seconds.
const VICTORY_PAUSE := 0.9

@export var player_scene: PackedScene
@export var damage_label_scene: PackedScene
@export var victory_scene: PackedScene
@export var team_banner_scene: PackedScene

@onready var players_container: VBoxContainer = %Players
@onready var party_panel: Control = $PartyPanel
@onready var action_menu: BattleActionMenu = %ActionMenu
@onready var menu_fight: PanelContainer = %MenuFight
@onready var actor_name: Label = %ActorName
@onready var actor_face: BattleFace = %ActorFace
@onready var target_panel: BattleTargetPanel = %TargetPanel
@onready var messenger: PanelContainer = %Messenger
@onready var messenger_label: Label = %MessengerLabel
@onready var turn_list: BattleTurnList = %TurnList
@onready var attack_button: Button = %Attack
@onready var defend_button: Button = %Defend
@onready var focus_button: Button = %Focus
@onready var skills_button: Button = %Skills
@onready var items_button: Button = %Items
@onready var swap_button: Button = %Swap
@onready var orders_button: Button = %Orders
@onready var order_menu: Control = %OrderMenu
@onready var order_list: OrderList = %OrderList
@onready var take_over_label: KeyHints = %TakeOver
@onready var escape_button: Button = %Escape

var stage: BattleStage3D
var players: Array[Player] = []
## The row of each player.
var player_uis: Dictionary[Battler, BattlePlayerUI] = {}
## The rows of who is outside now. See [method replace_players].
var waiting_uis: Dictionary[Battler, BattlePlayerUI] = {}
## The question being answered, or null.
var request: BattleRequest
## The groups of targets being chosen. Empty when no target is being chosen.
var target_groups: Array[Array] = []
var target_index: int = 0
var target_action: BattleAction
## The menu that is open, and the button that opened the last one.
var step: Step = Step.FIGHT
var last_button: Button
## Whether the player wants to choose the next turn of someone who follows an order.
var is_taking_over: bool = false
## Whether someone who can still act follows one.
var has_orders: bool = false
## Whether a [BattleMoment] shows its lines.
var is_talking: bool = false
## The action being played. When someone strikes back, theirs.
var current_action: BattleAction
## Everything that was played since the last pause. Its actors aren't in their places.
var played_actions: Array[BattleAction] = []
## Who already got a blow of the current action.
var struck: Array[Battler] = []
## How many blows followed the first one.
var next_blows: int = 0
## The enemies that the player saw have nothing left to steal.
var empty_pockets: Dictionary[Battler, bool] = {}

## Emitted when the player chose something in the current step: a [enum Step], a [BattleAction] or an
## array of targets. It is null when the player went back.
signal answered(answer: Variant)

## Of the message that is waiting. See [method show_message].
var message_tween: Tween

func _ready() -> void:
	attack_button.pressed.connect(_on_attack_pressed)
	defend_button.pressed.connect(_on_defend_pressed)
	focus_button.pressed.connect(_on_focus_pressed)
	escape_button.pressed.connect(_on_escape_pressed)
	skills_button.pressed.connect(_on_menu_pressed.bind(Step.SKILLS))
	items_button.pressed.connect(_on_menu_pressed.bind(Step.ITEMS))
	swap_button.pressed.connect(_on_menu_pressed.bind(Step.PARTY))
	orders_button.pressed.connect(_on_menu_pressed.bind(Step.ORDERS))
	order_list.described.connect(show_message)
	order_list.order_changed.connect(_on_order_changed)
	for button: Button in get_fight_buttons():
		button.focus_entered.connect(_on_fight_button_focused.bind(button))
	action_menu.action_chosen.connect(_on_action_chosen)
	action_menu.action_focused.connect(_on_action_focused)
	menu_fight.hide()
	action_menu.hide()
	messenger.hide()
	party_panel.hide()

func setup(_stage: BattleStage3D, _players: Array[Player]) -> void:
	stage = _stage
	# The list of the engine changes before the screen does.
	players = _players.duplicate()
	show_take_over()
	for player in players:
		add_player_ui(player)

func add_player_ui(player: Player) -> void:
	var player_ui := player_scene.instantiate() as BattlePlayerUI
	players_container.add_child(player_ui)
	player_ui.setup(player)
	player_ui.pressed.connect(_on_battler_pressed.bind(player))
	player_uis[player] = player_ui

func replace_player(old: Player, member: Player) -> void:
	players[players.find(old)] = member
	var old_ui := player_uis[old]
	add_player_ui(member)
	players_container.move_child(player_uis[member], old_ui.get_index())
	player_uis.erase(old)
	old_ui.queue_free()
	show_take_over()

## Everybody on the side of the party changes. The rows of the ones who left wait, because they may come back.
func replace_players(arrived: Array[Player]) -> void:
	for player in players:
		player_uis[player].hide()
		waiting_uis[player] = player_uis[player]
		player_uis.erase(player)
	players = arrived.duplicate()
	for player in players:
		if waiting_uis.has(player):
			player_uis[player] = waiting_uis[player]
			waiting_uis.erase(player)
			player_uis[player].show()
		else:
			add_player_ui(player)
	show_take_over()

func set_active(battler: Battler) -> void:
	for player in player_uis:
		player_uis[player].set_active(player == battler)

# --- Events ---
func play(events: Array[BattleEvent]) -> void:
	for i in events.size():
		var event := events[i]
		if event.type == BattleEvent.Type.SWAPPED:
			replace_player(event.other, event.battler)
		if player_uis.has(event.battler):
			player_uis[event.battler].update_values(event)
		if stage.get_view(event.battler) and event.hp > 0:
			var body := stage.get_view(event.battler)
			body.aura.show_level(event.focus)
			body.show_condition(float(event.hp) / event.battler.get_max_hp(), event.statuses)
		if is_next_blow(event):
			await stage.get_view(current_action.actor).repeat_attack()
		await play_event(event, stage.get_view(event.battler), i + 1 < events.size() and is_same_moment(event, events[i + 1]), get_pause(events, i))
		if event.type == BattleEvent.Type.BATTLE_ENDED and event.result == BattleEngine.Result.VICTORY:
			if i + 1 < events.size():
				await show_rewards(events.slice(i + 1))
			else:
				await show_message(tr("Victory!"), 1.2)
			break
	current_action = null
	await finish_actions()

func show_rewards(events: Array[BattleEvent]) -> void:
	for event in events:
		if event.type == BattleEvent.Type.ITEM_FOUND and event.other is Enemy:
			GameManager.monsters.learn_loot(event.other, event.stuff)
	messenger.hide()
	party_panel.hide()
	var victory := victory_scene.instantiate() as BattleVictory
	add_sibling(victory)
	await victory.play(events)
	victory.queue_free()

## Everybody goes back to their place.
func finish_actions() -> void:
	var played := played_actions
	played_actions = []
	for action in played:
		await stage.finish_action(action)

## Whether the next event is the same hit on another target.
func is_same_moment(event: BattleEvent, next: BattleEvent) -> bool:
	return event.type == next.type and event.battler != next.battler

## Whether the attacker, who is already there, strikes the same target again.
func is_next_blow(event: BattleEvent) -> bool:
	if current_action == null or not current_action.is_close() or not event.type in [BattleEvent.Type.DAMAGED, BattleEvent.Type.MISSED]:
		return false
	if event.battler in struck:
		next_blows += 1
		return true
	struck.append(event.battler)
	return false

## How long a blow is seen before what follows.
func get_pause(events: Array[BattleEvent], index: int) -> float:
	var event := events[index]
	if index + 1 < events.size():
		var next := events[index + 1]
		if is_same_moment(event, next):
			return STAGGER
		if next.battler == event.battler and next.type in [BattleEvent.Type.DAMAGED, BattleEvent.Type.MISSED]:
			return NEXT_BLOW
	return 0.6

func play_event(event: BattleEvent, view: BattlerView3D, has_twin: bool, pause: float) -> void:
	var battler_name := event.battler.name if event.battler else ""
	if view and view.is_down and event.hp > 0:
		view.revive()
	match event.type:
		BattleEvent.Type.BATTLE_STARTED:
			await show_message(get_opening_text(event.opening), 1.3)
			messenger.hide()
			party_panel.show()
			await stage.finish_opening()
		BattleEvent.Type.MOMENT:
			await play_moment(event)
		BattleEvent.Type.ARRIVED:
			show_message(tr("%s joins the battle!") % battler_name)
			if has_twin:
				stage.add_enemy(event.battler, event.entry)
				await wait(STAGGER)
			else:
				await stage.add_enemy(event.battler, event.entry)
				await wait(0.5)
		BattleEvent.Type.TURN_STARTED:
			messenger.hide()
			turn_list.show_order(event.battler, event.turn_order)
			view.set_defending(false)
			set_active(event.battler)
		BattleEvent.Type.SWAPPED:
			turn_list.show_order(event.battler, event.turn_order)
			set_active(event.battler)
			show_message(tr("%s takes the place of %s.") % [battler_name, event.other.name])
			Audio.play_sfx(Audio.sounds.swap)
			await stage.swap(event.other, event.battler)
		BattleEvent.Type.SIDE_CHANGED:
			await finish_actions()
			replace_players(event.arrived)
			set_active(null)
			show_message(tr("The monsters take the place of the party!") if event.amount > 0 else tr("The party is back!"))
			Audio.play_sfx(Audio.sounds.swap)
			await stage.replace_party(event.left, event.arrived)
			await wait(0.4)
		BattleEvent.Type.TURN_SKIPPED:
			await show_message(tr("%s can't act.") % battler_name, 1.0)
		BattleEvent.Type.ACTION_STARTED:
			if event.action is BattleActionTeam:
				await play_team(event.action)
			else:
				await play_action(event.action)
		BattleEvent.Type.JOINED_IN:
			# The one before goes back to its place meanwhile.
			for action in played_actions:
				stage.get_view(action.actor).finish_action()
			played_actions.clear()
			await play_action(event.action, messenger_label.text)
		BattleEvent.Type.COUNTERED:
			show_text(tr("Counter!"), view)
			await play_action(event.action)
		BattleEvent.Type.REFLECTED:
			await play_reflection(view, stage.get_view(event.other))
		BattleEvent.Type.RESISTED:
			if event.battler is Enemy and event.battler.is_immune_to(event.status):
				GameManager.monsters.learn_immunity(event.battler, event.status)
			show_text(tr("No effect"), view)
			await wait(pause)
		BattleEvent.Type.WEAKENED:
			await play_weakening(event, view)
		BattleEvent.Type.MISSED:
			show_text(tr("Miss"), view)
			Audio.play_sfx(Audio.sounds.miss)
			view.dodge()
			await wait(pause)
		BattleEvent.Type.DAMAGED when event.amount <= 0:
			remember_affinities(event)
			show_text(tr("No effect"), view)
			Audio.play_sfx(Audio.sounds.block)
			await wait(pause)
		BattleEvent.Type.DAMAGED:
			remember_affinities(event)
			add_label(view).setup_damage(event.amount, event.is_critical, get_affinity_text(event),
					DamageLabel.CRITICAL_COLOR if event.get_affinity() > 1.0 else DamageLabel.RESIST_COLOR)
			play_blow(view, event.is_critical)
			stage.play_vfx(VFXManager.vfx_bank_battle.bank["hit"], view)
			var strength := CRITICAL_STRENGTH if event.is_critical else WEAKNESS_STRENGTH if event.get_affinity() > 1.0 + AFFINITY else 1.0
			stage.play_impact(stage.get_view(current_action.actor) if current_action else null, view, strength,
					event.hp <= 0 and stage.is_last_enemy(event.battler))
			await wait(pause)
		BattleEvent.Type.HEALED:
			show_value(view, event.amount, true)
			if get_vfx(current_action) == null or get_vfx(current_action).sound == null:
				Audio.play_sfx(Audio.sounds.heal)
			await wait(pause)
		BattleEvent.Type.CHARGE_CHANGED:
			if event.amount > 0 and event.charge == Battler.MAX_CHARGE:
				Audio.play_sfx(Audio.sounds.boost)
				if event.battler is Player:
					await show_message(get_charged_text(event.battler), 0.8)
		BattleEvent.Type.FOCUS_CHANGED:
			if event.amount > 0:
				await show_message(tr("%s gathers strength!") % battler_name, 0.9)
			elif current_action == null or current_action.actor != event.battler:
				Audio.play_sfx(Audio.sounds.weaken)
				await show_message(tr("%s lost the strength gathered.") % battler_name, 0.8)
		BattleEvent.Type.STATUS_ADDED:
			await show_status_message(event, event.status.message_ally_affected, event.status.message_enemy_affected)
		BattleEvent.Type.STATUS_REMOVED:
			await show_status_message(event, event.status.message_restore_ally, event.status.message_restore_enemy)
		BattleEvent.Type.STAT_CHANGED:
			if event.amount != 0:
				Audio.play_sfx(Audio.sounds.boost if event.amount > 0 else Audio.sounds.weaken)
				var text := tr("%s: %s rose.") if event.amount > 0 else tr("%s: %s fell.")
				await show_message(text % [battler_name, tr(event.stat.display_name)], 0.8)
		BattleEvent.Type.TURN_DELAYED:
			var text := tr("%s's next turn was pushed back.") if event.amount > 0 else tr("%s's next turn comes sooner.")
			Audio.play_sfx(Audio.sounds.weaken if event.amount > 0 else Audio.sounds.boost)
			await show_message(text % battler_name, 0.8)
		BattleEvent.Type.DIED:
			Audio.play_sfx(Audio.sounds.enemy_down if event.battler is Enemy else Audio.sounds.player_down)
			await view.die(BattleStage3D.LAST_FALL_SPEED if stage.is_last_enemy(event.battler) else 1.0)
		BattleEvent.Type.ESCAPE_FAILED:
			await show_message(tr("The way is blocked!"), 1.0)
		BattleEvent.Type.BATTLE_ENDED:
			turn_list.hide()
			if event.result == BattleEngine.Result.VICTORY:
				var party: Array[Battler] = []
				party.assign(players)
				stage.celebrate(party)
				Audio.play_music(Audio.sounds.victory_music, 0.15)
				await wait(VICTORY_PAUSE)
			elif event.result == BattleEngine.Result.ESCAPED:
				Audio.play_sfx(Audio.sounds.escape)
				for player in players:
					stage.get_view(player).flee()
				await show_message(tr("Got away!"), 1.0)
			else:
				await wait(1.5)
		BattleEvent.Type.STOLEN:
			Audio.play_sfx(Audio.sounds.stolen)
			show_text(tr(event.stuff.display_name), view)
			if event.battler is Enemy:
				GameManager.monsters.learn_stolen(event.battler, event.stuff)
				remember_pockets(event)
				await show_message(tr("%s stole: %s!") % [event.other.name, tr(event.stuff.display_name)], 1.2)
			else:
				await show_message(tr("%s took %s from the party!") % [event.other.name, tr(event.stuff.display_name)], 1.4)
		BattleEvent.Type.STEAL_FAILED:
			remember_pockets(event)
			Audio.play_sfx(Audio.sounds.miss)
			await show_message(tr("%s couldn't steal anything.") % event.other.name if event.amount > 0 \
					else tr("%s has nothing to steal.") % battler_name if event.battler is Enemy else tr("There was nothing to take."), 1.0)
		BattleEvent.Type.GIVEN_BACK:
			await show_message(tr("The party has %s back!") % tr(event.stuff.display_name), 1.0)

## The player doesn't have to try again with one that has nothing left.
func remember_pockets(event: BattleEvent) -> void:
	if event.battler is Enemy and event.amount == 0:
		empty_pockets[event.battler] = true

# --- Elements ---
func get_affinity_text(event: BattleEvent) -> String:
	var affinity := event.get_affinity()
	return tr("Weak!") if affinity > 1.0 + AFFINITY else tr("Resists") if affinity < 1.0 - AFFINITY else ""

## What the player saw is known in every other battle, and in the [MonsterBook].
func remember_affinities(event: BattleEvent) -> void:
	if event.battler is Enemy:
		for element in event.affinities:
			var difference: float = event.affinities[element] - 1.0
			if absf(difference) > AFFINITY:
				GameManager.monsters.learn_affinity(event.battler, element, int(signf(difference)))

## Whether the player knows that this action would steal from someone with nothing left.
func is_empty_for(action: BattleAction, battler: Battler) -> bool:
	return empty_pockets.has(battler) and action.get_effects().any(func(effect: Effect): return effect is EffectSteal)

## What the player knows about the elements of an action against this enemy: more than 0 is a weakness.
func get_known_affinity(action: BattleAction, battler: Battler) -> int:
	var known := 0
	if battler is Enemy:
		for element in get_elements(action):
			known += GameManager.monsters.get_affinity(battler, element)
	return known

func get_elements(action: BattleAction) -> Array[Element]:
	if action is BattleActionAttack:
		return action.actor.get_attack_elements()
	var elements: Array[Element] = []
	for effect in action.get_effects():
		if effect is EffectDamage:
			elements.append_array(effect.elements.filter(func(element: Element): return element and element not in elements))
	return elements

# --- Scenes ---
## The lines and the music. The battle goes on when the last line was read.
func play_moment(event: BattleEvent) -> void:
	if event.moment.music:
		Audio.play_music(event.moment.music)
	var dialogue := TalkLine.make_dialogue(event.moment.lines)
	if dialogue == null:
		return
	await finish_actions()
	messenger.hide()
	party_panel.hide()
	is_talking = true
	show_take_over()
	GameManager.change_game_state(GameManager.GameStates.DIALOGUE)
	var balloon := DialogueManager.show_dialogue_balloon(dialogue, "start")
	balloon.connect("line_shown", _on_line_shown.bind(event.battler, balloon))
	await balloon.tree_exited
	GameManager.get_back_to_last_game_state()
	is_talking = false
	show_take_over()
	party_panel.show()
	stage.camera.show_all()

## Names the enemies, if they aren't many.
func get_opening_text(opening: int) -> String:
	var names := stage.views.keys().filter(func(battler: Battler): return battler is Enemy).map(func(enemy: Battler): return enemy.name)
	var text := tr("Enemies appeared!")
	if names.size() == 1:
		text = tr("%s appeared!") % names[0]
	elif names.size() <= 3:
		text = tr("%s and %s appeared!") % [", ".join(names.slice(0, -1)), names[-1]]
	match opening:
		BattleEngine.Opening.PARTY_FIRST: return text + "\n" + tr("They haven't seen you!")
		BattleEngine.Opening.ENEMIES_FIRST: return text + "\n" + tr("You were surprised!")
	return text

## The skill goes back to its user.
func play_reflection(from: BattlerView3D, to: BattlerView3D) -> void:
	show_text(tr("Reflected!"), from)
	from.flash(Color(0.6, 0.85, 1.0))
	Audio.play_sfx(Audio.sounds.block)
	await wait(0.35)
	var vfx := get_vfx(current_action)
	if vfx:
		var targets: Array[BattlerView3D] = [to]
		await stage.throw_projectiles(vfx, from, targets)
		Audio.play_sfx(vfx.sound)
		stage.play_vfx(vfx, to)

## What poison and the like take in each turn.
func play_weakening(event: BattleEvent, view: BattlerView3D) -> void:
	show_value(view, event.amount, false)
	view.flash(Color(0.55, 0.2, 0.7))
	Audio.play_sfx(Audio.sounds.weaken)
	if event.status:
		await show_status_message(event, event.status.message_continuous_effect_ally, event.status.message_continuous_effect_enemy)
	await wait(0.3)

## All prepare together, and then the leader does its part. The others follow with their own events.
func play_team(action: BattleActionTeam) -> void:
	messenger.hide()
	party_panel.hide()
	Audio.play_sfx(Audio.sounds.strong_move)
	var banner := team_banner_scene.instantiate() as TeamBanner
	add_child(banner)
	banner.play(action.members, tr(action.get_label()), BattleStage3D.TEAM_TIME)
	await stage.gather_team(action.members)
	party_panel.show()
	await play_action(BattleActionSkill.new(action.members[0], action.skill).with_targets(action.targets), tr(action.get_label()))

## Who can do what with a full charge.
func get_charged_text(player: Player) -> String:
	for skill in player.team_skills:
		var members := skill.find_members(GameManager.party, players)
		if skill.is_strong and members and members.all(func(member: Battler): return player_uis[member].shown_charge == Battler.MAX_CHARGE):
			return tr("%s: %s is ready!") % [tr(" and ").join(members.map(func(member: Battler): return member.name)), tr(skill.display_name)]
	var has_own := player.get_skills().any(func(skill: Skill): return skill.is_strong)
	return (tr("%s can do a strong move!") if has_own else tr("%s is fully charged.")) % player.name

## [param team_title] is what several do together, when this is a part of it.
func play_action(action: BattleAction, team_title: String = "") -> void:
	current_action = action
	struck.clear()
	next_blows = 0
	played_actions.append(action)
	if action is BattleActionAttack or action is BattleActionDefend or action is BattleActionFocus:
		messenger.hide()
	elif action is BattleActionEscape:
		await show_message(tr("%s looks for a way out...") % action.actor.name, 0.8)
	elif action is BattleActionCallTeam:
		Audio.play_sfx(Audio.sounds.strong_move)
		await show_message(tr("%s calls the monster team!") % action.actor.name, 0.8)
	else:
		show_message(team_title if team_title else tr(action.get_label()))
	var vfx := get_vfx(action)
	if action is BattleActionDefend:
		Audio.play_sfx(Audio.sounds.defend)
	elif action is BattleActionFocus:
		Audio.play_sfx(Audio.sounds.focus)
	elif action is BattleActionSkill and action.skill.is_strong and team_title == "":
		Audio.play_sfx(Audio.sounds.strong_move)
	elif action is BattleActionSkill and not action.skill.is_melee:
		Audio.play_sfx(vfx.start_sound if vfx and vfx.start_sound else Audio.sounds.cast)
	elif vfx:
		Audio.play_sfx(vfx.start_sound)
	await stage.start_action(action, team_title != "")
	if vfx:
		var targets := stage.get_views(action.targets)
		await stage.throw_projectiles(vfx, stage.get_view(action.actor), targets)
		Audio.play_sfx(vfx.sound)
		for target in targets:
			stage.play_vfx(vfx, target)

func get_vfx(action: BattleAction) -> VFX:
	if action is BattleActionSkill:
		return action.skill.vfx
	if action is BattleActionItem:
		return action.item.vfx
	if action is BattleActionAttack and action.actor is Player and action.actor.equip.weapon.item:
		return action.actor.equip.weapon.item.vfx
	return null

## The weapon, and what happened to it. A spell has its own sound, which was already heard.
func play_blow(view: BattlerView3D, is_critical: bool) -> void:
	var action := current_action
	if action is BattleActionAttack or action is BattleActionSkill and action.skill.is_melee:
		var weapon: Weapon = action.actor.equip.weapon.item if action.actor is Player else null
		var sound: SFX = weapon.weapon_type.sound if weapon and weapon.weapon_type else stage.get_view(action.actor).visual.attack_sound
		Audio.play_sfx(sound if sound else Audio.sounds.hit)
	elif get_vfx(action) == null or get_vfx(action).sound == null:
		Audio.play_sfx(Audio.sounds.hit)
	if is_critical:
		Audio.play_sfx(Audio.sounds.critical)
	if view.pose == CharacterVisual3D.DEFEND:
		Audio.play_sfx(Audio.sounds.block)

func show_target_panel(action: BattleAction) -> void:
	if action.targets.size() == 1:
		var target := action.targets[0]
		var affinity := get_known_affinity(action, target)
		var is_empty := is_empty_for(action, target)
		var note := tr("Weak to it") if affinity > 0 else tr("Resists it") if affinity < 0 else ""
		target_panel.show_one(target, tr("Nothing left to steal") if is_empty else note, affinity > 0 and not is_empty)
		return
	var has_enemies := action.targets.any(func(battler: Battler): return battler is Enemy)
	var has_players := action.targets.any(func(battler: Battler): return battler is Player)
	target_panel.show_many(tr("Everyone") if has_enemies and has_players else tr("All enemies") if has_enemies else tr("All allies"))

func show_status_message(event: BattleEvent, ally_message: String, enemy_message: String) -> void:
	var message := enemy_message if event.battler is Enemy else ally_message
	if message:
		await show_message("%s %s" % [event.battler.name, tr(message)], 0.8)

func show_message(text: String, seconds: float = 0.0) -> void:
	messenger_label.text = text
	messenger.show()
	if seconds > 0.0:
		message_tween = create_tween()
		message_tween.tween_interval(seconds)
		await message_tween.finished

## Whoever has read a message goes on.
func _input(event: InputEvent) -> void:
	if message_tween and message_tween.is_running() and not UI.is_locked and (event.is_action_pressed("action") or event.is_action_pressed("ui_accept")):
		get_viewport().set_input_as_handled()
		message_tween.custom_step(LONGEST)

func show_value(view: BattlerView3D, value: int, is_heal: bool, is_critical: bool = false) -> void:
	add_label(view).setup(value, is_heal, is_critical)

func show_text(text: String, view: BattlerView3D) -> void:
	add_label(view).setup_text(text)

func get_label_position(view: BattlerView3D, side: float) -> Vector2:
	var place := get_global_transform().affine_inverse() * stage.get_screen_position(view.get_top_position())
	return Vector2(place.x + side, maxf(place.y, LABEL_TOP))

func add_label(view: BattlerView3D) -> DamageLabel:
	var label := damage_label_scene.instantiate() as DamageLabel
	label.follow(self, get_label_position.bind(view, LABEL_SIDES[next_blows % LABEL_SIDES.size()]))
	return label

## The tween belongs to this node, so nothing continues after the battle is removed.
func wait(seconds: float) -> void:
	var tween := create_tween()
	tween.tween_interval(seconds)
	await tween.finished

# --- Choosing ---
## Lets the player choose, going back and forth between the menus, until there is an action with targets.
func ask(_request: BattleRequest) -> BattleAction:
	request = _request
	actor_name.text = request.actor.name
	actor_face.show_battler(request.actor)
	show_take_over()
	var order: PartyOrder = request.actor.order
	Audio.play_sfx(Audio.sounds.turn)
	var menu := Step.FIGHT
	var choice: BattleAction = null
	var last: BattleAction = null
	last_button = attack_button
	while choice == null:
		open_menu(menu, last)
		var answer: Variant = await answered
		if answer is BattleAction:
			last = answer
			choice = await ask_targets(answer)
		else:
			# Someone who has just been given an order follows it now.
			if menu == Step.ORDERS and request.actor.order != order and request.actor.order:
				choice = request.actor.order.brain.get_action(request)
			menu = answer if answer is int else Step.FIGHT
	# The targets aren't marked anymore.
	preview(choice)
	request = null
	show_take_over()
	order_menu.hide()
	menu_fight.hide()
	action_menu.hide()
	messenger.hide()
	stage.camera.show_all()
	return choice

## Going back finds the cursor where it was: on the button of the menu, or on [param last].
func open_menu(menu: Step, last: BattleAction = null) -> void:
	step = menu
	messenger.hide()
	highlight_players([])
	stage.camera.show_actor(stage.get_view(request.actor).global_position)
	menu_fight.show()
	set_fight_menu_enabled(menu == Step.FIGHT)
	action_menu.visible = menu not in [Step.FIGHT, Step.ORDERS]
	order_menu.visible = menu == Step.ORDERS
	if menu == Step.FIGHT:
		last_button.grab_focus()
	elif menu == Step.ORDERS:
		order_list.open(GameManager.party.get_members(), request.actor)
	else:
		action_menu.open(get_menu_actions(menu), last)

func get_fight_buttons() -> Array[Button]:
	return [attack_button, defend_button, focus_button, skills_button, items_button, swap_button, orders_button, escape_button]

func set_fight_menu_enabled(is_enabled: bool) -> void:
	for button: Button in get_fight_buttons():
		button.focus_mode = Control.FOCUS_ALL if is_enabled else Control.FOCUS_NONE
		button.disabled = not is_enabled
	focus_button.visible = find_action(BattleActionFocus) != null
	orders_button.visible = not PartyOrderList.get_for_game().orders.is_empty()
	swap_button.visible = not GameManager.party.reserve.is_empty() or find_action(BattleActionCallTeam) != null
	if is_enabled:
		swap_button.disabled = get_menu_actions(Step.PARTY).is_empty()
		skills_button.disabled = get_menu_actions(Step.SKILLS).is_empty()
		items_button.disabled = get_menu_actions(Step.ITEMS).is_empty()
		focus_button.disabled = not focus_button.visible or not find_action(BattleActionFocus).can_use()
		skills_button.modulate = BattleActionMenu.READY_COLOR if has_strong_move() else Color.WHITE
		escape_button.disabled = find_action(BattleActionEscape) == null

func get_menu_actions(menu: Step) -> Array[BattleAction]:
	if menu == Step.PARTY:
		return request.actions.filter(func(action: BattleAction): return action is BattleActionSwap or action is BattleActionCallTeam)
	if menu == Step.SKILLS:
		# The strong ones go first when they are ready, and last while they charge.
		var skills := request.actions.filter(func(action: BattleAction): return action is BattleActionSkill)
		var strong := skills.filter(action_menu.is_strong)
		var normal := skills.filter(func(action: BattleAction): return not action.skill.is_strong)
		return strong + normal if has_strong_move() else normal + strong
	return request.actions.filter(func(action: BattleAction): return action is BattleActionItem)

func has_strong_move() -> bool:
	return request.actions.any(func(action: BattleAction): return action_menu.is_strong(action) and action.can_use())

func find_action(type: Script) -> BattleAction:
	for action in request.actions:
		if is_instance_of(action, type):
			return action
	return null

## Shows the turn order after an action, while it is only being considered.
func preview(action: BattleAction, targets: Array[Battler] = []) -> void:
	turn_list.show_order(request.actor, request.preview(BattleTurnList.SIZE, action, targets), targets)

# --- Orders ---
## Returns whether the player wanted the turn that starts, and forgets it.
func take_over() -> bool:
	var result := is_taking_over
	is_taking_over = false
	show_take_over()
	return result

## Tells how to stop someone who chooses alone.
func show_take_over() -> void:
	has_orders = players.any(func(player: Player): return player.order != null)
	take_over_label.visible = has_orders and request == null and not is_talking
	take_over_label.pattern = "You choose the next turn." if is_taking_over else "{cancel}: choose the next turn"

# --- Targets ---
## Returns the action with the chosen targets, or null when the player went back.
func ask_targets(action: BattleAction) -> BattleAction:
	var groups := request.get_target_groups(action)
	if action is BattleActionDefend or action is BattleActionFocus or action is BattleActionEscape or action is BattleActionSwap \
			or action is BattleActionCallTeam:
		return action
	set_fight_menu_enabled(false)
	action_menu.hide()
	target_action = action
	target_groups = groups
	target_index = 0
	focus_target()
	var answer: Variant = await answered
	target_groups = []
	target_panel.hide()
	stage.set_targets([])
	highlight_players([])
	if answer == null:
		return null
	var targets: Array[Battler] = []
	targets.assign(answer)
	return action.with_targets(targets)

func highlight_players(battlers: Array[Battler]) -> void:
	for player in player_uis:
		player_uis[player].set_highlighted(player in battlers)

func focus_target() -> void:
	var targets: Array[Battler] = target_groups[target_index]
	stage.set_targets(targets)
	highlight_players(targets)
	target_action.targets = targets
	messenger.hide()
	show_target_panel(target_action)
	preview(target_action, targets)

func _unhandled_input(event: InputEvent) -> void:
	if UI.is_locked:
		return
	if request == null:
		if has_orders and not is_taking_over and not is_talking and event.is_action_pressed("cancel"):
			Audio.play_sfx(Audio.sounds.select)
			get_viewport().set_input_as_handled()
			is_taking_over = true
			show_take_over()
		return
	if event.is_action_pressed("cancel"):
		if step == Step.FIGHT and target_groups.is_empty():
			return
		Audio.play_sfx(Audio.sounds.cancel)
		answer_now(null)
	elif target_groups:
		if event.is_action_pressed("ui_left", true) or event.is_action_pressed("ui_up", true):
			move_target(-1)
		elif event.is_action_pressed("ui_right", true) or event.is_action_pressed("ui_down", true):
			move_target(1)
		elif event.is_action_pressed("action") or event.is_action_pressed("ui_accept"):
			Audio.play_sfx(Audio.sounds.select)
			answer_now(target_groups[target_index])
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_on_battler_pressed(stage.find_battler(event.position))

func move_target(step: int) -> void:
	target_index = wrapi(target_index + step, 0, target_groups.size())
	Audio.play_sfx(Audio.sounds.cursor)
	focus_target()
	get_viewport().set_input_as_handled()

## The same press must not reach the menu that opens next.
func answer_now(answer: Variant) -> void:
	get_viewport().set_input_as_handled()
	answered.emit(answer)

# --- Connected methods ---
func _on_attack_pressed() -> void:
	answered.emit(find_action(BattleActionAttack))

func _on_defend_pressed() -> void:
	answered.emit(find_action(BattleActionDefend))

func _on_focus_pressed() -> void:
	answered.emit(find_action(BattleActionFocus))

func _on_escape_pressed() -> void:
	answered.emit(find_action(BattleActionEscape))

func _on_menu_pressed(menu: Step) -> void:
	answered.emit(menu)

## Someone of the battle with that name, or the enemy that the moment is about.
func _on_line_shown(line: DialogueLine, enemy: Battler, balloon: DialogueBalloon) -> void:
	var speaker := enemy
	for battler: Battler in stage.views:
		if battler.name == line.character:
			speaker = battler
	if line.character:
		stage.show_speaker(speaker, line.get_tag_value("animation"))
		if stage.get_view(speaker):
			balloon.set_body(stage.get_view(speaker).visual)

func _on_order_changed(member: Player) -> void:
	if player_uis.has(member):
		player_uis[member].show_order(member.order)

func _on_action_chosen(action: BattleAction) -> void:
	answered.emit(action)

func _on_action_focused(action: BattleAction) -> void:
	var others: Array[Battler] = action.get_others() if action is BattleActionTeam else ([] as Array[Battler])
	highlight_players(others)
	show_message(get_team_text(action) if action is BattleActionTeam else get_call_text(action) if action is BattleActionCallTeam \
			else tr(action.get_data().description))
	preview(action)

func get_call_text(action: BattleActionCallTeam) -> String:
	return tr("They fight in your place for %d turns, once per battle.") % action.get_turns(request.rules)

## With whom it is done, and who isn't ready.
func get_team_text(action: BattleActionTeam) -> String:
	for member in action.members:
		if not action.can_help(member):
			return tr("%s can't act.") % member.name
	for member in action.members:
		if action.skill.is_strong and member.charge < Battler.MAX_CHARGE:
			return tr("%s isn't fully charged yet: %d%%") % [member.name, member.charge]
	for member in action.members:
		if not action.skill.can_pay_cost(member):
			return tr("%s doesn't have enough MP.") % member.name
	return "%s: %s" % [tr("With %s") % tr(" and ").join(action.get_others().map(func(member: Battler): return member.name)), tr(action.skill.description)]

func _on_fight_button_focused(button: Button) -> void:
	if request:
		last_button = button
		messenger.hide()
		if button == focus_button:
			show_message(tr("The next move will be %s times as strong.") % str(find_action(BattleActionFocus).get_next_multiplier()))
		match button:
			focus_button: preview(find_action(BattleActionFocus))
			defend_button: preview(find_action(BattleActionDefend))
			escape_button: preview(find_action(BattleActionEscape))
			_: preview(find_action(BattleActionAttack))

## A click on a battler chooses the group of targets it belongs to.
func _on_battler_pressed(battler: Battler) -> void:
	for group in target_groups:
		if battler in group:
			answered.emit(group)
			return
