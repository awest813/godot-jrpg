## Makes things with the recipes that the party knows: it mixes, cooks or forges them. The player chooses a recipe, and then what goes in each
## of its places: better ingredients give better results.
class_name MenuMixing extends Control

enum States {RECIPE, PLACE, INGREDIENT}

const BUTTONS: Dictionary[Recipe.Work, String] = {Recipe.Work.MIXING: "Mix", Recipe.Work.FORGING: "Forge", Recipe.Work.COOKING: "Cook"}

@export var row_scene: PackedScene
@export var forge_menu: PackedScene
@export var cook_menu: PackedScene

@onready var title: Label = %Title
@onready var hint: Label = %Hint
@onready var list: VBoxContainer = %List
@onready var place_list: VBoxContainer = %Places
@onready var best_button: Button = %Best
@onready var mix_button: Button = %Mix
@onready var quality_label: Label = %Quality
@onready var results: RichTextLabel = %Results
@onready var description: Label = %Description

var title_text: String = ""
## Empty is all of them.
var allowed: Array[Recipe] = []
var work: Recipe.Work = Recipe.Work.MIXING
## At a forge, a part of the price of what is made better.
var improve_rate: float = 0.5
var inventory: Inventory = GameManager.party.inventory
var state: States = States.RECIPE
var recipes: Array[Recipe] = []
var recipe: Recipe
## What is in each place of the recipe. Null is nothing.
var chosen: Array[Stuff] = []
var place: int = 0
## What the rows are while the player chooses an ingredient.
var candidates: Array[Stuff] = []
## What the party eats after this menu closes, or null.
var meal: Dish
var meal_timing: CookTiming.Result = CookTiming.Result.GOOD

func _ready() -> void:
	MenuManager.register_menu(self)
	title.text = tr(title_text)
	recipes = GameManager.party.recipes.filter(func(known: Recipe): return known.work == work and (allowed.is_empty() or allowed.has(known)))
	mix_button.text = tr(BUTTONS[work])
	best_button.pressed.connect(_on_best_pressed)
	mix_button.pressed.connect(_on_mix_pressed)
	for button: Button in [best_button, mix_button]:
		button.focus_entered.connect(_on_button_focused)
	if recipes or get_improvable():
		go_to_recipes()
	else:
		description.text = tr("You don't know any recipe for this.")
		best_button.hide()
		mix_button.hide()

func _exit_tree() -> void:
	MenuManager.unregister_menu(self)

func handle_back() -> bool:
	match state:
		States.INGREDIENT:
			go_to_places()
			return true
		States.PLACE:
			go_to_recipes()
			return true
	return false

## For the details of things in other menus: "Plant, quality 2". Empty if no recipe can use it.
static func describe(stuff: Stuff) -> String:
	if stuff.ingredient_kinds.is_empty():
		return ""
	var kinds := ", ".join(stuff.ingredient_kinds.map(func(kind: IngredientKind): return String(TranslationServer.translate(kind.name))))
	return TranslationServer.translate("%s, quality %d") % [kinds, stuff.quality]

# --- States ---
func go_to_recipes() -> void:
	state = States.RECIPE
	hint.text = tr("What will you make?")
	MemberMenu.clear(list)
	for known in recipes:
		var row := add_row(list, tr(known.display_name), known.icon)
		row.modulate.a = 1.0 if known.can_make(known.pick(inventory, true), inventory) else 0.45
		row.pressed.connect(_on_recipe_pressed.bind(known))
		row.focus_entered.connect(_on_recipe_focused.bind(known))
	for item in get_improvable():
		var row := add_row(list, tr(item.display_name), item.icon, str(get_improve_price(item)))
		row.modulate.a = 1.0 if GameManager.party.money >= get_improve_price(item) else 0.45
		row.pressed.connect(_on_improve_pressed.bind(item))
		row.focus_entered.connect(_on_improve_focused.bind(item))
	MemberMenu.close_list(list)
	list.get_child(maxi(recipes.find(recipe), 0)).grab_focus()

## What a smith can make better: what the party carries, but not what they wear.
func get_improvable() -> Array[ItemEquippable]:
	var found: Array[ItemEquippable] = []
	if work == Recipe.Work.FORGING:
		found.assign(inventory.equippables.keys().filter(func(item: ItemEquippable): return item.can_improve()))
	return found

func get_improve_price(item: ItemEquippable) -> int:
	return maxi(int(item.get_base().price * improve_rate * (item.plus + 1)), 1)

## Focuses the current place, or the button that mixes when everything is there.
func go_to_places(to_button: bool = false) -> void:
	state = States.PLACE
	hint.text = tr("What goes in?")
	show_candidates()
	(mix_button if to_button else place_list.get_child(place)).grab_focus()

func go_to_ingredients() -> void:
	state = States.INGREDIENT
	show_candidates()
	list.get_child(maxi(candidates.find(chosen[place]), 0)).grab_focus()

# --- Lists ---
func add_row(parent: Node, content: String, icon: Texture2D, side: String = "") -> Button:
	var row: Button = row_scene.instantiate()
	row.text = content
	row.icon = icon
	row.get_node("Price").text = side
	parent.add_child(row)
	return row

func show_places() -> void:
	MemberMenu.clear(place_list)
	var parts := recipe.get_places()
	for i in parts.size():
		var stuff := chosen[i]
		var row := add_row(place_list, tr(stuff.display_name) if stuff else tr(parts[i].get_title()), stuff.icon if stuff else null,
				"+%d" % stuff.quality if stuff else tr("none"))
		row.modulate.a = 1.0 if stuff else 0.45
		row.pressed.connect(_on_place_pressed.bind(i))
		row.focus_entered.connect(_on_place_focused.bind(i))
		row.focus_neighbor_left = row.get_path()
		row.focus_neighbor_right = row.get_path()
	show_results()

func show_candidates() -> void:
	candidates = recipe.get_candidates(place, chosen, inventory)
	MemberMenu.clear(list)
	for stuff in candidates:
		var row := add_row(list, "%s x%d" % [tr(stuff.display_name), inventory.get_amount(stuff)], stuff.icon, "+%d" % stuff.quality)
		row.focus_mode = Control.FOCUS_ALL if state == States.INGREDIENT else Control.FOCUS_NONE
		row.pressed.connect(_on_candidate_pressed.bind(stuff))
		row.focus_entered.connect(_on_candidate_focused.bind(stuff))
	MemberMenu.close_list(list)

## Every result with the quality it needs. The one that these ingredients make is bright.
func show_results() -> void:
	var quality := recipe.get_quality(chosen)
	var is_complete := recipe.has_ingredients(chosen, inventory)
	var current := recipe.get_result(chosen) if is_complete else null
	quality_label.text = tr("Quality: %d") % quality
	var lines: PackedStringArray = []
	for result in recipe.get_results():
		var line := tr(result.stuff.display_name) if result.stuff is Dish else "%s x%d" % [tr(result.stuff.display_name), result.amount]
		if result.quality > 0:
			line += "  (%d)" % result.quality
		var line_color := "#ffd970" if result == current else "#ffffffaa" if result.quality <= quality else "#ffffff55"
		lines.append("[color=%s]%s%s[/color]" % [line_color, "> " if result == current else "   ", line])
	var dish := (current if current else recipe.get_results()[0] if recipe.results else null)
	if dish and dish.stuff is Dish and dish.stuff.meal_description:
		lines.append("\n[color=#ffffffaa]%s\n%s[/color]" % [tr(dish.stuff.meal_description), tr("Lasts %d battles.") % dish.stuff.lasts])
	results.text = "\n".join(lines)
	mix_button.modulate.a = 1.0 if recipe.can_make(chosen, inventory) else 0.45

# --- Signals ---
func _on_recipe_focused(known: Recipe) -> void:
	state = States.RECIPE
	recipe = known
	best_button.show()
	mix_button.show()
	place = 0
	chosen = recipe.pick(inventory)
	show_places()
	description.text = tr(recipe.description)

func _on_recipe_pressed(known: Recipe) -> void:
	recipe = known
	go_to_places(recipe.has_ingredients(chosen, inventory))

func _on_place_focused(index: int) -> void:
	# The mouse can come here from the recipes.
	state = States.PLACE
	hint.text = tr("What goes in?")
	place = index
	show_candidates()
	description.text = get_text(chosen[index]) if chosen[index] else tr("Needs: %s") % tr(recipe.get_places()[index].get_title())

func _on_place_pressed(index: int) -> void:
	place = index
	if candidates:
		go_to_ingredients()
	else:
		description.text = tr("You have nothing that goes here.")
		Audio.play_sfx(Audio.sounds.denied)

func _on_candidate_focused(stuff: Stuff) -> void:
	description.text = get_text(stuff)

func _on_candidate_pressed(stuff: Stuff) -> void:
	chosen[place] = stuff
	show_places()
	go_to_places()

func _on_button_focused() -> void:
	# What a smith makes better has no recipe.
	if recipe == null:
		return
	state = States.PLACE
	hint.text = tr("What goes in?")
	MemberMenu.clear(list)
	description.text = tr(recipe.description)

func _on_best_pressed() -> void:
	chosen = recipe.pick(inventory, true)
	show_places()

func _on_mix_pressed() -> void:
	var plus: int = 0
	var timing := CookTiming.Result.GOOD
	if recipe.can_make(chosen, inventory):
		var stuff := recipe.get_result(chosen).stuff
		if work == Recipe.Work.FORGING and stuff is ItemEquippable and stuff.can_improve():
			plus = await forge(stuff)
		elif work == Recipe.Work.COOKING:
			timing = await cook(stuff)
		mix_button.grab_focus()
	var result := recipe.make(chosen, inventory, plus)
	if result == null:
		description.text = tr("You can't carry more.") if recipe.has_ingredients(chosen, inventory) else tr("Something is missing.")
		Audio.play_sfx(Audio.sounds.denied)
		return
	Audio.play_jingle(Audio.sounds.mixed)
	if work == Recipe.Work.FORGING:
		GameManager.party.works += 1
	GameManager.quests.check()
	if result.stuff is Dish:
		meal = result.stuff
		meal_timing = timing
		queue_free()
		return
	if timing == CookTiming.Result.PERFECT:
		inventory.add_item(result.stuff)
	# The same again, if there is enough.
	if not recipe.has_ingredients(chosen, inventory):
		chosen = recipe.pick(inventory)
	show_places()
	if plus > 0:
		description.text = tr("Beautiful work: %s!") % tr(result.stuff.get_improved(plus).display_name)
	else:
		description.text = tr("Made: %s x%d!") % [tr(result.stuff.display_name), result.amount + (1 if timing == CookTiming.Result.PERFECT else 0)]

## Returns how good it turned out: 2 is "+2".
func forge(item: ItemEquippable) -> int:
	var instance := forge_menu.instantiate() as MenuForge
	instance.item = item
	instance.works = GameManager.party.works
	get_tree().root.add_child(instance)
	await instance.tree_exited
	return instance.plus

func cook(stuff: Stuff) -> CookTiming.Result:
	var instance := cook_menu.instantiate() as MenuCook
	instance.stuff = stuff
	get_tree().root.add_child(instance)
	await instance.tree_exited
	return instance.result

func _on_improve_focused(item: ItemEquippable) -> void:
	state = States.RECIPE
	recipe = null
	MemberMenu.clear(place_list)
	best_button.hide()
	mix_button.hide()
	quality_label.text = ""
	results.text = ""
	description.text = tr("A good smith can make it better, and it never gets worse. It costs %d %s.") % [get_improve_price(item), tr(GameManager.money_name)]

func _on_improve_pressed(item: ItemEquippable) -> void:
	var party: Party = GameManager.party
	if party.money < get_improve_price(item):
		description.text = tr("You don't have enough %s.") % tr(GameManager.money_name)
		Audio.play_sfx(Audio.sounds.denied)
		return
	party.remove_money(get_improve_price(item))
	var better := item.get_improved(maxi(await forge(item), item.plus))
	party.works += 1
	inventory.remove_item(item)
	inventory.add_item(better)
	go_to_recipes()
	focus_improved(better)
	if better == item:
		description.text = tr("It is as good as before. The smith learned something.")
	else:
		Audio.play_jingle(Audio.sounds.mixed)
		description.text = tr("Beautiful work: %s!") % tr(better.display_name)

func focus_improved(item: ItemEquippable) -> void:
	var place_of_item := get_improvable().find(item)
	if place_of_item >= 0:
		(list.get_child(recipes.size() + place_of_item) as Control).grab_focus()

func get_text(stuff: Stuff) -> String:
	return "%s (%s)" % [tr(stuff.description), describe(stuff)] if describe(stuff) else tr(stuff.description)
