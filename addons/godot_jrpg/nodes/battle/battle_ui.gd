## The 2D battle screen. It plays the events of the battle and lets the player choose actions.
##
## It never changes a battler. Everything it shows comes from [BattleEvent]s, and everything the player
## can do comes from a [BattleRequest].
class_name BattleUI extends Control

## The menus where the player chooses an action.
enum Step {FIGHT, SKILLS, ITEMS}

@export var enemy_scene: PackedScene
@export var player_scene: PackedScene
@export var damage_label_scene: PackedScene

@onready var background: TextureRect = %Background
@onready var enemies_container: Control = %Enemies
@onready var players_container: VBoxContainer = %Players
@onready var action_menu: BattleActionMenu = %ActionMenu
@onready var menu_bottom: PanelContainer = %MenuBottom
@onready var menu_fight: PanelContainer = %MenuFight
@onready var messenger: PanelContainer = %Messenger
@onready var messenger_label: RichTextLabel = %MessengerLabel
@onready var face: BattleFace = %Face
@onready var turn_list: BattleTurnList = %TurnList
@onready var attack_button: Button = %Attack
@onready var defend_button: Button = %Defend
@onready var skills_button: Button = %Skills
@onready var items_button: Button = %Items

## The [BattleBattlerUI] of each battler.
var battler_uis: Dictionary[Battler, BattleBattlerUI] = {}
## The question being answered, or null.
var request: BattleRequest
## The groups of targets being chosen. Empty when no target is being chosen.
var target_groups: Array[Array] = []
var target_index: int = 0
var target_action: BattleAction

## Emitted when the player chose something in the current step: a [enum Step], a [BattleAction] or an
## array of targets. It is null when the player went back.
signal answered(answer: Variant)

func _ready() -> void:
	attack_button.pressed.connect(_on_attack_pressed)
	defend_button.pressed.connect(_on_defend_pressed)
	skills_button.pressed.connect(_on_menu_pressed.bind(Step.SKILLS))
	items_button.pressed.connect(_on_menu_pressed.bind(Step.ITEMS))
	for button: Button in [attack_button, defend_button, skills_button, items_button]:
		button.focus_entered.connect(_on_fight_button_focused.bind(button))
	action_menu.action_chosen.connect(_on_action_chosen)
	action_menu.action_focused.connect(_on_action_focused)
	menu_fight.hide()
	action_menu.hide()
	messenger.hide()

func setup(settings: BattleSettings, players: Array[Player], enemies: Array[Enemy]) -> void:
	background.texture = settings.background
	background.size = settings.background_size
	for i in enemies.size():
		var enemy_ui := enemy_scene.instantiate() as BattleEnemyUI
		enemies_container.add_child(enemy_ui)
		enemy_ui.setup(enemies[i], settings.enemies[i])
		battler_uis[enemies[i]] = enemy_ui
	for player in players:
		var player_ui := player_scene.instantiate() as BattlePlayerUI
		players_container.add_child(player_ui)
		player_ui.setup(player, face)
		battler_uis[player] = player_ui
	for battler in battler_uis:
		battler_uis[battler].pressed.connect(_on_battler_pressed.bind(battler))
	if players:
		face.texture = players[0].face

# --- Events ---
func play(events: Array[BattleEvent]) -> void:
	for event in events:
		var battler_ui: BattleBattlerUI = battler_uis.get(event.battler)
		if battler_ui:
			battler_ui.update_values(event)
		await play_event(event, battler_ui)

func play_event(event: BattleEvent, battler_ui: BattleBattlerUI) -> void:
	var battler_name := event.battler.name if event.battler else ""
	match event.type:
		BattleEvent.Type.BATTLE_STARTED:
			await show_message(tr("Enemies appeared!"), 1.5)
		BattleEvent.Type.TURN_STARTED:
			messenger.hide()
			turn_list.show_order(event.battler, event.turn_order)
			if event.battler is Player:
				face.texture = event.battler.face
		BattleEvent.Type.TURN_SKIPPED:
			await show_message(tr("%s can't act.") % battler_name, 1.0)
		BattleEvent.Type.ACTION_STARTED:
			await play_action(event.action)
		BattleEvent.Type.MISSED:
			await show_message(tr("It missed %s.") % battler_name, 0.8)
		BattleEvent.Type.DAMAGED:
			show_value(battler_ui, event.amount, false)
			play_vfx(VFXManager.vfx_bank_battle.bank["hit"], battler_ui)
			if event.is_critical:
				show_message(tr("Critical hit!"))
			await battler_ui.play_damage()
		BattleEvent.Type.HEALED:
			show_value(battler_ui, event.amount, true)
			await wait(0.6)
		BattleEvent.Type.STATUS_ADDED:
			await show_status_message(event, event.status.message_ally_affected, event.status.message_enemy_affected)
		BattleEvent.Type.STATUS_REMOVED:
			await show_status_message(event, event.status.message_restore_ally, event.status.message_restore_enemy)
		BattleEvent.Type.STAT_CHANGED:
			if event.amount != 0:
				var text := tr("%s: %s rose.") if event.amount > 0 else tr("%s: %s fell.")
				await show_message(text % [battler_name, tr(event.stat.display_name)], 0.8)
		BattleEvent.Type.TURN_DELAYED:
			var text := tr("%s's next turn was pushed back.") if event.amount > 0 else tr("%s's next turn comes sooner.")
			await show_message(text % battler_name, 0.8)
		BattleEvent.Type.DIED:
			await battler_ui.die()
		BattleEvent.Type.BATTLE_ENDED:
			turn_list.hide()
			if event.result == BattleEngine.Result.VICTORY:
				await show_message(tr("Victory!"), 1.5)
			else:
				await wait(1.5)
		BattleEvent.Type.MONEY_EARNED:
			await show_message(tr("Earned %d %s.") % [event.amount, GameManager.money_name], 1.5)
		BattleEvent.Type.XP_EARNED:
			await show_message(tr("Party earned %d XP.") % event.amount, 1.5)
		BattleEvent.Type.LEVELED_UP:
			await show_message(tr("%s reached level %d!") % [battler_name, event.amount], 1.5)
		BattleEvent.Type.ITEM_FOUND:
			await show_message(tr("Found: %s!") % tr(event.stuff.display_name), 1.0)

func play_action(action: BattleAction) -> void:
	if action.actor is Player:
		face.texture = action.actor.face
	var verb := tr("uses")
	var vfx: VFX = null
	if action is BattleActionAttack:
		await show_message("%s %s %s" % [action.actor.name, tr("attacks"), get_targets_label(action)], 0.6)
		return
	if action is BattleActionDefend:
		# The status has its own message.
		return
	if action is BattleActionSkill:
		vfx = action.skill.vfx
		if action.skill.message:
			verb = tr(action.skill.message)
	elif action is BattleActionItem:
		vfx = action.item.vfx
	show_message("%s %s %s %s %s" % [action.actor.name, verb, tr(action.get_label()), tr("on"), get_targets_label(action)])
	if vfx:
		for target in action.targets:
			play_vfx(vfx, battler_uis[target])
	await wait(1.0)

func get_targets_label(action: BattleAction) -> String:
	if action.targets.size() == 1:
		return action.targets[0].name
	var has_enemies := action.targets.any(func(battler: Battler): return battler is Enemy)
	var has_players := action.targets.any(func(battler: Battler): return battler is Player)
	if has_enemies and has_players:
		return tr("everyone")
	return tr("all enemies") if has_enemies else tr("all allies")

func show_status_message(event: BattleEvent, ally_message: String, enemy_message: String) -> void:
	var message := enemy_message if event.battler is Enemy else ally_message
	if message:
		await show_message("%s %s" % [event.battler.name, tr(message)], 0.8)

func show_message(text: String, seconds: float = 0.0) -> void:
	messenger_label.text = text
	messenger.show()
	if seconds > 0.0:
		await wait(seconds)

func show_value(battler_ui: BattleBattlerUI, value: int, is_heal: bool) -> void:
	var label := damage_label_scene.instantiate() as DamageLabel
	VFXManager.add_child(label)
	label.global_position = battler_ui.get_hit_position()
	label.setup(value, is_heal)

func play_vfx(vfx: VFX, battler_ui: BattleBattlerUI) -> void:
	VFXManager.play_at_screen_position(vfx, battler_ui.get_hit_position(), 10.0)
	if vfx.target_flash:
		battler_ui.play_target_flash(vfx.target_flash)
	if vfx.screen_flash:
		VFXManager.play_screen_flash(vfx.screen_flash)

## The tween belongs to this node, so nothing continues after the battle is removed.
func wait(seconds: float) -> void:
	var tween := create_tween()
	tween.tween_interval(seconds)
	await tween.finished

# --- Choosing ---
## Lets the player choose, going back and forth between the menus, until there is an action with targets.
func ask(_request: BattleRequest) -> BattleAction:
	request = _request
	var menu := Step.FIGHT
	var choice: BattleAction = null
	while choice == null:
		open_menu(menu)
		var answer: Variant = await answered
		if answer is BattleAction:
			choice = await ask_targets(answer)
		else:
			menu = answer if answer is int else Step.FIGHT
	request = null
	menu_fight.hide()
	action_menu.hide()
	messenger.hide()
	return choice

func open_menu(menu: Step) -> void:
	messenger.hide()
	menu_fight.show()
	set_fight_menu_enabled(menu == Step.FIGHT)
	action_menu.visible = menu != Step.FIGHT
	if menu == Step.FIGHT:
		attack_button.grab_focus()
	else:
		action_menu.open(get_menu_actions(menu))

func set_fight_menu_enabled(is_enabled: bool) -> void:
	for button: Button in [attack_button, defend_button, skills_button, items_button]:
		button.focus_mode = Control.FOCUS_ALL if is_enabled else Control.FOCUS_NONE
		button.disabled = not is_enabled
	if is_enabled:
		skills_button.disabled = get_menu_actions(Step.SKILLS).is_empty()
		items_button.disabled = get_menu_actions(Step.ITEMS).is_empty()

func get_menu_actions(menu: Step) -> Array[BattleAction]:
	if menu == Step.SKILLS:
		return request.actions.filter(func(action: BattleAction): return action is BattleActionSkill)
	return request.actions.filter(func(action: BattleAction): return action is BattleActionItem)

func find_action(type: Script) -> BattleAction:
	for action in request.actions:
		if is_instance_of(action, type):
			return action
	return null

## Shows the turn order after an action, while it is only being considered.
func preview(action: BattleAction, targets: Array[Battler] = []) -> void:
	turn_list.show_order(request.actor, request.preview(BattleTurnList.SIZE, action, targets))

# --- Targets ---
## Returns the action with the chosen targets, or null when the player went back.
func ask_targets(action: BattleAction) -> BattleAction:
	var groups := request.get_target_groups(action)
	if action is BattleActionDefend:
		return action
	set_fight_menu_enabled(false)
	action_menu.hide()
	target_action = action
	target_groups = groups
	target_index = 0
	focus_target()
	var answer: Variant = await answered
	target_groups = []
	for battler_ui: BattleBattlerUI in battler_uis.values():
		battler_ui.set_highlighted(false)
	if answer == null:
		return null
	var targets: Array[Battler] = []
	targets.assign(answer)
	return action.with_targets(targets)

func focus_target() -> void:
	var targets: Array[Battler] = target_groups[target_index]
	for battler in battler_uis:
		battler_uis[battler].set_highlighted(battler in targets)
	target_action.targets = targets
	show_message(get_targets_label(target_action))
	preview(target_action, targets)

func _unhandled_input(event: InputEvent) -> void:
	if request == null or UI.is_locked:
		return
	if event.is_action_pressed("cancel"):
		Audio.play_sfx(Audio.sfx_bank_ui.bank["cancel"])
		answer_now(null)
	elif target_groups:
		if event.is_action_pressed("ui_left", true) or event.is_action_pressed("ui_up", true):
			move_target(-1)
		elif event.is_action_pressed("ui_right", true) or event.is_action_pressed("ui_down", true):
			move_target(1)
		elif event.is_action_pressed("action") or event.is_action_pressed("ui_accept"):
			Audio.play_sfx(Audio.sfx_bank_ui.bank["select"])
			answer_now(target_groups[target_index])

func move_target(step: int) -> void:
	target_index = wrapi(target_index + step, 0, target_groups.size())
	Audio.play_sfx(Audio.sfx_bank_ui.bank["cursor"])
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

func _on_menu_pressed(menu: Step) -> void:
	answered.emit(menu)

func _on_action_chosen(action: BattleAction) -> void:
	answered.emit(action)

func _on_action_focused(action: BattleAction) -> void:
	show_message(tr(action.get_data().description))
	preview(action)

func _on_fight_button_focused(button: Button) -> void:
	if request:
		preview(find_action(BattleActionDefend if button == defend_button else BattleActionAttack))

## A click on a battler chooses the group of targets it belongs to.
func _on_battler_pressed(battler: Battler) -> void:
	for group in target_groups:
		if battler in group:
			answered.emit(group)
			return
