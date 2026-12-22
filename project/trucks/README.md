# Trucks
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
| `weight_height` | Height of the weight above the frame. Lower is harder to tip (0 if left out) | -0.5 to 1 |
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
