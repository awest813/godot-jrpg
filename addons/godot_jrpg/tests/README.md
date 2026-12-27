# Tests

## Automated tests

```
godot --headless --import
godot --headless --path . --scene res://addons/godot_jrpg/tests/run_tests.tscn
```

The exit code is 0 when everything passes. To run only some tests, add `-- --filter=save`.

- `unit/`: rules, formulas, turn order, events and saving.
- `integration/`: plays the real scenes, from the title to a battle, back to the map, and save/load.
  `test_simulation.gd` plays 1,000 battles without a screen, and takes about a minute and a half.
- `data/`: the party and the battle that the tests use. They don't depend on the demo's balance.
- `framework/`: the runner and the `TestCase` base class.

To add a test, create `unit/test_<something>.gd` with `extends TestCase` and methods starting with
`test_`. A test fails when a `check` fails, when the code raises an error, or when it takes more than a
minute.

## The whole demo

```
godot --headless --path . --fixed-fps 60 --scene res://addons/godot_jrpg/tests/playthrough/playthrough.tscn
```

Plays the demo from the title to the ending with the same input as a player, in a few seconds. After changing a map, an
enemy or the story of the demo, change the route in `playthrough.gd` too.

## Example scenes

The other folders contain scenes to open and run by hand in the editor.
