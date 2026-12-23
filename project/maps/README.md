# Map packs
One folder is one pack. Packs here come with the game. What players make or import lives in `user://maps`, in the same form.

A pack is data only. The game reads these three files and nothing else, and checks every number in them (`scripts/map_packs.gd`). A bad pack is left out and the Map editor page says why.

| File | What is in it |
|---|---|
| `pack.json` | `format` (1, or 2 when the pack deletes or moves things of the map or has trees; games before that say it needs a newer version), `id` (the folder's name), `name`, `author`, `about` |
| `things.json` | `things`, `trails`, `clear` (circles without trees: x, z, radius), `gone` (things of the map itself that are taken away; only there when used), `water` (2 m squares: x, z, wide, long, height) |
| `ground.bin` | Only where the ground or mud changed. May be left out |

One of the `things`: `k` is rock, log, loose, tire, sign or tree (pine or birch, `s` is its size). `t` is its type from `data/obstacle_types.json` or `data/rock_shapes.json`. `at` is x, height above the ground, z. `q` is how it is turned, any way round. A thing pushed into the ground just has a lower height, so nothing new had to be added to the format. `s` is its size: three numbers for a rock, thickness and length for a log.

A `sign` is a big board with `text`, or a trail sign with `planks`, 1 to 4: `{"text": up to 40 letters, "arrow": "", left, right, both or ahead, "tag": the name of a trail, or ""}`. Left and right are as seen from its front. A pack with planks is format 3 (game 0.19 or newer).

One of the `trails`: `name`, `stars` 1 to 4, `width` in metres, `pts` the clicked points (x, z). The game makes the line, the ribbon and the signs from them.

`ground.bin`: `HRZ1`, the unpacked size, then deflate. Inside: `HRG1`, how many ground squares, how many mud squares, then for each its place (2 bytes) and 256 whole numbers: centimetres up or down, or steps of mud. A square is 16 x 16 points, 2 m apart.

How much a pack may have is `LIMITS` in `scripts/map_packs.gd`.

`penny_loop` is made by `godot --headless --path . --fixed-fps 60 -- --mapedit --only=example`.
Checks: `-- --mapedit`. Pictures (needs a window): `-- --mapeditpics=FOLDER`.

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
