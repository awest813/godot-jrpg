## Makes things with the recipes that the party knows. The player chooses a recipe, and then what goes in each
## of its places: better ingredients give better results.
class_name MenuMixing extends Control

enum States {RECIPE, PLACE, INGREDIENT}

@export var row_scene: PackedScene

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
var inventory: Inventory = GameManager.party.inventory
var state: States = States.RECIPE
var recipes: Array[Recipe] = []
var recipe: Recipe
## What is in each place of the recipe. Null is nothing.
var chosen: Array[Stuff] = []
var place: int = 0
## What the rows are while the player chooses an ingredient.
var candidates: Array[Stuff] = []

func _ready() -> void:
	MenuManager.register_menu(self)
	title.text = tr(title_text)
	recipes = GameManager.party.recipes.filter(func(known: Recipe): return allowed.is_empty() or allowed.has(known))
	best_button.pressed.connect(_on_best_pressed)
	mix_button.pressed.connect(_on_mix_pressed)
	for button: Button in [best_button, mix_button]:
		button.focus_entered.connect(_on_button_focused)
	if recipes:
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
	MemberMenu.close_list(list)
	list.get_child(maxi(recipes.find(recipe), 0)).grab_focus()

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
		var line := "%s x%d" % [tr(result.stuff.display_name), result.amount]
		if result.quality > 0:
			line += "  (%d)" % result.quality
		var line_color := "#ffd970" if result == current else "#ffffffaa" if result.quality <= quality else "#ffffff55"
		lines.append("[color=%s]%s%s[/color]" % [line_color, "> " if result == current else "   ", line])
	results.text = "\n".join(lines)
	mix_button.modulate.a = 1.0 if recipe.can_make(chosen, inventory) else 0.45

# --- Signals ---
func _on_recipe_focused(known: Recipe) -> void:
	state = States.RECIPE
	recipe = known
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
	state = States.PLACE
	hint.text = tr("What goes in?")
	MemberMenu.clear(list)
	description.text = tr(recipe.description)

func _on_best_pressed() -> void:
	chosen = recipe.pick(inventory, true)
	show_places()

func _on_mix_pressed() -> void:
	var result := recipe.make(chosen, inventory)
	if result == null:
		description.text = tr("You can't carry more.") if recipe.has_ingredients(chosen, inventory) else tr("Something is missing.")
		Audio.play_sfx(Audio.sounds.denied)
		return
	Audio.play_jingle(Audio.sounds.mixed)
	GameManager.quests.check()
	# The same again, if there is enough.
	if not recipe.has_ingredients(chosen, inventory):
		chosen = recipe.pick(inventory)
	show_places()
	description.text = tr("Made: %s x%d!") % [tr(result.stuff.display_name), result.amount]

func get_text(stuff: Stuff) -> String:
	return "%s (%s)" % [tr(stuff.description), describe(stuff)] if describe(stuff) else tr(stuff.description)
