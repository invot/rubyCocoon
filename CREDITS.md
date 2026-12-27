# Ruby Cocoon: credits

**Approved broadleaf artwork candidate (not yet integrated):** [Stylized tree](https://sketchfab.com/3d-models/stylized-tree-6ba26deef34249ddb8694888b47db449)
by [roroer](https://sketchfab.com/roroer), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), modified:
recoloured, root flare added, rearranged into three variants, decimated into LODs.
See [source and modification details](licenses/broadleaf_roroer.md).

**Menu icons** (items, notice symbols, stars, hearts, gold, energy, arena crests, the travel book's tabs and the flute
game's control prompts) are recoloured and restyled by `tools/bake/build_icons.gd` from these vector packs (sources kept in
`tools/icon_src/`, choices and colours in `tools/icon_manifest.gd`):
- [game-icons.net](https://game-icons.net), [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/), by
  Lorc, Delapouite, Carl Olsen, Caro Asercion, Cathelineau, DarkZaitzev, Faithtoken, Lucas (lucasms) and Sbed.
  See [licence and contributor list](licenses/game-icons.net%20-%20License.txt).
- *at-icons* 1.6.0 by Valentin Fossati (Voxybuns) and contributors, MIT. See [licence](licenses/at-icons%20-%20MIT.txt).
- *Input Prompts* 1.5 by [Kenney](https://www.kenney.nl), CC0: the info and arrow flairs, the Switch direction buttons and the Xbox A / B
  prompts; the touch pad (Xbox d-pad, A, B and START, and a PAUSE pill made from the START pill and the Pause key), the
  keyboard strip's keys and the controller illustration's buttons (`assets/ui/input_prompts/`). See [licence](licenses/Kenney%20Input%20Prompts%20-%20License.txt).

**Controller illustrations:** [Controllercons 2.1](https://controllercons.github.io/) by Kieran McClung,
SIL Open Font License 1.1. Duotone SVGs use a white fill and larger rasterization size for the game UI.
See [provenance](licenses/controllercons.md) and [licence](licenses/Controllercons%20-%20OFL.txt).

**Cocoon Cove layout proposals:** *Towns* and *WholeHouseFBX* by
[loafbrr](https://sketchfab.com/loafbrr), CC BY 4.0. Extracted scenery meshes, LODs,
resized and smoothed textures. See [source links and licence](licenses/pirate_cove.md).

Code, procedural buildings, maps and writing were made for this project.
The Brimwheel Brothers' broken slot cabinet uses [Slot Machine](https://sketchfab.com/3d-models/slot-machine-5b4f6094b2cd469fb2904c256f7515eb) by [davidgersch](https://sketchfab.com/davidgersch), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), as a visual reference. Ruby Cocoon builds its own low-poly cabinet and damage details with the game's painted materials.
The supplied fences replace the former PSX fence meshes and Bellerive's procedural garden ironwork:
**Low Poly wood fence on grass** by cattleya (CC BY 4.0), **Iron Fence** by BaseCubeRo
(CC BY-NC-SA 4.0), and the supplied **Low Poly stone fence on grass** archive (no creator or license included).
Display lawns were removed, reusable sections fitted to tiles, and textures smoothed.
See [source details, embedded licenses and conversion notes](licenses/supplied_fences.md).
The procedural exterior windows (`scripts/gfx/cartoon_windows.gd`) use the supplied **Stylized Cartoon Windows**
by Canino3d and **Windows Pack** by Midox as visual references. Both identify CC BY 4.0 in their GLB metadata;
no meshes or textures from either pack are redistributed. See [window reference provenance](licenses/window_references.md).
Kelpwick's stilt huts are adapted from the user-supplied **Low poly stylized tribal tropical hut** archive:
its mesh and painted wood, plaster, windows and thatch, with pastel plaster, solid wooden doors, stilts and stairs.
The wooden fences share the huts' painted timber texture.
See [source details and conversion notes](licenses/tribal_hut.md).
Kelpwick's arena uses **Stylized House** by [Kesenkai](https://sketchfab.com/kesenkai),
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), supplied as `stylized_house.glb`.
The TV antenna and original door are removed; the model is fitted to its plot and given the huts' solid wood door.
See [source and conversion details](licenses/kelpwick_arena.md).
The procedural harbour pleasure boats, shallow-water footstep sounds, the night crickets and the ducks' quack (`tools/bake/make_sfx.py`) are original project assets.
The battle mural textures (`assets/battle/backdrops/`) are rendered derivatives of the regional scenery already
credited below, baked by `tools/bake/bake_battle_backdrops.gd` and passed through the shared smoothing pipeline.
See [battle backdrop provenance](licenses/battle_backdrops.md). The translucent yellow targeting arrow is original procedural geometry.
The pre-baked battle ring graphics (`assets/ui/battle/`) and encounter sweeps (`assets/audio/battle/`) are generated
from the project's existing battle and sound code by `tools/bake/bake_battle_art.gd`. House measurements
(`assets/houses/measurements.res`) are geometry metadata derived from the credited house models below; their meshes
and textures are unchanged.
The downloaded packs themselves aren't kept in the repository (they were in `psx/`, `voxelassets/`, `ui/`,
`music/`, `sfx/`, `new models/` and `new beasts/`): only what the game uses is, converted into `assets/`, plus the
fonts in `ui/` and the sound effects in `sfx/` the game plays. The licence files the packs came with are in
`licenses/`. To rebuild an asset with its `tools/` importer, download its pack again (the sources are listed below).
**Project rule: a pack that came with no credit or licence is used as Creative Commons.** Packs with their own terms follow those terms.

## Supplied stylized environment collections

- **Environment Pack - Stylized Nature**, **Environment Pack - Grass**, and **Environment Pack - Stylized Rock**,
  supplied by the user as three ZIP archives. No author, source URL or license document was included in those
  archives; no license or creator is inferred. See `licenses/supplied_environment_packs.md` for the provenance record.
  `tools/import/prepare_stylized_nature.py` extracts selected showcase objects; `tools/import/import_stylized_nature.gd` preserves
  their normals/UVs, centers and normalizes them, bakes their textures, and generates LODs. Some yellow foliage is
  recolored green. Grass uses the pack's simpler solid-blade clumps. The shared texture smoothing pass supplies the game's soft finish. Original downloads are untouched.

## Western packs (Dustwell Oasis and the desert roads)

- **Stylized Desert Cliffs Asset Pack**, **Low Poly Western**, **Western Pack: Hand Painted House Set (Low Poly)**,
  **Western Town Buildings LowPoly Package**, **Western Saloon** and **Western Diorama - Low Poly**, supplied by the user
  as six ZIP archives of OBJ and PNG files. None names an author or a licence, so (the user's rule) they are recorded
  as Creative Commons; see `licenses/supplied_environment_packs.md`.
- `tools/import/import_western.gd` bakes the covered wagon and water trough of Low Poly Western, painted by part, into
  `assets/exteriors/wagon.res` and `water_trough.res`. The cliff pack was tried and dropped (the desert keeps the
  terrain's own cliffs). The other packs were the reference for Dustwell's
  buildings (false fronts, boardwalk porches, the saloon's balcony and batwing doors, the barred jail), which
  `scripts/gfx/frontier_builder.gd` builds from the game's own wall pieces. Original downloads are untouched.

## Cliff textures (`assets/textures/surfaces/cliff_*.png`)

The cliffs themselves are the terrain's own, built from the maps' heights (`scripts/world/terrain_mesh.gd`); these
packs only gave their rock its texture. `tools/import/import_cliffs.gd` crops a stretch of rock face from each pack's
colour texture, turns it grey (the game colours it per biome, `WorldDB.CLIFF_LOOKS`), makes it tile seamlessly and
bakes it at 512 px or less; `tools/smooth_textures.gd` then softens it. No meshes are used. Original downloads are
untouched.
- **Sandstone | Cliff** by YadroGames (https://sketchfab.com/erroratten), licensed under CC BY 4.0
  (https://creativecommons.org/licenses/by/4.0/), in two versions:
  https://sketchfab.com/3d-models/sandstone-cliff-f525eb2600e34f78b6e2811d678ce246 (`cliff_rock.png`, the warm
  fluted rock of the coast, rivers and jungle) and
  https://sketchfab.com/3d-models/sandstone-cliff-49722e53941c46339b0cfd74bfcb5669 (`cliff_sandstone.png`, the
  desert, western and mesa cliffs).
- **Stylized Cliff-Faces**, supplied by the user as a ZIP of OBJ and PNG files (`cliff_slate.png`, from
  `CliffFaces_Set01_Diffuse.png`: the mountain, volcano, hot spring, moor and steampunk cliffs). It came with no
  credit, so it's Creative Commons; see `licenses/supplied_environment_packs.md`.
- Looked at and not used: **[Free] Layered Cliffs** by SimplePolygon (CC BY 4.0), **Cliff_Stylized** by acipa1234
  (CC BY-SA 4.0) and **Modular cliff** (supplied as a ZIP, no credit).

## PSX art (`psx/` → `assets/nature/`, `props/`, `boats/`, `robots/`, `houses/`, `exteriors/`, `interiors/`, `textures/surfaces/`)
The low-poly PS1-style world. The packs were downloaded into `psx/` (not part of the game; see
`psx/Jade Coccon index.csv`). `tools/bake/build_psx_textures.gd` and `tools/import/import_psx_models.gd` make the
copies the game uses. *Changes made to all of them:* textures shrunk to 128 px or less and, for the
surface textures, turned grey so the game can colour them per town and biome; some models brightened,
desaturated or recoloured; each model's meshes merged into one, with automatic levels of detail.
- **3D Retro Medieval/Fantasy Building Kit** by chilly_durango, CC0,
  https://chilly-durango.itch.io/medieval-building-parts (wall, wood, cobble and paving textures).
- **Mini Texture Pack 2: Rooftops** by Screaming Brain Studios, CC0,
  https://screamingbrainstudios.itch.io/mini-texture-pack-2-rooftops (roof and bamboo textures).
- **RetroGround Free** by Binbun3D, licensed under CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/),
  https://binbun3d.itch.io/retroground-free (ground textures).
- **FOXTEX** by Foxhead, CC0, https://foxh3ad.itch.io/foxtexcom (water and lava animation frames).
- **Retro PSX Style Tree Pack** by Elegant Crow, CC0, https://elegantcrow.itch.io/psx-retro-style-tree-pack (trees).
- **PSX Forest Free** by heyheythere - https://heyheythere.itch.io/psx-forest-free - CC BY 4.0
  (bushes, fern, boulder, dead tree, stump, fence, log, campfire).
- **PSX Cemetery Kit Free** by heyheythere - https://heyheythere.itch.io/psx-cemetery-kit-free - CC BY 4.0
  (headstones, celtic cross, tomb, gas lamp, iron gate, stone wall and pier).
- **PSX Castle Kit Free** by heyheythere - https://heyheythere.itch.io/psx-castle-kit-free - CC BY 4.0
  (cask, crate, banner, torch, round pillar; a door and banners for a castle-keep
  arena, no longer in the game).
- **PSX Western Town Kit Free** by heyheythere - https://heyheythere.itch.io/psx-western-town-kit-free - CC BY 4.0
  (tumbleweed).
- **PSX The Island Pack** by Caliber Creations, https://caliberuk.itch.io/psx-the-island-pack (palms, beach
  plants, rocks, rowboats). Free for games, including commercial ones; the raw files may not be redistributed.
- **Ferry**, a passenger motor boat in 35 OBJ parts downloaded into `psx/ferry/` (Captain Gull's ferry at
  Bellerive, baked by `tools/import/import_psx_ferry.gd`). *Changes made:* only the outside kept (the seats and floors
  under its roof, its roof vents, side boards, display stand and waterline ring left out), cut from about 1.5
  million to 4,400 triangles, painted flat colours (it came with no materials). It came with no credit, so it's
  Creative Commons.
- **Water Temple Island**, a temple on an island in 22 OBJ parts downloaded into `psx/water_temple/` (the Temple of
  Tides, baked by `tools/import/import_psx_tide_temple.gd`). *Changes made:* only the temple kept (the island, its trees and
  rocks, the sea dome, the courtyard's carved paving, the fountain's jet, the roof's fretted rim, the grand stair and
  the foundation below ground left out), cut from about 80,000 to 5,300 triangles, and laid with the game's own mossy
  stone textures (it came without materials); a gatehouse and plants are added in the game. It came with no credit, so it's
  Creative Commons. A Minecraft jungle temple pack, downloaded at the same time, was used only as a layout reference.

### Towns and buildings (`assets/houses/`, `assets/exteriors/`, `assets/interiors/`)
Made by `tools/import/import_psx_houses.gd`, `tools/import/import_psx_exterior.gd`, `tools/import/import_psx_interior.gd`,
`tools/import/import_psx_furniture.gd` and `tools/import/import_psx_phones.gd`.
*Changes made:* models merged, centred, turned to face one way and scaled to the game's people; textures shrunk to
128 px or less; houses re-skinned per town from the pack's own tiles; wall sections split so each building's own wall
finish shows through; counters, booths and street furniture stretched to fit their tiles; the furniture pack's
untextured pieces cut out of its showrooms, sized to their tiles and coloured part by part (frames, bedding,
upholstery) over a wood grain and cloth weave of our own.
- **PS1 House Pack - 100 Low Poly Houses, Textured Inside and Out** by najjar320,
  https://najjar320.itch.io/ps1-house-pack-100-low-poly-houses (the houses and shops). Free for commercial use; credit
  appreciated, not required; the files may not be redistributed.
- **PSX modular house interior pack** by DissonantVoid, https://dissonantvoid.itch.io/psx-retro-interior-pack
  (kitchens, bathrooms, wardrobes, shelves, ornaments, doors, windows, wall and floor textures). Free for
  commercial use; the files may not be redistributed.
- **Furniture pack** by Anker's Assets, CC0, https://ankersassets.itch.io/ (six OBJ showrooms, `model_0.obj` to
  `model_5.obj`, with no textures, downloaded into `psx/furniture/`: the bunk beds, sofas, armchairs, desks,
  nightstands, TV stand and bench).
- **KayKit Furniture Bits 1.0** by Kay Lousberg, https://www.kaylousberg.com, CC0 (glTF copied into
  `psx/kaykit_furniture/`; baked by `tools/import/import_kaykit_furniture.gd` into `assets/interiors/kk_*.res`): every
  room's houseplants (potted cacti), floor and table lamps, chairs and stools, beds, tables, coffee tables, the long
  chest of drawers used for dressers, and the area rugs; since 2026-11-15 also the dressed wall shelves, low
  cupboards, loose pillows and a set of books in homes. *Changes made:* each piece sized to its tiles; its atlas
  halved to 512 px; the blue cloth split off and painted from a grey copy of the atlas so each room can colour it.
  See [licence](licenses/KayKit%20Furniture%20Bits%20-%20License.txt).
- **Rustbound Iron Cage** by Ar3Designer (https://sketchfab.com/Ar3Designer), licensed under
  [CC BY 4.0](http://creativecommons.org/licenses/by/4.0/),
  https://sketchfab.com/3d-models/rustbound-iron-cage-fcc2a26b6d8e49ed96c1909fec32dade, supplied as
  `psx/iron_cage/rustbound_iron_cage.glb` (the cages in the prologue's freight warehouse, baked by
  `tools/import/import_iron_cage.gd` into `assets/props/iron_cage.res`). *Changes made:* its base and 36 bars merged into
  one mesh; only the colour texture kept, at 512 px and smoothed for the game's painted look (no normal or metal
  maps); tinted darker in the film.
- **Well** by VitSh (https://sketchfab.com/VitSh), licensed under
  [CC BY 4.0](http://creativecommons.org/licenses/by/4.0/),
  https://sketchfab.com/3d-models/well-016743c084c24cde9b40f18d44d60e25, supplied as `psx/town_well/well.glb`
  (Dustwell's town well, baked by `tools/import/import_dustwell_church.gd` into `assets/props/town_well.res`). *Changes
  made:* merged into one mesh two tiles across; its palette texture enlarged by whole pixels and smoothed, and the
  shaft's green floor painted dark for the dry well.
- **JBL+Speakers STANDING TRIPOD**, **LIGHTING RIGG 8 METER CENTER** and **LIGHT BAR 10METER GANTUNG WSDESIGN** by
  eventdesignws (https://sketchfab.com/eventdesignws), licensed under [CC BY 4.0](http://creativecommons.org/licenses/by/4.0/),
  https://sketchfab.com/3d-models/jblspeakers-standing-tripod-bc525345c2774620bd507c8f02794245,
  https://sketchfab.com/3d-models/lighting-rigg-8-meter-center-98c7da13456b42beb9ec5605490419c8 and
  https://sketchfab.com/3d-models/light-bar-10meter-gantung-wsdesign-70b5eeb80628457da69a606ebc08adcc, supplied as
  `psx/music_gear/*.glb` (the switched-off sound and light gear on the Oasis Saloon's concert stage, prepared by
  `tools/blender/music_gear.py` and baked by `tools/import/import_music_gear.gd` into `assets/props/music_speaker.res`,
  `music_stage_lights.res` and `music_bar_lights.res`). *Changes made:* from each rig only a few of its light fixtures
  kept, its truss, hoists, chains and cables removed and each fixture stood upright on the floor; all three decimated to a few thousand triangles; their materials
  replaced by soft painted colour squares of one shared atlas.
- **Lowpoly Instrument Set**, supplied by the user as `Lowpoly Instrument Set.zip` (38 uncoloured OBJ parts) with no
  author or licence named, so used as Creative Commons under the project's rule; kept in `psx/music_gear/` (the
  band's instruments on the Oasis Saloon's concert stage, baked as above into `assets/props/music_<instrument>.res`).
  *Changes made:* its parts sorted into separate instruments, the long ones stood upright, each sized for the game,
  and painted from the shared atlas (it came without materials).
- **Western Church** (a whitewashed plank church, "Iglesia"), supplied by the user as `Western Church.zip` with no
  author or licence named, so used as Creative Commons under the project's rule; kept in `psx/western_church/`
  (Dustwell's old church, baked by `tools/import/import_dustwell_church.gd` into `assets/exteriors/western_church.res`).
  *Changes made:* turned to stand y-up, scaled to 6.3 tiles across with its nave shortened to 6.6; only its colour
  texture kept, at 1024 px with its ambient occlusion multiplied in, and smoothed (no normal, metal or roughness maps).
  Its two crosses (the steeple's and the front door's) cut away; the air emblem and plaque hung in their place are
  the game's own (`tools/bake/bake_air_emblem.py`).
- **warehouse FREE LOW-POLY FOR GAMES** by dasy444 (https://sketchfab.com/dasy444), Sketchfab Standard licence,
  https://sketchfab.com/3d-models/warehouse-free-low-poly-for-games-32eeb06ebf8a45db85ea5f98b26f33de: used only as
  a visual reference for the prologue's freight warehouse (its shape, truss roof, window bands and containers),
  which is built in `scripts/story/opening.gd` from the game's own pieces. None of its meshes or textures are in
  the game.
- **Antique 1930s Rotary Telephones** by Mad_Lobster_Workshop (https://sketchfab.com/Mad_Lobster_Workshop),
  https://sketchfab.com/3d-models/antique-1930s-rotary-telephones-c08787c11a494006afbc50a435e7c4c8, downloaded as
  `psx/phones/antique_1930s_rotary_telephones.glb` (the red phone in homes, Beast Centers, shops, arenas and temple
  doorways, baked by `tools/import/import_psx_phones.gd`). *Changes made:* the red one of the five taken, its cord left off,
  cut from about 9,600 to 600 triangles, its texture replaced by flat colours sampled from it. The file's licence
  says only "COPYRIGHT TO Mad_Lobster_Workshop": **check the terms before release.**
- **Old public telephone** ("telefone publico antigo"), downloaded into `psx/phones/source/` with its textures (the
  payphone by each town's square, on a post and hood of our own, baked by `tools/import/import_psx_phones.gd`). *Changes
  made:* its cord left off, its orange painted red, cut from about 18,600 to 500 triangles, flat colours sampled from
  its textures. It came with no credit, so it's Creative Commons.
- **Retro Modular House Pack** by Elegant Crow, CC0, https://elegantcrow.itch.io/retro-modular-house-pack (wall
  sections with doors, windows and shutters: shop fronts and the landmarks).
- **DINER**, **6TWELVE** and **Trailer Park** by Elbolilloduro, https://elbolilloduro.itch.io (shop counters, diner
  booths and tables, coffee machines, kitchen appliances, lamps, plants and ornaments). Free for commercial use; the
  files may not be re-uploaded.
- **PSX Mall Kit Free** by heyheythere - https://heyheythere.itch.io/psx-mall-kit-free - CC BY 4.0 (the till).
- **PSX Building Kit Free** by heyheythere - https://heyheythere.itch.io/psx-building-kit-free - CC BY 4.0 (chimney).
- **Retro 3D Assets Pack - Urban Props #1**: 3D Model by Conor McKenna (CyberThreat/Aphelios),
  https://cyberthreat.itch.io/retro-3d-style-assets-pack-1-urban-props, licensed under CC BY 4.0
  (https://creativecommons.org/licenses/by/4.0/) (benches, bins, hydrants, air conditioners, dumpsters).
- **PSX Dungeon Boxes and Barrels Pack** by Games by McSteeg, https://mcsteeg.itch.io (the older crates and barrels,
  no longer shown). Free for commercial use; the files may not be redistributed.
- **KayKit Dungeon Pack 1.1** by Kay Lousberg, https://www.kaylousberg.com, CC0 (the treasure chests that hold the
  items lying about the world and the temples' treasures, the fitted and cracked masonry lining Dustwell Well's excavated halls, the crates and barrels, the street benches, made by stretching its stool along the seat, and the temple dragons' hoards of coins, trunks, arms, candles, keys and plates; baked by
  `tools/import/import_kaykit.gd`), and the dirt floors, barrels, boxes, kegs and broken tables of the Dustwell Well's caves
  (`-- --well-floors`). Its **1.0** release (same author and licence) gives the dungeon wall, corner, T, crossing and
  end pieces of the well's cut stone and Dale's bedroom (`-- --well-walls`).
  See [licence](licenses/KayKit%20Dungeon%20Pack%20-%20License.txt).
- **Rope Bridge** by TheMelon (https://sketchfab.com/TheMelon),
  https://sketchfab.com/3d-models/rope-bridge-18b72530ee144dc190aad9dc86c1c1fc, licensed under CC BY 4.0
  (https://creativecommons.org/licenses/by/4.0/) (the rope bridges over the Dustwell Well's cracks, downloaded as
  `psx/rope_bridge/rope_bridge.glb` and baked by `tools/import/import_rope_bridge.gd` into `assets/props/rope_bridge_*.res`).
  *Changes made:* one of its two halves kept without the centre pier and stretched over each gap, cut into posts,
  planks and ropes, its three dangling planks put back in line, recoloured with the game's wood and rope.
- **Mallard Duck (Drake), Stylized, Rigged & Animated** by Liray 3D, Standard Fab licence (Jared's ducks, in the
  dream, the jail and on the roads: `assets/animals/duck.glb`, cut down to 5,000 triangles with its rig and clips).
  See [source and modifications](licenses/duck_stylized_liray3d.md).
- **PSX style modular hedges** by valsekamerplant, CC0, https://valsekamerplant.itch.io/psx-style-hedges.
- **Stasis Chamber** by KieranEdwards (https://sketchfab.com/KieranEdwards),
  https://sketchfab.com/3d-models/stasis-chamber-0d09b5d0355d4727bd601015f394de3f, licensed under CC BY 4.0
  (https://creativecommons.org/licenses/by/4.0/) (the Beast Centers' healing machine, downloaded as
  `psx/stasis_chamber.glb` and baked by `tools/import/import_psx_stasis.gd`). *Changes made:* cut from about 18,500 to
  2,900 triangles; normal and metal maps left off; textures shrunk to 128 px; the glass made to glow while it heals;
  a lamp per beast added round its foot. No longer in the game: the Beast Centers now heal at a stone font
  (`scripts/gfx/beast_temple.gd`).
- **FREE Castle and Fort Builder Pack** by Games by McSteeg, https://mcsteeg.itch.io/castle-and-fort-builder-pack
  (walls, round towers, battlements, cone roofs and windows for a castle-keep arena, the rubble stone warmed to
  sandstone; no longer in the game). Free for personal and
  commercial games; may not be redistributed as your own.
- **FREE PSX Alone in the Dusk** by EmaceArt (Maciej EmacArt),
  https://emaceart.itch.io/alone-in-the-dusk-psx-environment-asset-kit (a rooftop billboard and a utility pole for the
  electronics shop; no longer in the game). EmacEArt Asset
  License: free for personal and commercial use, credit not required; the files may not be resold or passed on as
  standalone files.

### Beasts, before the modular creatures (`assets/psx/beasts/`, made by `tools/import/import_psx_beasts.gd` and `tools/bake/make_beast_icons.gd`; no longer used, except the Codex head)
*Changes made:* models turned, centred and scaled to one size; textures shrunk to 128 px; every model is
recoloured in the game with each beast's own colours (and its menu icon rendered from it and recoloured the same way).
- **Everything Library 01 - Animals** by David OReilly, https://davidoreilly.itch.io/everything-library-animals
  (most of the beasts).
- **LowPoly Animated Monsters** by Quaternius, CC0, https://quaternius.itch.io/lowpoly-animated-monsters
  (the dragon and the slime).
- **Animated Robot** by Quaternius, CC0 (the OBJ copied into psx/quaternius_robot/): the Codex's head, head only,
  recoloured orange with flat-fronted eyes and separate brows by `tools/import/import_codex_head.gd`.
  See [licence](licenses/Quaternius%20Animated%20Robot%20-%20License.txt).
- **PS1/PSX Fish Pack** by CursedLake, https://cursedlake.itch.io/ps1psx-fish-pack (clownfish, catfish, perch).
- **Fish - PolyPack Asset** by ALSTRA INFINITE, https://alstrainfinite.itch.io/fish (the shark).
- **PS1/PSX style alpaca & capybara models** by obliviist,
  https://obliviist.itch.io/ps1psx-style-alpaca-capybara-models.

### Robots (`assets/robots/`, made by `tools/import/import_psx_robots.gd` and `tools/bake/make_beast_icons.gd`)
*Changes made:* models merged, turned, centred and scaled to one size; the T-posed arms swung down to the sides;
textures shrunk to 128 px; menu icons rendered from them.
- **Retro Robots without Rig - PSX Asset** by Bricchi Games, https://bricchi-games.itch.io/retro-robots, licensed
  under CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/) (Clockwork Sentry, Steam Mecha, Iron Golem).
- **Low poly Robot guy** by CokeEnthusiast, https://cokeenthusiast.itch.io/low-poly-robot-guy (Tank Walker). No
  licence is given on the page, so it's used as Creative Commons under the project's rule; the author notes its texture was
  made with ChatGPT.

### Townsfolk and the hero (`assets/townfolk/`, made by `tools/import/import_townfolk.gd`)
*Changes made:* the kit's 80 people split into their parts (each distinct piece kept once) and rigged on one
skeleton of our own, weighted by where each part sits on the body; the legs drawn longer and the heads smaller;
recoloured by a shader (skin, hair, eyes, clothes) from each person's look, the kit's own colours kept on the
details; whites added to the eyes. The game poses the skeleton itself (walk, run, idle, talk, sit).
- **Townfolk collection** (a stylized characters kit; its texture is `65588_STYLIZED_CHARACTERS_TEXTURE.png`),
  downloaded into `new models/townfolk collection/`. It came with no author or licence, so it's used as Creative Commons
  under the project's rule.
- The trainers' camo jacket (collar, belt, padded sleeves and trousers) is made by `tools/import/import_townfolk.gd` on the
  kit's own pieces, after the look of the "camo-jacket duo" models in `new models/camo-jacket duo/` (none of their
  meshes or textures are used).
- **Backpacks** (`new models/backpack/`): eight of its packs and bags, turned to sit on the back, scaled to the
  townsfolk, coloured (the pack has no textures) and given shoulder or cross-body straps of our own. It came with
  no author or licence, so it's used as Creative Commons under the project's rule.

### People, before the townsfolk (`assets/psx/people/`, made by `tools/import/import_psx_people.gd`; no longer used)
*Changes made:* textures shrunk to 256 px; each face moved onto a front-facing texture of its own with anime eyes
painted in; the hero's texture repainted (red jacket over a white shirt, belt, jeans, red sneakers). The game poses
the skeletons itself.
- **Characters PSX** by Elbolilloduro, https://elbolilloduro.itch.io/characters-psx (the townsfolk, Beast Center
  staff and Umbral Legion). Free for commercial use; the files may not be re-uploaded.
- **Male Character | PSX / PS1** by yugg0, https://yugg0.itch.io/male (the hero), on a base mesh by Vinrax.

## Hatchery cinematic (`assets/interiors/hatch_*`)

- **Sci-Fi Platforms** — user-supplied `Sci-Fi Platforms.zip`: the lower platform, with its source UVs and texture.
- **TCM Core (Virlance)** — user-supplied `TCM Core (Virlance).zip`: the overhead core and its three articulated tongs.

The stone vault, lanterns and the core's column of metal and wires are original to this project, built and painted
by `tools/hatchery_chamber.gd`.

*Changes made:* selected geometry centred and scaled, source material bindings rebuilt (the archives contain no
MTL files), the core recoloured to bronze and the platform to stone and brass, meshes simplified, textures filtered
through the game's smoothing pipeline, and lights, fog, the core's inner light and the tong animation added. `tools/import/prepare_hatchery.py` and
`tools/import/import_hatchery.gd` reproduce the bake. Author/source-page and licence metadata were not included in these
archives; see `licenses/hatchery_assets.md` for the provenance record and outstanding attribution fields.

The merge cinematic's chamber (`assets/interiors/hatch_roundels.res`) uses the walls, ceiling and ceiling cables of
*War Doctor's TARDIS Interior (Old)*, with its floor, glass, console, struts and doorway removed. Its plaster is
the Beast Centers', its flagstones continue the hatch's, and its bottle-bottom glass and corner columns are made by the bake.
That archive also included no author, source page or licence. The film's TCM Cores are simplified, white-and-steel
repaints of the hatch's.

## User-supplied shrine and ice props

- **Cube World Totem - Proto Series**: the bird-topped three-face Old Shrine totem.
- **Ice cube study**: the sliding ice block mesh and painted blue/turquoise fracture texture.

These archives were supplied by the user on 2026-11-16 without author/license documents. Source details and processing are recorded in [licenses/requested_props.md](licenses/requested_props.md).

## Voxel art (`voxelassets/`; no longer in the game)
The voxel models were all replaced by the PSX ones above and removed. They came from, among others:
- **StickyBizcuit**: village/dungeon pack. The required easter egg is the hidden NPC "Bizcuit" in the
  north-west corner of Cocoon Cove, plus the book "Building Worlds One Cube at a Time".
- **Kytric**: Voxel Path and Terrain (CC0).
- **Maria Starko** and other free samples (see the voxel credits).

## UI (`ui/` → `assets/ui/`, built by `tools/bake/build_ui_assets.py`)
- **Complete UI Book Styles Pack (Free), Travel Book Lite** by Crusenho Agus Hennihuno,
  https://crusenho.itch.io. *Changes made:* sprites cropped and scaled up for the menus.
- **Fantasy RPG UI Pack (Demo)** by dobo_ui, https://dobo-ui.itch.io/fantasy-rpg-ui-pack.
  *Changes made:* pixelated and recoloured to the TravelBook palette (dialogue scroll, name plate,
  ribbons, buttons, toggles, arrows, icons).
- **set1 / set2** pixel UI sheet (bars, stars, crests): author not included with the files.
  *Changes made:* crest gems recoloured per arena.
- **Fantasy UI Borders** by Kenney (https://kenney.nl), CC0 (`licenses/Kenney Fantasy UI Borders - License.txt`):
  the battle HUD's window, row and slot borders (`assets/ui/kenney/`: panel-border-010, -008, -001 and divider-003,
  the pack's white line art). *Changes made:* none to the files; `scripts/ui/frame_box.gd` (`FrameBox.legacy`) draws
  them as nine-patches over the blurred battle box. Other windows have no border since 13 November 2026.
- Fonts: **Quattrocento Sans** (Regular and Bold) by Pablo Impallari, Igino Marini and Brenda Gallo (all interface text
  but spoken dialogue), from [Google Fonts](https://github.com/google/fonts/tree/main/ofl/quattrocentosans), unchanged
  under the SIL Open Font License 1.1 (`licenses/QuattrocentoSans-OFL.txt`, `ui/QuattrocentoSans-*.ttf`);
  **Cormorant SC** (Bold) by Christian Thalmann (the 3D intro/title logo and the title plaque), from Google Fonts
  under the SIL Open Font License 1.1, unchanged (`ui/CormorantSC-Bold.ttf`; its OFL file still needs adding to
  `licenses/`);
  **League Spartan** by The League Spartan Project Authors, from Google Fonts under the SIL Open Font License
  (`licenses/League Spartan - OFL.txt`): no longer shipped (the web loading page now uses Quattrocento Sans), though
  `tools/trailer/compositor.py` and `tools/perf/vo_web.py` still look for `ui/LeagueSpartan.ttf`;
  **Noto Sans Symbols** by The Noto Project Authors, from [Google Fonts](https://github.com/google/fonts/tree/main/ofl/notosanssymbols),
  unchanged under the SIL Open Font License 1.1 (`licenses/Noto Sans Symbols - OFL.txt`), supplies missing UI symbols
  such as the four arrow keys (`ui/NotoSansSymbols.ttf`);
  **Noto Sans Symbols 2** by The Noto Project Authors, from [Noto Fonts](https://github.com/notofonts/noto-fonts/tree/main/hinted/ttf/NotoSansSymbols2),
  unchanged under the SIL Open Font License 1.1 (`licenses/NotoSansSymbols2-OFL.txt`), supplies directional triangles.
  Symbol fallback layout metrics are matched to each interface face at runtime; the font files are unchanged.
  **Lunchtime Doubly So** (the original 3D intro/title logo; no longer in the game).

## Music (`music/` → `assets/audio/music/`, re-encoded by `tools/bake/convert_audio.py`)
*One Song*, the Rubywave Five’s Oasis Saloon loop, was composed and synthesized for Ruby Cocoon.

*Pennsylvania Rose* by **Kevin MacLeod** (album *Scoring: Aspiring*, 2007, per the supplied MP3's metadata)
is Cocoon Cove's town theme. User-supplied source: `Pennsylvania Rose.mp3`; game copy:
`assets/audio/music/pennsylvania_rose.mp3` (128 kbps, 44.1 kHz). No licence accompanied this file;
its licence still needs recording.

Most tracks appear to be by **Kevin MacLeod (incompetech.com)**, licensed under Creative Commons
Attribution 4.0 (http://creativecommons.org/licenses/by/4.0/). Please confirm each one:
Adventures in Adventureland, Ancient Rite, At Launch, Derp Nugget, Desert City, Ether Vox,
Ethernight Club, Farting Around, Half Mystery, Hep Cats, Industrious Ferret, Journey To Ascend,
Magic Scout - Cottages, Magic Scout - Manor, Nerves, Pleasant Porridge, Poofy Reel, Rising Tide,
Rising Tide (faster), Screen Saver, Unanswered Questions, Wholesome, Wind of the Rainforest
(trimmed to a 5-minute loop).

*Bit Quest* by **Kevin MacLeod** (incompetech.com, 2015, per the supplied MP3's metadata), Creative Commons
Attribution 4.0, plays while the Codex runs a lesson in battle. User-supplied source: `Bit Quest.mp3`; game copy:
`assets/audio/music/bit_quest.mp3`.

*Space Jazz* by **Kevin MacLeod** (incompetech.com, 2021, per the supplied MP3's metadata), Creative Commons
Attribution 4.0, plays in the character creator. User-supplied source: `Space Jazz.mp3`; game copy:
`assets/audio/music/space_jazz.mp3`.

The title screen uses the supplied `ruby-intro.mp3`, tagged *idea do do do* by **tetragammon**.
The game copy is `assets/audio/music/ruby_intro.mp3`.

From Pixabay (Pixabay Content License):
- "The Return of the 8-bit Era" by DJARTMUSIC
- "Retro Egyptian Theme" by Howling Hound Music
- two "Retro Arcade Game Music" tracks by Monume

## Sound effects (`sfx/`)
Menu, combat, pickup, environment, feedback, transition, creature and magic effects, plus the
BitCrushHits, Coin, Explosion, Hit, Jump, PowerUp, Select, Shoot, RetroTextures and UI Samples packs.
Sources and licences were not included with the files: check them before release.

### Sonniss GDC 2026 (`assets/audio/sfx/`)

- **Cinematic Sound Design — Paper Foley**: *Encyclopedia Glossy Page Turn Muted* (book and battle page turns).
- **Epic Stock Media — Fantasy Game 2 — Sound Kit for Enchanted Realms**: *Action Inventory Open Flip Cloth
  Canvas Bag Slide Light 02* (opening beast arrangement).
- **CB Sounddesign — APPlicable Sounds**: *Kalimba 3 Up* (gifts, ring placement and attaching bait).
- **Cinematic Sound Design — User Interface**: *Interface Plucks Happy* (healing).
- **Cinematic Sound Design — Hybrid Game & UI Elements**: *Foley Coin Flip Single Fast* (payments).
- **Epic Stock Media — HD Lock And Mechanism Sound Design Kit**: *Click Deep Mechanism Latch Button Nearfield
  Thunk 02* (puzzle levers and the hatchery mechanism).
- **Alexander Kopeikin — Emotion and Magic**: *magic, energy flow, astonishment-001* (merging/evolution,
  shrine ritual and departing summons; 3.4-second excerpt).
- **344 Audio — Cinematic Fight Vol. 1**: *4 x Punch, Body 02* (ordinary battle impacts; first punch, 0.6 seconds).
- **Cinematic Sound Design — Ultra Transitions & Impacts**: *Woosh Sweep Slide Infographics Basic* (missed attacks).
- **Cinematic Sound Design — Interface & Infographics**: *Interface Accept Glassy Snap* (menu confirmations),
  *Interface Pop High Short* (0.075-second dialogue syllable, with the game's per-speaker pitch variation
  plus the approved three-semitone lift).
- **Cinematic Sound Design — UI Interaction Elements**: *Deny Muted* (unavailable or invalid actions, and failed
  capture, flute and fishing attempts).
- **Just Sound Effects — Rocky Coast of Norway**: *Soft Waves Cliffs* (Shellhaven surf).
- **344 Audio — East Coast America Vol. 1**: *Forest Crickets, Birds, Connecticut 02* (Coastal Path nature).
- **Cinematic Sound Design — Sci-Fi Drones**: *Roomtone Space Ship Interior Muted* (Gearhart Tower and intro).
- **CB Sounddesign — APPlicable Sounds**: *Bird Flutes 3* (egg reveal).
- **InMotionAudio — USA Hotel**: *USALightSwitch On05* (settings toggles and pause opening).
- **Jake Fielding — Cinematic Horn Braams**: *Huge-32* (0.8-second boss-encounter variation).
- **344 Audio — Ghostly Presences Vol. 1**: *Evil Spell Ambience* (moor exteriors).
- **Epic Stock Media — Strange Game Ambient Loops 3**: *Dark Loop Mystic Forest Tonal Steady Synth*
  (cathedral interiors).
- **Alexander Kopeikin — Emotion and Magic**: *magic, energy flow, astral travel-015* (merge cinematic swell; 4.2-second excerpt).
- **Epic Stock Media — Elemental Mutation Whooshes and Impacts**: *Impact Electric Tonal Deep Movement Motion Hiss
  Glitch 01* (merge cinematic, beasts vanishing; 2.4-second excerpt).
- **Epic Stock Media — Fantasy Game 2 — Sound Kit for Enchanted Realms**: *Magic Light Spell Enchantment Potion Effect
  Tonal Bright 03* (merge cinematic reveal; 3-second excerpt).

User-supplied Sonniss.com GDC 2026 Game Audio Bundle, under the
[Sonniss GDC bundle licence](https://sonniss.com/gdc-bundle-license/).
*Changes made:* gain adjusted and converted to 44.1 kHz stereo Ogg Vorbis. Approved excerpts, edge fades and
the five ambient loops' one-second crossfades are recorded in the conversion manifest.
See `licenses/sonniss_gdc2026.md` and `tools/sfx_sources.json` for provenance and conversion details.

### Existing game audio reused (`assets/audio/sfx/`)

*Environment_CrateBreak_001.mp3*, formerly the hatch reveal, now supplies the approved 0.22-second
critical-hit excerpt, with a fast decay and gain adjustment. Its original source and licence remain part of the
unidentified existing SFX collection above; this recording did not come from the Sonniss bundle.

*Dread_Hit.wav*, generated by the game's `tools/bake/make_sfx.py`, supplies a second boss-encounter variation:
a 0.7-second excerpt with a shortened tail. The complete intro dread hit remains unchanged.

## Place-name pictures (`assets/ui/place_banners/`, baked by `tools/place_banners/build.py`)

- The user's own picks of vector illustrations from **Unsplash** (Unsplash License; credit given as a courtesy), kept
  in `tools/place_banners/svg/`: Alghozy, Anna Magenta, Anupam Raisim Kerketta, Aruthra R, Betsy Nwankwo, Carlos Cano,
  Deep, Public Domain Vectors, Sadat Alam Protik and Tasha Kostyuk. *Changes made:* cropped to wide strips (some
  mirror-tiled), several recoloured to suit their places, and faded toward the middle.
- Building patterns (`assets/ui/place_banners/rooms/`), the user's picks from **Unsplash**, kept in
  `tools/place_banners/svg_rooms/`: Annie Spratt, Marchell Manuputty, Pixeliota, Sandeep Kumar, Simple Wallpapers and
  Sonika Agarwal. *Changes made:* recoloured into eight palettes (or hue-shifted), cropped or repeated into strips,
  and faded toward the middle.

## Home decor kit (`assets/interiors/home/`, baked by `tools/import/import_home_decor.gd`)

- The lamps, plants, frames, wall pieces, trim, cushions and tabletop things are Claude's own procedural models and
  painted atlas (runbook 037a candidate rev_001; no third-party geometry or texture).
- The framed prints are the user's picks of vector illustrations from **Unsplash** (Unsplash License; credit given as
  a courtesy): Anna Magenta, Balaji Krishnamurty, Deep, Marchell Manuputty, Pixeliota, Robin Granqvist, Royyan Wijaya
  and Simple Wallpapers. *Changes made:* reduced to up to four colour masks and recoloured per room scheme.
- The user's *Cozy Cartoon Rooms* OBJ collections were studied for shapes (recessed windows, wall cubbies, closets)
  only; nothing from them is in the game.

## Levers and buttons (`assets/props/switch_*.res`)

User-supplied **Levers & Switches** OBJ collection (2026-11-16). Author and
license were not included in the archive and remain unverified. Simplified and
retextured with the game's fence wood, smooth stone and red controls.
See [provenance and triangle counts](licenses/supplied_switches.md).

## World map and location markers (`assets/ui/world_map/`)

- **Fantasy Map Assets Lite** by **Deface Games** (defacegames.com), user-supplied
  `Fantasy Map Assets LITE 230713.zip`: aged paper, compass, mountains, trees, cactus and waves.
  The included README permits use of the assets and icons with no attribution required;
  the original terms are preserved in `licenses/fantasy_map_assets_lite_readme.docx`.
- **Map Legend Icons 2** by **SPOICAT**, user-supplied `Map Legend Icons 2.zip`,
  **CC0 1.0 Universal**. City, Flag and Question markers are used on the map and for
  location notices. See `licenses/map_legend_icons_2.txt`.

Changes: transparent padding trimmed and exports resized; decorative stamps recolored
in warm ink and composited with custom geography by `tools/import/prepare_world_map.py`.
Original downloaded archives are unchanged. The map has crisp irregular coastlines
without an ink outline; water and artwork are masked to the paper's silhouette at runtime.

Typography: Fuzzy Bubbles and Noto Sans Old North Arabian from Google Fonts, licensed under SIL OFL 1.1; see `licenses/fuzzybubbles-OFL.txt` and `licenses/notosansoldnortharabian-OFL.txt`.

- Hotel spa sign: [Steam](https://game-icons.net/1x1/delapouite/steam.html) by Delapouite, CC BY 3.0; recoloured and baked using the shared icon pipeline.

- Dustwell beavers use [Beaver Inc, Global Game Jam 2020](https://sketchfab.com/3d-models/beaver-inc-global-game-jam-2020-4f9358a91d284c5ea66b3169a485bc9c) by Edriviel, licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The game adapts the material for scene lighting and scales and rotates the model to fit the trainer rig.
