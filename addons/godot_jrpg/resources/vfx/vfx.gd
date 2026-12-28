class_name VFX extends Resource

## A 3D scene placed on the target. Its GPUParticles3D play once.
@export var vfx_node: PackedScene
## A 3D scene that flies from the user to the target first. It looks to -Z.
@export var projectile: PackedScene
## In metres per second.
@export var projectile_speed: float = 13.0
## Heard when it reaches the target.
@export var sound: SFX
## Heard when the user begins. Empty is the one of the spells, in [SystemSounds].
@export var start_sound: SFX
## Flash on the target.
@export var target_flash: BattlerFlash
## Flash applied to the entire screen.
@export var screen_flash: FlashEffect
