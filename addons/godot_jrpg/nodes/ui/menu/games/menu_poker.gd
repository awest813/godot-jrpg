## A [PokerTable]. The rules are in [PokerGame], and this shows them.
class_name MenuPoker extends Control

const NEXT_CARD := 0.1
## To see the card of the dealer lose.
const DOUBLE_PAUSE := 0.5

@export var button_scene: PackedScene

@onready var title: Label = %Title
@onready var tokens_label: Label = %Tokens
@onready var card_box: HBoxContainer = %Cards
@onready var prizes: GridContainer = %Prizes
@onready var text: Label = %Text
@onready var buttons: HBoxContainer = %Buttons

## Set it before it opens.
var game: PokerTable
var rng := RandomNumberGenerator.new()
var play: PokerGame
var views: Array[CardView] = []
## The names of the hands and their prizes, to light the one of the player.
var prize_labels: Dictionary[PokerHand.Rank, Array] = {}
var last_bet: int = 0
## The cards are moving.
var is_busy: bool = false

func _ready() -> void:
	MenuManager.register_menu(self)
	title.text = tr(game.display_name)
	play = PokerGame.new(game, GameManager.party, rng)
	for i in PokerGame.HAND:
		var view := card_box.get_child(i) as CardView
		view.pressed.connect(_on_card_pressed.bind(i))
		views.append(view)
	var ranks := game.prizes.keys()
	ranks.sort_custom(func(a: int, b: int): return game.prizes[a] > game.prizes[b])
	for rank: PokerHand.Rank in ranks:
		var labels: Array[Label] = [Label.new(), Label.new()]
		labels[0].text = tr(PokerHand.NAMES[rank])
		labels[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL
		labels[1].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		for label in labels:
			label.theme_type_variation = &"SmallLabel"
			prizes.add_child(label)
		prize_labels[rank] = labels
	last_bet = game.get_lowest_bet()
	update_prizes(last_bet)
	ask_bet(tr("How much do you bet?"))

## What was won is never lost, however the menu closes.
func _exit_tree() -> void:
	play.collect()
	MenuManager.unregister_menu(self)

## Between two hands the player can leave. A prize is taken first.
func handle_back() -> bool:
	if is_busy or play.phase == PokerGame.Phase.CHANGE or play.phase == PokerGame.Phase.DOUBLE:
		return true
	if play.phase == PokerGame.Phase.WON:
		take_prize()
		return true
	return false

# --- What is shown ---
## Answers with the function that each one calls. Without any, the cards are the answer.
func show_buttons(answers: Dictionary[String, Callable], first: int = 0) -> void:
	for button in buttons.get_children():
		buttons.remove_child(button)
		button.queue_free()
	for answer in answers:
		var button: Button = button_scene.instantiate()
		button.text = answer
		button.pressed.connect(answers[answer])
		buttons.add_child(button)
	if answers:
		buttons.get_child(first).grab_focus()
	tokens_label.text = Shop.name_tokens(GameManager.party.tokens)

func set_cards_open(is_open: bool) -> void:
	for view in views:
		view.focus_mode = Control.FOCUS_ALL if is_open else Control.FOCUS_NONE
		view.mouse_filter = Control.MOUSE_FILTER_STOP if is_open else Control.MOUSE_FILTER_IGNORE

func update_prizes(bet: int, rank: PokerHand.Rank = PokerHand.Rank.NOTHING) -> void:
	for each in prize_labels:
		prize_labels[each][1].text = str(game.get_prize(each, bet))
		for label: Label in prize_labels[each]:
			label.modulate = CardView.GOLD if each == rank else Color.WHITE

# --- A hand ---
func ask_bet(words: String) -> void:
	text.text = words
	set_cards_open(false)
	var answers: Dictionary[String, Callable] = {}
	for bet in game.bets:
		answers[tr("Bet %d") % bet] = start.bind(bet)
	show_buttons(answers, maxi(game.bets.find(last_bet), 0))
	for i in game.bets.size():
		(buttons.get_child(i) as Button).modulate.a = 1.0 if GameManager.party.tokens >= game.bets[i] else 0.45

func start(bet: int) -> void:
	if is_busy:
		return
	if not play.deal(bet):
		Audio.play_sfx(Audio.sounds.denied)
		text.text = tr("You don't have enough %s.") % tr(Shop.TOKEN_NAME)
		return
	last_bet = bet
	update_prizes(bet)
	text.text = ""
	show_buttons({})
	await show_hand(range(PokerGame.HAND))
	update_prizes(bet, play.rank)
	text.text = tr("Choose the cards to keep, and change the others.")
	set_cards_open(true)
	show_buttons({tr("Change"): change} as Dictionary[String, Callable])
	views[0].grab_focus()

## Turns the cards of these places.
func show_hand(places: Array) -> void:
	is_busy = true
	for i in places.size():
		var view := views[places[i]]
		view.show()
		if i < places.size() - 1:
			view.flip_to(play.cards[places[i]], i * NEXT_CARD)
		else:
			await view.flip_to(play.cards[places[i]], i * NEXT_CARD)
	is_busy = false

func _on_card_pressed(place: int) -> void:
	if is_busy:
		return
	if play.phase == PokerGame.Phase.CHANGE:
		views[place].is_kept = not views[place].is_kept
		Audio.play_sfx(Audio.sounds.card)
	elif play.phase == PokerGame.Phase.DOUBLE and place > 0:
		choose(place)

func change() -> void:
	if is_busy or play.phase != PokerGame.Phase.CHANGE:
		return
	var kept: Array[bool] = []
	var places: Array[int] = []
	for i in views.size():
		kept.append(views[i].is_kept)
		if not views[i].is_kept:
			places.append(i)
	play.change(kept)
	set_cards_open(false)
	show_buttons({})
	if places:
		await show_hand(places)
	for view in views:
		view.is_kept = false
	update_prizes(play.bet, play.rank)
	if play.phase == PokerGame.Phase.WON:
		Audio.play_sfx(Audio.sounds.tokens if play.rank < PokerHand.Rank.FOUR else Audio.sounds.jackpot)
		ask_double("%s!" % tr(PokerHand.NAMES[play.rank]))
	else:
		ask_bet(tr("Nothing this time. Again?"))

# --- Double or nothing ---
func ask_double(words: String) -> void:
	text.text = "%s %s" % [words, tr("You win %s.") % Shop.name_tokens(play.pot)]
	set_cards_open(false)
	var answers: Dictionary[String, Callable] = {tr("Take them"): take_prize}
	if play.can_double():
		answers[tr("Double or nothing")] = start_double
	show_buttons(answers)

func take_prize() -> void:
	if is_busy:
		return
	play.collect()
	Audio.play_sfx(Audio.sounds.tokens)
	ask_bet(tr("Again?"))

func start_double() -> void:
	if is_busy or not play.can_double():
		return
	play.start_double()
	show_buttons({})
	is_busy = true
	for i in range(1, views.size()):
		views[i].show_card(play.cards[i - 1], false)
	views[0].is_face_up = false
	await views[0].flip_to(play.dealer)
	is_busy = false
	text.text = tr("Find a higher card than the first one, for %s.") % Shop.name_tokens(play.pot * 2)
	set_cards_open(true)
	views[0].focus_mode = Control.FOCUS_NONE
	views[1].grab_focus()

func choose(place: int) -> void:
	var result := play.choose(place - 1)
	is_busy = true
	set_cards_open(false)
	await views[place].flip_to(views[place].card)
	await get_tree().create_timer(DOUBLE_PAUSE).timeout
	for i in range(1, views.size()):
		if i != place:
			views[i].show_card(views[i].card)
			views[i].is_dim = true
	is_busy = false
	if result > 0:
		Audio.play_sfx(Audio.sounds.jackpot if play.doubles == game.max_doubles else Audio.sounds.tokens)
		ask_double(tr("Higher!"))
	elif result == 0:
		ask_double(tr("The same. Nobody wins."))
	else:
		Audio.play_sfx(Audio.sounds.denied)
		ask_bet(tr("Lower. It's all gone. Again?"))
