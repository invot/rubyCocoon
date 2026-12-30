# Settings and performance

[◀ Manual index](index.md)

Resolution, graphics presets and the work done to keep loading and play smooth: baked ground and props, light scenery, shader warm-up and texture finishes. Measured numbers and remaining limits are in [performance measurements](../docs/performance.md).

## Video, graphics and loading

### Title screen Settings

**Settings** in the title menu opens the same settings as the Start book's Settings page: 3D resolution, graphics, music and sound volume, text speed, interface color, input, key guide, diagonal movement, fullscreen and window size. Up/Down (or taps) choose a row, Left/Right adjust it, A or a tap steps it on, and B closes. Changes apply and save at once.

### Window and fullscreen

**Fullscreen** switches between full screen and a window on desktop. **Window size** selects **1280 x 720, 1600 x 900, 1920 x 1080 or 2560 x 1440** for the windowed game and centres the window on the screen. A size larger than the usable screen is fitted to it. The window keeps its own size until a size is chosen, so a command-line `--resolution` is preserved.

### Resolution

Settings → **Resolution** selects **540p, 720p, 1080p or 1440p** for the 3D scene, including hatch and merge films. Phones can also go lower, and older phones offer less at the top (see [Phones](#phones)).

- Width follows the window's aspect ratio, so wide phones still gain usable space.
- Lower resolutions enlarge smoothly (bilinear), with a mild halo-free sharpen on Forward+ and Mobile (`resolve_sharpen.gdshader`); Compatibility (desktop OpenGL, the web) keeps plain bilinear.
- Rendering above the display's height is downsampled. Menus, dialogue and touch controls retain full resolution and their normal sizes.
- World textures keep their painted filtering; nothing is drawn as blocky pixels.
- The default is **540p**, **432p** on mid-range phones and **360p** on phones with older GPUs (see [Phones](#phones)).

### Graphics

**Graphics** independently selects **Min / Mid / High / Max** at every resolution, applies immediately and persists between launches. These are rendering presets using the established materials and lighting.

| Preset | What it enables |
|---|---|
| **Min** | Disables dynamic shadows, glow and anti-aliasing. Runs at 30 fps. |
| **Mid** | Keeps authored soft shadows and glow with 2x MSAA. Runs at 30 fps. |
| **High** | Draws what Mid draws, at 60 fps. |
| **Max** | 4x MSAA (2x on phones) and authored ambient occlusion on Forward+ and Compatibility (other screen-space effects require Forward+). Runs at 60 fps. |

Max also gently blurs distant outdoor scenery on Forward+ and Mobile, keeping the hero, nearby paths and interactions sharp; interiors stay sharp. Compatibility skips this depth-of-field effect.

- Mobile and Compatibility skip unsupported effects. Deliberately shadowless scenery remains shadowless.
- The default is **Max** on desktop and **Mid** or **Min** on phones (below). Use Left/Right to adjust a focused setting, or tap / press A to cycle it.
- Fresh or missing video preferences use the device's default resolution and tier. Saved values are kept, including ones saved before the game recorded whether the player had chosen them.
- Far meshes are simplified sooner on lower tiers: Min allows 4 pixels of error, Mid and High 2 (4 on phones) and Max 1 (2 on phones).

#### Phones

Phones (the Android and iOS apps, and mobile browsers) start at **Mid** and **540p**, and offer **360p to 1440p**. The starting settings follow the graphics chip:

| Phone | Graphics chips | Starts at |
|---|---|---|
| Older | Adreno below 640 and 700–709; Mali-T; Mali-G below G76; PowerVR | 360p, **Min** only |
| Mid-range | Adreno 640–649 and 710–729; Mali-G76 to G78 and G510 to G615; Xclipse 500s | 432p, **Mid** |
| Others, including unrecognised chips | | 540p, **Mid** |

A phone with an older GPU (such as the Galaxy A71) starts at **360p** with **Min**, because higher settings are very slow there and Mid and Max both lose the graphics device on the A71 (High draws what Mid does):

- Graphics offers Min only. A saved Mid, High or Max is left in the file and drawn as Min at 540p or lower, so it cannot crash the game.
- Resolution offers **360p, 432p and 540p**, plus 720p unless a higher graphics tier is saved. A higher saved resolution is kept but not used.

<img src="images/phone.jpg" width="640" alt="On a 20:9 phone: the d-pad, A and B, and Start and Pause around a Bellerive street."><br><sub>On a 20:9 phone: the d-pad, A and B, and Start and Pause around a Bellerive street.</sub>

### Performance in play

- **Outdoors**, every batch of trees, grass, flowers and ground blocks is split into 8x8-tile chunks, so only what's near the camera gets drawn. (A map-wide batch was previously drawn in full every frame, then again for every shadow layer.)
- **The sun** uses two shadow layers out to 30 units. Trees deep in a wood, grass tufts and flowers cast no shadow.
- **Street lanterns** stay lit in every town, with translucent glass panes with corner rails tapering to meet them, warm glowing burners and small shadowless lights that fade beyond the nearby view. A **weak phone** under a bright sky draws the lanterns but casts no light from them or other outdoor point lamps: it barely shows in daylight, and each surface a lamp reaches needs another shader variant, compiled on first sight.
- **Compiled shader pipelines** are saved each time the cache grows by 0.25 MB (`save_chunk_size_mb` in `project.godot`), so a phone app that is killed still has them on its next launch.
- **Contact shade** under each character is one small shared quad with no lighting or texture.
- **Frame rate:** Min and Mid are capped at 30 fps on every device, for an even picture and a cooler phone. High and Max are capped at 60 fps on every device. Loading screens ignore these limits (phones still stop at 60), so they are not stretched out.
- **Enclosed-room suns** also use two shadow splits over 30 units on Mid and Max; Min disables their shadows. Indoor coverage is checked at reachable room edges, including the largest generated building interior.

### The web download

- The same artwork slideshow fills the browser during download, with a progress window at the bottom and no title (the game's name first appears on the title screen's stone plaque).
- The bar retains the engine's real download progress. Game-specific silly captions stay for five seconds; their trailing dots cycle through blank, one, two and three dots every half second, in both the web loader and in-game loading screens.
- Artwork and captions share `assets/loading/slideshow.json` with the game. Errors keep their original engine notice and hide the progress window.
- Browser reduced-motion preferences stop the zoom. Artwork and fonts are copied beside the export so they appear before the game data is ready.

### Stalls and loading

Entering a different outdoor town or path (including returning from a building and the first outdoor load) shows the artwork slideshow with a bar along the bottom:

- the destination on the left
- a playful game-specific caption on the right (its trailing dots hidden in place, so the line never shifts)
- a thin gem progress bar under them (`loading_screen.gd`; `--scene=loading` previews it)

Towns with matching artwork use their own scene for the whole load, with the same slow zoom: Cocoon Cove's dock, Bellerive's fountain, Scaraba's sparring, Emberfall's springs, Vinehollow's grove and Gravenmoor's ghosts. `assets/loading/slideshow.json` maps town IDs to art; destinations without a matching scene retain the shuffled slideshow. Preview a match with `--scene=loading --map=tidewater`.

- Progress measures completed construction phases rather than elapsed time, and reaches full after arrival state and audio are ready. Fast transitions add no minimum display delay.
- Room-to-room moves and same-map reloads keep short black fades. Input and pause are blocked during loading; the overlay fades away on arrival.

### Entering the game from the title

New Game's character creator, Continue and Load Game wind in the multicolour swirl instead (`UI.enter_swirl`):

- The bar along the bottom says only "Entering Rubisa" over its progress, with no artwork, standing between the d-pad and A/B on touch.
- The swirl winds out to show the creator or the saved place (`UI.swirl_cover` / `leave_swirl`).
- New Game starts the creator while the swirl is still winding in (`UI.make_hero`): the creator stays hidden and paused behind it (its mirror's camera off until it shows), and its bedroom goes up a step at a time (`RoomBuilder.build_sliced`, the same steps as `build`; film sets give way after 8 ms rather than 50).
- That makes the creator ready about when the swirl has covered the screen (about 1.0 s after the press against about 1.3 s loading afterwards, desktop measurement).
- The title reads the creator's files in the background while it waits (`assets/loading/creator_preload.json`, listed by `tools/bake/bake_creator_preload.gd`; not on the web) and builds the hero's model once, so the swirl keeps only a 30-50 ms frame or two as the room goes up, and its first draw.
- `--scene=title --burst=<path> --burst_every=0.2` captures frames through it; `--idle=<s>` sits at the menu first, as a player would, while the title loads scripts in the background.

### Building the next map

- The next map is built behind the artwork or fade, yielding between terrain chunks, scenery rows, house plans and NPCs after 50 ms of work (12 ms on the web, which mixes its music on the same thread).
- The 3D view is switched off until the map is finished, and its first draw also happens while the screen is still black.
- The ground meshes of the last three outdoor maps are remembered, so walking back out of a house doesn't generate the street again. The first visible buildings are ready before the fade-in.
- Up to 64 hidden buildings can remain cached for walking back (`world.gd` `HIDDEN_BUILDING_CACHE`); off-screen buildings stay invisible and stop processing. Stationary cameras reuse visibility results.
- Street-prop placement proves local connectivity where possible, retaining the full-map check for chokepoints.
- House geometry measurements are baked by `tools/bake/bake_house_measurements.gd` after house imports; `-- --verify` checks them against the source meshes.
- The most recent outdoor scenery set also survives a room trip, avoiding repeated scenery construction and GPU uploads. Actors and interactions rebuild from current state; a changed layout or door lock invalidates the set. Only one detached outdoor set is retained.
- Item pickups replace arrival notices immediately, with short Bag hints.

### Repeated work

- Beast animation measurements are shared by recipe, with a bounded cache. The creator updates changed choices and reuses its swatch styles. A rig only ever held still (a statue cast in metal: `BeastModel.rig(genes, k, true)`, `bellerive_roof_vista.gd` `_statue`) skips the lying-down measurements, the slow part of a recipe's first build, and keeps no shared measurement entry; its rest pose is unchanged.
- Bellerive's Sky Tower roof starts its vista's pack models and PSX surface textures on worker threads before the room's own build goes on (`bellerive_roof_vista.gd` `preload_async()`, called from `world.gd` `_build_room`; `voxel_assets.gd` / `voxel_textures.gd` `preload_async(`, then `mesh()` / `psx_image()` take the finished load). Other maps with a heavy vista or room can do the same.
- Battle ring glyphs and encounter sweeps are baked by `tools/bake/bake_battle_art.gd` (`-- --verify` checks exact image and audio data), so the first encounter does not paint or synthesize them. These are UI graphics and generated audio, not new world textures.
- Footstep and encounter sounds warm during loading, and the music cache retains three recent tracks while active crossfades keep their streams.
- Battles use the world's two shadow splits and 30-unit range; live portraits follow the graphics preset's MSAA.
- See [the performance audit](../docs/performance.md) for measurements and remaining limits.

### Shaders compiled at the title (prototype, step 009b)

- The dedicated desktop Compatibility build (`compatibility_build`, engine shader cache off) compiles every map's shader combinations while the title menu waits (`scripts/gfx/shader_precompile.gd`), a few per frame in small off-screen views lit as the maps are, and keeps them for the session.
- Choosing a menu item stops it, and anything left compiles behind the next fade as before.
- The list is `assets/shaders/compat_warmup.scn`, written by `--scene=shader-manifest` (headless, every town, road and room, every Scaraba Desert section in each variant with its buildings' rooms, and Valkoog's rooms as you walk in). Regenerate it after adding maps, lighting set-ups or material kinds.
- The web and native runs with the shader cache on skip it (both measured far slower); Forward+ and Mobile don't need it.

### Ground on disk

Every outdoor map's ground meshes are baked into `assets/ground/` (`scripts/world/ground_store.gd`, `--scene=bake-ground`), so a map's ground is read back instead of generated behind the black screen. Ground a story has changed some other way is generated once on the device and kept in `user://ground/` (at most 24 maps).

### Generated meshes on disk

Cocoon Cove's houses (each kit house reshaped for its plot), the voxel props (signposts, flowers, obstacles), the house pack's painted doors and windows, the fences and the townsfolk's dyed body parts are baked into `assets/baked_meshes/` (`scripts/gfx/mesh_store.gd`, `--scene=bake-meshes`) and read back on a map's first visit instead of generated.

- Their shared materials are saved once, and their textures link back to the game's own.
- First builds on desktop: Cocoon Cove about 945 → 647 ms, Bellerive about 1076 → 907 ms.

### No building is built while you walk

Every building on a map is built behind the arrival fade and kept, hidden while its base is off-screen, so walking up to one no longer stalls a frame while it is built (10-150 ms each).

### Light scenery

The bushes, shrubs and trees are simplified to triangle budgets as they are baked (`tools/import/import_stylized_nature.gd`: about 700 for a bush, 1,400 for a tree, a quarter to a half of the pack's), since hundreds stand on every map.

### Every object textured

Lit materials that would draw as bare flat colour get one of the soft finishes painted by `tools/bake/build_soft_textures.py` (soft paint, woven fabric, brushed metal, satin), applied by `scripts/gfx/surface_finish.gd` as each object enters the scene.

- People wear fabric and satin, and beasts satin, in their own shaders.
- Each finish's average brightness is divided out, so colours stay as authored.
