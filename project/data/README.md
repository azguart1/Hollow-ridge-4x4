# Rocks and logs
- `obstacle_types.json`: every type and number. Change this file, then run the tool.
- `obstacles.json`, `rock_shapes.json`: made by `python3 tools/obstacles.py` (needs numpy, scipy and pillow). Do not edit by hand.
- Run the tool again after `tools/worldgen.py`, since rocks and logs must sit on the new ground. It never changes the ground.

| In obstacle_types.json | What it is |
|---|---|
| `kinds` | Grip on rock and wood: `grip` with slow wheels, `slide` with spinning wheels, `wet` in water. `friction` is how the body drags |
| `rocks` | Rock shapes. `seed` makes a new one, `size` is half its width, height and depth, `box` starts from a block, `round` high means sharper edges |
| `logs` | Loose logs, in metres and kilograms per cubic metre |
| `looks` | Bark colour and moss |
| `features` | Things that can stand on a trail. `easy` and `hard` are how high rocks stick out on each side |
| `trails` | What comes along a trail, by stars or by trail name, and about how many metres apart |
| `playgrounds` | Named rock areas away from the trails |

Pictures and sounds come from `tools/obstacle_assets.py`.
Checks: `godot --headless --path . --fixed-fps 60 -- --rocks`, and for two players `--logs2=host` with `--logs2=ADDRESS`. Pictures: `-- --rockpics=FOLDER`.
