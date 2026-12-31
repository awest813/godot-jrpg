# Audit and plan: from 2D JRPG framework to 3D PS2-style JRPG maker

Audited at commit `7d80e96` on Godot 4.7-stable. Paths are relative to `addons/godot_jrpg/`.

**[ran]** = reproduced by running it in a scratch copy. **[read]** = found by reading the code.

## 1. Verdict

It is a usable base for the **rules and data**, but not yet for a 3D game or a maker.

| Area | Decision | Why |
|---|---|---|
| Stats, traits, formulas, items, equipment, status, skills | **Keep, fix** | Data-driven and dimension-agnostic, but several parts are not wired into combat |
| Battle phases, action pool | **Replace the round flow, keep the actions** | FFX-style turns resolve one action at a time, so a round-wide pool no longer fits; `BattleAction` types and targeting rules carry over |
| `BattleSignals` (75 signals), `BattleUI` | **Replace** | Typed around `Control`, `Vector2` and focus state |
| `Command` / `CommandList` / `EventRunner` | **Keep the concept, rebuild the runner** | Right model for a maker; too small and can hang |
| Menus | **Keep, restyle** | Screen-space, so they mostly work over 3D; remove `Camera2D` centring |
| `Map`, `MapPlayer`, `GridEntity`, tilesets | **Replace** | Entirely 2D: tile steps, four directions, `ShapeCast2D` |
| Save/load | **Rebuild** | Does not save party progress |
| Database editor | **Build** | A mock-up: the "new enemy" button only prints a message |

There are 269 scripts and about 7,600 lines, so replacing the presentation layer is affordable.

## 2. Audit findings

### 2.1 Fix first: the core loop is broken

1. **Every battle uses the test encounter, and never returns to the map. [ran]**
   `Battle.initialize()` (`nodes/battle/battle.gd:18`) awaits `InputManager.input_setup_complete`,
   which was already emitted at startup. The code after it never runs. A battle requested with 1 enemy
   started with the scene's default 3, and `battle_finished` had not fired 30 seconds after victory was triggered,
   although the victory phase itself completed. Separately, the engine's `_ready()` starts the battle before `initialize()` is called,
   so removing the `await` alone is not enough: settings must be set before the node enters the tree.
2. **Saves lose progress. [ran]** The save file stores the party as a reference to
   `tests/actors/test_party.tres`. Money set to 98765 was not in the file. Levels, HP, inventory and
   equipment live in the same resource.
3. **Equipment and stat traits do not affect combat. [ran]** A +500 attack weapon raised
   `get_attack()` from 10 to 510, but damage stayed at 20. Formulas and turn order read
   `stats.x.get_value()` instead of the trait-aware getters.
4. **Battles without visuals hang. [ran]** `BattleActionAttack` awaits `damage_finished`, which only UI
   nodes emit. This blocks simulation and automated battle tests.
5. **A waited command that finishes immediately hangs its event. [ran]** `EventRunner` calls `resolve()`
   and only then awaits `finished`. Reproduced with a waited `CommandPlaySFX`. `CommandCameraShake` has
   the same shape, and `CommandChangeFace` never emits at all [read].

### 2.2 Rules bugs

- `FormulaHitChanceFireEmblem` and `FormulaHitChanceProportion` do arithmetic on `Stat` objects and raise
  script errors. [ran]
- `FormulaHitChanceSigmoid` uses the attacker's evasion, not the defender's. [read]
- `FormulaEffectChanceBasic` returns the defender's dodge as the *hit* chance, on a 0-100 scale where 0-1
  is expected (it returned 10.0). [ran]
- `EffectStatModifier` defaults to `"Attack"` but lookup keys are lowercase, so the default buff does
  nothing. Buff durations never count down: a 1-turn buff was still active after 5 turns. [ran]
- Effect criticals are rolled twice, so a 50% chance behaves as 25%. [read]
- HP and MP clamp to base stats, ignoring max-HP/MP traits. [read]
- The battle skill menu does not check MP. The map menu does. [read]

### 2.3 Present in data but not wired up [read]

Run button, status-on-hit and status-on-defend chances, skill/equipment restriction traits, HP/MP
regeneration, reflection, counter-attack, step-based status expiry, play time and step counters, and
switches (saved, but no command reads or writes them). Enemies only basic-attack random targets.

Since then all of it works.

### 2.4 Architecture problems for 3D

- **Logic depends on UI.** `BattleEngine` emits `Control.FocusMode` values and calls
  `gui_get_focus_owner()`. `PlayerManualController` picks a target group by checking which `Control` has focus.
- **Battlers have no visual abstraction.** `Enemy.sprite`, `EnemySettings.position/size` and
  `BattleEnemyUI` assume a textured button. Players have no battlefield presence, only a face portrait.
- **Definition and runtime state share one resource.** `Player` holds both the authored character and
  current HP/XP. This is the root of the save bug and lets a playthrough mutate project assets in memory.
- **Pacing is hard-coded** as `create_timer(1.0-2.0)` inside phases and actions, so animations cannot
  drive timing.
- **Two scene-change paths.** New games go through `Director`; loading calls `change_scene_to_file()`,
  which discards it. `CommandWait` then has no `Director` to use.
- **Framework depends on test data.** Seven scenes under `nodes/` reference `tests/`.

### 2.5 Project health

- No automated tests or CI. Test scenes are manual.
- `project.godot` enables `godot_ai`, but `plug.gd` does not install it, so a fresh clone logs errors at
  startup. Plugin versions are not pinned.
- `CLAUDE.md` says Godot 4.6; the project is on 4.7. `CLAUDE.md` and the README describe a 2D-only framework.
- Some player-facing text is hard-coded in Portuguese and some in English.
- Code is MIT. The art is mostly CC-BY/OGA-BY and needs attribution; the 3D version should not ship it.

### 2.6 Already helpful for 3D

Jolt 3D physics is selected, Phantom Camera has 3D nodes, the hit/heal VFX are already 3D particles, and
the project imports and runs on Godot 4.7 with the current plugin releases (after ignoring `godot_ai`).

## 3. Target

**Decided: the maker is a Godot editor plugin.** In it, creators build with database, event
and encounter tools and need no code for a standard game. A standalone application would also need its own
level editor, asset importer and exporter, and is a much larger product.

**Decided: 3D only.** Keep the 2D map running as a reference until the vertical slice (M3) works, then remove it.
Supporting both would double every map, battle and editor feature. The cost is that merging future upstream
changes will get harder.

**First complete game a creator can make:** explore a town and a field, talk to NPCs, shop, rest, open
chests, fight visible or random encounters, level up, equip, save, reload, and beat a boss.

### Influences

Dragon Quest VIII, Final Fantasy X and the Atelier games. What this takes from them are ways to play, never their
names, characters, art or music.

| From | What it means here | State |
|---|---|---|
| Final Fantasy X | Turns by speed, with a visible order that each choice changes | Done |
| | Changing members in the middle of a battle | Done |
| | A strong move that charges during the battle (overdrive) | Done |
| | Growing on a board of nodes instead of levels (sphere grid) | Later, as another kind of class |
| Dragon Quest VIII | The party walks behind the leader | Done |
| | Spending turns to make the next blow stronger (tension) | Done, with the strong moves |
| | Exploring a wide land with chests, a day and a night, and enemies that can be seen | Chests and enemies done, the rest later |
| | Making equipment out of other equipment | Done, with the recipes |
| | A hall of games, with tokens and rare prizes | Done, with slot machines and poker |
| | An arena with ranks and prizes | Done, one for the party and one for its monsters |
| | Recruiting monsters that are seen on the maps | Done |
| | Calling the monster team in a normal battle, where it takes the place of the party for some turns | Done |
| | Attacks for certain groups of monsters, like two skeletons | Done |
| Atelier | Gathering on the maps, and ingredients from enemies | Done |
| | Recipes where better ingredients give better results | Done |
| | Requests from people, with a list of what they ask for | Done, with the notice board |
| | Properties that pass from the ingredients to the result | Later: each thing in the inventory would need its own data |

### Performance target

**Decided:** no web or low-end-device export, but the low preset must run on somewhat modern integrated
graphics: **30 fps on Low at 720p output** with 640x448 internal 3D, in the heaviest battle and field
scene. Proposed test hardware, to confirm in M1: Intel Iris Xe or Radeon Vega/600M-class graphics.

| Preset | Internal 3D | Shadows | Effects |
|---|---|---|---|
| Low | 448 lines | Blob only | Fog; reduced particles; no bloom |
| Medium | 896 lines, at most native | Blob + sun or moon shadow | Bloom |
| High | Native | Blob + sun or moon shadow | Bloom, MSAA, full particles |

### Art target

PS2, **not** PS1: no vertex wobble, no affine texture warping, no nearest-neighbour pixels. These are
starting budgets to tune in the M1 spike, not hardware claims.

| Element | Starting target |
|---|---|
| Internal 3D resolution | 640x448, upscaled with linear filtering; UI at native resolution; 4:3 and 16:9 |
| Field / battle character | 1,500-3,000 / 3,000-6,000 triangles |
| Textures | 128-256 px, up to 512 for heroes; bilinear + mipmaps; optional reduced palette |
| Lighting | Baked or vertex-colour environments, per-vertex lighting on characters, blob shadows |
| Materials | Diffuse + vertex colour, optional fake specular/env map; no PBR look |
| Atmosphere | Distance fog, additive particles, soft bloom, light colour grading |
| Animation | 30 fps feel, blended skeletal animation, texture-swap faces |
| Optional filter | Subtle interlace/CRT softness, off by default |

## 4. Architecture

```
Editor plugin   Database | Event editor | Encounter/formation editor | Validator | New-game wizard
                    | authors
Definitions     CharacterDef  EnemyDef  SkillDef  ItemDef  MapData  EncounterDef   (read-only .tres)
                    | instantiated as
Runtime state   GameState { party, inventory, switches, variables, quests, map, spawn, time }
                    |
Core rules      BattleEngine, TurnScheduler, formulas, traits      (no Node3D, no Control)
                    | BattleEvents                 ^ BattleRequest / choice
Presentation    BattleStage3D, BattlerView3D, camera, HUD   |  HeadlessPresenter
```

1. **Definitions are read-only; runtime state is separate.** Battlers get a runtime object
   (`BattlerState`) pointing to a definition by stable ID. Saves are versioned data (IDs, numbers), never
   resource references, with a migration function per version.
2. **The engine returns events; a presenter plays them.** An action yields `[ActionStarted, Missed, Damaged,
   Healed, StatusAdded, Died]`. The engine awaits `presenter.play(events)`. The 3D presenter takes as long
   as the animation; the headless one returns immediately. This replaces most of the 75 signals and all
   hard-coded timers.
3. **Selection is data, not focus.** The engine issues `BattleRequest(actor, legal_actions, legal_targets)`;
   a human, NPC, enemy brain or simulation controller answers it. The HUD handles its own cursor.
4. **Turns are conditional (CTB), as in *Final Fantasy X*.** See the next section. `TurnScheduler` stays an
   interface so round-based or ATB modes can be added later, but only CTB is built for v1.
5. **Visuals are attached data.** `CharacterVisual3D` maps a model and animation library to standard names
   (`idle, walk, run, attack, cast, hit, defend, ko, victory`), with attach points and scale.
   `SkillPresentation` holds camera shot, animation, VFX, SFX and hit-frame markers.
6. **Commands are awaited directly.** `await command.execute(context)` replaces the resolve/finished
   pair and removes the hang. The context carries the triggering event, map and game state.
7. **One scene-flow service** owns map changes, battle entry/return, load and fades, and places the player
   by spawn-point ID.

### Turn system: FFX-style CTB

- Each battler has a counter. The lowest acts next; time then advances by that amount for everyone. After
  acting, the battler's counter becomes `base_delay(speed) x action_rank x haste/slow`.
- Choose and resolve **one action at a time**. There is no round, so `action_pool`, `calc_action_order()`,
  `BattlePhasePlayers` and `BattlePhaseResolveActions` are retired.
- `SkillDef` and `ItemDef` gain a `rank`: quick actions return sooner, heavy ones later. Delay attacks push a
  target's counter back.
- The HUD shows the upcoming turns. `TurnScheduler.preview(action, targets)` is a pure function, so the queue
  updates while the player is still hovering over a choice.
- Statuses and buffs count down on the **affected battler's own turns**, replacing the round upkeep. Defend
  lasts until that battler's next turn.
- Swapping party members mid-battle works as in FFX: the new one acts in the same turn.
- The delay calculation is a `Formula`, like the existing damage formulas, so creators can tune it.
- Ties break by a fixed rule (speed, then party before enemies, then slot) to keep seeded battles repeatable.

### Existing pieces and their replacements

| Now | Becomes |
|---|---|
| `Map` | `Map3D` + `MapData` (music, environment preset, encounter table, camera mode) |
| `MapPlayer` | `FieldPlayer3D` (`CharacterBody3D`, camera-relative analogue walk/run, slopes/steps) |
| `GridEntity`, `Event`, `EventArea` | `MapEvent3D` with action / touch / automatic / parallel triggers and conditional pages |
| Four `ShapeCast2D` | One forward interaction area with prompt |
| `BattleEnemyUI`, face-only players | `BattlerView3D` for both sides |
| `EnemySettings.position/size` | `FormationSlot` markers + optional offset |
| `BattleSettings.background` | `BattleStage3D` scene |
| `PhantomCamera2D` | Phantom Camera 3D: follow, battle shots |

## 5. Milestones

Each ends with something that runs. Sizes are relative.

### M0 - Safe foundation (S)
**Status: done.** Section 2 describes the code before it. `CommandCameraShake` only warns for now, because
no camera has a `shake()` method; it gets a real one with the 3D camera.

- Pin plugin versions; fix the `godot_ai` reference; add a headless test runner and CI.
- Write failing tests for every item in 2.1 and 2.2, then fix them. Item 2 gets a minimal fix here: save
  the party's changed values. The full save format comes in M2.
- Move default data out of `tests/`.
- **Done when:** CI is green; the existing 2D game can go map -> chosen battle -> victory -> map -> save ->
  restart -> load with progress intact.

### M1 - PS2 look and feel spike (S, can run alongside M0)
**Status: built, and the art direction is approved.** The benchmark on integrated graphics is still open. The room is
`addons/godot_jrpg/demo/look_test/`; its README has the controls and the benchmark.

![Every renderer and preset](look_test_comparison.jpg)

What it showed (rendered in software, so this is about looks, not speed):

- **Mobile and Forward+ look almost the same.** In Compatibility the picture gets brighter as soon as Medium
  turns on real shadows, so its presets don't match. **Mobile is the recommendation**, if the benchmark
  confirms its speed. The project still starts in Compatibility.
- **This look needs no lightmaps.** Shading baked into vertex colours, plus lighting per vertex, is enough and
  works on every renderer. Lightmap baking was not compared.
- With lighting per vertex, only the sun or moon casts real shadows on Mobile and Forward+, so the High
  preset has no shadows from local lights.
- The internal image keeps square pixels, so Low is 448 lines high and 796 wide on a 16:9 window, not 640.
- The room is 8,600 triangles. The stand-in knight is 5,300 with its gear: inside the battle budget, above the
  field one. The benchmark draws about 50,000 in total, with 8 characters.

Still open: run the benchmark on integrated graphics, to fix the renderer and budgets.

- One small room and one rigged character: internal resolution, shared shader, fog, blob shadow, bloom,
  follow camera, controller movement.
- Decide the renderer. With web export out, start from Mobile and compare it with Compatibility and
  Forward+ on real integrated graphics: frame time, lightmap **baking** and post-processing. Do not lock in
  lighting before this. Needs a physical test machine; a cloud session has no GPU.
- **Done when:** side-by-side captures are approved as the art direction, and renderer and budgets are fixed,
  and the room meets the performance target.

### M2 - Core/presentation split (L, highest risk)
**Status: done.** Decisions made while building it:

- The definition/runtime split keeps the runtime copies from M0 (`create_runtime_copy()`) instead of adding a
  second set of state classes. A test checks that battles change no game data.
- Durations are chosen when a status is added, not rolled each turn. Otherwise the preview could not be exact.
- The preview assumes that the action hits and nobody dies.
- There is no Fight/Run menu before each turn. Escape comes in M4.
- The reinforcement learning controllers were removed. A `Brain` and `HeadlessPresenter` do that job now.
- Regeneration, poison damage and the other parts of section 2.3 were left for M4, and are done.

- Definition/runtime split, versioned saves, scene-flow service.
- Presenter and request interfaces, new command execution, `HeadlessPresenter`.
- CTB scheduler, action ranks, turn preview, own-turn status durations, delay/haste/slow.
- Port the 2D battle UI only far enough to play a CTB battle with a plain turn list.
- **Done when:** core has no reference to `Control`, `Node3D` or `Camera`; 1,000 seeded headless battles
  finish with no hang and repeat exactly with the same seed;
  the previewed turn order always matches what then happens.

### M3 - Playable 3D vertical slice (L)
**Status: done, except the measurement on integrated graphics.** Decisions made while building it:

- The demo is "The Old Road" (`demo/`): village, road with five fights and a camp, ruins with two and a boss. The bot in
  `tests/playthrough/` finishes it in 10 minutes of game time, without reading or looking around.
- Battles have their own camera (`BattleCamera3D`) instead of Phantom Camera: a new shot can start at any moment.
- The map leaves the tree during a battle, so only one 3D scene is drawn.
- Switches, chests, dialogue choices, save points, healing, the settings menu and enemies that choose skills
  came early from M4, because the demo needed them.
- `stats_modifiers` of the equipment had no effect. Now it adds to the stats.
- Music and sounds came later: original, made by the scripts in `assets/audio/source/`.
- The 2D code is gone. The 2D art in `assets/sprites/` is still there.

- `Map3D`, `FieldPlayer3D`, `MapEvent3D`, visible encounters, transitions, two connected maps.
- `BattleStage3D`, `BattlerView3D`, attack/skill/item/defend/hit/KO/victory animations, battle camera,
  in-world target cursor, damage numbers, turn-queue display with live preview. Restyled HUD and menus.
- **Done when:** a 10-15 minute town -> field -> boss game is playable from title to ending with a
  controller, at the M1 performance target on integrated graphics. **Then remove the 2D map and battle code.**

### M4 - Complete JRPG feature set (M)
**Status: started.** Done, because the event editor needed them: variables, if/else with conditions, choices, loops, shared
events, comments, shops, inns, party changes with a reserve, walking and
animated characters, escaping from battles. Missing: the rest of the second line below.

- Commands: switches and variables, if/else, choices, loops, call common event, move route, transfer, camera,
  give item/money, party change, shop, inn, animation, wait.
**Done so far:** escape, chests, shops, inns, party changes, settings and graphics presets, enemy tactics with
conditions, party swap in battle, and livelier battles: skill animations, projectiles, elemental effects, weapon
trails, hit stop, recoil, dodge, block, entrances and close-ups. Classes with levels, a second class and mastery,
weapons that are seen, with elements, skills and status, new equipment, class and item menus, fixed and scene
cameras, and dialogues with faces, moods, animations, a log and text settings. Random battles by map and by area, and quests with a log. Gathering and recipes. Music, battle and map sounds, ambience, short tunes, footsteps and voices. Weak points that are seen and remembered, status seen on the body, sleep, confusion and paralysis, and emotes in dialogues. A book of the monsters. Stealing in battle, locks and pockets. Bonds and romance, and a choice of difficulty. A forge with better equipment, meals, fishing with a book of its own, and dates. A main menu with the party, the place and the time, saves with faces, status and skills in full, a screen for the rewards, and windows in the colour of the player. A battle screen with the faces of the next turns, icons for commands, skills and statuses, and what is known of each target. Team attacks that the bonds teach, with a full charge of everybody. A notice board with requests, some of which come back. **Left:** followers,
localisation, and the rest of section 2.3.

- Section 2.3 features, enemy skill AI with conditions, escape, revive, random encounters, chests, quest log,
  party followers, mid-battle party swap, graphics presets, settings menu, localisation of all text.
- **Done when:** the slice can be rebuilt with commands and data only, with no custom script.

### M5 - The maker tools (L)
**Status: built; nobody else has tried them yet.** `addons/godot_jrpg/editor/README.md` explains them. Decisions:

- An event has one list of commands, not pages. *If* with a switch does the same, and an event can still depend on a switch.
- The form of the database is Godot's own inspector, so a new class works without a screen of its own.
- The first map, the party and the title of a game are project settings (`ProjectOptions`), so a game changes nothing in the addon.
- The check found a real mistake in the first run: the item Venom had no effects. A test keeps the demo free of problems.

- **Database:** create, duplicate, search, delete-with-reference-check and undo for characters, classes,
  enemies, skills, items, status, elements, encounters. Build it generically from resource properties, not
  one hand-made screen per type.
- **Event editor:** ordered command list with nesting, pages and conditions; place events in the 3D viewport.
- **Formation editor:** drag slots in a battle stage preview; "test battle" button.
- **Import helper:** map a GLB's animations to standard names and apply the PS2 material.
- **Validator** (missing references, unreachable spawns, absent animations) and **new-game wizard**.
- **Done when:** someone who did not build it makes a two-map game with one boss without writing code.

### M6 - Release (M)
- Original or CC0 starter kit: modular town/field/dungeon pieces (done: 71, with a panel to build with them, and a ground to shape and paint, with water), a horse to ride, a land that joins the maps with its map in the menu and a small one in the corner, 4 heroes, 6 enemies, UI skin, VFX, audio.
- Export presets, performance pass, tutorial, API docs, sample game, save-migration test.

**Order:** M0 and M1 -> M2 -> M3 -> M4 -> M5 -> M6. Prototype one database screen during M4 to
test the generic editor early. Do not start the editors before M3: they would be built on data shapes that
are still changing.

## 6. Risks

| Risk | Response |
|---|---|
| Editor tooling grows without limit | Stay a Godot plugin; the M5 "Done when" test is the scope limit |
| 3D art becomes the bottleneck | One shared humanoid skeleton and animation set; modular kits; prototype with CC0 assets |
| M2 breaks battle rules unnoticed | M0 tests on each action and formula. Whole battles cannot be compared before and after, because turn order changes by design |
| Renderer or performance proves wrong late | M1 decision gate on real integrated graphics; re-measure at the end of M3, M4 and M6 |
| CTB is hard to balance | Rank and delay are data; use headless battles to measure win rate and turns per battle |
| Saves break as the maker evolves | Versioned saves with migrations from M2 |
| Third-party plugin updates | Pin versions; wrap dialogue, camera and fade behind small adapters |

**Out of scope for v1:** action combat, open-world streaming, online multiplayer, in-engine modelling, a
standalone editor, and reinforcement-learning integration (the headless core keeps it possible).

## 7. MIT projects that can help

Licence files and code were read in December 2026. None of these has been run inside this project yet, so
test each one before depending on it. GitHub stars and a licence say nothing about the art in a repository:
check that separately.

| Project | Use | How |
|---|---|---|
| [Ultimate Retro Shader Collection](https://github.com/Zorochase/ultimate-retro-shader-collection) (Godot 4.2-4.7) | M1: looked at, not used | It targets PS1/N64. Without wobble and affine mapping, and with bilinear filtering and received shadows added, little of it was left, so the project has its own small shader in `resources/shaders/ps2/`. No code was copied |
| [GDQuest Open RPG](https://github.com/gdquest-demos/godot-open-rpg) (Godot 4.7, 2D) | **M2-M3: reference** | `BattlerAnim` emits `action_triggered` from the animation, which is how hit frames should drive damage. Also has target cursors and damage labels. Not a dependency: it brings Dialogic and its own battler model |
| [Resources as Sheets](https://github.com/don-tnowe/godot-resources-as-sheets-plugin) (Godot 4.4) | **M4-M5: optional editor addon** | Bulk edit `.tres` files as a table, with undo. Covers balancing work, so our database screens can focus on guided editing |
| [FuncGodot](https://github.com/func-godot/func_godot_plugin) | **M1/M5: optional level building** | Builds Godot scenes from TrenchBroom maps, with collision and entities. Suits low-poly towns and dungeons, but creators need a second program |
| [Cyclops Level Builder](https://github.com/blackears/cyclopsLevelBuilder) | **M1/M5: optional level building** | Blocks out levels inside the Godot editor. The current version targets Godot 4.8, so pin an older one |
| [3D Turn-Based Combat](https://github.com/Cute-Fame-Studio/3D-TurnBasedCombat) (Godot 4.6) | Reference only | Looked at again for enemy AI: aggressive and defensive types became the conditions of `Tactic`. 3D battlers with animation states. Fixed turn rotation in one 1,200-line manager, so not a base |
| [Utility AI](https://github.com/Pennycook/godot-utility-ai) (Godot 4) | M4: idea used, no code copied | Scores what the situation allows. `BrainTactics` does it with weights that a creator can read |
| [GPUTrail](https://github.com/celyk/GPUTrail) (Godot 4) | M4: idea used, no code copied | Smooth ribbons behind a weapon. It uses one particle per frame; ours is a small mesh that also works at 30 fps |
| [Stairs Character](https://github.com/Andicraft/stairs-character) (Godot 4) | Idea used, no code copied | Lifts the body, moves it ahead and puts it down with `body_test_motion`. Ours goes far enough for a capsule to stand on the edge, and the model follows smoothly |
| [Godot AutoSim](https://github.com/applesnort/godot-autosim) (Godot 4.6+) | Idea used, no code copied | Compares ways to play over many games. *Simulate* in the Database does it with the real battle rules |

Looked at and rejected:

- [Pandora](https://github.com/bitbrain/pandora) keeps RPG data in its own `data.pandora` file, which would
  replace this project's Resources.
- [JRPG Combat Addon](https://github.com/LeviOS31/JRPG-turn-based-combat-addon-Godot) only has turns per team.

**No MIT project with an FFX-style CTB turn order was found**, so M2 writes its own scheduler. It is small, and it
is the part that must be tested most.

**Rule for reuse:** prefer a pinned dependency in `plug.gd`. When code is copied instead, keep its copyright
notice and add the project to `THIRD_PARTY.md`, because MIT requires the notice to travel with the code.

What the studios say about pace and balance, and what the project does with it, is in [JRPG_ADVICE.md](JRPG_ADVICE.md).

## 8. Decisions

| Question | Decision |
|---|---|
| Plugin or standalone app | Godot plugin |
| Drop 2D after M3 | Yes |
| First battle style | FFX-style CTB; round-based is not in v1 |
| Web / low-end devices | No, but Low must reach 30 fps at 720p on somewhat modern integrated graphics |
| Field camera | Follow camera |

Fixed-angle camera zones are optional and only come after v1.
