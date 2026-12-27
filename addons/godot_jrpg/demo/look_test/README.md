# Look test

A small room to judge the PS2 look and measure what it costs.

```
godot --path . --rendering-method mobile --scene res://addons/godot_jrpg/demo/look_test/look_test.tscn
```

| | Keyboard | Controller |
|---|---|---|
| Move | WASD or arrows | Left stick |
| Walk | Hold Shift | Push the stick partly |
| Turn the camera | Q/E, Page Up/Down | Right stick |
| Low, Medium, High | 1, 2, 3 | |
| Benchmark | B | |

`--rendering-method` can be `gl_compatibility`, `mobile` or `forward_plus`.

## Benchmark

Close other programs, plug in the charger, and run this from the project folder. It opens a 1280x720 window
three times, once per renderer, and takes about two minutes.

```
godot --path . --rendering-method gl_compatibility --scene res://addons/godot_jrpg/demo/look_test/look_test.tscn -- --benchmark --all-renderers
```

The last window shows where the report was saved. The target is 30 fps on Low, for the slowest 1% of the
frames too. The load is 8 animated characters, 6 fires and 7 local lights.

## Files

- `room.glb` and most textures are original, made by `source/make_room.py`.
- `knight.glb` and `textures/knight.png` are the Knight of
  [KayKit Adventurers](https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0) by Kay
  Lousberg (CC0), reduced by `source/trim_character.py`. It is a stand-in, not the final character style.
