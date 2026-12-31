# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Godot JRPG is a Godot 4.7 framework/addon for building 3D JRPGs with the look of the PS2, inspired by RPG Maker VX Ace. The plan is in `docs/PS2_JRPG_MAKER_PLAN.md`. All code lives under `addons/godot_jrpg/` and is written in GDScript.

## Commands

**Install third-party plugins (required after cloning):**
```
godot --headless -s plug.gd install
```

**Run the project:**
```
godot --path .
```

**Run headless (for simulation/testing):**
```
godot --headless --path .
```

**Run a specific test scene:**
```
godot --path . --scene addons/godot_jrpg/tests/battle/test_battle.tscn
```

**Run the automated tests (exit code 1 on failure):**
```
godot --headless --path . --scene res://addons/godot_jrpg/tests/run_tests.tscn
```
Add `-- --filter=<text>` to run only the tests whose `file.method` contains the text. After adding or moving files, run `godot --headless --import` first.

**Play the whole demo automatically (a few seconds, exit code 1 if it can't be finished):**
```
godot --headless --path . --fixed-fps 60 --scene res://addons/godot_jrpg/tests/playthrough/playthrough.tscn
```

Automated tests are `TestCase` scripts in `tests/unit/` and `tests/integration/` (inside `addons/godot_jrpg/`); any script or engine error during a test fails it. CI runs them on every push. The other folders in `tests/` are scenes to open by hand. The demo game is in `addons/godot_jrpg/demo/`; the tests use their own data, in `tests/data/`. Nothing outside `tests/` may depend on `tests/`.

## Architecture

### Autoloads (Singletons)

Registered in `project.godot`. These are always available globally:

- **`GameManager`** — state machine (`INTRO`, `TITLE`, `MAP`, `MAP_ACT`, `MENU`, `BATTLE`, `BATTLE_ACT`, `DIALOGUE`, `GAME_OVER`). Controls `can_open_menu` and `can_act` flags. Also handles save/load. `party` is a runtime copy; the one set in the editor is the starting party and must not change during play.
- **`MenuManager`** — stack-based menu system. Menus push/pop on a stack; manages process mode and focus history.
- **`SceneFlow`** — the only place that changes scenes: `change_scene()`, `start_battle()`, spawn points and fades.
- **`EventRunner`** — runs `CommandList` resources sequentially, awaiting commands marked `is_wait`.
- **`Audio`** — music with fades (`play_music()`, `play_jingle()`, `get_music_state()`), sounds and the ambience of maps. `Audio.sounds` is the `SystemSounds` of the game. Null is silent.
- **`UI`**, **`VFXManager`** — UI helpers and visual effects.

### Battle System

The rules and the screen are apart. `core/`, and the resources a battle uses, must not refer to nodes, autoloads or timers (`tests/unit/test_core.gd` checks it).

- **`BattleEngine`** (`core/battle/battle_engine.gd`) — the rules. `BattleEngine.new(settings, party, presenter, seed)`, then `await run()` returns a `Result`.
- **`BattlePresenter`** — `play(events)` shows an array of `BattleEvent`, `ask(request)` asks the player. `BattleUIPresenter` uses the 3D `BattleStage3D` and the menus of `BattleUI`; `HeadlessPresenter` shows nothing.
- **`BattleRequest`** — given to a controller to choose: `get_legal_actions()`, `get_target_groups(action)`, `preview(count, action, targets)`.
- **`BattleAction`** subclasses — `perform(engine)` does it; `forecast()` tells the preview what it does to the turn order.
- **`CTBScheduler`** — turns as in FFX: the wait is the delay (from speed, haste and slow) times the action's `rank`. The preview runs the same code on copies (`Battler.create_draft()`), so an effect that changes speed, status or turns needs a `forecast()`.
- **`BattleActionSwap`** — a member of `Party.reserve` takes the actor's place and acts in the same turn. It changes `engine.players`, never the party. `engine.fought` has everyone who took part.
- **Calling the monster team** — `BattleActionCallTeam`: `engine.helpers` (from `MonsterTeam`, set by `Battle`) take the place of the whole
  party, which waits in `engine.hosts`. The scheduler counts their turns (`start_visit()`), so the preview knows when they leave. Who acts may
  not be in `engine.battlers` anymore at the end of its turn. They come fully charged, for one `TeamSkill`. `BattleRules.helper_turns` and `helper_rest`, `BattleSettings.allows_monster_team`.
- **Moments** — `BattleSettings.moments` (`BattleMoment`) happen once each, between turns (`engine.play_moments()`): lines, music, `arrivals` and a skill. `engine.enemies` can grow during a battle; `engine.files` has the resource each enemy came from. The editor logic is `JRPGMoments`.
- **Focus and strong moves** — `Battler.focus` multiplies the next action that calls `engine.use_power()`: any new effect whose amount should grow must call it. A `Skill.is_strong` needs `Battler.charge` at 100. Change them with `engine.change_focus()` and `change_charge()`.
- **Team attacks** — `TeamSkill` (`resources/skills/team/`) and `BattleActionTeam`, whose actor can be any member. Each partner's part is a `JOINED_IN` event with a normal `BattleActionSkill`. `Party.team_skills` are the known ones, and `BondLog.apply_to()` adds the ones of the bonds. The `leader` and the partners can be `Enemy`s:
  then it is for the `TeamMonster`s that are like them, which list it in `team_skills`; `MonsterTeam.can_do()` says if they all fight, and `BrainTeamwork` uses it. Ask `action.get_parts()` who does each effect, and `action.get_effects()` for all of them: never `get_data().effects`.
- **After a defeat** — `SceneFlow.start_battle()` keeps the map, and `BattleBackup` gives the party back its state from before the battle if the player tries again (`BattleSettings.can_retry`). What a battle changes in a member or in the inventory has to be in it.
- **Status and counters** — effects give a status with `engine.add_status()`, which checks `TraitStatusCancel`, and kill with `engine.kill()`. `engine.perform()` lets the targets of an action that `is_close()` strike back; `take_turn()` applies `regenerate()` (poison is a negative HP Regen).
- **Surprises** — `BattleEngine.opening` gives one side the first turns. `Encounter3D.get_opening()` and `be_struck()` (from `FieldPlayer3D.strike()`), `EncounterTable` and `CommandStartBattle` decide it; `BattleSettings.allows_surprise` can refuse it.
- **`Difficulty`** (`resources/battle/difficulty/`) — traits for every enemy, and rates for XP and money. `GameManager.difficulty` is given to the engine as a parameter.
- **`BattleTransition`** (`resources/battle/transitions/`) — how the screen goes to a battle, played by `ScreenTransition`. The one of `BattleSettings`, or else of `ProjectOptions`. `Battle.set_speed()` applies the battle speed of the settings to `Engine.time_scale`, so nothing in a battle may set it.
- **Weak points** — `BattleEvent.affinities` has what the elements did. `BattleUI` shows it and remembers it in `GameManager.monsters`.
- **`BattleRules`** (`resources/battle/rules/`) — formulas and constants.

- **The screen of the battle** — `BattleTurnList` (faces, `Battler.face`, or a letter), `BattleActionMenu`, `BattleTargetPanel` and a `BattlePlayerUI` per member, with the looks `BattleRow`, `ActivePanel` and `MarkedPanel` of the theme. It is made for 1280 x 704 and shown at half size. The icons of skills and statuses are made by the scripts in the `source/` folders beside them.
- **`BattleStage3D`** (`nodes/battle/stage/`) — a scene with the scenery and the places of both sides, set in `BattleSettings.stage`. It has a `BattlerView3D` per battler and a `BattleCamera3D`. The map leaves the tree during a battle.
- A `Skill` has the look of its action: `animation` (any name of the model; a missing one falls back to `attack` or `cast`), `is_melee` and `vfx`, which can have a `projectile`.
- A `Status` shows itself with its group *Look*; `BattlerView3D.show_condition()` applies it, with the HP of the event. `turn_to()` can be stopped, so never await it.
- `BattleStage3D.clear_sight()` fades who stands before the next shot. `camera.show_all()` goes before the return home.

The engine calls `add_event()` for each change. The UI must read the values from the event, not from the battler, which may be ahead. `BattleVictory` shows the rewards from the events too (`BattleGrowth` has the levels and stats before and after); its `auto_time` keeps tests from waiting for a press. Random choices use only `engine.rng` / `request.rng`, so a seed repeats a battle.

### Actor / Battler Hierarchy

```
Actor (Resource)
  └── Battler
        ├── Player   — adds level, XP, PlayerClass, EquipmentSlots
        └── Enemy
```

`Battler` holds `Stats`, `status: Array[Status]`, `traits: TraitList`, and a `BattlerController`. Stats have base values plus level-growth values; final values go through `TraitAggregator`, which also adds the `stats_modifiers` of the equipment. `Actor.visual` is its `CharacterVisual3D` scene (`demo/characters/README.md`).

### Trait System

`TraitAggregator` (per battler) collects `TraitList` entries from: player class, all equipped items, all active statuses, and the battler's own traits. It exposes facade methods like `get_stat_modified()`, `get_elemental_damage_dealt_modified()`, etc.

`Trait` subclasses fall into three families:
- **Value traits** (`TraitStat`, `TraitDamageDealt`, `TraitElementDamageDealt`, …) — modify numeric values via `sum + multiplier`.
- **Flag traits** (`TraitFlag`, `TraitCanUseSkill`, …) — boolean restrictions.
- **Chance traits** (`TraitStatusChanceAttack`, …) — attach status effects on events.

Status durations count the turns of the battler that has them, and are chosen when the status is added.

Call `battler.refresh_traits()` after any equipment change, status change, or level-up. In formulas, read stats with the trait-aware getters (`get_attack()`, `get_max_hp()`…), not `stats.attack.get_value()`.

### Classes

`PlayerClass.levels` teach skills for the class points of the battles, and `mastery_traits` stay forever once they are all done. A `Player` has `player_class` and a `second_class`, which gives its skills but not its stats; `classes` are the unlocked ones. Read skills with `battler.get_skills()`, never `skills`: it adds the ones of classes and traits. `Player.can_equip()` asks the class (`weapon_types`, `closed_slots`...), and then the traits.

### Skill boards

`Player.skill_board` is a `SkillBoard` of `SkillPanel`s (`resources/skills/board/`). `learn_panel()` spends `get_skill_points()`, which are counted from the level minus the learned panels: only `learned_panels` (ids) and `bonus_skill_points` are saved. `HexGrid` has the maths and `HexPainter` the drawing, for the menu (`SkillBoardView`) and the editor (`editor/skill_board/`, with `JRPGBoards` as its logic).

### Formula System

All game-math uses pluggable `Formula extends Resource` objects with a `calculate(parameter)` method. Swap formulas in the inspector without touching game logic. Families:

- Damage: `FormulaHitChance`, `FormulaCriticalChance`, `FormulaDamage`, `FormulaCriticalDamage`
- Effect-specific: `FormulaEffectChance`, `FormulaEffectCriticalChance`, `FormulaEffectDamage`, `FormulaEffectCriticalDamage`
- Progression: `FormulaXP`, `FormulaStatGrowth`

Each formula family has several built-in implementations (e.g. RPG Maker-style, Pokémon-style, sigmoid, Fire Emblem-style).

### Controller System

`BattlerController.choose(request)` returns the action of a battler:
- `PlayerManualController` — asks the presenter, or follows `Player.order` (a `PartyOrder`, `resources/battle/orders/`) unless `presenter.is_taking_over()`.
- `PlayerNPCController`, `EnemyAIController` — call `brain.get_action(request)`. `BrainPlanner` scores every action and is what the orders use: a new effect needs its part in `get_hits()`, `get_care()` or `get_support()`. Other brains: `BrainDumb`, `BrainRandom`, `BrainSkills`, and `BrainTactics`, a list of `Tactic`s (what, to whom, when, how often). `Effect.is_useful(target)` keeps a tactic from wasting a turn: override it in a new effect.

### Maps, events and commands

- A map is an inherited scene of `nodes/maps/map_3d.tscn` (`Map3D`). `SceneFlow` opens it, and the map creates the player at a `Marker3D`; markers look to -Z, character models to +Z.
- A `MapExit3D` without a `spawn_point` arrives at the marker `From<name of the map it leaves>` (`MapExit3D.get_arrival_name()`), or else at `default_spawn`. `EventPlacer` makes that marker with each exit.
- `MapEvent3D` (an `Area3D`) runs a `CommandList` on `ACTION`, `TOUCH` or `AUTO`, and can depend on a switch. `EventRunner.run_event()` owns the flow, because the event may be freed meanwhile. Subclasses: `NPC3D`, `MapExit3D`, `Encounter3D`, `Chest3D`.
- `NPC3D` (`npc_3d.tscn`) is a person: movement, gestures, `remarks`, and `news` (a condition that shows a "!"). `MapEvent3D.prompt` is the text of `ActionPrompt3D`; turn an event with `turn_visual()` and call `stop_turning()` before turning it in another way.
- `GameManager.clock` (`GameClock`, always the same object) has the time. `Map3D.time_speed` moves it, `DayLight3D` applies the `DayLook` of a map or a battle stage on copies, `NPC3D.routines` move people, and `ConditionTime` asks. Listen to both `hour_changed` (people walk) and `jumped` (they are already there).
- `ONCE` and `VANISH` events are remembered in a switch named `<map file>/<node path>`: renaming either changes old saves.
- A command overrides `execute(context)`, which may use `await`; `context.cancel()` skips the rest of the list. They are in `resources/events/commands/`.
- `GameManager.get_switch()` / `set_switch()` and `get_variable()` / `set_variable()` are the state of the story. Dialogues (`demo/dialogues/`) can use them too.
- `Party.players` fight and `Party.reserve` wait: use `get_members()` for what concerns everybody. `Party.away` left the story and can come back.
- A command that opens a menu uses `EventRunner.show_menu()`.
- Random battles: an `EncounterTable` in `Map3D.encounters` or in an `EncounterZone3D` (one without a table is safe). `RandomEncounters` counts the metres of `FieldPlayer3D.walked`; `TraitEncounterRate` changes how many.
- `Recipe` (`resources/mixing/`): parts ask for one `Stuff` or an `IngredientKind`, and the `quality` of what the player puts in decides the `RecipeResult`. `Party.recipes` are the known ones. `CommandOpenMixing` opens `MenuMixing`. A thing to mix is an `Item` without effects.
- `CommandCamp` (`campfire_3d.tscn`): `CampScene3D` sits copies of the party on the markers `Seats`, and `Map3D.stand_ins` tells the dialogues who they are. `CharacterVisual3D.rest` is the pose after a gesture.
- `GatherPoint3D` draws from its `finds`, and grows again after `regrow_distance` metres. The variable with its `<map file>/<node path>` remembers when.
- `GameManager.quests` is the `QuestLog`: `Quest` files are data and never change, and the state is in the log. `CommandQuest` starts and advances them, `ConditionQuest` asks. A `QuestStep` with an `enemy` or a `condition` ends alone; a new condition that counts something overrides `get_progress()`.
- A `QuestStep` with a `delivery` never ends alone: `QuestLog.hand_in()` takes the things, for a `QuestBoard` or `CommandQuest`.
  `QuestBoard` (`resources/quests/`) is a list of `BoardRequest`s, and has all the rules of the board: `MenuBoard` and `NoticeBoard3D` only show it.
  A quest that comes back starts with `quests.start(quest, true)`. `CommandOpenMixing.pack()` keeps a `Dish` that somebody wants.
- `GameManager.monsters` is the `MonsterLog` (`resources/monsters/`): what the player knows about each enemy, by the path of its file, because battles use copies. `SceneFlow` counts the battles and `BattleUI` what was seen in them. `MonsterBook` is only the list and the order, and `MenuMonsters` shows both.
- Thieves: `EffectSteal` takes from `Enemy.pockets` (a runtime copy of `stealable`) with `engine.steal()`. A `Lock` on a `MapEvent3D` and
  `NPC3D.pockets` ask `Party.find_thief()` (`TraitThievery`). What an event does at once when it is used, like the lid of a chest, goes in
  `begin()`, not in `start()`, because a lock can stop it.
- `GameManager.bonds` is the `BondLog` (`resources/bonds/`): how near the hero is to each `Bond`, by the path of its file. A `BondLevel`
  with a scene waits for `CommandSpendTime`. What a bond gives goes in `Battler.added_traits`, with `apply_to()`, after every change of the party.
- `Outing` (`resources/bonds/`) belongs to a `Bond`: `CommandGoOut` shows it on another map with `SceneFlow.start_visit()` and `end_visit()`,
  and the map before waits outside of the tree. The answers change `context.mood` with `CommandDateMood`.
- `Recipe.work` is mixing, forging or cooking, and `MenuMixing` shows only one of them. The rules of the games inside are without a screen:
  `ForgeWork`, `CookTiming` and `FishingFight`. `ItemEquippable.get_improved(n)` is the "+n" of a thing: never duplicate one, or it won't stack or be saved.
- A `Dish` is eaten at once (`Party.eat()`), and gives traits through `BondLog.apply_to()` for some battles.
- `FishingSpot3D` (`nodes/fishing/`) has what bites; `FishingScene3D` shows it and `MenuFishing` plays it. `GameManager.fish` is the `FishLog`.
- `Map3D.scene_camera` (`nodes/camera/`) is the camera of the scenes: `show_view()`, then `release()`, which `EventRunner` does when an event ends. `CameraZone3D` is a fixed camera while the player is in it. Priorities: player 10, zone 20, scene 30.
- `DialogueBalloon` shows the faces of `GameManager.cast` (a `SpeakerCast`; a party member uses `Player.face`). A line can have `[#mood=...]`, `[#animation=...]` and `[#emote=...]` (`Emote3D`, pictures in `resources/dialogue/emotes/`). `BodyPose3D` nods and slumps over any animation. `CommandStartDialogue.shows_speakers` frames both.
- `CommandTalk` has `TalkLine`s, which become a dialogue at runtime: `to_script_line()` keeps any words from being read as syntax. `PartyChat` (in each `Map3D`) plays the `PartyTalkList`s of the map and of `GameManager`.
- Commands find characters by name with `context.find_character()` and move them with `CharacterMover`; `is_acting` tells the player and the events not to change their animation meanwhile.
- `PartyFollowers3D` (`Map3D.followers`): the party behind the player. They have no bodies and only copy its trail; `Map3D.shows_party` turns them off.
- `Mount` (`resources/field/`) is what `Party.mount` rides. `Riding3D` (`player.riding`) calls it, sits the player on it (`RiderPose3D`
  bends the legs over any animation) and steers. `EventRunner` puts the player on foot for every event without `keeps_mount`.
  `Encounter3D.be_trampled()` is for the weak ones, which give `Mount.xp_rate` of their XP once. Whoever sets the position or rotation of `FieldPlayer3D.model` has to leave it alone while `is_on()`.
- `WorldMap` and `WorldPlace` (`resources/field/`): the map of the land, `GameManager.world_map`. `MenuMap` shows it and `SceneFlow.travel()`
  goes to a place that was visited (the switch `<map file>/visited`, set by `Map3D`). `Map3D` refers to `MenuMap` only by its path, or the scripts load in a circle.
- `HallGame` (`resources/games/`): what is played for `Party.tokens`. The rules (`SlotMachine`, `PokerGame`, `PokerHand`) have no screen, and
  `nodes/ui/menu/games/` shows them. `GameTable3D` is one on a map. `PrizeCounter` is a `Shop` paid with tokens: the menu of the shops asks
  `shop.get_money()`, `pay()` and `get_stock()`, never `money` or `stock`. A constant of nested lists needs `Array[Array]`: with packed arrays it has wrong values.
- `Arena` (`resources/arena/`) has `ArenaRank`s: battles in a row, played by `CommandOpenArena`. A won rank is the switch `arena/<file>/<number>`.
  One with `fighters` on `MONSTERS` is for `GameManager.monster_team` (`MonsterTeam`, `resources/monsters/team/`): `create_party()` makes a
  `Party` of its `TeamMonster`s, each one a `Player` made from an `Enemy`, and `start_battle()` takes it as `team`. Such a battle has
  `engine.gives_rewards` off, and nothing in it may touch `GameManager.party`. `CommandRecruitMonster` after a battle recruits.
  `SceneFlow.start_battle()` with `can_be_lost` returns a defeat to the map, and whoever asked for it has to heal the party.
- `EffectTravel` (a skill or an item for the map) opens `MenuMap.open_to_fly()`, which pays when the party goes with `SceneFlow.fly()`.
  `PartyFlight3D` shows copies of the party meanwhile. `Map3D.allows_travel` is for the map alone, and `allows_flight` for this too.
- An `EncounterTable` with `is_visible` is for `RoamingEnemies` (`Map3D.roaming`), which puts `Encounter3D`s around the player; `RandomEncounters` skips it.
  `RandomEncounters.get_table_at()` says what a region has.
- `CornerMap` (`nodes/ui/corner_map/`, in `map_3d.tscn`): `MapCamera` takes a picture of the map from above, once, of what has the render
  layer 20 (`mark_scenery()`: no events and no characters). `find_goal()` is where a `QuestStep` leads. `Map3D` starts it with `call()`, or the scripts load in a circle.
- `PieceBatches` draws equal `.glb` pieces with a `MultiMesh` for each 32 m, and hides what is behind the fog when it is dense. The bodies stay in the pieces.
- `FieldPlayer3D.climb_step()` lifts the body on steps up to `STEP_HEIGHT`, and `rise` makes the model follow smoothly. `keep_safe()` brings back a player who falls out of the map.
- `Encounter3D` sees in a cone (`sight`, `sight_angle`) and only without a wall between, hears who runs behind it (`hearing`), and goes around things with `find_way()`.
- Physics layers: 1 World, 2 Events, 3 Characters.

### 3D look

- `nodes/field/`: `FieldPlayer3D` (camera-relative movement), `FollowCamera3D` (turns a third-person `PhantomCamera3D`), `BlobShadow3D`, and `GraphicsQuality`, which applies a `GraphicsPreset` (`resources/graphics/low|medium|high.tres`). Without a preset it uses the one in `GameSettings`, chosen in the settings menu.
- 3D surfaces use `resources/shaders/ps2/`: lighting per vertex, and baked shading in the vertex colours.
- `PhantomCamera3D` moves itself below a spring arm at runtime: keep a reference to it, don't look it up by path.
- `world_size` of the PS2 shader places a ground texture on the world, so pieces of ground continue each other.
- The meshes of the demo are made by the scripts in the `source/` folders: change the script, not the `.glb`.
- Music and sounds are made by the scripts in `assets/audio/source/`: change the script, not the `.ogg` or `.wav`.
- `demo/look_test/` is a test room and benchmark.

### Item / Equipment / Inventory

- `Stuff → Item` — consumable/passive items with `EffectList` and `TraitList`. `used_on` controls MAP/BATTLE/BOTH availability.
- `Stuff → ItemEquippable → Weapon/Armor/Shield/Head/Accessory`
- `EquipmentSlots` holds one slot per type. `Player.wear()` and `take_off()` move things from and to an `Inventory` and follow the rules (class, both hands); `change_equipment()` only puts them.
- `ItemEquippable.model` is shown in the hand by `CharacterVisual3D.show_equipment()`. A `Weapon` can have `elements`, `vfx`, `is_two_handed` and `other_hand_model`.
- `Inventory` stores `Dictionary[Item, int]` and `Dictionary[ItemEquippable, int]`.

### Menu System

`MenuManager` maintains a stack of `Control` menus. Opening a menu: instantiate → add as child of scene root → `MenuManager.register_menu()`. Closing: `queue_free()` → `MenuManager.unregister_menu()` auto-restores the previous menu and focus. Cancel input at the map level opens the main menu. A menu about one character extends `MemberMenu`: `previous` and `next` change who.

- `MenuAsk.ask()` asks a question over the open menu. `KeyHints` is a label with the names of keys or buttons (`{cancel}: back`): never write a key in a text.
- The looks are type variations of `game_theme.tres` (`Box`, `MenuRow`, `TitleLabel`, `HPBar`...). `WindowColors` turns the blues of the theme, so don't put blue boxes in a scene.
- A button of `Menu` needs an icon and a line in `Menu.DESCRIPTIONS`. `SaveList` is the base of `MenuSave` and `MenuLoad`.

### Editor tools

`editor/` (see its README): the Database, the event editor, `EventPlacer`, `JRPGValidator`, `JRPGProjectSetup`, `JRPGCharacterImport`.

- `database/catalog.gd` (`JRPGCatalog`) has the categories, icons and short notes of the Database: a new kind of file goes there, with an icon in `icons/`. `home.gd` is its first page.
- `forms/`: an `EditorInspectorPlugin` arranges the inspector of every game resource, also outside the Database. `JRPGForms` has the order, the labels, the `HOLDERS` (lists shown without their class) and `is_file_class()`. What a layout doesn't mention goes at the end. `ONLY_WITH` hides a property that some values of another one make useless, and `CHOICES` has better words for an enum. A new effect, trait or part of a list needs an `EDITOR_TEXT`. `instantiate_property_editor()` forgets the editors added before: make all of them first.
- `ui/picker.gd` is the window to choose anything by writing; `ui/tools.gd` has the buttons and the lists for it. Use them instead of long menus.
- `events/event_panel.gd` is the dock "Event": the commands, and for an `NPC3D` the tabs of `people/`. `JRPGPeople` has their logic without the editor, so it can be tested. Routines are changed on copies, because duplicated nodes share them. `map_view.gd` draws in the edited scene without an owner, so it is never saved.
- A `CommandList` inside of a resource, like the scene of a bond, is written in the same dock: `Tools.write_commands()`.
- `editor/scenes/`: the commands in time, with a preview. `JRPGScenePlan` has when each command happens and where the camera and everybody are at a second; what the game does too is in `SceneMath`. A new command that takes time or moves something needs its part in `JRPGScenePlan.read()`. The preview shows copies on their own render layer, so the map never changes.
- `editor/pieces/`: the dock "Pieces". `JRPGPieces` has the logic without the editor: every scene inside of a folder `pieces/<group>/` is one, and `GRIDS` and `NATURAL_GROUPS` say how a group is placed. They go to the node `Pieces` of the map. The ones of the demo are made by `demo/world/source/make_pieces.py`; what goes on the grid has its ends on whole metres.
- `Ground3D` (`nodes/maps/ground_3d.gd`) is a `@tool`, unlike other nodes: it makes its meshes (chunks of 16 m) and its collision from `heights` (one per metre) and `paint` (a compressed picture, 4 pixels per metre), without an owner, so scenes only save the numbers. `ps2_ground.gdshader` draws it: `cliff_end` is the slope that nobody can climb. A material in a folder `grounds/` is a look.
- The water of `Ground3D` (`has_water`, `water_level`) is a mesh with the depth in its UV, for `ps2_water.gdshader` (looks in folders `waters/`). There are no walls: `is_deep_at()` says where nobody goes (not on a bridge above it), `keep_dry()` turns the player along the shore, and NPCs, enemies and followers ask too. Who moves in a new way has to ask. `JRPGPieces.WATER_GROUPS` are the pieces that float.
- `editor/ground/`: the dock "Ground". `JRPGGround` has the brushes without the editor; `ground_painter.gd` changes the arrays of the node in place during a stroke, so it gives it copies first, for the undo. `find_standing()` says what goes up with the ground.
- `editor/world/`: the page "World map". `JRPGWorld` has the logic without the editor: it draws the picture of a map and finds its places.
  `demo/world/source/make_kingdom.tscn` makes the ground, the pieces and the picture of the land of the demo and keeps its events: change the script.
- The lists of the Database hide `JRPGLibrary.is_from_framework()` files (the pickers and *Find anything* don't): get what a list shows
  with `database.get_entries()`.
- `editor/tables/`: the tables of the Database. `JRPGTables` has the columns of each class and the sums (`+10%`) without the
  editor, and `database/table_page.gd` shows them. A new number that is worth comparing goes in `COLUMNS`.
- `editor/battle_test/`: how hard a battle is. `JRPGBalance` starts the game without a window, which plays the battles
  (`test_battle.gd`) and leaves the results in `.godot/`; it also explains them, without the editor. The Database shows them
  (`balance_page.gd`, `battle_report.gd`), and `expected_level` is the level they are tried at: the one of an `EncounterTable` is for all of
  its battles, so a result is kept by `JRPGBalance.get_key(battle, level)`.
- `editor/talk/`: `talk_editor.gd` takes the place of the inspector for `CommandTalk` and `CommandShowChoices`, and `party_talk_editor.gd` in the Database. `JRPGTalk` has their logic without the editor.
- `Battler.create_runtime_copy()` keeps levels, HP and MP: previews and simulations depend on it.
- An exported packed array needs a typed constant as its default, or the editor sees another type.
- Game scripts are not `@tool`: in the editor only `get()`/`set()` of exported properties and constants of scripts work on their objects. `in` misses empty properties: use `JRPGLibrary.has_property()`. New ones come from `JRPGLibrary.create()`.
- A new `Command` or `Condition` declares `EDITOR_MENU`, `EDITOR_TEXT` and, if something can't be empty, `EDITOR_REQUIRED`.
- The editor thinks that a new part without a path is of the open scene: `JRPGLibrary.name_parts()` gives it the one of its file. The Database does it after each change.
- Changes go through `EditorUndoRedoManager`; listen to `history_changed` and `version_changed` (undo).
- A scene made by a script inherits another only if its file already says it: `JRPGProjectSetup.inherit()`.
- `JRPGProjectSetup` makes new games and maps; `LOOKS` are the maps of the demo that a new one can look like, copied without their story. Lists show the files of the game before the ones of the addon: sort with `JRPGLibrary.is_before()`.
- `ProjectOptions` has the choices of a game (party, first map, title, cast). `tests/unit/test_validator.gd` fails if the demo has a problem.

### Third-Party plugins
- Never make changes in third-party plugins directories, only in addons/godot-jrpg.

### Other instructions
- Avoid solving problems with `await get_tree().process_frame`.
- Use methods in the form `_method` (with underline) only for methods connected to a signal, like `_on_signal_emmited`.
