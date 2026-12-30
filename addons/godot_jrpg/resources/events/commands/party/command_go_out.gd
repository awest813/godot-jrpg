## The hero goes somewhere with someone, and comes back. See [Outing].
class_name CommandGoOut extends Command

const EDITOR_MENU := "Party/Go out with someone"
const EDITOR_TEXT := "{bond} and the hero go out: {outing}"
const EDITOR_REQUIRED: PackedStringArray = ["bond", "outing"]
const FADE_TIME := 0.7
const PARTNER := "partner"
## Between the two, in metres.
const DISTANCE := 1.1
const CAMERA_DISTANCE := 4.2
const RESULT_TEXTS: Dictionary[Outing.Success, String] = {
	Outing.Success.AWKWARD: "It was a quiet way back.",
	Outing.Success.NICE: "You had a nice time together.",
	Outing.Success.WONDERFUL: "Neither of you will forget this day.",
}

@export var bond: Bond
@export var outing: Outing

static func create(_bond: Bond, _outing: Outing) -> CommandGoOut:
	var cmd := CommandGoOut.new()
	cmd.bond = _bond
	cmd.outing = _outing
	return cmd

func execute(context: CommandContext) -> void:
	var from := SceneFlow.get_active_scene() as Map3D
	if from == null:
		return
	var bonds: BondLog = GameManager.bonds
	var music := Audio.get_music_state()
	await Fade.fade_out(FADE_TIME).finished
	if outing.hour >= 0:
		GameManager.clock.go_to(outing.hour)
	# Also when it is the same map: they come back to where they were.
	var map: Map3D = SceneFlow.start_visit(outing.get_map_path() if outing.map else from.scene_file_path, outing.place)
	# The ground is there from the next step of the physics.
	await map.get_tree().physics_frame
	var partner := place_partner(map)
	show_both(map, partner)
	await Fade.fade_in(FADE_TIME).finished
	var visit := CommandContext.new(null, map)
	await EventRunner.run_in(outing.scene, visit)

	var success := outing.get_success(visit.mood)
	var level := bonds.get_level(bond)
	var is_better := bonds.add_outing(bond, outing, success, GameManager.clock.day)
	await CommandShowMessage.create(tr(RESULT_TEXTS[success])).execute(visit)
	if success == Outing.Success.WONDERFUL and is_better and outing.keepsake:
		GameManager.party.inventory.add_item(outing.keepsake)
		Audio.play_jingle(Audio.sounds.item_found)
		await CommandShowMessage.create(tr("To remember it by: %s.") % tr(outing.keepsake.display_name)).execute(visit)
	await Fade.fade_out(FADE_TIME).finished
	EventRunner.finish_view()
	SceneFlow.end_visit()
	Audio.restore_music(music)
	GameManager.change_game_state(GameManager.GameStates.MAP_ACT)
	bonds.apply_to(GameManager.party)
	await Fade.fade_in(FADE_TIME).finished
	if bonds.get_level(bond) > level:
		await CommandChangeBond.show_level(bond, context)

## At the right of the player, looking at the same thing.
func place_partner(map: Map3D) -> Node3D:
	if map.followers:
		map.followers.hide()
	var scene := bond.get_visual()
	if scene == null:
		return null
	var partner := scene.instantiate() as CharacterVisual3D
	partner.name = PARTNER
	map.add_child(partner)
	var angle := map.player.model.rotation.y
	partner.global_position = CharacterMover.get_ground(map, map.player.global_position - Vector3.RIGHT.rotated(Vector3.UP, angle) * DISTANCE)
	partner.global_rotation.y = angle
	partner.hold(partner.weapon_bone, null, null)
	partner.hold(partner.shield_bone, null, null)
	partner.add_child(BlobShadow3D.new())
	partner.play(partner.rest)
	# The dialogues find a member of the party there.
	if bond.player:
		map.stand_ins[GameManager.party.find_member(bond.player)] = partner
	return partner

## From the place of the camera, or else from in front of them.
func show_both(map: Map3D, partner: Node3D) -> void:
	var marker := map.find_child(outing.view, true, false) as Node3D if outing.view else null
	if marker:
		map.scene_camera.show_view(marker.global_transform, 0.0)
	elif partner:
		var middle := (map.player.global_position + partner.global_position) / 2.0 + Vector3.UP * 1.1
		map.scene_camera.show_view(map.scene_camera.get_view(middle, map.player.model.global_basis.z + Vector3.UP * 0.12, CAMERA_DISTANCE), 0.0)
