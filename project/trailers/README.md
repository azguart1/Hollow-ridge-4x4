# Trailers

Each folder is one trailer: a `trailer.json`, read and checked by scripts/trailer_library.gd. A bad folder is skipped with a printed reason.
The look is drawn by scripts/trailer_model.gd and follows these numbers. The garage lists them all, lowest `order` first.

Metres and kilograms. x is right, y is up, z is back. The middle of the deck is 0, 0, 0 and the front is at -z.

| Field | Meaning |
|---|---|
| id, name, about, order, price | As for trucks. The id goes in saves: do not change it later. |
| mass | Weight with nothing on it |
| deck | width, length, and height of the boards above the frame's middle |
| coupler | Where it sits on the ball |
| axles | One to three places along the trailer. A little behind the middle keeps weight on the hitch |
| wheels | side: distance from the middle. height: top of the spring. travel: how far it moves. spring: stiffness of each wheel |
| style | The look: car, runner, tiller, logs, service or lowboy |
| carries | "any" for everything that fits, or a list of cargo ids. Left out: only the big loads, and only with ramps |
| best_for | Cargo ids that pay 25% more on it |
| gentle | 0 to 1. Lower is softer on fragile loads |
| bed | [middle, length] of the part that takes cargo, if not the whole deck |
| seat, steer, engine | Somebody can sit at `seat`, turn the wheels up to `steer` degrees and use an engine with `force` (newtons) and top `speed` (m/s) |
| stock | fuel (tanks) and kits it hands out. Refills at camp |
| ramps | May be left out. length, width, and side: distance from the middle |
