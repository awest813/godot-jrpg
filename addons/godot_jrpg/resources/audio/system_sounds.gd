## The sounds and the music that the game uses by itself. An empty one is silent. A game can have its own:
## see [ProjectOptions].
class_name SystemSounds extends Resource

@export_group("Menus")
@export var cursor: SFX
@export var select: SFX
@export var cancel: SFX
## Something that can't be done.
@export var denied: SFX
@export var equip: SFX
## A panel of a skill board was learned.
@export var panel_learned: SFX
## Buying and selling.
@export var buy: SFX
@export var save: SFX
## The voice of the dialogues. See [member Speaker.voice_pitch].
@export var text: SFX

@export_group("Maps")
## When the map has none.
@export var footstep: SFX
## Steps in shallow water. Without it, they sound as on the ground.
@export var wade: SFX
@export var chest: SFX
## A [Lock] opens.
@export var unlock: SFX
## Picking something up.
@export var gather: SFX
## A gift that someone likes.
@export var gift: SFX
## A smith hits the metal, and hits just the right place.
@export var hammer: SFX
@export var hammer_perfect: SFX
## Something falls in the water.
@export var splash: SFX
## A fish bites.
@export var bite: SFX
## The line of the fishing rod comes back.
@export var reel: SFX
## Something is in the pan.
@export var sizzle: SFX
## A battle starts.
@export var encounter: SFX
@export var quest_news: SFX
@export var fly: SFX
@export var land: SFX
## A slot machine starts, and one of its reels stops.
@export var reels: SFX
@export var reel_stop: SFX
## The party gets tokens, and a lot of them.
@export var tokens: SFX
@export var jackpot: SFX
## A playing card is turned.
@export var card: SFX
@export var item_found: Music
@export var quest_done: Music
@export var inn: Music
## Something was made out of ingredients.
@export var mixed: Music

@export_group("Battles")
## A blow, when the weapon has no sound.
@export var hit: SFX
@export var critical: SFX
@export var miss: SFX
@export var block: SFX
@export var defend: SFX
@export var cast: SFX
@export var heal: SFX
## A stat rose, or the next turn is closer.
@export var boost: SFX
@export var weaken: SFX
@export var focus: SFX
## Someone starts a strong move.
@export var strong_move: SFX
@export var player_down: SFX
@export var enemy_down: SFX
## A player has to choose.
@export var turn: SFX
@export var swap: SFX
@export var escape: SFX
@export var money: SFX
## Something was stolen.
@export var stolen: SFX
@export var level_up: Music

@export_group("Music")
@export var title_music: Music
## When the [BattleSettings] have none.
@export var battle_music: Music
@export var victory_music: Music
@export var game_over_music: Music
