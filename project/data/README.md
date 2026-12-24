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

# The 25 new rocks and 10 new logs
- `stones.json`: made by `python3 tools/stones.py` (needs numpy and scipy). Do not edit by hand. The shapes are functions in that file, the colours are in `scripts/stone_model.gd`.
- `stone_picks.json`: the names that players can use. Only these show up in the map editor and are allowed in map packs. Empty means none.
- Numbers: in `rocks.bin` and `obstacles.json` the old shapes are 0 to 10 and the new ones 11 and up, in the order of `stones.json`, picked or not. Never change that order: put a new one at the end.
- A rock has half its width as 1, like the old ones. `size` is its usual half width in metres, `deep` which part of its height is in the ground. Map tools: `import stones; SH += stones.shapes()`.
- A log is a look: `{"look": "driftwood", "radius": 0.24, "length": 4.8}`. Any length works, its ends keep their shape.

Checks: `-- --stones` (`--only=build`, `look`, `drive` or `editor`, `--these=name,name`, `--with=yj`). Pictures: `-- --stonepics=FOLDER`.

# Trail tags, posts and boards
- Which trail has which tag, where the posts and arrow boards stand and what they say is worked out from `world.json` by `scripts/trail_signs.gd`. Numbers are under `marks` in `side.json`; `fixed` there gives a trail a tag of your own choice.
- `signs.bin` keeps the result, because finding room for 1800 signs takes a while. AFTER ANY CHANGE to the ground, trails, trees, rocks or `marks`: `godot --headless --path . --fixed-fps 60 -- --signs=bake`. Forgotten? Then the game works it out again at every start, for about 10 to 40 seconds in the background.

Checks: `-- --signs`, with a real truck `-- --signs=drive --list=4,21`. Pictures: `-- --signpics=FOLDER`.
