# Demo characters

Made from [KayKit Adventurers](https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0) and
[KayKit Skeletons](https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Skeletons-1.0) by Kay Lousberg (CC0)
with `source/make_characters.py`, which keeps one set of gear and the animations the game uses.

To add your own character, make a scene whose root is a `CharacterVisual3D` with the model below it:

- The model looks to **+Z**, as glTF characters do, with its feet at the origin.
- Its `AnimationPlayer` has `idle`, `walk`, `run`, `attack`, `cast`, `item`, `hit`, `defend`, `ko`, `victory` and,
  if you like, `battle_idle`. A missing one is replaced by `idle`.
- These are optional too, and make battles livelier: `attack_2` (takes turns with `attack`), `cast_long` (great
  spells, filmed from near), `block`, `dodge` (also to leap back after a blow), `get_up` and `entrance` (an enemy when the battle starts).
- A skill can use any other one: write its name in the skill's `animation`. The demo has `stab`, `spin`, `bash`,
  `slam` and `taunt`. A character without it uses `attack` or `cast`.
- What is long and in a hand, like a sword, leaves a light when it swings.
- `attack_moment`, `cast_moment` and `item_moment` are when the action takes effect, in seconds.
  `other_moments` has the ones of the other animations.

Then set it as the `visual` of a player or an enemy.

What it holds in battle and on the map is the equipment of the player: the `model` of a weapon goes to the bone
`handslot.r`, and the one of a shield to `handslot.l` (*Equipment* has other names). Something without a model shows what
the character's own model has there. `source/make_weapons.py` makes the ones in `demo/weapons/`.
