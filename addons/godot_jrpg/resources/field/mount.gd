## An animal or a thing that the player rides on the maps, like a horse. The party has one at a time ([member Party.mount]),
## and [CommandSetMount] gives it. See [Riding3D].
class_name Mount extends Resource

@export var display_name: String
@export_multiline var description: String
## Its root is a [MountVisual3D].
@export var visual: PackedScene
## In metres per second. The player runs at 4.6.
@export_range(0.5, 30.0, 0.1) var run_speed: float = 8.5
@export_range(0.5, 10.0, 0.1) var walk_speed: float = 2.4
## In degrees per second. A big animal turns slowly.
@export_range(30.0, 720.0, 5.0) var turn_speed: float = 210.0
## How often random battles start while riding it: 0 is never, and 1 as often as on foot.
@export_range(0.0, 1.0, 0.05) var encounter_rate: float = 0.5
## Running, it knocks over the enemies whose battle gives less than this part of the XP for the next level of the leader. 0
## knocks over nobody. An [Encounter3D] can decide it by itself.
@export_range(0.0, 1.0, 0.01) var knocks_below: float = 0.2
## The part of the XP of their battle that each member gets for that, once for each group.
@export_range(0.0, 1.0, 0.05) var xp_rate: float = 0.5
@export_group("Sounds")
## When the player calls it.
@export var call_sound: SFX
@export var hoof_sound: SFX
