# Walkthrough

[◀ Manual index](index.md)

Ruby Cocoon is played in one line, one area at a time. This walkthrough follows that line from the opening film to the crypt beneath Gravenmoor, with a section for each map in the order you reach it.

- Controls are in the [README](../README.md).
- The rules behind what happens here are in [gameplay mechanics](gameplay.md).
- The gates and unlocks in order are listed in [progression and unlocks](progression.md).

Every road between towns narrows to one bottleneck with a puzzle, getting harder as you go; each map below describes its own.

<img src="images/worldmap.jpg" width="640" alt="The Coastal Path glows on the map of Rubia on the right. Its endpoints and wild beast levels appear on the left."><br><sub>Use Left and Right to browse areas. Select a visited town to confirm a flight when you have a way to fly.</sub>

## Contents

- [Hints from the people around you](#hints-from-the-people-around-you)
- [Prologue: Gearheart Tower and the nightmare](#prologue-gearheart-tower-and-the-nightmare)
- [Before you set out: the character creator](#before-you-set-out-the-character-creator)
- [The Coast](#the-coast)
  - [Cocoon Cove](#cocoon-cove)
  - [Coastal Path](#coastal-path)
  - [Bellerive](#bellerive)
- [The Isle of Tides](#the-isle-of-tides)
  - [Isle Trail](#isle-trail)
  - [Shellhaven and Kelpwick](#shellhaven-and-kelpwick)
  - [Temple of Tides](#temple-of-tides)
- [The Desert](#the-desert)
  - [Dune Road](#dune-road)
  - [Dustwell Oasis](#dustwell-oasis)
  - [Mesa Trail](#mesa-trail)
  - [The Scaraba Desert and Scaraba](#the-scaraba-desert-and-scaraba)
- [The Mountains](#the-mountains)
  - [Copperpick and the Mine Road](#copperpick-and-the-mine-road)
  - [Cogsworth and Gearheart Tower](#cogsworth-and-gearheart-tower)
- [The Volcano](#the-volcano)
  - [Caldera Road](#caldera-road)
  - [Emberfall](#emberfall)
- [Summit Pass](#summit-pass)
- [The Jungle](#the-jungle)
  - [Jungle Trail](#jungle-trail)
  - [Vinehollow](#vinehollow)
- [The River and the moor](#the-river-and-the-moor)
  - [Moor Road](#moor-road)
  - [Riverbend and Gravenmoor](#riverbend-and-gravenmoor)
- [Planned story additions](#planned-story-additions)
- [Appendix: story revision of 17 November 2026](#appendix-story-revision-of-17-november-2026)

## Hints from the people around you

Townsfolk and residents add a casual hint about what to do next to whatever else they say (`chatter_db.gd` HINTS, by `Story.next_goal()`), so what they talk about moves on as soon as you've done it.

## Prologue: Gearheart Tower and the nightmare

**Narrative revision (spoilers):** [Story direction and implementation status](../docs/story-direction.md) covers Jared/Vexmora, Marlyse, Matt Gearheart, the spirit-energy shutdown and the brothers' spaceships ending. The revised development plan is [here](../docs/development-plan.md).

### The opening film

New Game opens with a 113-second cinematic:

1. Matt Gearheart's kidnapping scheme in **Gearheart Tower**.
2. A close-up of the sleeping hero.
3. A separate dungeon nightmare.
4. Waking at home in **Cocoon Cove**.

Everything is told by people talking: there is no narration and no title card. Lines advance automatically, in the game's white speech bubbles over whoever is speaking. A voice from off screen, like Mom calling up the stairs, gets the stationary bottom-centre bubble.

- **A / Enter**, or a tap on the dialogue, reveals the typing and then advances a beat.
- A tap of **B** also advances.
- **Holding B** (or Esc, or Start) for a second skips the whole film.

The top-centre HUD names those controls over the scene's place for the first four seconds of each scene (`Enter: Next · Hold Esc: Skip`, or `A: Next · Hold B: Skip` on a pad or phone), then slides away. Hold B and it comes back to say keep holding, with a thin bar filling under it.

On a phone only the pad's A and B show during the film, looking as they always do. Nothing can move, so the d-pad, Start and Pause step aside (`controls_overlay.gd` `set_film_mode`). Keyboard, controller and touch all work. Continue and Load Game go straight to your saved game.

### The meeting and the warehouse

The reveal is played straight (`scripts/story/opening.gd`):

- It opens on a friendly end-of-quarter meeting, where Engineer Mara, Foreman Briggs and Clerk Nell ask how the company made such a huge profit.
- Gearheart answers with a riddle (a cargo that "walks aboard by itself") and sends them home.
- He watches them into the lift until its doors shut on the last of them, then walks alone to a steel door in his office wall.
- As he steps through, the music stops dead and a dread hit sounds (`tools/bake/make_sfx.py`).

Behind the door is a freight warehouse under soft white hanging lamps:

- Rusted iron cages down its aisle, full of trainers (Lio, Bea and Orin among them, as the hero later finds them).
- At its far end, their beasts in smaller cages on pallets.

| Set | What it is built from |
|---|---|
| Gearheart's office by night | The game's own pieces: wood floor and a red rug, brick and dark panelling under timber beams, hanging lamps, three brass gears turning on the west wall, his new robots on lit plinths before the moonlit windows onto the neon city, the company sign over his desk, a drafting table, crates and the freight lift. |
| The warehouse | A concrete shed with a steel truss roof, a band of factory windows high in each long wall and a roller door (modelled on a low-poly warehouse supplied as a reference), filled with the game's own crates, barrels, racks and pallets beside shipping containers. |
| The cages | The **Rustbound Iron Cage** model (`tools/import/import_iron_cage.gd`, `assets/props/iron_cage.res`). |

### The nightmare

The spring scenes use the real places as sets (`main.gd` `build_set`):

- **Bedroom at night:** an open lawn and the sleeping hero's face, in dark blue moonlight, tucked in under a duvet with the sheet turned down, eyes shut and brows knitted. Crickets outside and no music: the `night` ambience, synthesised by `tools/bake/make_sfx.py`.
- **The dungeon:** from their cell the hero watches a duck climb out of the channel of water in front of it, waddle over and eat a crust of bread outside the bars (a long, quiet watch; ducks only quack), then asks why there are ducks in a dungeon.
- **The voice in the dark** behind them says those are his ducks, adds a duck fact, and asks for **a spork**, **your left sock**, or **a roll of toilet paper**. The chosen tool is highlighted in red as each letter types in and saved once per journey.
- **Waking:** the hero jokes about a maniac putting "ruin spring" on their calendar.

Skipping or replaying never rerolls the clue. Older saves receive a stable clue, and the later flute escape always remains available.

The mounted Gearheart Industries sign uses an original vector gear-and-split-heart logo inspired by the supplied reference.

**Next map:** [Cocoon Cove](#cocoon-cove)

## Before you set out: the character creator

<img src="images/maker.jpg" width="640" alt="The character creator: the hero in their bedroom beside a standing mirror that shows their back, with the Self tab open on the right and Hair, Face, Torso and Legs beside it."><br><sub>The character creator: the hero stands in their own bedroom beside a mirror that shows their back.</sub>

The character creator (`scripts/ui/hero_maker.gd`) stands the hero in their own bedroom, built as a set (`main.gd` `build_set`), beside a standing mirror on the left of the screen.

### The mirror and the room

- The mirror is a second camera where the main camera's reflection would stand, its picture projected back onto the glass.
- The room's missing front wall is put up for the mirror alone, so it shows the hero's back against wallpaper.
- Drag the hero to turn them round.
- The camera keeps the hero and the mirror in the room left of the menu, easing in a little on the part each tab dresses: the head for Hair and Face, the chest for Torso, the legs and feet for Legs, and the whole hero for Self.

### The tabs

The menu on the right has five tabs that together span its window, with a gap above it.

| Tab | What it changes |
|---|---|
| **Self** | Gender, name and skin. |
| **Hair** | Hair and hat. |
| **Face** | Eyes and glasses. |
| **Torso** | Shirt and pack. |
| **Legs** | Pants and shoes. |

Everything with a type and a colour has a small bold header with a line under it, then a **Type** row and a **Color** row. No tab has more than four rows, so nothing scrolls. Rows are laid out like Settings': the name on the left and the value on the right between soft arrows.

Pieces come from the wardrobe (`scripts/data/wardrobe_db.gd`): shirts, pants and shoes for each body, cut from the townfolk kit's people; hats and glasses, or None, for either.

### Gender and names

- Gender is **Male**, **Female** or **Non-Binary**.
- There is no separate Body row: Male and Female wear their own body and its clothes, while Non-Binary keeps the body of the gender chosen before it.
- Non-Binary characters use **they/them** and neutral terms in dialogue.
- Each gender has its own name choices, including **Tra** for Female and **Moss**, Rowan, River, Sage, Ash, Quinn, Avery, Robin, Ember and Sky for Non-Binary.
- Names are remembered when switching gender.
- **Ben** is 10% taller than the usual hero in both the creator preview and play (Andrew keeps his existing smaller scale).

### Music and leaving

- The creator plays Kevin MacLeod's *Space Jazz* (`Sfx.TRACKS` "creator").
- B asks before leaving ("Leave the character creator?" Leave / Stay).
- Backing out to the title brings the title music back.
- Its bedroom is the room alone (`build_set` `bare`): no journal and quest marker, nobody, and none of the room's own furniture mirror, since the creator stands its own where its camera wants it.

### The wardrobe mirror at home

The same standing mirror (`scripts/gfx/standing_mirror.gd`, map letter `}`, furniture `mirror`) stands against the back wall of the hero's bedroom, between the nightstand and the desk, off the way from the bed to the door. Its glass is a painted silver sheen rather than a second camera.

- Press A facing it to open the creator as a wardrobe (`hero_maker.gd` `wardrobe`, `UI.change_outfit`).
- It offers only **Head** (hat and glasses), **Torso** (shirt and pack) and **Legs** (pants and shoes), starting from what the hero wears.
- Start puts the clothes on (`GameState.set_outfit` changes only `OUTFIT_KEYS`, never the name, gender, skin, hair or eyes), and B asks before stepping away.
- `--scene=wardrobe --shots=<dir>` walks up to it, changes the shirt and checks the rest of the hero is untouched.

### Colour picking

- Each colour is a row of its own showing a swatch and the colour's name.
- A or a tap on it opens a grid of big colours over the menu: the arrows move through it, dyeing the hero as you go.
- A (or a second tap) keeps the colour and B puts the old one back, as the small **Confirm** and **Cancel** buttons centred along the grid's bottom edge say, each behind its A or B prompt.

### Starting the game

- Start (Space, a controller's Start, the touch pad's Start) begins the game.
- The small gem **Confirm** button hanging off the window's bottom right corner says so, behind the Start button's own prompt (Kenney's *Input Prompts*, trimmed to its drawing: the space bar, the controller's Start or Menu, or the Start pill on touch).
- On a 16:9 touch screen the menu can't move far enough left to clear A entirely: the last row's right arrow and the Start button may meet its edge. The rest of the row, the keys and the pad's own Start still work.

### Two names hide battle easter eggs

- **Moss** has a 10% chance each round to gather sparkles, charging the next trainer weapon attack. Its first target is knocked out instantly if it is an ordinary beast, even through Defend, shields or Sturdy. The charge lasts until that weapon use and does not stack; other actions keep it. Boss and GIANT encounters, guardians, legendary beasts, robots and trainers take normal damage.
- **Tra** can unsettle attacking foes (15% per beast's turn): a beast above the level of your strongest conscious beast defends instead, while a lower-level beast with a trainer may attack its own trainer, using the normal shield and battle-ending rules. Equal-level foes, support moves and wild beasts without a trainer cannot turn on a trainer.

Neither easter egg affects guided lessons or Codex simulations, and neither carries a charge between battles.

## The Coast

### Cocoon Cove

The hero knows nothing about the scheme. You start in your own bedroom, upstairs at home in **Cocoon Cove**, with no beasts, no flute and no songs.

**The journal.** Your **journal**, the main menu, lies on the floor in front of the bedroom door, blocking the way out, with the same yellow quest crystal used for story interactions.

- Select it to pick it up and open a short tour of all seven real menu pages, with explanatory tooltips: **A** advances and **Hold B** skips.
- Finishing or skipping leaves the journal open for ordinary use; close it to leave the room.
- The journal stays with you, and older saves retain their existing menu access.

**The opening errand.** Mom calls you down, and gives the egg and flute objective in the living room, even if the film was skipped (flags `woke_up`, `intro_done`).

**The town.** Cocoon Cove lies low in a cove ringed by tall cliffs on the north, the west and the east above the road out.

- Your home stands in a western garden on a gentle terrace one step above the town, with two small scenery homes at the back of it. A garden path runs along the terrace and short three-tile ramps lead down.
- The ramp by home comes out beside **Cocoon Cove Library**, a two-storey house at the compact square's western entrance. Speak to **Librarian Quill** for a free **World Map**, then open it from **Start → Map**.
- The town is a modern pirate cove: textured brown timber, varied pastel stucco, orange clay roofs, planted gardens and seaside cliffs. Crates and barrel staves use the same brown wood finish, with metal barrel hoops.
- The temple Beast Center faces the square and the apothecary stands on land to the east. The only dock entrance is down the right-hand stairs.
- A short pier holds a wooden neighbour's shack (a lived-in fisher's cabin inside, room `cove_dock_shack`) and ends at the **Old Gear Shack**. The plaster neighbour's home stands in a garden on land.
- Every house has a path to its door. Crates and barrels sit on spare edge tiles, leaving walking lanes and doors clear. The strips behind the buildings, where the camera can't see anyone, are fenced-in back yards with lawn, flowers and garden furniture rather than thickets of shrubs.

**The gear shack** (`s` on the map, room `shack`) has no second shore entrance, ships or boats. Nobody lives there, but a trainer left their starter gear behind:

- A **Worn Cap**, **Old Sneakers** and a **Rope Collar** for a beast.
- They are never sold (`item_db.gd` `found`), and you put them on from the Bag.
- The cap and sneakers are only found there; the Rope Collar can also be found in Bellerive's harbour equipment shack.

Existing saves keep their map access and all seven buildings keep their saved interior identities.

**First steps:**

1. Mom tells you that your father's flute is waiting with **Uncle Rafe** in Bellerive, the next town east.
2. Elder Rowan lets you choose one of four elemental eggs, one of each Draco line (`RaceDB.STARTERS`): Draco (Fire), Dropo (Water), Rocco (Earth) or Floppo (Air). The Fire Draco's last form, Dracomni, is Cocoon Cove's mascot.

   <img src="images/cove.jpg" width="640" alt="Cocoon Cove, the seaside hamlet where you start."><br><sub>Cocoon Cove, the seaside hamlet where you start.</sub>

3. The Beast Center hatches it into a **level 1** beast.
4. Get a free World Map from Librarian Quill at Cocoon Cove Library, on the way from home to the square. Once you have both a map and a hatched beast, speak to Scout Bram. He steps aside and opens the road to the Coastal Path.

**Previous map:** [Prologue: Gearheart Tower and the nightmare](#prologue-gearheart-tower-and-the-nightmare) · **Next map:** [Coastal Path](#coastal-path)

### Coastal Path

**1. The tutorial.** The **Coastal Path** is a winding trail through the woods with four teachers on it (`world_db.gd` LESSON_TRAINERS, `battle.gd` LESSONS).

- Each teacher looks straight across the trail where you can't slip past, so you always walk into their line of sight and they come over and stop you. You never need to talk to them first.
- Each gives a short guided battle: every floating choice and every menu has just the one thing to pick, the one being taught. ◄ ► stay put, and the teacher says what to do. The target and the beast to heal are chosen for you.
- You can't lose: your beasts are healed first and always keep at least 1 HP, and nobody can run, forfeit or hit you. Your beast grows a level or so.

| Teacher | Where | Lesson |
|---|---|---|
| Camper Tilly | On the trail | Attacking. |
| Fisher Dale | On the trail | Defend. |
| Youngster Kit | On the trail by the creek | Potions. He hands you one mid-battle and two more after. |
| Picnicker Mae | On the trail | Your slingshot. Then she gives you the **Codex** (see [gameplay](gameplay.md)), which swirls up into the middle of the screen to introduce itself. |

Until you have a flute there are no wild beasts on the path, only its teachers.

<img src="images/coastal_path.jpg" width="640" alt="The Coastal Path, the tutorial: a winding trail with teachers waiting on it."><br><sub>The Coastal Path, the tutorial: a winding trail with teachers waiting on it.</sub>

**2. The footbridge.** Mend the washed-out footbridge on the Coastal Path to reach Bellerive. The sign only says there's a footbridge ahead and a builder's cabin by the creek.

- Old Hal the builder, in the cabin just west of it, is too tired to rebuild it himself.
- Once you've talked to him you can take the logs stacked by his door and lay them across the creek.
- Go back in and he gives you a beast egg (a Driblo) to hatch at Bellerive's Beast Center.
- Mended, it's a plank footbridge with railings.

A small, continuous beach below the western trail has a low grassy approach and Shellhaven's smooth sand and shallow-water profile, without enclosing cliff walls, sunbathers, parasols or other resort dressing. It ends west of the creek; the river remains impassable until Hal's footbridge is repaired.

**Previous map:** [Cocoon Cove](#cocoon-cove) · **Next map:** [Bellerive](#bellerive)

### Bellerive

1. Talk to **Neighbor Nell**, Rafe's old friend beside Bellerive's west entrance, for directions to his house: the one with the **golden flute sign** above the door.
2. **Uncle Rafe** gives you the flute and teaches **Weaken**, briefly: a couple of lines on how the sheet works, then he plays the song once and it's your turn to play it back. He also tells you that no song can make a wild beast yours: new beasts only come from eggs. His lesson (and the guided battle after it) gives you 30 seconds per song.
3. The first lone wild beast you meet after that always leaves an egg, shown in the egg film. The Codex explains the flute in that battle.
4. Arenas only take trainers with a flute. Each is one big room, like a Beast Center (the camera follows you round it): the host at the lobby desk runs the arena ladder and nothing else, and the master waits in the hall on the other side of a wall that stops short of the front. You challenge them there, in person.
5. **Tide Captain Marina** can be challenged as soon as you reach Bellerive's arena. The Codex explains fighting with a whole side of your ring and elemental weaknesses when they first come up. Captain Gull's ferry to the Isle of Tides only takes trainers with her Wave Crest.

Bellerive, a French Quarter harbour town, also has the arena's coaches' lessons, **Sparkwire Electronics** (shield points, and the grand shield) and a Sky Tower.

**Previous map:** [Coastal Path](#coastal-path) · **Next map:** [Isle Trail](#isle-trail)

## The Isle of Tides

### Isle Trail

**Bottleneck:** Thorny brambles. A fire beast burns them; an air beast slices them down.

**Previous map:** [Bellerive](#bellerive) · **Next map:** [Shellhaven and Kelpwick](#shellhaven-and-kelpwick)

### Shellhaven and Kelpwick

Shellhaven's tourists keep carrying pieces of the **Temple of Tides** home as souvenirs, so Kelpwick's villagers stand across the way to the reef. The resort thinks the village quaint but backwards; the village thinks the resort is exploiting the island.

They step aside only for a trainer who proves they're no tourist: beat Reef Warden Nerissa in Kelpwick's great hut.

**Previous map:** [Isle Trail](#isle-trail) · **Next map:** [Temple of Tides](#temple-of-tides)

### Temple of Tides

- The journey runs in one line: the Dune Road north of Bellerive stays shut by sandstorms until you've beaten the guardian of the Temple of Tides on the Isle of Tides.
- Once **Abyssion** is yours, the Codex explains **Summon** in your next battle: choose it, play the Song of Tides and the water dragon strikes the opposing team.

**Previous map:** [Shellhaven and Kelpwick](#shellhaven-and-kelpwick) · **Next map:** [Dune Road](#dune-road)

## The Desert

### Dune Road

**Bottleneck:** A sheer cliff with a rope ladder coiled at the top. A beast with wings flies up and drops it.

**Previous map:** [Temple of Tides](#temple-of-tides) · **Next map:** [Dustwell Oasis](#dustwell-oasis)

### Dustwell Oasis

Dustwell Oasis is an old western main street.

- **Rosa** runs the Oasis Saloon and keeps the Rubywave Five trapped there on a debt contract, playing the songs she likes instead of their own. The dance studio next door is open at any trainer level.
- The saloon is quiet unless the band plays. Its regulars, Barkeep Dusty and the band backstage point to your next step in the story, including Slim's card-game alibi while that trail is open.
- The dry well is padlocked. Deputy Rusk hands you the **Town Well Key** (a key item) when you agree to catch his prisoner, and until you have it Rosa tells you the deputy holds it. The well leads to a cave where five beavers each claim to be the third strongest. Defeat them and Dale casts a spell that wakes the spring and refills the town well. Then he senses the gift in you: you can stir a trace of water barehanded, and a stone is what would channel it into real spells. He has only his own stone, so he sends you to the water mages at the Temple of Tides, whose panel opens to a gifted hand. His chest across the crack holds the Wellspring Pendant (water attacks +25%).
- Shortcut to the Temple of Tides: the front of Dale's workroom is a cliff over a channel that the crack runs into. Below that chest, a ledge leads onto stone steps that run east along the foot of the cliff, gently, down to a step at the water. Once the spring runs, Dale's rowboat floats at their foot. Push off and the stream carries you out to the temple's isle, where the boat runs aground on the south beach and Beachcomber Tully tells you that you crashed it. A trail leads up from the beach through the undergrowth to the temple path. Dale always has another boat tied up, so the ride works again.
- Elemental spells never use the flute: each is learned once from a teacher while you carry its element's stone, and one stone casts every spell of its element. Filling the lake ends Rosa's water monopoly. The Rubywave Five's debt still stands until you bring Rosa the diamond from the desert.
- The lake north of town stays dry until you get the **Water Stone**, learn **Torrent** at the Temple of Tides, and cast it from the rock shelf over the lakebed's south end.
- In the full game Captain Reed's riverboat then ferries you across the lake to its far (west) shore, where the Mesa Trail starts north to the Scaraba Desert. In the demo he offers the credits.

**The missing trainers.** The first missing-trainer news is here in Dustwell. Nobody explains it on arrival; four things tell it:

- Missing posters on the porch posts and notice boards.
- Kip, Junie and Tamsin, friends of Lio, Bea and Orin, searching the town (`story.gd` SEARCHERS, POSTERS).
- Townsfolk, the cottage folk and Barkeep Dusty saying **Sheriff Grubb** has gone north to Scaraba to investigate the missing trainers and has found a lead there (`chatter_db.gd` DUSTWELL_NEWS, DUSTWELL_HOME, HOME_FOLK; `story.gd` _talk_villager, _searcher, card_ledger).
- The jail's dopey **Deputy Rusk**, who asks you to catch Slim, the prisoner who walked out of his open cell and down the town well.

Slim stands across the first ladder down in the well's great chamber. Come within 3 tiles in any direction and he walks over, then steps aside. He warns you that the beavers below all claim to be the third strongest and seem to be protecting someone. He was framed with a trainer's flute in his saddlebag, and Barkeep Dusty's **Card Ledger** (a key item) proves he spent that night at the saloon's card table. Shown the ledger, the deputy clears Slim (who comes back up to wait behind the wagon on the dune shelf) and asks you to help find the missing trainers and the real culprit, pointing you to Captain Dalton of the gate watch in Scaraba (flags `convict_asked`, `well_unlocked`, `convict_found`, `slim_cleared`, `deputy_partner`).

**Previous map:** [Dune Road](#dune-road) · **Next map:** [Mesa Trail](#mesa-trail)

### Mesa Trail

The rope bridge over the canyon is out. From Captain Reed's landing, take the lower trail east and follow the switchbacks up four mesa shelves to the canyon's far (east) bank, then climb the straight trail cut north through the rock shelves to the top of the mesa, among dead trees and scrub. On top, turn west along the path to Pip's Kennel Barn; the way out north to the Scaraba Desert branches off the path on the way. Ranger Wren's optional cracked-boulder challenge is in a nook on the west spur, the path that climbs from the fork to the near bank of the broken bridge. The **Freight Tag** lies in the scree at the west end of the shelf just below the mesa top.

**Bridge shortcut:** Bridgeman Cal is at the far end of the broken bridge. He lost his tools in the Scaraba Desert. From the desert's south entrance, head west to the first mesa and look for a cave at the foot of the cliff. Climb down the ladders, past roaming wild beasts and a chest with a **Potion**, to find Bever Tuck at the bottom. Beat Tuck to get the **Bridge Tools** and the **Diamond** if you haven't found it at the lone palm. Bring the tools back to Cal and the repaired rope bridge stays open in both directions.

**Previous map:** [Dustwell Oasis](#dustwell-oasis) · **Next map:** [The Scaraba Desert and Scaraba](#the-scaraba-desert-and-scaraba)

### The Scaraba Desert and Scaraba

The Mesa Trail runs north into the **Scaraba Desert** (`route5`), and the desert into **Scaraba** (map id `sundown`), an old walled adobe town whose caravans the Jackals raid. Its arena master, **Windcaller Sable**, is missing, and the road north stays shut until she is home. In order: the castle museum, the dungeons under the castle, the wind temple of **Valkoog** west of the town, then Dustwell's jail and the tunnels under its church.

Scaraba Desert is one vast continuous map, mostly open sand with a little dry grass, scrub and stone, and long empty stretches between the places worth finding: pools with palms, Bever's Cliff Cave, the Dune Supply Stop, the Jackals' hideout, a half-buried shrine, three sleeping statues and a singing cactus. A pale track leads from the Mesa Trail past Bever's cave and the supply stop to a stone pentagon with a pressure plate at each corner, and stops there. Walking off the edge of the dunes brings you back to the map you came from. Read the stone tablet beside the pentagon for the carving and the clue to a caravan chest beside a lone palm far to the west.

Head east from the Mesa Trail entrance and keep going past the first stretch of sand to find the **Brimwheel Brothers**. Their old slot machine is broken, so the brothers spin in place as the reels. A round costs 5 gold and has a 1-in-16 chance of a match. If all three face the same way when they stop, their boxes show the same symbol. Sun wins a Minor Potion, Moon wins a Spirit Drop, Diamond wins 30 gold, and Star wins a Remedy Herb.

Bring the **Diamond** from Bever Tuck or the lone-palm chest to Rosa's office. Handing it over clears the debt (`band_freed`). The four musicians rush in, announce they're headed to **Cogsworth**, and promise two free tickets. You'll find them at the pentagon after they lose their way. Talk to them and read the tablet, then follow the carving in this order: **top center → bottom left → middle right → middle left → bottom right**. Assign one musician to each of the first four plates, in order, then step onto bottom right yourself. A correct assignment sinks the plate with a chime. On a wrong assignment, the musician steps back and you can try again. The final press opens the track north (`desert_star_open`), to Scaraba’s south gate.

Follow the shallow track of pale sand around each bend to Scaraba's gate; reaching it sets `desert_crossed`. The **Dune Supply Stop** on the way to the plates sells supplies and has a free save phone. Walk off the edge of the dunes and you'll end up at the entrance you used. The trail can also be followed south from Scaraba.

**In Scaraba.** Nobody stops you at the gate; the story comes out as you talk to people. People say the "wind twins" blew the caravans off the road, and mostly add that they can't believe it of two such good kids. **Gatewarden Omari** by the south gate saw a sheriff come in and never go out (`sheriff_asked`); **Captain Dalton** by the plaza tells you about three lost caravans and three missing trainers (`met_sheriff`), says Sheriff Grubb was asking after the twins and hasn't been seen since, and matches the Freight Tag if you picked it up. Either one starts the search. Once you have spoken to Dalton you can also raid the Jackals' hideout out in the desert. **Madam Hadiza** lost her purse and hands you a **Jackals' Handbill**, though she doubts what it says; a caravan driver and Tamsin add their own sightings. **Windcaller Sable** is missing (`leader_missing`, learned at her shut arena): no leader, no Spur Crest, no north road. Two Jackals keep their yard in the south-east corner and give nothing away. The Jackals keep a **den** in the adobe house off the south street (always open): the handbill press, their freight crates and a bed, kept by **Rook**. The dry town well west of the plaza (the same well as Dustwell's) has a rope ladder down into a small cave with a chest holding a **Gale Charm**.

**The castle museum.** The castle stands at the north end of the town. **Clerk Mina** in the ticket hall sells a ticket for 50 gold (the ticket opens no door), and **Guide Selim** shows you round. Five rooms run in order through the left-hand arch, telling of the **Allweavers**: **Musa**, first to raise a beast as a partner and first to bring two together as one; **Bryn**, who carved a flute that wild beasts stopped to hear; **Juna**, whose machine warmed eggs and merged beasts safely; **Tielle**, who mastered every element, brought the wizards together and ruled Rubia from Scaraba; and, in the fifth room, a bare plinth and a blank placard. An Allweaver comes every thousand years, the guide says, and Tielle was a thousand years ago. Once you are asking after the sheriff, **Clerk Mina** or **Guide Selim** will tell you they saw him go through the staff door into the storage room and not come out (`sheriff_seen`), which opens that door to you. Reading the blank placard (`museum_seen`) is optional.

**Under the castle.** In the storage room behind the staff door, Porter Amsel has seen the sheriff poking at the shelves. Pull the shelves on the back wall and they swing out (`castle_passage`) on an old door leading down into a dark dungeon with wild beasts (Lv 18–22), a chest with a **Revival Seed**, another with a **Potion**, and two hostile bevers, **Splint** and **Knot**, that you can walk round. **Inspector Grubb**, Dustwell's sheriff, stands in the only gap into the storeroom and fights you (Lv 17–18). He is guarding **Tam and Saffi** (8), his niece and nephew, whose parents were taken for using wind magic to hold a roof up in a storm. Once beaten he trusts you with them (`twins_found`), hands you a **Windward Charm** he pulled off one of Bart's boys, and goes back to his own jail. The twins follow you from then on, and they need two wind stones. Two very old bevers sit on them in their own dens off the dungeon: **Burl** and **Notch** each fight you with two Quillers beside them and give up a stone (`wind_stone_1`, `wind_stone_2`). Optionally, settle their argument over who is older: read Burl's bricks and Notch's scratched ladder, then tell either of them, for a **Revival Seed**.

**Valkoog.** From Scaraba's plaza, walk west through the gate in the town's west wall onto **Valkoog Approach** (`valkoog_road`), dunes with the temple's pyramid at their north end: follow the pale track in from the east gate to the foot of the grand stair. **Valkoog** rises in six landings, each with a wider star. The doors glow through the star's order and wait for wind (`valkoog_read`). Once they hold both wind stones, Tam and Saffi blow the doors open together (`valkoog_open`), and a stair drops away into the dark. Look for the gear conduit after the air guardian lifts the haze.

**Inside Valkoog.** A long stair leads down over the drop to three trap rooms and a great hall. Mouths in the walls blow you off the paths into the pits, which have steps back up. Floor plates marked Sun, Moon, Star, Eye, Leaf and Wave shut some of the mouths while somebody stands on them, so you send the twins to hold them: tap **Send Tam** or **Send Saffi** (bottom right), press **T** or **Y**, or the controller's left or right shoulder button, then pick a plate. A twin hops across any gap and stays there until you call them back. Nothing runs on a timer: the air is one move behind you, so a plate you step off stays down until your next step or order. A room starts afresh each time you walk into it. Once you are across the second hall its mouths fall still and bridges span the gaps; the third room has sunken floors, raised blocks and sleeping updrafts that the plates wake.

**The great hall.** There are no traps here. A mural in the west alcove shows four of the carved pillars in the order they want to be heard, and four plates open the shutters that let the wind reach them. Make the pillars sing in that order (the Eye, Sun, Star and Moon plates in turn), then stand on the spot before the dragon's door and play the tune back on your flute. It is the **Song of Winds**, and the door opens.

**The wind dragon.** Zephyrax stirs as you come near. It can't be beaten, only won over: wear it down, then choose **Summon** and play it the Song of Winds. The twins fight beside you, and a lost battle lets you try again in the same room without costing gold. Win and the dragon becomes your summon, then gives you the third wind stone, the **Air Stone**.

**The wizards and the Jackals.** Back in the great hall, show the stone to the great pinwheel: it turns and wakes two updrafts across the chasm to a ledge and a hidden door. Behind it five wind wizards, bald under their hoods, name you the next Allweaver. The Jackals burst in after you and announce that your Windcaller Sable is a wizard too. Beat Bart (`jackals_ambush`; three beasts at Lv 19–20) and the gang packs up for the city, gloating that Dustwell's sheriff is locked in his own jail with your Windcaller. The wizards then teach you **Gust** with a whirlwind (`gust_learned`) and send you to bring her home.

**The jail in Dustwell.** A **gate wagon** waits inside Scaraba's south gate (and at Reed's west landing) to carry you to the lake and Reed's boat across, so the trip doesn't cross the desert twice; it runs both ways. At the Dustwell jail three Jackals are waiting in ambush. Beat them (`jail_ambush`) and you learn that everyone was moved to the caves under the church, which is now open.

**The tunnels under the church.** Inside the church are the benches, the church well and Hoss's strongbox by the door, with the air mages' gold emblems on the wall (no crosses anywhere). Worn stone steps beside the well lead down to the undercroft, the mages' old torch-lit vaults, with bandit sentries and cave beasts. Five friendly beavers follow you and chew through the barred door, and an iron gate in the back wall of the room beyond now stands unlocked. Behind it are the tunnels (wild beasts Lv 24–28) with four locked cells: the trainers (**Lio**, **Bea**, **Orin** and Sable's three juniors), the five wizards, the sheriff, and **Windcaller Sable**, whom **Hoss** is guarding. Each cell has a gate held by Jackal guards and a second fight at the cell itself. Chests hold a **Mega Potion** and a **Revival Seed**. With all four found, Hoss confesses that the mage story was a front for a buyer who paid in Gearheart freight (`hoss_confessed`), the Jackals stand down (`jackals_disbanded`), and Sable admits she is a wizard herself. Hoss's strongbox upstairs gives the **Coded Ledger** and **Freight Manifest**.

**Home again.** Up on Dustwell's square **Kip**, **Junie** and **Tamsin** see the freed trainers, the posters come down (`trainers_freed`) and **Clem** shows his earth shard and leaves for the Caldera Road to be a real wizard (`clem_left`). Sable goes home with her juniors, Grubb keeps the twins in his own jail ("A sheriff's roof beats a storeroom") and the wizards take up Scaraba's little temple, the Beast Center. Walk into Scaraba's arena: Sable is at her ringside, bald, with the hat and wig on the bench, and the arena is open again (`sable_trainers_home`). Captain Dalton takes Hoss's ledger, has the manifest copied for you and pays the watch's bounty (2500 gold, two Revival Seeds and Bart's bat) if you never collected it (`dalton_ledger`); the law, he says, stops at Cogsworth's contracts. Beat Sable for the Spur Crest (`north_road_open`), your third crest, which gives you a second action each battle turn, and the north-gate soldiers stand aside.

Soldiers of the gate watch stand across Scaraba's north gate: the beasts in **Riposo Valley** (`route5b`) are too strong for most trainers, so they let through only one who has beaten **Windcaller Sable** in the Scaraba Arena (`north_road_open`).

North of the gate, **Riposo Valley** is a long valley road: sand and hardpan at its south mouth give way through a scrub band to green prairie grass at Copperpick. The old drovers' cut through the eastern loop is blocked by a boulder (clear it with an earth beast for a permanent shortcut). At the narrows a rock ridge crosses the valley, cut by a two-tile pass, and two person-sized **crayon statues** stand in it; more stand on side branches in front of crystal shards. The first touch (`riposo_statues_seen`) says what they are, and a sign points at **Volt at Sparkwire Electronics in Bellerive**. Take Scaraba's **Sky Tower** back to Bellerive: Volt builds the **Crayon Eater** key item, a mouth on a motor whose test pilot was a beast with a sweet tooth. Face a statue and press A, or tap it: the eater crunches it down, sets `crayon_statue_<n>` and clears the tile. Fly back, eat a gap in the row and follow the valley north to Copperpick. Wild beasts run at Lv 22–26.

**Previous map:** [Mesa Trail](#mesa-trail) · **Next map:** [Copperpick and the Mine Road](#copperpick-and-the-mine-road)

## The Mountains

### Copperpick and the Mine Road

**Bottleneck:** The mine checkpoint. Foreman Gorran signs a Miner's Pass when you beat him at the Copperpick Arena.

**Previous map:** [The Scaraba Desert and Scaraba](#the-scaraba-desert-and-scaraba) · **Next map:** [Cogsworth and Gearheart Tower](#cogsworth-and-gearheart-tower)

### Cogsworth and Gearheart Tower

Cogsworth is a steampunk city. CEO Matt Gearheart is holding it hostage and has sealed the road to the volcano. Fight up Gearheart Tower: each floor's robot sentries must fall before the stairs unlock.

In Cogsworth, defeat Gearheart, then use the **Freight Lock Control** on his tower's top floor to release the buyers' last captives (`tower_cages_opened`). The rescued trainers reunite in town, and their testimony points to Vexmora in Gravenmoor. (Lio, Bea and Orin are freed earlier, from the church under Dustwell; see [The Scaraba Desert and Scaraba](#the-scaraba-desert-and-scaraba).) Opening the cages is required before confronting Vexmora.

**Previous map:** [Copperpick and the Mine Road](#copperpick-and-the-mine-road) · **Next map:** [Caldera Road](#caldera-road)

## The Volcano

### Caldera Road

**Bottleneck:** Gearheart's steam gate, then a stream of lava that a water beast cools.

**Previous map:** [Cogsworth and Gearheart Tower](#cogsworth-and-gearheart-tower) · **Next map:** [Emberfall](#emberfall)

### Emberfall

The **Temple of Flame** sits on the Caldera Road.

**Previous map:** [Caldera Road](#caldera-road) · **Next map:** [Summit Pass](#summit-pass)

## Summit Pass

**Bottleneck:** A frozen pond of ice blocks that slide until they hit something.

**Previous map:** [Emberfall](#emberfall) · **Next map:** [Jungle Trail](#jungle-trail)

## The Jungle

### Jungle Trail

**Bottleneck:** The Jungle Warden blocks the crossing until you beat him.

**Previous map:** [Summit Pass](#summit-pass) · **Next map:** [Vinehollow](#vinehollow)

### Vinehollow

The village sells the finest gear in the land. The shaman needs the Sun, Moon and Earth relics; the ritual raises the hidden **Temple of Roots**.

**Previous map:** [Jungle Trail](#jungle-trail) · **Next map:** [Moor Road](#moor-road)

## The River and the moor

### Moor Road

**Bottleneck:** A fog bank that an air beast blows away, then a Legion sentinel to defeat.

**Previous map:** [Vinehollow](#vinehollow) · **Next map:** [Riverbend and Gravenmoor](#riverbend-and-gravenmoor)

### Riverbend and Gravenmoor

Gravenmoor is the Legion's town. Ghost beasts can be hatched and merged from here on. The gravedigger teaches the Requiem of Dusk. Commander Nyx guards the cathedral, and General Vexmora waits in the crypt beneath it.

Let the place and its people tell the story: avoid descriptive arrival popups.

- Gravenmoor's fog and glowing street lamps set its mood; locals react to the weather and the Legion.
- Old Mort explains that beaten ghosts leave Shadow Eggs, and Nurse Clover explains Shadow Eggs and ghost merging.
- Arriving still unlocks ghost eggs and merging, without interrupting movement.

**Previous map:** [Moor Road](#moor-road) · [Back to the manual index](index.md)

## Planned story additions

The Rubywave Five's desert quest is in the game (see [The Scaraba Desert and Scaraba](#the-scaraba-desert-and-scaraba)). Its [Cogsworth concert sequence](../docs/visual_overhaul/rubywave-five-story.md) is planned:

- Pick up the two promised **Rubywave Five Tickets** at Brass & Reed Music.
- Invite Gearheart Tower's superfan guard to "Table Banana", then leave them backstage so you can enter the tower.
- The existing tower, rescue and Caldera Road unlock follow.

Full requirements and future implementation steps are in the linked plan.

## Appendix: story revision of 17 November 2026

### Dustwell's well and the lake

- Dustwell's well leads to five beaver trainers, roaming wild beasts and dams.
- Straight passages lined with KayKit dungeon masonry cut through winding chambers of cooler grey cliff rock. Each defeated beaver moves above ground.
- The old Mine Road entrance has caved in. Saves from inside that cave resume at the well's entrance with their victories and claimed treasure preserved.
- The north road leads to a broad lake in a mesa bowl (`dustwell_channel`), its bed walkable while dry and its river draining out the east edge.
- The panel in the drained falls chamber opens to the hero's trace of water magic, before any stone. Beyond it the mages' sanctuary holds their bookshelves, a laid table and a locked red door. Accept Keeper Nerine's lesson to receive the temple's one **Water Stone** and learn **Water**. Watch her raise a towering fountain from the basin in the center of the room, then approach the yellow marker at the rim and raise it yourself (`torrent_demoed`, `learned_torrent`). Refusing leaves the lesson and the stone for another visit.
- Casting Torrent with the Water Stone from the rock shelf at the lake's south tip fills the lake and floats Captain Reed's riverboat.
- The boat ferries you between the Dustwell bank and the far (west) shore (`riverboat_west`), whose road is the Mesa Trail's south end (`route4` joins the landing's west edge through its `via` and `via_edge` in `world_db.gd`). The boat waits on whichever shore you walk in from.

### The family

- Mom befriends Marlyse in a scene on first arriving in Cogsworth.
- Jared is Vexmora, the scientist seeking to save his dying mother; Matt Gearheart, his older brother, funds the research for profit.
- Existing internal map IDs and save flags remain compatible. The captive rescue and Caldera Road unlock remain required.

### The jail escape

Before the scientist's final battle, Matt's attempted killing is stopped by Jared, and the player shares a jail cell with him.

- Escape by recalling the tool, or by playing Jared's difficult dirt-written Duck March with some prompt icons halved.
- The song puts one of Jared's ducks under your control: use the d-pad/arrows and A to waddle it to the brass catch and unlock it (A anywhere else just quacks). B returns to the escape choices.
- With the gate open, the hero and Jared walk out and his ducks follow them in a line (`prison_stage.gd walk_out`; preview with `--scene=jail --view=cell|duck|leave --at=s`, check with `--scene=jail --verify=1`).

### Ducks

Ducks (`scripts/gfx/duck.gd`, Liray 3D's mallard cut to 5,000 triangles in `assets/animals/duck.glb`) are animals, never characters: they float on water and waddle on land, and only quack.

- A few float by grassy banks on the roads, never in towns (`Shoreline.duck_spots`: today the desert road's oasis and the mountain road's pond).
- Press A beside one and it quacks, each quack shifted up to two semitones up or down at random (`Duck.PITCH_STEPS`; the sound is `assets/audio/sfx/duck_quack.ogg`).
- `--scene=ducks --map=route8 --presses=9 --verify=1`.
- Failed songs and wrong tool answers can be retried without spending items.

### The ending

After Jared's defeat, three controls in the deepest crypt must be used in order: **Intake Isolator**, **Spirit Reservoir**, **Network Shutdown**. Their saved flags prevent repeated operations.

- Mom's hockey-shirt-and-stick fight clears the goons from the controls.
- The machinery crisis is contained before Marlyse's acceptance scene and the brothers' home confrontation, fries memory and invitation to play spaceships.
- Only then is `game_cleared` set. Earlier completed saves retain their completion.
- Willing ghost companions remain playable. The Andrew/Jared bonus wedding remains after the revised ending.

Family films use A/Enter or a tap on dialogue to advance; tapping B also advances, and holding B/Esc skips with the shared film controls and a progress bar. Skipping preserves the story outcome.
