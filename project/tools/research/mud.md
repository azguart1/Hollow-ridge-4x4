# Mud: what others do, what real mud does, and what we build

Written for version 0.17. Ideas and principles only. No code, shaders, pictures, data or numbers were taken from other games, and none of their files were opened.

## 1. How Spintires, MudRunner and SnowRunner do it

From public articles and interviews only.

| Idea | What is publicly known | Source |
|---|---|---|
| Mud is its own fine layer | The hard ground is coarse. Where there is mud, a finer height layer lies on top, kept in squares, and only near trucks is it worked on | [1], [2] |
| Wheels draw into it | Place, size, speed and how deep a wheel is pressed in decide what gets drawn into the layer. The developer calls the method hand tuned, not strict physics | [1] |
| Mud moves aside | The layer also stores a sideways shift, so mud seems to slide away from a wheel | [1] |
| Tracks are separate | Tread marks are strips drawn over the ground after the wheel path | [1] |
| Bits | Loose mud floats and sticks to wheels, for looks only. Bigger chunks are real bodies | [1] |
| Water carries mud | Water has its own small simulation with height, foam and mud in it | [1] |
| Forces are their own thing | The picture and the forces use different data | [1] |
| Weight counts | An early look at MudRunner 2 praises water seeping into ruts, and heavier trucks sinking further | [3] |

How the wheels get their forces is not described anywhere public that we found. Ours is therefore built from section 3, not from theirs.

### What players like and dislike

- Liked: tracks that stay, trucks that struggle, and the pride of getting through [4] [5].
- Disliked: a camera that hides what holds the truck, and being tripped up without a reason you can see [6].
- Disliked: the only way out of trouble being a trip back to the garage [5].
- Disliked: numbers that do not explain themselves. Players had to work out by trial that thin stiff tires may cut through to firm ground while wide ones float, and heavier is sometimes better [7].
- Disliked: one tire that is best at everything, and long stretches that are only slow [8].

What we take from that: the mud must SHOW why you are stuck, technique must beat upgrades, and there is always a way out.

## 2. Moving ground in real time

- Sumner, O'Brien and Hodgins [9]: the ground is a grid of columns. An object pushes columns down, part of the material is squeezed, the rest goes to the nearest columns outside, and slopes that are too steep slide until they rest. Mud keeps steeper walls than sand. This is the frame of our system.
- Batman: Arkham Origins [10]: small height pictures, only the nearest surfaces refreshed each frame, a tiny amount added back over time.
- A Godot snow system [11]: one shared trail picture that drawing, movement and camera all read. Raised rims are stored in the same number as the dents.

## 3. Real mud

| Real effect | In plain words | Source |
|---|---|---|
| Pressure and sinkage | A tire sinks until the ground pushes back as hard as the load. Narrow and heavy sinks more, long contact sinks less | [12], [13] |
| Shear and cohesion | Sticky soil gives grip by area, loose soil by weight. In clay, extra weight costs more than it gives | [12], [14] |
| Slip sinkage | A spinning wheel digs. More slip digs more, but the gain levels off. More load and looser ground dig more | [15] |
| Pushing mud ahead | A deep wheel is a small bulldozer | [12] |
| Many passes | The first pass makes most of the rut, later ones less and less. Wet ground takes more passes and squeezes out more to the sides | [16], [17] |
| Wetness | The biggest factor of all: past a point ruts get deep quickly | [16] |
| Kinds | Clay is firm but like grease and fills the tread. Black bog has no floor | [18] |

How people drive it [18] [19]: keep moving, but do not spin. Some wheel speed throws the tread clean. Low range, lockers before you go in. Ruts guide the truck like rails. When it stops, back out first in your own tracks, and winch or strap if that fails. Lower tire pressure gives a longer footprint (we have no pressure control yet; bigger tires do that job here).

## 4. What we had

- Ruts 12.5 cm to a cell, pressed by every wheel; a small rim painted beside them; ruts closing over 15 minutes.
- Sinking by weight and speed, digging by slip, a wall of mud ahead, a little drag when deep, tread that clogs.
- Missing: mud was not really moved, tire width did nothing, the belly touched nothing, all mud was one kind, water was only paint, a pass never packed or loosened anything, and friends more than 110 m away left no ruts for you.

## 5. Our design

**The field.** Each 16 m square of mud keeps four numbers for every 12.5 cm cell: height, how worked it is (packed or churned), which way the last tire rolled, and how much water stands there.

**Pressing.** A wheel stamps a tire-wide slot along its path. What is taken out is counted. A part is squeezed into the ground, the rest is laid beside the tire as banks, or behind it when the wheel spins. Nothing taken out, nothing piled up: so a second truck in the same rut does not grow the banks for free.

**After.** Steep walls slump to a resting slope, water seeps in up to the level the kind of mud holds, banks and ruts flow back very slowly.

**Kinds**, by depth, so the colour, the map editor's words and old map packs all agree. A patch in data/wet.json can ask for another kind.

| Kind | Where | What it does |
|---|---|---|
| Slick | under about 10 cm | A greasy film on hard ground. Little drag, little grip |
| Clay | about 10 to 35 cm | Sticks to the tread, holds a rut with steep walls, packs down when rolled over |
| Bog | deeper | Dark and soft. Sinks far, every pass loosens it, ruts fill with water |
| Slop | mud under water | Thin soup. Washes the tread, grips little, closes quickly |

**Forces.** Sinkage from load, tire width and tire size. Grip by area and by weight. The mud wall ahead of the tire, taller where a bank lies in the way. Rut walls push a wheel back to the middle. Axles and belly press on the middle ridge, which drags and carries some of the weight, so a truck can hang.

**Always a way out.** All the holding back together is capped below what a winch pulls. Your own ruts behind you stay the easy way. Rocking works because each swing presses the wall further away.

**Together.** Every PC sends the slots its own wheels pressed, 7 bytes each, in small bundles. Someone who joins late gets the ruts in packed pieces, nearest and deepest first, 800 bytes a piece.

## 6. Four kinds of wet places (after 0.24)

Read for this: how people drive mud, how much a mired truck resists, what players of mud games praise and hate. Ideas only.

| What we read | What we made of it | Source |
|---|---|---|
| Some wheelspin throws the tread clean, too much digs. When it stops: do not spin, back up a little, go again, and gain a bit each time | A little spin bites (`bite`), every swing loosens the mud (`rock`), waiting lets it set | [20] |
| Clay fills the tread at once, momentum matters. Low range before you go in, lockers on | Sticky mud fills the tread quickly and costs power at the wheel (`bind`) | [21] |
| Mud up to the axle: the axle housing becomes a plough, and mud under the frame sucks. Wide tires float, narrow ones do better where the bottom is firm | Axles already drag on the ridge. Grip comes back where a tire reaches the firm ground (`floor_grip`) | [22] |
| Army recovery rule: stuck to the wheels takes about the truck's weight to pull out, to the fenders twice that. Backing out in the own tracks is easier | Sticky holds hard, but always less than our winch pulls, because a game needs a way out | [23] |
| Slip helps up to a point, then grip falls sharply | The same | [24] |
| Players: needed goals in deep mud with nothing to winch to are the worst part. Rescue is the fun part | The worst sort only where there is a way round | [25], [26] |

Tire pressure stays out: there is no pressure control. Wider, taller tires do that job, and sticky mud makes them count more (`tires`).

## Sources

1. P. Zagrebelny, Mud and Water of Spintires: MudRunner. https://www.gamedeveloper.com/programming/mud-and-water-of-spintires-mudrunner
2. MudRunner: Porting a Successful Title to Console. https://80.lv/articles/mudrunner-porting-a-successful-title-to-console
3. MudRunner 2 preview. https://wccftech.com/mudrunner-2-hands-off-preview/
4. Push Square review. https://www.pushsquare.com/reviews/ps4/spintires_mudrunner
5. Nintendo Life review. https://www.nintendolife.com/reviews/nintendo-switch/spintires_mudrunner_-_american_wilds_edition
6. PlayStation LifeStyle review. https://www.playstationlifestyle.net/review/614435-spintires-mudrunner-review-down-and-dirty/
7. Players on SnowRunner's tires (Reddit thread, read through a mirror). https://cal1.lr.ggtyler.dev/r/snowrunner/comments/s7w8ox/snowrunners_tire_physics_explained_in_details
8. Feedback to the SnowRunner team. https://community.focus-entmt.com/focus-entertainment/snowrunner/ideas/16875-subject-feedback-on-physics-vehicle-balance-and-map-design-questions-for-the-dev-team
9. Sumner, O'Brien, Hodgins, Animating Sand, Mud, and Snow. https://arxiv.org/pdf/2302.08683
10. C. Barre-Brisebois, Deformable Snow Rendering in Batman: Arkham Origins, GDC 2014. https://www.slideshare.net/colinbb/gdc2014-deformable-snow-rendering-in-batman-arkham-origins
11. A snow deformation system in Godot. https://80.lv/articles/creating-snow-deformation-system-for-large-terrains-in-godot
12. Thesis on wheels in soft soil, with the Bekker, Wong-Reece and Janosi-Hanamoto relations. https://webthesis.biblio.polito.it/16627/1/tesi.pdf
13. Wheel and soil simulation (narrow wheels sink more). https://yadda.icm.edu.pl/baztech/element/bwmeta1.element.baztech-fbdbbc81-e8ed-4540-b3d1-24ecf9ca3f29/c/trojnacki_simulation.pdf
14. Ground pressure, sand and clay for small vehicles. https://apps.dtic.mil/sti/pdfs/ADA460934.pdf
15. Slip sinkage experiments (summary only read). https://doaj.org/article/dedc741c5b2148c88bd854986747e865
16. Rut depth and passes of a forest machine. https://link.springer.com/doi/10.1007/s13595-020-00948-y
17. Rutting over many passes, dry and wet. https://mdpi.com/1999-4907/15/1/74
18. How to drive in mud, Unsealed 4X4. https://unsealed4x4.com.au/dirty-fun-how-to-drive-in-mud/
19. How to 4WD in mud, 4X4 Australia. https://www.4x4australia.com.au/gear/how-to-4wd-in-mud
20. Offroaders, driving in mud. https://www.offroaders.com/info/tech-corner/reading/mud.htm
21. How to drive in mud, complete guide, Unsealed 4X4. https://unsealed4x4.com.au/?p=173601
22. Mud depth guide (gives no sources of its own). https://www.brainbound.blog/mud-depth-offroad-guide
23. US Army ATP 4-31, Recovery. https://asktop.net/wp/download/ATPs/atp4_31.pdf
24. Tire and soil traction, International Journal of Forest Engineering. https://journals.lib.unb.ca/index.php/IJFE/article/download/30073/1882525337/1882525952
25. Players on mud in SnowRunner. https://steamcommunity.com/app/1465360/discussions/0/4422058658941821494
26. SnowRunner, an article. https://store.epicgames.com/news/snowrunner-is-a-trucking-game-where-your-only-enemy-is-earth

Pages were read through a summarising reader, not word for word. Where a source was only partly readable (12 stops before its end) we used only what was seen. The talk slides [10] do not explain how rims are made.
