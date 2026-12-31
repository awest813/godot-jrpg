# Godot JRPG

![godot-icon|128](icon.svg)

*This is a work-in-progress project*.

Godot JRPG is a framework for building 3D JRPGs (Japanese Role Playing Games) with the look of the PlayStation 2 in the
Godot game engine, inspired by RPG Maker.

![](docs/screenshots/town.jpg)
![](docs/screenshots/battle.jpg)
![](docs/screenshots/transition.jpg)
![](docs/screenshots/road.jpg)
![](docs/screenshots/boss.jpg)
![](docs/screenshots/camp.jpg)

## What Godot JRPG is?

- A framework built in Godot for JRPGs with visible enemies on the map and turn-based battles, like Final Fantasy X;
- A framework inspired by RPG Maker, specially RPG Maker VX Ace;
- A flexible tool which can be extended with code.

## What Godot JRPG is not?

- A "one-size-fits-all" tool for building RPGs. It isn't made for action RPGs, for example. You can use it as a base and extend the code;
- A finished maker, yet. A small game can be made [without code](addons/godot_jrpg/editor/README.md), and the
  [plan](docs/PS2_JRPG_MAKER_PLAN.md) says what comes next.

## Play the demo

Install it as below, then run the project. "The Old Road" goes from a village to a boss in about 10 to 15 minutes, and
its files are in `addons/godot_jrpg/demo/`.

| | Keyboard | Controller |
|---|---|---|
| Move | WASD or arrows | Left stick or d-pad |
| Walk slowly | Shift | Left stick, a little |
| Camera | Q and E, or the right mouse button | Right stick |
| Camera behind the player | R | Right stick, pressed |
| Talk with the party | T | Y |
| Map of the world | M | Select |
| Call the horse, get off | F | X |
| Talk, open, confirm | Enter, Space or C | A |
| Menu, cancel | Esc, X or Backspace | B |

## Make a game

The [editor tools](addons/godot_jrpg/editor/README.md) have a step-by-step for a first game with two maps and a boss.

![The event editor](addons/godot_jrpg/assets/screenshots/editor_events.png)

## Install

1. Clone repository or install via [Godot Asset Store](https://godotengine.org/asset-library/asset)
2. Install *[gd-plug](https://godotengine.org/asset-library/asset/962)* plugin via [Godot Asset Store](https://godotengine.org/asset-library/asset)
3. Execute: `godot --headless -s plug.gd install` to install third-party plugins.

The project needs Godot 4.7. To check the installation, run the [automated tests](addons/godot_jrpg/tests/README.md).

## Documentation

If you have any question, you can:

- Read the [documentation](addons/godot_jrpg/docs/README.md) (work-in-progress);
- Press F1 in Godot and search for the class name (work-in-progress).

## Structure

The project is structured in: 

- Assets
- Docs
- Editor
- Nodes
- Resources
- Tests

## Features

- Tools inside Godot: a database, an event editor, a battle editor, and a check that finds mistakes
- 3D maps with a follow camera, people, chests, exits, save points and enemies that chase the player
- The party walks behind the leader
- Surprise attacks: strike an enemy on the map before it sees you, and don't let it come from behind
- Battle transitions: the map swirls, breaks like glass or is cut in slices, for each battle
- Random battles by map or by area, with weights, conditions and equipment that changes how many there are
- Gathering on the maps, and recipes where better ingredients give better results
- Original music and sounds: themes for places and battles that fade and resume, footsteps, weapons, spells and voices
- Quests with steps, hunts, rewards, a log, and news on the screen
- Fast travel from the world map, with a spell or with an item
- A hall with slot machines, poker and a counter with prizes
- An arena with ranks of battles in a row
- Monsters that join after losing a battle, and fight in a league of their own
- Notice boards with requests: hunts, things to bring and dishes to cook
- Events made of commands, switches, and dialogues with choices
- Cutscenes on a timeline, with a preview in the editor: shots taken from the 3D view, and walks drawn on the map
- Fixed cameras, camera movements in the scenes, and dialogues with faces, moods, animations and a log
- Classes that teach skills, a second class, and weapons that are seen in the hands
- Camps on the way, where the party rests until morning, talks around the fire and mixes recipes
- Skill boards: hexagons to learn with the skill points of the levels, and an editor that draws them
- Turn-based battles where fast actions bring the next turn closer, with a preview of the turn order
- Bosses that talk, call for help or come back in another form in the middle of the battle
- Orders for the party, like healing first or saving MP: each member can fight alone, and you can take a turn back
- Strong moves that charge by fighting, and turns spent to make the next blow stronger
- Battles that run without a screen, for tests and balance
- Traits, status, elements, equipment, items and skills
- Formulas for damage, hit chance, criticals, levels and stats that can be swapped in the inspector
- Menus for keyboard and gamepad, save and load, a screen for the rewards of a battle, and settings with three graphics presets and the colour of the windows

The [plan](docs/PS2_JRPG_MAKER_PLAN.md) has what is done and what is missing.

## Dependencies

This addon uses third-party plugins. You can install all at once using [gd-plug](https://github.com/imjp94/gd-plug).

- [Phantom Camera](https://godotengine.org/asset-library/asset/1822), 
- [Dialogue Manager](https://godotengine.org/asset-library/asset/3654)
- [Godot Safe Resource Loader](https://godotengine.org/asset-library/asset/2249)
- [gd-plug - Plugin Manager](https://godotengine.org/asset-library/asset/962)
- [gd-plug-ui - Plugin Manager UI](https://godotengine.org/asset-library/asset/1926)
- [Universal Fade](https://godotengine.org/asset-library/asset/1454)

## Credits

### 3D characters

- [KayKit Adventurers](https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0) and [KayKit Skeletons](https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Skeletons-1.0) by Kay Lousberg, under CC0

### Music

- Original tunes, played with the instruments of FluidR3 GM by Frank Wen, under MIT ([license](THIRD_PARTY.md))

### Sprites

- For the tileset: [Hyptosis and Zabin](https://opengameart.org/content/lots-of-free-2d-tiles-and-sprites-by-hyptosis) under CC-BY 3.0 [license](https://creativecommons.org/licenses/by/3.0/);
- For the characters: [wulax](https://opengameart.org/users/wulax) under OGA-BY 3.0 [license](https://static.opengameart.org/OGA-BY-3.0.txt)
- For the battle background: [Nidhoggn](https://opengameart.org/users/nidhoggn) under CC0  [license](https://creativecommons.org/publicdomain/zero/1.0/)
- For the battle enemies: [CharlesGabriel](http://cgartsenal.blogspot.com/) under CC-BY 3.0 [license](https://creativecommons.org/licenses/by/3.0/)
- For the players faces: [CharlesGabriel](http://cgartsenal.blogspot.com/) under CC-BY 3.0 [license](https://creativecommons.org/licenses/by/3.0/)
- For the icons: [Lorc](http://www.reddit.com/user/Lorc) under CC-BY 3.0 [license](https://creativecommons.org/licenses/by/3.0/)
- For the game over background: [Ironthunder](https://opengameart.org/users/ironthunder) under CC-BY 3.0 [license](https://creativecommons.org/licenses/by/3.0/)

### Addons

- [derkork/godot-safe-resource-loader](https://github.com/derkork/godot-safe-resource-loader)
- [nathanhoad/godot_dialogue_manager](https://github.com/nathanhoad/godot_dialogue_manager)
- [imjp94/gd-plug](https://github.com/imjp94/gd-plug)
- [imjp94/gd-plug-ui](https://github.com/imjp94/gd-plug-ui)
- [KoBeWi/Godot-Universal-Fade](https://github.com/KoBeWi/Godot-Universal-Fade)
- [ramokz/phantom-camera](https://github.com/ramokz/phantom-camera) 
