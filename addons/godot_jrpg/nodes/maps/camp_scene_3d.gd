## The party around a fire while they camp. It sits a copy of each member on the [Marker3D]s of the node
## "Seats" of the event, or in a circle without them, and it hides the player. The camera goes to the marker
## "View", if there is one. Freeing it puts everything back. See [CommandCamp].
class_name CampScene3D extends Node3D

const RADIUS := 1.7
const SEATS := 4
const CAMERA_HEIGHT := 0.7
const CAMERA_DISTANCE := 5.0

var map: Map3D
var fire: Node3D

func _init(_map: Map3D, _fire: Node3D) -> void:
	map = _map
	fire = _fire
	name = "CampScene"

func _ready() -> void:
	var places := find_places()
	for member in GameManager.party.get_members():
		if member.visual and places:
			seat(member, places.pop_front())
	map.player.hide()
	var view := fire.get_node_or_null("View") as Node3D
	map.scene_camera.show_view(view.global_transform if view else get_view(), 0.0)

func _exit_tree() -> void:
	map.stand_ins.clear()
	map.player.show()
	map.scene_camera.release(0.0)

## Where they sit. They look to the fire.
func find_places() -> Array[Vector3]:
	var places: Array[Vector3] = []
	var seats := fire.get_node_or_null("Seats")
	if seats:
		for marker: Node3D in seats.get_children():
			places.append(marker.global_position)
		return places
	for i in SEATS:
		var angle := fire.global_rotation.y + PI + (i - (SEATS - 1) / 2.0) * TAU / 6.0
		places.append(fire.global_position + Vector3(sin(angle), 0.0, cos(angle)) * RADIUS)
	return places

func get_view() -> Transform3D:
	return map.scene_camera.get_view(fire.global_position + Vector3.UP * CAMERA_HEIGHT, fire.global_basis.z + Vector3.UP * 0.35, CAMERA_DISTANCE)

func seat(member: Player, place: Vector3) -> void:
	var visual := member.visual.instantiate() as CharacterVisual3D
	add_child(visual)
	visual.global_position = CharacterMover.get_ground(self, place)
	visual.face(fire.global_position)
	# Nobody eats with a sword in the hand.
	visual.hold(visual.weapon_bone, null, null)
	visual.hold(visual.shield_bone, null, null)
	visual.add_child(BlobShadow3D.new())
	if visual.has(CharacterVisual3D.SIT):
		visual.rest = CharacterVisual3D.SIT
		visual.play(visual.rest, 1.0, 0.0)
		# Not all at the same time.
		visual.animation_player.advance(randf() * visual.get_length(visual.rest))
	map.stand_ins[member] = visual
