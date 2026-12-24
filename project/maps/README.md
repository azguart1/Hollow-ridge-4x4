# Map packs
One folder is one pack. Packs here come with the game. What players make or import lives in `user://maps`, in the same form.

A pack is data only. The game reads these three files and nothing else, and checks every number in them (`scripts/map_packs.gd`). A bad pack is left out and the Map editor page says why.

| File | What is in it |
|---|---|
| `pack.json` | `format` (always the lowest that fits: 1, 2 when the pack deletes or moves things of the map or has trees, 3 with trail signs, 4 with buildings and props or with more than 300 trees, 5 when it says what kind of mud lies where; older games say it needs a newer version), `id` (the folder's name), `name`, `author`, `about` |
| `things.json` | `things`, `trails`, `clear` (circles without trees: x, z, radius), `gone` (things of the map itself that are taken away; only there when used), `water` (2 m squares: x, z, wide, long, height) |
| `ground.bin` | Only where the ground or mud changed. May be left out |

One of the `things`: `k` is rock, log, loose, tire, sign, tree (pine or birch, `s` is its size) or prop (a building or other thing, see below). `t` is its type from `data/obstacle_types.json` or `data/rock_shapes.json`. `at` is x, height above the ground, z. `q` is how it is turned, any way round. A thing pushed into the ground just has a lower height, so nothing new had to be added to the format. `s` is its size: three numbers for a rock, thickness and length for a log.

A `sign` is a big board with `text`, or a trail sign with `planks`, 1 to 4: `{"text": up to 40 letters, "arrow": "", left, right, both or ahead, "tag": the name of a trail, or ""}`. Left and right are as seen from its front. A pack with planks is format 3 (game 0.19 or newer).

One of the `trails`: `name`, `stars` 1 to 4, `width` in metres, `pts` the clicked points (x, z). The game makes the line, the ribbon and the signs from them.

`ground.bin`: `HRZ1`, the unpacked size, then deflate. Inside: `HRG1`, how many ground squares, how many mud squares, then for each its place (2 bytes) and 256 whole numbers: centimetres up or down, or steps of mud. A square is 16 x 16 points, 2 m apart.

How much a pack may have is `LIMITS` in `scripts/map_packs.gd`.

`penny_loop` is made by `godot --headless --path . --fixed-fps 60 -- --mapedit --only=example`.
## Kinds of mud
How deep the mud is comes from the mud points. What KIND it is comes by name, the same names everywhere. Without a name it is `mud`. Numbers for each: `places` in `data/wet.json`.

| Name in the data | In the editor | What it is |
|---|---|---|
| `mud` | Mud | What there always was, by depth: slick, clay, bog |
| `sticky` | Deep sticky mud | Holds, sucks, ruts stay. Best 45 to 64 cm deep |
| `sticky_hard` | Deep sticky mud, worst | The same, worse. Only where there is a way round |
| `puddle` | Thick puddle | Soup over soft ground. Best 40 to 60 cm deep |
| `puddle_thick` | Thick puddle, worst | Heavier soup |
| `muddy_water` | Muddy water | Shallow brown water on a firm, greasy bottom. Best 10 to 35 cm deep |

- In a pack, `things.json` has `mud_kinds`: `{"sticky": [[x, z, wide, long], ...]}` in points of the ground, 2 m apart (point = (metres + 1023) / 2). Such a pack is format 5.
- In a map made by a tool, `world.json` has `mud_kinds`: `[{"kind": "puddle", "at": [x, z], "to": [x, z], "r": 6}]` in metres. `to` may be left out: then it is a circle. Make `r` about 2 m more than half the width of the hole. `spots` in `data/wet.json` is the same list for the normal map.
- `puddle`, `puddle_thick` and `muddy_water` BRING THEIR OWN WATER. Give the whole hole as mud depth and do not put a pool or water there. The soup stands level, as high as the lowest edge of the hole, so on a slope only the lower end is full.
- For notes on trails: "Deep mud here" fits `sticky` on harder trails and `mud` on easy ones, "Mud hole" and "puddle" fit `puddle`, "Water crossing here" where the map has no water fits `muddy_water`.

`mud_yard` has one pit of each. It is made by `-- --mudkinds=build_yard` and opened from the dev tools (Places, Mud test yard).

Checks: `-- --mapedit`. Pictures (needs a window): `-- --mapeditpics=FOLDER`.

## Side trails on a big map
A folder with `map.json` is a big map (`bigcountry` is the plain ground and is never changed, `bigcountry_roads` is what is played). What the ground files hold is at the top of `tools/bigmap_look.py`.

Side trails on a big map come from a drawing:
1. `python3 tools/bigtrails.py OUT hollow_ridge_roads.json` (or a saved message or `reports.json`, more than one is fine). It cuts the lines, puts the obstacles on them and writes `OUT/trails_report.txt` in plain words. Read that first.
2. `gd.sh . 3000 --bigtrails=all --map=OUT --out=DRIVE.txt` checks the map and drives every trail both ways.
3. Where a truck needed help: `python3 tools/bigtrails.py --ease OUT DRIVE.txt FIXES.json`, then step 1 again with `--fixes FIXES.json`. Keep FIXES.json with the drawing.
Pictures: `-- --bigtrails=FOLDER --map=OUT` with a window, `--kind=garden,ledge` or `--only=NAME` for less.

It writes these next to the ground files, in metres of that map. They are the same as in `data/`, so the same code reads them:
| File | What is in it |
|---|---|
| `world.json` | `paths` (the side trails, as in `data/world.json`), `pools` (water in pits and mud holes), `mud_full`, `mud_blocks` (16 m squares with mud, counted from the corner of this map), `mud_kinds` (sticky, puddles and muddy water where the notes, the grade and the flat ground ask for them; never sticky_hard), empty `trails` and `fords` |
| `obstacles.json` | `rocks`, `fixed`, `tires`, `loose` as in `data/obstacles.json`; the other lists are there and empty |
| `rocks.bin` | loose stones: x, y, z, size |
| `side.json` | `pay`, `near` and `marks`, as in `data/side.json` |
| `mud.bin` | New, because a big map has no splat.png: deflate, one byte for each 2 m cell like height.bin, 255 is `mud_full` metres. height.bin is already lower by that much, so without mud.bin there would be ditches |

A path here has more than one in `data/`, and old files without it stay valid: `id` (of the drawn line), `named` ("owner", or "tool" when the name was made up), `region`, and `things`: kind, metres from the start, half its length, how hard 1 to 4, and its key for FIXES.json. A thing `deck` is a log bridge: there `pts` lie on the bridge, not on the ground. Every trail is also in `roads` in map.json with kind trail or climb, so do not draw both.

What notes can say: `WORDS` in `tools/bigtrails_plan.py`. Names stay the same when built again into the same folder.
Test drawing: `tools/test_trails/TEST_ONLY_drawing.json`. It is made up. It must never go into this folder.
Checks without the game: `python3 tools/test_trails/check.py`.

## Trees, buildings and props
A tree: `{"k": "tree", "t": "pine", "at": [x, height, z], "q": [...], "s": [1.0]}`, size 0.3 to 2.5. A prop is the same with `"k": "prop"`, size 0.5 to 2. Its `t` is one of `KINDS` in `scripts/editor/map_props.gd`:

| Group | Kinds |
|---|---|
| Buildings | cabin, shed, garage, outhouse, tower |
| Fences and boards | fence, board_fence, gate, block, notice |
| Camp | tent, campfire, bench, table, woodpile |
| Yard | pump, barrel, barrels, tire_stack, crate, pallets, wagon |

They never move, so nothing is sent online. They are only for looks and to drive around: the fuel pump gives no fuel. To add a kind, add a line to `KINDS` and draw it in `make()`. Never rename one: packs use the names.

A pack can have 1500 trees and 300 props. Each kind is drawn in one go for every 32 m square, so many of one kind close together cost little, and one of every kind everywhere costs the most. Measured in one view: the plain map takes 1790 draws, 1500 trees add 240, and 300 props of all 22 kinds mixed add 700. Up to about 150 mixed props in one place is a good rule; fences and barrels in rows can be many more.

The tree brush puts trees on a loose grid as wide as "Space between", and keeps off trails, water, cliffs, camp, buildings and other trees. A pack keeps the trees, not the brush strokes.
Checks for this alone: `-- --mapedit --only=build`, two players: `-- --mapnet=host --port=N` and `-- --mapnet=127.0.0.1:N --port=N`. Pictures: `-- --mapeditpics=FOLDER --only=build`.

## Playing together
Everybody needs the same packs. `MapPacks.list_hash()` gives a short list to send when joining, `MapPacks.missing(theirs)` says in plain words what the one who joins has to change, or "". A host that answers a joiner asks `MapPacks.missing(MapPacks.list_hash(), their_list)`.

## Two people on one map
Each builds in a pack of their own. `scripts/editor/pack_combine.gd` makes one pack out of them (Map editor page, "Combine packs"). While editing, `MapLayer.show_theirs(packs)` shows the packs of others without letting them into ours.
Checks for this alone: `-- --mapedit --only=together`. How trucks do in mud of every depth: `-- --mapedit --only=sink`.
Turning and sinking things (`scripts/editor/map_pose.gd`): `-- --mapedit --only=poses`.

## Deleting and moving what belongs to the map
One of `gone`: kind, type, x, z, as in `["rock", "block_b", -37.58, -51.39]`. Kinds are in `scripts/editor/map_own.gd`. It is a place and a type, never a number in a list, so it still fits after the map was built again: the same type within half a metre counts as the same thing. What is not found is left alone, and the Map editor page and Check say how many. A thing that was moved is one of `gone` plus a changed copy in `things`; `x` on such a log keeps its finer looks (bend, moss, stubs, ends, notch).
Gone in any pack that is on is gone. Camp, job stops, supply crates, landmarks and trail boards cannot be deleted.
Checks for this alone: `-- --mapedit --only=gone`.

## A big map to play on
`bigcountry_roads` is 6.1 km across. It has two ways in: for drawing (`World.drawing`, only ground, water and trees, nothing is saved) and to play on (title page, Big map, Play on it). For playing, `scripts/big_play.gd` reads these from the map's folder, and works without any of them:

| File | What is in it |
|---|---|
| `play.json` | `camp`, `landmarks` and `crates`, as in `data/world.json`. Made by `python3 tools/bigmap_places.py maps/bigcountry_roads` |
| `world.json` | `trails`, `paths`, `landmarks`, `crates`, `pools`, `mud_full`, `mud_blocks`, as in `data/world.json` |
| `side.json`, `obstacles.json`, `rocks.bin` | As in `data/` |
| `mud.bin` | How much mud on each 2 m cell, one byte, deflate, 255 is `mud_full` metres. In place of the green in `data/splat.png` |
| `jobs/` | `places.json`, `spots.json` and `board.json`, see `data/jobs/README.md` |

What is different from `data/`, because the map has another size:
- Positions are metres from the middle of this map. `mud_blocks` count 16 m squares from its corner. Ground cells are 2 m, as many along a side as `cells` in map.json.
- There is no splat.png, paths.png, trees.bin or grass.bin: `surface.bin` holds the kind of ground, the trees and the roads.
- Heights of landmarks and crates in the files do not count: they stand on the ground as it is. Only a `dock` keeps its own height. Trees go away around them by themselves.
- The roads in map.json are ways to drive. A trail that is also in `roads` (kind trail or climb) is not a fast road and not drawn twice.
- Mud lies in ground that is already dug out by as much, by the tool.

Run `tools/bigmap_places.py` again after new roads or trails: a place that is in the way moves, the others stay. Do not rename a place, saves know it by its name.
What belongs to a map in a save (places, crates, trails, flags, objectives, the trailer and truck left outside) is kept under the name of its folder: `scripts/map_save.gd`. So do not rename the folder either.
Playing together: the host's map decides. A friend who is on another one is moved, and turned away when any of these files is different.
Checks: `-- --bigplay`, two games `--bigplay=host --port=N` and after READY `--bigplay=join --port=N` (or `hostsmall` and `joinbig`), hill spots `--bigplay=spots`, pictures `--bigplay=FOLDER`. `--map=FOLDER` takes another folder.
