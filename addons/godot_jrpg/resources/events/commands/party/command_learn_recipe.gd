## Teaches a recipe and tells the player. One that is known does nothing.
class_name CommandLearnRecipe extends Command

const EDITOR_MENU := "Party/Teach a recipe"
const EDITOR_TEXT := "Teach the recipe {recipe}"
const EDITOR_REQUIRED: PackedStringArray = ["recipe"]

@export var recipe: Recipe

func execute(context: CommandContext) -> void:
	if GameManager.party.learn_recipe(recipe):
		Audio.play_jingle(Audio.sounds.item_found)
		await CommandShowMessage.create(tr("New recipe: %s!") % tr(recipe.display_name)).execute(context)
