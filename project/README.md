# Hollow Ridge 4x4
Read START_HERE.md in the folder above this one.

## Big map
- `maps/bigcountry/`: ground, water and trees of the 6 km map. NEVER run `tools/bigmap.py` over it once roads are being drawn: the drawing would no longer fit.
- Draw roads in the game (title: "Big map: draw roads", or `-- --bigroads`) or in the page `tools/bigmap_page.py` makes. Both use the same `hollow_ridge_roads.json`.
- `python3 tools/bigmap_roads.py DRAWING.json maps/bigcountry maps/NEWNAME` cuts the roads into a copy of the map.
- Code: `big_world.gd` (map), `big_look.gd` (fly, jump), `road_editor.gd`, `road_plan.gd`. Tests: `-- --bigmap`, `-- --bigroads=test`, with a screen `-- --bigroads=late`.
