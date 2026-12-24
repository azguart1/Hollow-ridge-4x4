# Objectives and money: what the files here do

Everything there is to do in the open world is read from this folder at start and checked. A broken entry is skipped with a printed reason, it never stops the game. Nothing here can hold scripts, so it is safe for a Workshop.

| File | What it holds |
|---|---|
| money.json | Every pay number. `multiplier` is the one knob for the whole economy. Four numbers in a row are for 1, 2, 3 and 4 stars: easy work pays little, hard work a lot. Side trail bonuses are in ../side.json |
| board.json | How many objectives are going on at once, how close, how long they stay |
| cargo.json | Things to haul: looks, size in metres, pieces, kg per piece, how fragile, stars |
| places.json | Words for the landmarks, and our own places ("posts") that get a sign and take deliveries |
| spots.json | Hill spots for flags. Test each new one, see below |
| mastery.json | Titles and paint for using one truck a lot |
| types/*.json | The kinds of objectives |

## A new cargo
Copy an entry in cargo.json and give it a new `id`. `look` is one of crate, logs, sack, glass, generator, drum, pipes, canoe, timber, boiler. Anything else is drawn as a crate. `"trailer": true` means it only fits on a trailer.
Where a load sits on a truck comes from `cargo` in its truck.json: a `bed`, a `roof`, or both.

## A new kind of objective
Add a file to types. `logic` picks what it is built on: rescue, supply, reach, clear, scout or twist. `mark` is its letter on the map, `weight` how often it comes up, `most` how many at once.
Radio lines may use words in { }: rescue {truck} {near} {to}, supply {cargo} {from} {to}, reach {spot}, clear {trail}, scout {place} {when}, twist {name} {say}.
A rescue kind has a `start` (rolled, stuck, empty, broken, blown) and `steps` in order: upright, pull, fuel, repair, bring.

## Pay
pay = par minutes x rate for the stars x (1 + conditions) x grade x fresh or repeat + first time bonus, rounded to `round`.
`work` in a rescue kind is the minutes for finding and fixing it. Par comes from the real driving distance, never from how long you took. scripts/pay.gd does the sums.

## Checks
- `--jobs` runs all of it alone. `--jobs --only=gen,rules` runs just the quick parts (gen, rules, stale, supply, cargo, rescue, tow, trailer, reach, crew, scout, twist).
- `--jobs2=host` and `--jobs2=ADDRESS` with two players.
- `--jobspots --list=x,z;x,z` drives a test truck to hill spots and says which can be climbed. Add `--upg` for a built truck and give such a spot `"built": true`.
- `--jobpics=FOLDER` saves pictures. Needs a window.

## Another map
A big map (maps/*/) has a `jobs` folder of its own with the same kinds of files. `places.json` and `spots.json` take the place of the ones here. `board.json` there only holds what is different, and under `types` numbers of a type that are different on that map, as in `"supply": {"trip": [900, 6500]}`.
On a big map `par.road` in money.json says how many metres a second a trip takes on each kind of road, so a long drive on a highway is not paid like the same distance through the woods. Everything else goes at `par.speed`.
