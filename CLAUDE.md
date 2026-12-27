# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Godot JRPG is a Godot 4.7 framework/addon for building classic 2D JRPGs, inspired by RPG Maker VX Ace. All code lives under `addons/godot_jrpg/` and is written in GDScript.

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

Automated tests are `TestCase` scripts in `tests/unit/` and `tests/integration/` (inside `addons/godot_jrpg/`); any script or engine error during a test fails it. CI runs them on every push. The other folders in `tests/` are scenes to open by hand. The default game data (party, classes, enemy, encounter) is in `addons/godot_jrpg/demo/`, and nothing outside `tests/` may depend on `tests/`.

## Architecture

### Autoloads (Singletons)

Registered in `project.godot`. These are always available globally:

- **`GameManager`** — state machine (`INTRO`, `TITLE`, `MAP`, `MAP_ACT`, `MENU`, `BATTLE`, `BATTLE_ACT`, `DIALOGUE`, `GAME_OVER`). Controls `can_open_menu` and `can_act` flags. Also handles save/load. `party` is a runtime copy; the one set in the editor is the starting party and must not change during play.
- **`MenuManager`** — stack-based menu system. Menus push/pop on a stack; manages process mode and focus history.
- **`SceneFlow`** — the only place that changes scenes: `change_scene()`, `start_battle()`, spawn points and fades.
- **`EventRunner`** — runs `CommandList` resources sequentially, awaiting commands marked `is_wait`.
- **`Audio`**, **`UI`**, **`VFXManager`** — audio playback, UI helpers, and visual effects.

### Battle System

The rules and the screen are apart. `core/`, and the resources a battle uses, must not refer to nodes, autoloads or timers (`tests/unit/test_core.gd` checks it).

- **`BattleEngine`** (`core/battle/battle_engine.gd`) — the rules. `BattleEngine.new(settings, party, presenter, seed)`, then `await run()` returns a `Result`.
- **`BattlePresenter`** — `play(events)` shows an array of `BattleEvent`, `ask(request)` asks the player. `BattleUIPresenter` uses the 2D `BattleUI`; `HeadlessPresenter` shows nothing.
- **`BattleRequest`** — given to a controller to choose: `get_legal_actions()`, `get_target_groups(action)`, `preview(count, action, targets)`.
- **`BattleAction`** subclasses — `perform(engine)` does it; `forecast()` tells the preview what it does to the turn order.
- **`CTBScheduler`** — turns as in FFX: the wait is the delay (from speed, haste and slow) times the action's `rank`. The preview runs the same code on copies (`Battler.create_draft()`), so an effect that changes speed, status or turns needs a `forecast()`.
- **`BattleRules`** (`resources/battle/rules/`) — formulas and constants.

The engine calls `add_event()` for each change. The UI must read the values from the event, not from the battler, which may be ahead. Random choices use only `engine.rng` / `request.rng`, so a seed repeats a battle.

### Actor / Battler Hierarchy

```
Actor (Resource)
  └── Battler
        ├── Player   — adds level, XP, PlayerClass, EquipmentSlots
        └── Enemy
```

`Battler` holds `Stats`, `status: Array[Status]`, `traits: TraitList`, and a `BattlerController`. Stats have base values plus level-growth values; final values go through `TraitAggregator`.

### Trait System

`TraitAggregator` (per battler) collects `TraitList` entries from: player class, all equipped items, all active statuses, and the battler's own traits. It exposes facade methods like `get_stat_modified()`, `get_elemental_damage_dealt_modified()`, etc.

`Trait` subclasses fall into three families:
- **Value traits** (`TraitStat`, `TraitDamageDealt`, `TraitElementDamageDealt`, …) — modify numeric values via `sum + multiplier`.
- **Flag traits** (`TraitFlag`, `TraitCanUseSkill`, …) — boolean restrictions.
- **Chance traits** (`TraitStatusChanceAttack`, …) — attach status effects on events.

Status durations count the turns of the battler that has them, and are chosen when the status is added.

Call `battler.refresh_traits()` after any equipment change, status change, or level-up. In formulas, read stats with the trait-aware getters (`get_attack()`, `get_max_hp()`…), not `stats.attack.get_value()`.

### Formula System

All game-math uses pluggable `Formula extends Resource` objects with a `calculate(parameter)` method. Swap formulas in the inspector without touching game logic. Families:

- Damage: `FormulaHitChance`, `FormulaCriticalChance`, `FormulaDamage`, `FormulaCriticalDamage`
- Effect-specific: `FormulaEffectChance`, `FormulaEffectCriticalChance`, `FormulaEffectDamage`, `FormulaEffectCriticalDamage`
- Progression: `FormulaXP`, `FormulaStatGrowth`

Each formula family has several built-in implementations (e.g. RPG Maker-style, Pokémon-style, sigmoid, Fire Emblem-style).

### Controller System

`BattlerController.choose(request)` returns the action of a battler:
- `PlayerManualController` — asks the presenter.
- `PlayerNPCController`, `EnemyAIController` — call `brain.get_action(request)`. Brains: `BrainDumb`, `BrainRandom`.

### Event / Command System

Map events use `Event` nodes with an `EventBus` child. Triggering an event runs a `CommandList` through `EventRunner`. A command overrides `execute(context)`, which may use `await`; `context.cancel()` skips the rest of the list. Built-in `Command` subclasses: `CommandStartBattle`, `CommandChangeScene`, `CommandStartDialogue`, `CommandPlaySFX`, `CommandCameraShake`, `CommandWait`, `CommandChangeFace`.

### 3D field (used only by the look test for now)

- `nodes/field/`: `FieldPlayer3D` (camera-relative movement), `FollowCamera3D` (turns a third-person `PhantomCamera3D`), `BlobShadow3D`, and `GraphicsQuality`, which applies a `GraphicsPreset` (`resources/graphics/low|medium|high.tres`).
- 3D surfaces use `resources/shaders/ps2/`: lighting per vertex, and baked shading in the vertex colours.
- `PhantomCamera3D` moves itself below a spring arm at runtime: keep a reference to it, don't look it up by path.
- `demo/look_test/` is the test room and benchmark. Its `source/` scripts make the meshes and textures.

### Item / Equipment / Inventory

- `Stuff → Item` — consumable/passive items with `EffectList` and `TraitList`. `used_on` controls MAP/BATTLE/BOTH availability.
- `Stuff → ItemEquippable → Weapon/Armor/Shield/Head/Accessory`
- `EquipmentSlots` holds one slot per type; `Player.change_equipment()` swaps items and refreshes the trait aggregator.
- `Inventory` stores `Dictionary[Item, int]` and `Dictionary[ItemEquippable, int]`.

### Menu System

`MenuManager` maintains a stack of `Control` menus. Opening a menu: instantiate → add as child of scene root → `MenuManager.register_menu()`. Closing: `queue_free()` → `MenuManager.unregister_menu()` auto-restores the previous menu and focus. Cancel input at the map level opens the main menu.

### Third-Party plugins
- Never make changes in third-party plugins directories, only in addons/godot-jrpg.

### Other instructions
- Avoid solving problems with `await get_tree().process_frame`.
- Use methods in the form `_method` (with underline) only for methods connected to a signal, like `_on_signal_emmited`.
