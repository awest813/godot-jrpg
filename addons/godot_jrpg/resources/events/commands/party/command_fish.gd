## The player fishes until they leave. [FishingSpot3D] runs it by itself.
class_name CommandFish extends Command

## Nobody has to choose it: it needs its spot.
const EDITOR_MENU := ""
const MENU := "res://addons/godot_jrpg/nodes/fishing/menu_fishing.tscn"

func execute(context: CommandContext) -> void:
	var spot := context.source as FishingSpot3D
	var map := SceneFlow.get_active_scene() as Map3D
	if spot == null or map == null:
		return
	var rod := FishingRod.find_best(GameManager.party.inventory)
	if rod == null:
		await CommandShowMessage.create(tr("Something moves in the water. With a fishing rod, you could catch it.")).execute(context)
		return
	if not spot.has_fish():
		await CommandShowMessage.create(tr("The water is still. The fish will be back later.")).execute(context)
		return
	var scene := FishingScene3D.new(map, spot, rod)
	map.add_child(scene)
	var menu := (load(MENU) as PackedScene).instantiate() as MenuFishing
	menu.spot = spot
	menu.rod = rod
	menu.scene = scene
	await EventRunner.show_menu(menu)
	scene.queue_free()
	GameManager.quests.check()
