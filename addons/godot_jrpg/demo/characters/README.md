# Demo characters

Made from [KayKit Adventurers](https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0) and
[KayKit Skeletons](https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Skeletons-1.0) by Kay Lousberg (CC0)
with `source/make_characters.py`, which keeps one set of gear and the animations the game uses.

To add your own character, make a scene whose root is a `CharacterVisual3D` with the model below it:

- The model looks to **+Z**, as glTF characters do, with its feet at the origin.
- Its `AnimationPlayer` has `idle`, `walk`, `run`, `attack`, `cast`, `item`, `hit`, `defend`, `ko`, `victory` and,
  if you like, `battle_idle`. A missing one is replaced by `idle`.
- `attack_moment`, `cast_moment` and `item_moment` are when the action takes effect, in seconds.

Then set it as the `visual` of a player or an enemy.
