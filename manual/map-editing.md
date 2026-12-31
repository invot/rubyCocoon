# Editing the maps

[◀ Manual index](index.md)

The maps are plain text in `scripts/data/maps/`. Each string is one row of tiles, and the legend is at the top of each file.

## Contents

- [Tiles](#tiles)
- [Weapon fixtures](#weapon-fixtures)
- [Signs](#signs)
- [Push puzzles and anchors](#push-puzzles-and-anchors)
- [Valkoog's wind puzzles](#valkoogs-wind-puzzles)
- [Heights, cliffs and ramps](#heights-cliffs-and-ramps)
- [Floods and levers](#floods-and-levers)
- [Bridges and trees](#bridges-and-trees)
- [Rooms and levels](#rooms-and-levels)
- [Towns](#towns)
- [The continuous Scaraba Desert](#the-continuous-scaraba-desert)
- [Riposo Valley](#riposo-valley)
- [Checking maps](#checking-maps)

## Tiles

### Buildings

Buildings are solid rectangles of one letter, for example:

- `C` Beast Center, `X` electronics, `V` Sky Tower
- `I` Gearheart Tower, `B` cathedral, `J` hideout, `Q` temple

### Ground and obstacles

| Tile | Meaning |
|---|---|
| `a` | Walkable shallow water. |
| `~` | Ordinary water, blocked. |
| `w j d o y l i \| x m` | Obstacles. |
| `n` | A washed-out footbridge, mended with the logs stacked by Old Hal's door. |
| `k` | A cliff that needs a winged beast. |
| `u` | A boulder (push puzzle: moves one tile). |
| `e` | An ice block (slides). |
| `c` | An icy floor. |
| `*` | A crystal shard. |
| `&` | A story gate. |

`s` is Cocoon Cove's Old Gear Shack, at the end of the dock (room `shack` in `interior_maps.gd`). `b` is Old Hal the builder's log cabin by the Coastal Path's footbridge (room `kit_cabin` in `interior_maps.gd`, an id kept from when it was Youngster Kit's; its `builder` anchor puts Hal by the fire).

A map's `shoreline: [west_x, slope_start_z, east_x, offshore_end_z]` supplies the smooth sandy profile shared by terrain, character grounding and touch picking; only the authored shallow row is walkable.

### Room templates

In `interior_maps.gd`:

- `>` and `<` are stairs to the next and previous floor.
- `w` in a wall is a window, and a furniture letter is furniture: `room_builder.gd` `KINDS` builds it from `interior_maps.gd` `FURNITURE` and `map_loader.gd` `ROOM_CHARS` (`c` chair, `t` table, `b` bed, `E` desk, `B` bookshelf, `s` shelf, `l` floor lamp, `p` plant, `k` counter, `N` nightstand, `Q` dresser, `)` pouf, `[` basket …). A kind no letter names is a **fixture**, `"fixtures": [[x, y, kind], …]`: `"barrel"`, `"crate"` and `"boulder"` (a large stone) are the workshop props DunGen places, beside `"lockers"`, `"booth"`, `"diner_table"`, `"cash_desk"`, `"computer"`, `"large_plant"`, `"side_coffee_table"`, `"concert_table"` and `"cot"`, and the dungeon props (`"keg"`, `"big_barrel"`, `"barrel_stack"`, `"big_crate"`, `"crate_stack"`, `"trunk"`, `"broken_table"`, `"candles"`, `"torch_stand"`, `"statue"`, `"totem"`, `"tomb"`, `"gravestone"`, `"iron_cage"`, `"banner"`, `"sword_shield"`, `"ice_block"`, `"bones"`, `"stump"`, `"bush"`). Furniture and fixtures stand in caves too, on the cave's floor. Area rugs are `"rug_rects": [[x, y, w, h], …]` in the room's `"rug"` colour, and long runners `"runners"`. DunGen's **Props** layer paints the furniture and fixtures (its Objects layer's **Area rug** drags a rug), so a room's props can be laid out and seen in its Game look. A prop turned in DunGen (R) is `"prop_yaws": [[x, y, degrees]]` by its top-left tile: `map_loader.gd` makes it `"furniture_turns"`, and `room_builder.gd` `furniture_layout` faces it that way with its back to whatever wall is then behind it.
- `K` is a kennel pen and `@` a red phone.
- `_` is a pool of water, sunk in stone. A door symbol of `<` or `>` in `doors` is drawn as stairs.
- An `encounter` with `"roam": true` lets its wild beasts walk the room's floor (a temple's maze) instead of only its mist; `"area": [x, y, w, h]` keeps them to part of the room.
- An `encounter`'s optional `"beasts": [{"race": 30, "lv": [21, 24]}, ...]` gives each race its own level range. Keep
  `"races"` (the same races, the first the most common) and `"lv"` (lowest to highest of them) beside it: phone hints
  and pack sizes read those. DunGen, the dungeon editor (`tools/dungeon_builder`, hosted at
  https://dungen.rubycoccon.pages.dev), writes all three.

## Weapon fixtures

Weapon fixtures use each road's `weapon_obstacles` list, rather than a tile letter. Every entry has:

- a stable `id`
- a `type` (`bullseye`, `bell`, `switches`, `cracked_rock`, `stump`)
- cardinal ordered `targets`
- a reachable default tap approach (`use_from`)

A also works from another clear cardinal approach within seven tiles (one tile for the bat).

- Optional `blocks` retain their original floors when cleared.
- `effect` is `ladder` (an authored ramp becomes a rope ladder), `gate`, or `chest` (a suspended chest falls).
- `reward` gives a chest's `pos` and `item`.

Keep firing lanes clear of trees, rocks, buildings and intervening terrain. Ranged weapons can cross water and shoot up to a visible ledge; a bat still needs an adjacent target on joined ground.

Never rename an existing fixture's `id`: saves use `weapon_<map>_<id>` and a separate `_chest` flag. Keep rewards off the story route. Leave at least **12 tiles** between different fixtures' interaction areas (targets, barriers, rewards and firing tiles); the map checker enforces this spacing in both locked and solved layouts.

## Signs

Signs (`+`) belong on verges beside paths, never on paths, paved walking lanes, bridges or door approaches. Keep them readable and reachable from adjacent level ground. The map checker checks their inferred ground and interaction approach.

## Push puzzles and anchors

- An anchor named `puzzle_exit` marks the tile that counts as solved; `puzzle_area` draws the maze walls plain.
- **Anchors** named `item:<id>` place a fixed item (one anchor letter can be used on several tiles, each with its own flag).
- `inspector`, `warden` and `sentinel` place the road blockers.
- Room templates can have `anchors` too, `item:<id>` ones included.
- A room anchor's character must mean nothing else in a room's `rows`: not a room tile (`ROOM_CHARS` in `map_loader.gd`, which keeps retired letters such as `O`, `R` and `X` as plain floor), not furniture (`InteriorMaps.FURNITURE`), not `P`, and not `*` (a shard) or `$` (a random item). The ones left are the digits and `-`, `'`, `` ` ``, `]`, `{`, `?`, `;` and `,` (plus any character a room's own `doors` claims first). Or name the tile in `anchor_tiles` instead.

## Valkoog's wind puzzles

The wind temple's rooms (`wind_temple_maps.gd`, `wind_sanctum_maps.gd`) are **plate rooms**: a room's `"wind": {"kind": "plates", "pieces": {...}}`, each piece on the room anchor `wind_<id>`. `scripts/world/wind_puzzle.gd` has the rules, `temple_plates.gd` the play, `wind_pieces.gd` the models; [the plate rooms' room data](../docs/wind-pieces-format.md) lists every key.

- **Pieces:** a `plate` (`symbol`: sun, moon, star, eye, leaf or wave) is down while the hero or a twin stands on it; a `hole` blows a stream that shoves the hero, shut or opened by plates; an `updraft` sleeps until a plate or pinwheel wakes it, then carries the hero on; a `pillar` sings its note when a stream reaches it; a `pinwheel` is turned once and for good. Plates and updrafts are floor, the rest solid.
- **Rules:** a plate the hero steps off stays down until that step's air has acted. A room starts afresh each time it is walked into, both twins beside the hero. `"done_at"` shuts a crossed room's holes for good (`wind_quiet_<room>`).
- **Twins:** with them along, the room spawns them and shows the two send buttons (`twin_send_hud.gd`).
- **Testing:** `tools/check_temple_plates.gd` plays the trap rooms' solutions through the rules and looks for dead ends, `tools/check_wind_sanctum.gd` covers the great hall and the rooms after it, and `--scene=temple-plates` walks the trap rooms' solutions in the real world.

## Heights, cliffs and ramps

A map's `heights` rows (one character per tile, lined up with `rows`) give each tile a level, `0`-`9`, one unit apiece.

- `^ v < >` is a ramp rising that way, and a run of them climbs evenly between the levels at its two ends (give it two tiles a level; runs side by side make a wide ramp).
- Neighbours on different levels meet at a cliff.
- `/` and a backslash (written `\\` in the GDScript strings) are diagonal cliffs across their tile: each half takes the level of the neighbours along its two sides, which must agree, and one half must be higher.
- A tile with a diagonal is out of bounds to everyone; walkable ground there becomes `MapGen.LEDGE` (its first type kept in `m["ledges"]` for the ground's look), and scenery on it moves onto the high half.
- Keep the back and sides high and the south low (the camera looks north), put every building, its doorstep and everyone standing about on level ground, and keep tall things off high ground just south of a road.
- `"cliffs": "walls"` draws a town's cliffs as stone retaining walls.

**Cutting corners:** `godot --headless --path . --script res://tools/cliff_corners.gd [-- --write] [map ids]` cuts the square corners of the maps' cliffs into diagonals (outer corners first, then inner ones).

- It reports each corner it leaves square and why (a doorstep, someone standing there, a shore, bridge or ramp beside it, or the only way through) and never cuts a corner that would shut anywhere off. Without `--write` it only reports.
- Run it after drawing new high ground, then both checkers.

**Cliff rock** per biome is `WorldDB.CLIFF_LOOKS`: `tex` (`rock`, `sandstone` or `slate`, the greyed textures `tools/import/import_cliffs.gd` bakes from the cliff packs), `tint`, `scale` (repeats per unit along and down the face), `flutes` (how deep the ribs are), and optionally `band` (strata in a second colour). Cliff faces have no moss overlay. A biome's `"woods"` is the share of its wood tiles that grow a tree (the volcano's thin dead wood).

## Floods and levers

A map's (or a room's) `floods` give a character for each stretch of water that a lever drains (`{"flag", "wet", "dry"}`; with `"rises": true`, a dry channel that fills instead).

- The character stands for its `wet` tile until the flag is set, then for its `dry` one: ground, floor, or a way on, such as stairs that are also in the room's `doors`.
- An anchor `lever:<flag>` places the lever that sets the flag, and the map's `levers[flag]` gives its words (`ask`, `lines`, `done`).
- An anchor `chest:<item>` places a treasure chest.
- `tools/check_maps.gd` checks every map both flooded and drained, and checks that no lever stands behind the water it drains.

### Rooms of several levels

The Temple of Tides shows how a room's `heights` rows work outdoors (`elevation.gd`), with `level_h` the height of a level and `top_level` the digit that is floor level, so the rest sink below it.

- Ramps are drawn as flights of steps and the drops between levels as stone faces (`room_builder.gd` `_levels`), and walls and doors reach down to the floor beside them.
- `water_levels` (`[[flag, y], ...]`) sets the water: it stands at the first `y` whose flag isn't set, drawn by `tide_water.gd`; `floods` decides which tiles are under it.
- `stone_doors` lists door characters drawn as engraved stone doors in an aqua frame, which sink into the floor to open. `arch_doors` builds a door as the temples' stone archway in any room, `stone_panels` as a sealed panel of the wall's own stone, `open_doors` lists door characters left open (an archway with a recessed tunnel behind it), `staff_doors` puts the STAFF ONLY plate on a door's leaf, and `locked_doors` holds a door shut until its flag is set (`""` for one that never opens).
- `puzzle` names a water puzzle in `scripts/data/tide_puzzles.gd`, whose letters in `rows` are its falls' spots and whose levers are anchors `switch:<n>` (0-3 route the falls; the maze's hidden `switch:4` drains it after all four are down). Its back-wall cubby uses `TidePuzzles.CUBBY_TILE`, with the interaction anchor on the raised tile directly in front.
- An anchor `chest:<item>@<flag>` lies hidden until the flag is set. A chest's save flag counts the map's chests in reading order; a `#<n>` on the end of its anchor gives it number n instead, so a moved chest keeps its flag.

## Bridges and trees

- `"bridge_rails": true` puts rails along a map's plank bridges.
- `"rope_bridge": {"start": Vector2i(x, y), "span": 10, "flag": "mesa_bridge_repaired"}` spans a canyon east to west using the Dustwell Well bridge kit. Start is the first tile east of the west bank. Both banks need the same flat elevation. Author the tiles below the deck at canyon-floor height. The flag makes the deck walkable at bank height while the terrain stays below it.
- `"ornate_bridges": [[x, y, w, d]]` builds a stone bridge with balustrades over those tiles (`temple_props.gd`).
- `"bridge_rise": 0.7` stands an ornate bridge's deck that far above its ends, clear of the water with open air under its arch, and gives it two low stone steps up at either end (`world.gd` `_build_bridges`: `BRIDGE_RUN` tiles of them, `BRIDGE_TREADS` steps to a tile). Under a raised deck an open, round-headed arch springs from an abutment at either end and rises to just under the crown. `"bridge_camber": 0.55` arches the deck upward that far at its crown, the balustrades following it. The steps and deck are walked by the tiles' own `ground_h`, so the tiles at either end must be clear of anything standing on them.
- `"tall_trees": [[x, y, w, d]]` makes the trees in those areas an old wood, half as tall again with wider crowns.
- `"low_trees"` areas grow only thickets of shrubs on their tree tiles (undergrowth south of a path, where trees would hide you).

## Rooms and levels

Natural caverns use `"cavern": true` and share Dustwell Well's rock walls and dirt floors on both flat and stepped layouts.

Most rooms are `stage` rooms with a fixed camera, an open front, and the blue entry door (`D`) in a side wall. The door usually has a glazed upper panel. Scaraba uses solid painted panels.

- A building of several rooms (`SHOP_ROOMS`, `HOUSES`) joins them with doors in their walls (`doors`: a symbol for each, and the room it leads to), each room loaded on its own; locked doors (`L`, red) can say what's behind them (`locked`).
- `_through_door` swings the hinged door open and `spawn_at` shuts it behind you. In the Oasis Saloon, `theater_door` marks the single side-wall exit tile at the centre of a pair of doors. Keep a plain wall tile on either side for the wider frame and curtains.
- Stairs (`>`) lead to the next room in the set, which is always a landing (`home_hall`, `house_up_hall`: two tiles deep, the stairwell `<<<` at one end and the doors to that floor's rooms off it).
- Sky Tower lobbies have a visible side-wall entrance like home; lobbies and open-air decks use the same three-tile stair flights and recessed stairwells as home (`stair_flights` in their room templates). Kelpwick has a stairless cargo workroom. Its exterior spiral pairs the outdoor foot with the lookout exit, uses the model’s own tread centres for both clips, and borrows the outdoor scenery for the roof view.
- `RoomBuilder.stair_ways_in` says where each flight can be stepped onto from (its open end only), and coming back down you step off the foot of the flight.
- A room's walls take their finish per zone from `room_builder.gd` `ZONES`, and `"wall_tex": {"stone": "wall_brick"}` names one for a zone instead (brick, `wall_wood` boards, `wall_plaster` with its skirting, the house papers, tiles, marble, `ashlar` or `blocks`), and a `"*"` key names one for every zone. Brick, tiles and boards named this way show their courses, grout and seams (`PATTERNED_WALLS`); the zones' own picks stay smooth. `"wall"` is the colour those walls are tinted with (`"trim"` the plastered ones' skirting and boards), and `"wall_height"` how high they stand (2.8 by default; a cave's rock stands `well_cave.gd` `WALL_H` over the floor beside it, `"tall_back"` higher at its back). DunGen's Room tab picks the material and the colour apart.
- Floors are laid in a material and a colour: `"floor_tex": {"wood": "floor_wood"}` names the floor per zone (`floor_wood`, `floor_wood_2`, `floor_carpet`, `floor_carpet_2`, `floor_tiles`, `floor_stone`, `floor_marble`, `floor_terracotta`, `floor_ancient`, `floor_ring`, `checker` or `floor_cave`), and a `"*"` key lays one floor in every zone at once; `"floor_colour"` lays it in that colour (`room_builder.gd` `floor_surface`): the planks' gaps, the carpet's weave and the tiles' grout stay, in a darker shade. DunGen's Room tab picks the material and the colour apart, with swatches for each.
- Walls can be capped and blacked out: `"black_caps": true` lays a black ceiling tile over every wall and four tiles out behind the back and side walls (`room_builder.gd` `_wall_caps`), so the wall tops end in black rather than the backdrop; `"black_walls": [[x, y], …]` draws those wall tiles flat, unlit black (`_black_walls`), to block the backs of details in front of them; and `"false_walls": [[x, y], …]` are invisible walls (a stage set's false wall) that still block walking. DunGen's Room tab has the caps, and its Objects layer the two wall brushes (on a `#` or a window `w`).
- Fog is a room's own, not painted a tile at a time: `"fog": 7` (1-10; none when absent) hazes the whole room in its own pale wall colour (`world.gd` `_build_room`, `FOG_STEP`), 10 being a very thick fog that hides the far wall. `g` is where wild beasts hide, not a mist tile.
- Raised platforms are `"dais": [{"rect": [x, y, w, h], "steps": [[x, y]] or [[x, y, ">"…]], "rails": false}]`: their tiles stand `room_builder.gd` `DAIS_H` (0.3) over the floor, a step cut into a platform's edge (or on the floor beside it) becomes a ramp up, and a wooden railing runs round the edges that open onto the floor (`"rails": false` leaves a stage open towards its audience). A room with a `heights` grid builds the heights and ignores the platform (`map_loader.gd` prefers `heights`). `"rails": [[x, y, "n"|"e"|"s"|"w"]]` is a railing along that tile's edge on its own, for a stairwell's side, a high walk or a pool's edge; runs that meet join into one balustrade. A cave with a `heights` grid (or a platform, whose tiles become levels) is built by `well_cave.gd` (`room_builder.gd` `_cavern`), so its ramps get their leaning ladders and its platforms their rock cliffs rather than one flat slab. DunGen's Objects layer paints the platforms, their steps and the railings.
- A building whose floors go **down** (`"descends": true` in each of its rooms: the Dustwell church's undercroft, the cistern under Grubb's house in Scaraba, Gravenmoor's cathedral and crypt) reads its stairs the other way: a room's stairwell (`<<<`) leads on to the next room in the set, below, and arrives at the foot of that room's flight (`from_above`); the flight (`>>>`) climbs back up and arrives beside the stairwell it came down (`from_below`). Each stair needs a wall at one end, which is where it climbs to.
- Temple and vault rooms (`"ancient": true`, with `"blocks": true` for the template's own stone as dressed blocks) give their flights a solid stone parapet and their stairwells a low stone kerb instead of wooden rails; `"stone_stairs": true` does the same in any room (the whitewashed church nave). `"temple": true` lights a room as a temple's, dark and lit by its torches, without a `temple_` key (Valkoog's halls).
- `world.gd` `_take_stairs` walks you on up or down the treads (`_on_flight`) while the screen goes dark (`goto_map`'s `fade`, `STAIR_FADE`), and `_arrive_by_stairs` walks the last of them on the other floor.
- `tools/check_maps.gd` checks that every stage room has an outside window and that walls with doors to other rooms have none. The Saloon's `office_window` marks the first of two adjacent `w` tiles immediately right of Rosa's door. They share one indoor view of her desk, two tiles deep, and supply no daylight. The checker also verifies access to the open end of every stair flight.
- Every dungeon of several floors (temples, the crypt, the undercroft, Gearheart Tower) uses the same three-tile flights and stairwells (`stair_flights`), never single stair tiles; the old one-tile stubs are only drawn for a room without it.
- `--scene=doorway` checks the doors, stairs and Mom at home, then walks both ways through the Saloon's theater and office doors. `--scene=dungeon-stairs` walks every dungeon's stairs both ways.

## Towns

`"exit_woods": {"north": [from, to], ...}` stands tall trees across a side's road out past the map edge, at that depth range, so a road's far end is hidden (Bellerive's Dune Road approach); on the desert lands (biomes with `"boulders"`) a rockfall of sandstone boulders can fill the road instead. Both are exempt from the road-clear backdrop check; `world_landscape.gd` `_exit_cover` names the tiles to plant and the cells the follow camera counts as `EDGE_COVER` tiles high solid cover (`world_characters.gd` `_cache_rims`), so it may pan up to that edge.

`"north_climb": [rise, most]` takes the north road uphill past the map edge instead (`elevation.gd`): the ground in the road's columns rises `rise` tiles per tile up to `most`, between the walls the edge band carries on, so the road leaves the top of the screen with no end in sight (Dustwell's canyon road). The follow camera counts the climb, so it may pan up to the north edge.

Towns follow one plan: a main row of buildings with their backs to the tree line, a boulevard along their doors that the town's entrances lead straight onto, and a plaza with the statue in the middle. Shops sit around the plaza and houses at the ends. Big towns have a second row well to the south, behind deep back gardens (six rows behind two-storey shops).

**A town's own look:** `"style"` builds a town's buildings in a style of its own, whatever its biome's (Dustwell's `"frontier"`, `frontier_builder.gd`; Scaraba's `"adobe"`, `adobe_town.gd`).

- `building_looks` can set a building's `"paint"` (red, orange, yellow, pink, coral, gold, rose) and `"frontier"` (`"saloon"`, `"jail"`).
- Authored `street_props` may be the two-tile `wagon`, `water_trough` or `bench` (a two-seat bench in the shared wood, `voxel_props.gd` `bench()`; procedural benches also take the next front tile east, or become a planter where it isn't free), or Scaraba's `adobe_stall`, `adobe_jars` and `adobe_well` (no longer placed: Scaraba's well is a climbable `J` well plot like Dustwell's). A town well is a 2x2 `J` plot whose `building_looks` entry has `"well": true`; add `"dry": true` for a well with no lock. Any other well is boarded over until `well_unlocked`; none ever shows water (`scripts/gfx/well_model.gd`). Keep two rows of shrubs or other blockers behind it so nobody stands hidden behind it (`tools/town_check.py`); shrubs behind a well always grow, even in a desert garden.
- A desert yard's `street_props` may also be plants, each stood in the middle of its tile and turned its own way (`world.gd` `YARD_PLANTS`): `saguaro`, `saguaro_one` and `barrel_cactus` (`voxel_props.gd` cacti), `agave` and `prickly_pear` (`frontier_builder.gd` `yard_plant`). A prop that would cut off a tile or a door is skipped, so keep each dead-end strip's plant at its far end.
- A building with `"yard": true` in `building_looks` gets no random street furniture round it: its yard is dressed by hand (Dustwell's three cottages, whose yards share their fences with no gap between them).
- A room's `"npcs"` role `"folk"` is a named townsperson at home (`chatter_db.gd` `HOME_FOLK`, by room and digit): their name, clothes and what they say as the story goes on (`"lines"` with the town well dry, `"flowing"` once it's filled, `"freed"` once Dustwell's trainers are home). Dustwell's cottages (`dustwell_mint`, `dustwell_iris`, `dustwell_peach`) tell of the town and the old church this way.
- `"town_wall": {"low_from": row}` builds a town wall on the map's `W` tiles (`adobe_town.gd`; low from that row south).
- `"palm_groves": [[x, y, w, d]]` grows palms on a desert town's tree tiles and low shrubs on its bush tiles there instead of boulders.
- `"dead_groves": [[x, y, w, d]]` turns a dry map's tree tiles there into bare dead trees (`voxel_assets.gd` `BARE`: the pack's dead tree with its leafy tufts taken off) and now and then a saguaro, its bush tiles into desert bushes, and scatters dry grass and stones on its open ground, instead of boulders and rock lines (the top of the Mesa Trail).
- `"big_rocks": [lo, hi]` lets a map's `#` rocks grow lo to hi tiles across where they hide nothing: a rock with walkable ground up to three rows north of it (not 1.5 levels higher) stays a low rock, one beside walkable ground keeps the usual size (`world.gd` `_rock_room`).
- `"backdrop_boulders": false` clears the desert scatter beyond a map's edges. `"rock_scatter": 0.0` gives its `#` tiles bare rock ground, which suits authored cliff shelves.
- `"natural_edges": true` runs a desert map on into open country (Dustwell River Landing; `world.gd` `_build_far_land`). Past the terrain's margin the land carries on at the rim's commonest level, strewn with clumped boulders, scrub, cacti and pebbles, out to banded mesas and buttes, and a depth fog fades it all into a clear blue sky. Its `#` rocks lie loose on sand, a varied rock each (the map's front row partly only stones, so it never stands in a line), and pebbles lie about on its sand.
- `prop_clearance: [[x, y, width, depth], ...]` reserves walking lanes and door approaches from both authored and procedural street furniture; authored cargo is also checked for route connectivity.

The camera looks down from the south, so a roof, a tower or a tree hides whatever is just north of it. `python tools/town_check.py` traces the camera's line of sight to every walkable tile (with each building's real roof shape) and reports any tile where the path or the player would be hidden, plus any door, exit or person you can't reach.

### Bellerive

Bellerive keeps the plan in a French Quarter's form:

- Creole townhouses along Rue Royale.
- The Place d'Armes (an open flower garden round the statue) before the bell tower.
- A riverfront row of cottages and shops with walled courtyard gardens behind them (the camera has to see over them), and the promenade on the quay.
- Its catching ground is a fenced park between the town and the arena (`"meadow": {"rect": [...]}`: wild beasts live only in it, in its long grass), where Miss Odile feeds them candy corn; the arena's forecourt is fenced off from the river, so the way there is through the park.
- The waterfront has a continuous boardwalk at least two tiles deep, flush against the stone retaining wall, with stone stairs and matching side parapets starting south of the quay balustrade.
- Lamps sit within continuous wall sections, garden fences end in capped posts, and the eastern shoreline is fenced below the arena.
- Beside the arena the quay's wall drops to a narrow rocky beach at sea level that nothing leads down to (the map's `"rocky_beach": [[x, y, w, d]]`: sand strewn with beach rocks, scenery only, `world.gd` `_rocky_beaches`).
- Crates and open boxes sit against the retaining wall, leaving two clear dock rows and the stairs accessible.
- The steamboat pier runs straight south, two tiles wide, without a crosswise landing.
- Boat berths leave clearance from docks and one another, including paddle wheels and sail booms. The eastern dock ends at a second fishing shack standing over the water, with a Rope Collar, Cloth Band and Twine Anklet (starter beast gear, each giving a 5% stat bonus) to collect inside. Gil's original shack and fishing lesson sit at the west end, with his berth extended south to keep the boardwalk clear.
- The Sky Tower's roof room (`skytower_top`, `"open": true`) gets the hand-built Bellerive vista (`scripts/gfx/bellerive_roof_vista.gd`) instead of the generic drop under an open-air roof: town, garden, park, quay, woods, the sand clearing in the north and its mesas are scenery only, built from one fixed seed, so edits to the real town plan do not move the view on the roof. Its townhouses are light vista-built copies of the Creole row (`_townhouse`, a few milliseconds a house), not `creole_builder.gd`'s walkable buildings. Change the vista script to change what the roof looks over; other towns' roofs are untouched.

### Cocoon Cove

Cocoon Cove uses the supplied, repaired pirate-cove kit (`cove_buildings.gd`).

- Its levels are gentle: the sea and dock 0, the town 1, one terrace 2, and every ramp three tiles long; a rim of tall cliffs (level 6) closes the north, the west and the east above the road out.
- Home and the two scenery homes stand on the terrace, the library (the kit's two-storey `whole_house`, door in the middle) and Beast Center at the land square, and the apothecary to the east. The plaster neighbour's home stands in the western garden.
- Only the right-hand stairs reach the short dock, whose only buildings are wooden shacks: one neighbour (room `cove_dock_shack`) and the gear shack (`s`, room `shack`) at the far end. A path leads to every door, the scenery homes' included.
- Where the camera can't see anyone (the strips behind tall buildings and the south edge of home's lawn), the ground is a fenced-in back yard: a wood picket fence (`z`) closes round lawn, flowers and a few garden props, never thickets and never open lawn the player could stand on unseen. `tools/debug/cocoon.gd` allows walkable ground inside a closed ring of fence to stay unreachable and still requires every other walkable tile to connect to town. Hedges stay one tile thick: a hedge (`t`) is drawn only along its edges, so a thick mass of it would look like lawn you can't walk on.
- Crates and barrels occupy spare edge tiles; `prop_clearance` rectangles reserve walking lanes, stairs and door approaches for both authored and procedural furniture. Its starter gear remains as `item:<id>` anchors.
- Standard full-size doors come from `HouseModels`; the library's awning covers only its door. Each kit house's ground storey is stretched until its doorway takes that 1.8-unit door (clearly taller than the hero), and the kit's own door slab is cut away so the door lies on the wall. All source exterior openings are sealed.
- Its `building_order` lists building origins in saved interior order; `building_looks` selects preferred house models and skins (or `cove_model` for the pirate kit), and `scenery_houses` places noninteractive buildings on solid woodland footprints. After changing its plots, run `tools/bake/bake_cove_measurements.gd` before the Python checker.

## The continuous Scaraba Desert

The Scaraba Desert (`route5`) is one 224×288 tile map, so the player, doors and saves keep stable world coordinates, laid out in `scripts/world/scaraba_desert.gd` as a 7×9 grid of 32×32 sections. Most sections are open dunes: blank sand with a tuft of dry grass, a small shrub or a rock here and there. Each set piece (`POIS`) has a section of its own, and at least one open section lies between any two, so most of a crossing is a long walk over empty sand.

- **Saved tiles.** The open sections come from a handful of saved tiles in `scripts/data/maps/desert_tiles.gd`: four kinds of dunes and three trail pieces (straight, bend and fork). Each is laid in one of eight orientations (`turn_cell`, `turn_point`: four quarter turns, mirrored or not), picked for each open section from its place in the grid. A tile's blockers (shrubs, rocks, cacti; written into the map as bushes, `t`, over sand) keep five tiles off its sides and four off its trails, so any tile can sit beside any other or at the rim. Add a tile there, and add it to `BLANK` to use it for open dunes.
- **Streaming.** `terrain_stream.gd` builds only what is near the hero. A terrain chunk with nothing but plain sand shows one shared flat mesh, moved into place. Each section's scatter is built when it comes into view and freed when it falls well behind. A section with nothing left out (no set piece, clearing or trail crossing it) shares its MultiMeshes with every other section laying the same tile, turned by its own transform. Only the set pieces' `detail_rects` (what they changed, plus two tiles of sand) go through the ordinary tile-by-tile terrain and scatter (`terrain_mesh.gd` `regions`, `world.gd` `_span_cols`). Wild beasts spawn in nearby sand and despawn when far away.
- **The trail.** A shallow track of pale sand (`trail_texture`) always runs from the Mesa Trail gate west past Bever's Cliff Cave, north and east past the Dune Supply Stop, and north to the five plates, and it stops there. Set pieces' own stretches are `POI_TRAILS`; the trail's sections between them are `TRAIL`. Once the plates are pressed (`desert_star_open`), `OPEN_TRAIL` and `POI_OPEN_TRAILS` add the way on north to Scaraba's gate. Every stretch runs from the middle of one side of its section to the middle of another, so neighbouring stretches meet. `route()` gives the trail as one line of points (tests walk it).
- **Scaraba's gate.** Once the trail runs to the town, Scaraba's south wall stands across the gate section's top row (`TOWN_SPAN`, `W` tiles) with its gateway on the trail (`GATEWAY`), so the trail ends at the town's gate instead of fading out at the map's edge. The wall is the town's own adobe wall (`adobe_town.gd` `wall()`, its `"town_wall"` limited to that row, its merlons facing the desert and a little lower than in town, `TOWN_WALL_TALL`, so the town shows over it). `adobe_town.gd` `town_front()` adds the rest past the map's north edge: corner towers and side walls, the street running on through the gateway, houses either side of it and one across its end, and palms over the wall. The edge's sand veil keeps clear of the wall. Before the plates are pressed the desert has no wall and no town there.
- **Valkoog's approach.** The air temple is not in the desert at all: it has a map of its own, **Valkoog Approach** (`valkoog_road`, `scripts/world/valkoog_road.gd`), west out of Scaraba's town centre, laid from the desert's old `valkoog` section (`desert_sections.gd`) as one 32×26 map: the terraced pyramid and its grand stair at the north end, an east gate into the desert, and the pale track from it along the dunes to the stair's foot. So the section's old place in the desert, (1, 1), is open dunes like the rest, and the desert's trail simply ends at the town's gate. `GameState._valkoog_road` moves an older save's temple rooms (`route5#0` → `valkoog_road#0`) and their flags over. `MapLoader.building_of` finds a building by its number.
- **Crossing.** Each edge sends a lost traveller back to the map they entered from (`desert_entry`), behind a longer fade so the step through the edge is seen. The far gate lets you through once the plates are pressed. The rim is blank sand with only a tuft of dry grass here and there, and a wash of warm yellow and sand folds in over the screen as the hero nears it, a little at nine tiles out and all the way at the rim; both gates keep clear of it (`world.gd` `_build_edge_veil`). A save from before the sections (no `desert_sections` flag) comes back by the gate it entered from.
- **Pools.** Each pool's shore, its palm, a ring of green grass and the traveller in the oversized hat beside it are placed from `OASES`, `OASIS_GRASS` and `OASIS_GUIDE` (the guide's look and lines are `desert_sights.gd` `GUIDES`, in `OASES` order). A pool is never bare sand, and the person there always says something silly and then something that helps with the way on.
- **The plates and the diamond.** `scripts/story/rubywave.gd` builds a low sandstone pentagon with a pressure plate at each corner. The top supports actors at `world.ground_h`. The stone tablet (`STAR_TABLET`) shows the star with the bottom-right-to-top stroke absent. After Rosa's hand-in sets `band_freed` and promises the tickets, the band waits near the tablet and the player assigns them to the first four points of the carving in order, then takes the lower-right plate. Correct assignments persist under `desert_star_assignments`. Unfinished assignments from the older puzzle start fresh. The caravan chest holding `desert_diamond` is at the lone palm, two sections west.
- **Buildings.** Keep the desert's first building number empty (`route5#0`, where Valkoog's temple stood; `"keep_order_ids"`), the Jackals' Hideout at `route5#1`, the Dune Supply Stop at `route5#2`, and Bever's Cliff Cave at `route5#3`. The cave's south-facing door tile is at ground level below its mesa, on the trail. Its `"cliff_cave"` look cuts a hole into the south cliff face directly above the door tile. Inside is one long cave (`scaraba_bever_cave`, the user's DunGen layout): the way in is at the top of the back wall, wooden ladders step down seven floors past a chest, and Bever Tuck waits on the open ground at the front. Wild beasts roam the ledges, but never Tuck's own floor. The supply stop uses the standard apothecary and its counter phone. Valkoog's terraces live on in its own map, which reuses the same section's rows.
- **The Brimwheel Brothers.** Their broken slot cabinet stands in a clearing east of the Mesa Trail entrance. Keep the walk from the south spawn to the cabinet clear before the plates are pressed.
- **Testing.** `check_maps.gd` checks the grid and its buildings in both states. `--scene=desert-layout` walks the trail from the south gate past the cave and shop to the plates, then after the solve on to Scaraba and back, and checks the edge returns, the hand-in, the plates, the shop and save migration. With `--desert_shots=res://build/shots/...`, it opens the real office and desert for screenshots. `--scene=build-profile --maps=route5` times the build.


## Riposo Valley

`route5b` is a single 30×54 route map, not a desert-style director. Its south mouth lines up with Scaraba's north gate (x14-15) and its north mouth with Copperpick's south road (x20-21), and its biome is `prairie` (green ground and prairie trees, with the desert's sand still used at the south mouth). A rock ridge (y25-31, level 2) crosses the valley with a two-tile pass; the crayon statues stand in it, with more on side branches. They are `weapon_obstacles` entries of `type: "crayon"` with their own `flag_name` (`crayon_statue_<n>`), `blocks` on their own tile, and a `use_from` tile in front; `tools/check_maps.gd` leaves them out of the 12-tile fixture spacing rule and the exit-blocking test, because they are a story lock (Volt's `crayon_eater`), not a weapon lock. The old drovers' cut (x16, y14-22) is a one-tile shortcut gully blocked by an earth boulder (`o`). `tools/cliff_corners.gd --write` has cut the ridge's square corners.

## Checking maps

**Nothing tall between a road and the camera:** `check_maps.gd` flags any tree or building up to three tiles south of a road, a bridge, the plaza or anyone standing about, further when it stands on higher ground (trees in a map's last three rows are drawn as shrubs, or low rocks in the desert, so they don't count). Use bushes, rocks, fences, water or tall grass there instead. On the Coastal Path everything south of the trail is low.

**No slipping past a teacher:** `check_maps.gd` also walks every way from each of a map's exits to the others and flags a teacher (`world_db.gd` LESSON_TRAINERS, ARENA_LESSONS) whose line of sight (straight ahead, 4 tiles, up to the first wall or person) it can get past without crossing, and indoors one who doesn't see the tile you come in on. Teachers notice you as you arrive on a map and after another teacher's lesson, not only when you step into their sight (`world.gd` `spot_you`).

After editing, run the map checkers (the Godot one also flags anyone indoors who faces a wall):

```sh
godot --headless --path . --script res://tools/check_maps.gd
python tools/town_check.py
```
