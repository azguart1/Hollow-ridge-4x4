# Trucks
Players make their own with the vehicle editor in the game (title screen or pause menu). Those live in `user://trucks/<id>/`, in the same form as the folders here. What is extra for them is at the end of this page.

One folder is one truck: `truck.json` (numbers and places) and its `.glb` model. The game reads every folder here when it starts. A folder with a mistake in it is skipped, and the game prints which folder and why.

The Homesteader and the Old Mule are drawn in code. Their numbers are at the top of `scripts/truck_library.gd`.

## Add a truck
1. Copy the `xj` folder and give it a new name.
2. Put your `.glb` in it.
3. Change `id`, `name`, `about` and `model` in `truck.json`, then the numbers and places.
4. Open the project once in Godot so it imports the model.
5. Check it: `godot --headless --path . --fixed-fps 60 -- --trucks`, then `--self`, then `--trail=3 --truck=yourid`.
6. Look at it: `godot --path . -- --look=FOLDER --truck=yourid`.

## The model
- Metres. x is right, y is up, the front points to -z. The ground is y = 0, the middle between the axles is z = 0, and wheels are 0.47 in radius with hubs at y = 0.47 (other sizes: see `radius`).
- Needed parts: `body`, `bumper_f`, `bumper_r`, `axle_f`, `axle_r`, `wheel_fl`, `wheel_fr`, `wheel_rl`, `wheel_rr`. Axles and wheels have their own middle at 0, 0, 0; the rest sit where they belong.
- Extra parts for upgrades can have any name, like `winch` or `sliders`.
- The model's material names pick the look: `paint` (takes the garage colour), `seam` (paint in shadow), `glass`, `chrome`, `polish`, `steel`, `dark`, `coat`, `iron`, `rubber`, `fabric`, `stitch`, `red`, `lamp`, `lens`, `tail`, `amber`. Any other name turns out dark, unless you add it under `materials`.
- Everything must be inside the one `.glb` file. Keep it under about 12 MB.

## truck.json, field by field
Places are three numbers, `[right, up, back]`, in metres, measured in the model. A minus z is toward the front.

| Field | What it is | Allowed |
|---|---|---|
| `id` | Name used in saves and online. Never change it once people have played. The K10 is `ridgeback`. | small letters, numbers, _ |
| `name`, `about` | What the garage shows | up to 32 and 120 letters |
| `model` | File name of the `.glb` in this folder | no folders in the name |
| `price` | Dollars | 0 to 1000000 |
| `order` | Place in the garage list, low first (100 if left out) | 0 to 1000 |
| `paint` | Colour it comes in: 0 red, 1 cream, 2 blue, 3 green, 4 orange, 5 black, 6 silver, 7 tan (0 if left out) | 0 to 15 |
| `sound` | The engine you hear: `v8`, `v6`, `i4` (four cylinder), `i6` (straight six) or `diesel` (`v8` if left out) | one of these words |
| `mass` | Kilograms | 500 to 12000 |
| `torque` | Engine strength. About 0.2 for each kilogram feels right | 50 to 5000 |
| `base`, `track` | Between the axles, and between the left and right wheels | 1.5 to 6, 1 to 3 |
| `radius` | Wheel size on the ground. The wheel parts are scaled by radius / 0.47 | 0.25 to 1 |
| `drop` | How far the model is lowered to meet the springs. Around -0.36 to -0.27. Closer to 0 makes the body sit higher | -2 to 2 |
| `planted` | How firmly it stands when built up: 1 cannot be rolled, 0.5 is normal | 0 to 1 |
| `sits` | Moves only the looks of the body up or down, in metres | -0.2 to 0.2 |
| `weight_height` | Height of the weight above the frame. Lower is harder to tip (0 if left out) | -0.5 to 1 |
| `travel` | How far the wheels move up and down, metres (0.5 if left out) | 0.3 to 0.9 |
| `ride` | Metres the body stands higher above its wheels (0 if left out) | -0.15 to 0.45 |
| `gearing` | Above 1 pulls harder and goes slower (1 if left out) | 0.6 to 1.8 |
| `weight_back` | Middle of the weight, metres behind the middle of the truck (0.05 if left out) | -0.6 to 0.6 |
| `comes_with` | Upgrades it already has when it is bought: `{"winch": 1, "lift": 2}` | the names and levels under Upgrades |
| `spin` | How hard it is to turn over nose to tail, around, and sideways, for each kilogram. Shorter trucks have less | 0.2 to 6 each |
| `lift` | Metres that one lift level adds (0.06 if left out) | 0 to 0.3 |
| `eye` | Hood camera | |
| `cable` | Where the winch cable comes out | |
| `hitch` | `front` and `rear`: where ropes hold on. Keep them low or towing tips the truck | |
| `headlamp` | The right headlamp. The left one is the mirror of it | |
| `roof_light` | Where the light bar shines from | |
| `hull` | 1 to 8 solid boxes, each with `size` and `at` (its middle). Usually the sides, the cab and the frame | |
| `cargo` | Where loads go: a `bed`, a `roof` or both, each with `at` (the middle of its floor) and `size` (width and length). Left out, loads go on top of the highest `hull` box | |
| `materials` | Your own: `"name": {"color": [r, g, b], "rough": 0.6, "metal": 0}` | 0 to 1, up to 16 |
| `upgrades` | What shows up when an upgrade is bought, below | |

## Upgrades
`winch`, `snorkel` and `lights` have one level, `armor` has two, `engine`, `tires` and `lift` have three, `lockers` has one. `hook` is the winch hook: it shows with the winch and goes away while the cable is out. All of them may be left out.

Each is a list with one `{ }` for each level. A level can hold:
- `parts`: names of parts in the model
- `boxes`: `size`, `at`, and if you like `turn` (radians) and `material`
- `rods`: `from`, `to`, `thick` (half the width), and if you like `material`
- `"on_bumper": true` if it is bolted to the front bumper, so it sags along when that is bent

## Rules
A `truck.json` is only numbers and words. It cannot hold scripts, and `model` cannot point outside its own folder.

## Trucks made by players
The vehicle editor writes these, and they can be written by hand too. Code: `scripts/editor/vehicle_*.gd`.

| File | What it does |
|---|---|
| `vehicle_editor.gd` | The pages, undo, the turning table, the test drive |
| `vehicle_pages.gd` | Every line on every page: limits and explanations. Add a value here |
| `vehicle_row.gd`, `vehicle_card.gd` | One line with a slider; the bars and advice on the right |
| `vehicle_numbers.gd` | Works out climbing, tipping, speed, clearance, a fair price, and what is wrong |
| `vehicle_kit.gd`, `vehicle_sculpt.gd` | Draws a kit truck from its numbers |
| `vehicle_presets.gd` | The kit trucks to start from |
| `vehicle_glb.gd` | Checks, cleans and takes apart a player's .glb |
| `vehicle_files.gd` | user://trucks, on and off, copies, .zip |
| `vehicle_yard.gd` | The builder's field north of camp |
| `vehicle_garage.gd`, `vehicle_share.gd` | The garage page; playing with friends who do not have the truck |

The body comes from one of three places:
1. `"kit": { }` : a truck drawn in code from numbers. No `model`, and `drop`, `eye`, `cable`, `hitch`, `headlamp`, `roof_light`, `cargo`, `hull` and `spin` may be left out: the kit works them out from its shape. The numbers, their limits and what they mean are at the top of `scripts/editor/vehicle_kit.gd`. Places in a kit truck are measured from the middle of its frame.
2. `"model": "game:xj"` : the body of one of the trucks in this folder. Nothing is copied.
3. `"model": "model.glb"` in the player's folder, with
   - `parts`: `{"body": ["Hull", "Cab"], "wheel_fl": ["Wheel.001"], ...}`. Names of pieces in the model. One wheel is enough, the others copy it. Without wheels the truck gets the game's tires
   - `fix`: `{"scale": 1, "turn": [0, 180, 0], "move": [0, 0, 0]}`, degrees and metres
   - `looks`: `{"CarPaint": "paint"}`. Material name in the model, and one of own, paint, glass, chrome, steel, dark, rubber, lamp, tail, amber, red

Other files next to them: `user://trucks.json` (which are off, which came from somebody else), `user://trucks/<id>/start.json` (for "put back"), `user://trucks_export` (packed .zip files), `user://trucks_import` (put .zip files here and the editor offers to take them in).

### Safe with files from strangers
- Only `truck.json` and one `.glb` are ever read. No scenes, no resources, no scripts.
- A `.glb` is at most 32 MB, 200 thousand triangles, 1500 pieces, 64 materials, and pictures of at most 4096 by 4096. Every index and offset in it is checked before Godot sees it, and Godot gets a clean copy with only shapes, colours and pictures: no extras, lamps, cameras, animation or links to other files.
- A `.zip` is read by content. Paths inside it are never used to write anything, and one that would unpack to something huge is refused.
- If the game stops while it opens a model, that truck is switched off at the next start.

### Hook for net.gd
Friends who do not have a truck get its numbers on a small card (`vehicle_share.gd`). A kit truck is then built for real on their side, a truck with its own model becomes a plain truck of the same size. Without these lines they see the first truck of the game instead, which is wrong but harmless.
1. `my_info()`: add `"card": VehicleShare.card(main.save.truck)`.
2. `clean()`: `var card := str(i.get("card", "")).left(VehicleShare.MAX + 1)`, use `VehicleShare.take(str(i.get("truck", "")), card)` instead of `Truck.known(...)`, and return `"card": card if truck_id.begins_with("guest_") else ""` with the rest.
3. `_apply_players(p)`, just before `players = p`: `for id in p: p[id].truck = VehicleShare.take(str(p[id].get("truck", "")), p[id].get("card", ""))`.
4. `haul.gd`, where it fills `d.truck` for the parked truck: add `"card": VehicleShare.card(parked.id)`.

Tests: `--vehedit`, one part with `--vehedit --only=kit` (kit, every, mixes, same, tilt, glb, hostile, fuzz, zip, gone, share, pad, warm), pictures with `--vehpics=FOLDER`, two players with `--vehnet=host` and `--vehnet=ADDRESS` (needs the hook).
