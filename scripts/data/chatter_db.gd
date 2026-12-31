extends RefCounted
## Things townsfolk, house residents, trainers and mascots say. Each entry is one short conversation.
## "{player}" is replaced with the player's name.

const WorldDB = preload("res://scripts/data/world_db.gd")

## Anyone, anywhere.
const QUIRKY := [
	["I've been practising my 'wild beast appears' sound. BWAAAMP!", "...Did that scare you? It scared ME."],
	["My beast and I wear matching hats.", "Well, I wear a hat. He wears a bucket. It's the same energy."],
	["Psst. Want to know a secret?", "...I don't have one. I just really like saying 'psst'."],
	["I named my beast 'Lunch'.", "Now every time I call him, I get hungry. Rookie mistake."],
	["Some say the Sizzlotec was the very first beast.", "Others say it was a very confident potato. I'm in the potato camp."],
	["I counted every blade of grass in town. Then the wind blew.", "...Three. Four. Five..."],
	["Shh! I'm practising being a statue for the plaza.", "...", "Darn. I blinked."],
	["My grandma merged two beasts and got one that only speaks in sneezes.", "Bless you, Grandma's beast. Bless you forever."],
	["Have you ever looked at an egg and thought, 'that egg is judging me'?", "No? Just me, then. Carry on."],
	["I'm not lost. I'm exploring this exact spot. Very thoroughly.", "For three days."],
	["I tried to soothe a wild beast with my kazoo.", "It soothed ME instead. I live in a bush now. Part-time."],
	["Do you think beasts dream?", "Mine dreams it's a slightly bigger version of itself. Ambitious little thing."],
	["Theory: the Sky Tower bird is just three small birds in a trench coat.", "Hang on. Birds don't wear coats. ...Do they?"],
	["My shoes are on the wrong feet on purpose. It confuses the wild beasts.", "And me. Mostly me."],
	["Every morning I shout 'GOOD MORNING' at the sea.", "One day it'll answer. One day."],
	["Shh! I'm hiding from my beast. We're playing hide and seek.", "It's been winning since Tuesday."],
	["Is that a flute? Can you play 'Happy Birthday'?", "It's not my birthday. I just like to be prepared."],
	["I keep a diary of every cloud I see.", "Today's cloud looked like a cloud. Very disappointing entry."],
	["I'm the official town puddle inspector.", "That puddle over there? Exquisite. Five stars. Would splash again."],
	["They say merging mixes two beasts' best traits.", "So I merged my sandwich with my other sandwich. Now I have lunch."],
	["Rumour has it if you spin around ten times in tall grass, you meet a wild beast.", "Rumour also has it you fall over. Both rumours are true."],
	["I'm writing a book called 'Beasts I Have Petted'.", "Chapter one: all of them. Chapter two: more of them."],
	["Ever notice nobody in town locks their doors?", "I've been inside eleven houses today. Lovely curtains, all of them."],
	["My beast learned a new move: Stare Menacingly.", "It's not very effective. It is VERY unsettling, though."],
	["I'm saving up for a Golden Flute. So far I have... one button.", "It's a nice button."],
	["{player}! I KNEW it was you. I never forget a face.", "...Who are you again?"],
	["Hello! I'm doing a survey. Do you like surveys?", "Great, that's the survey. Thank you for your time."],
	["My beast ate my homework. I don't have homework. I'm forty-two.", "I don't know where it found homework."],
	["I've decided to become mysterious.", "...", "How am I doing? Be honest."],
	["Wild beasts are just tame beasts that haven't met the right snack yet. That's my philosophy."],
	["I once high-fived a Hoobertus. My hair has been like this ever since."],
	["I'm training to be the world's best trainer trainer.", "I train trainers to train. My first student is a rock. We're making progress."],
	["Excuse me, have you seen a sock? Blue, slightly heroic, answers to 'Gerald'?"],
	["They say an egg dropped by a defeated beast is a gift.", "I got one once. It was a regular chicken egg. Delicious, though."],
	["Some people collect beasts. I collect beast sneezes. In jars.", "Don't open the green one."],
]

## Town-specific characters (keyed by town id).
const TOWNS := {
	"caccoon": [
		["First day of spring! The Dracos woke up hungry. One tried to eat the trainer-season bunting."],
		["The Dracos nap on the rooftops here.", "I tried it once. The roof did not appreciate me."],
		["Elder Rowan has been 'about to retire' for forty years.", "Every year he says 'just one more trainer'. That's you! Congratulations, you're his excuse."],
		["Welcome to Cocoon Cove: population small, naps large."],
	],
	"tidewater": [
		["I'm a sailor! Well, I've seen a boat.", "From a distance. It was very nautical."],
		["The ferry captain says the sea is 'moody'.", "I say it's just wet. We don't talk anymore."],
		["Sparkwire Electronics fixed my toaster! Now it plays music.", "It doesn't toast anymore. But what a voice."],
		["The café on the riverfront sells beignets. Wear dark clothes and you'll leave covered in sugar.", "Wear light clothes and nobody will ever know."],
		["Every balcony on Rue Royale has a fern on it. I asked why.", "The ferns wouldn't say."],
		["Miss Odile feeds the wild beasts in the park candy corn, and they follow her round like ducklings.", "I tried it. They followed me round like a bill collector."],
		["Somebody plays the trumpet on the promenade every evening.", "Badly. Lovingly, but badly."],
	],
	"shellhaven": [
		["We took a day trip to Kelpwick. So rustic! They cook over actual fire.", "I asked for a menu and they handed me a fish."],
		["I brought home a little carving from the temple steps. Well, from the temple. Well, it was part of the temple.", "It looks lovely on the mantelpiece. Much better than on some old wall."],
	],
	"kelpwick": [
		["Resort folk call our huts 'charming'. They say it the way you'd talk about a puppy.", "We built these huts to stand a hundred storms. Their hotel needs a new coat of paint every spring."],
		["I dive for pearls! Today I found a spoon.", "It's a very shiny spoon. I'm calling it a pearl."],
	],
	"dustwell": [
		["This oasis is the only water for miles. I drink it very, very politely."],
		["Sand gets everywhere. EVERYWHERE.", "I found some in a dream once."],
	],
	"sundown": [
		["My sister played the guardian song up at the temple. Every note rang true. The dragon kept its eyes shut."],
		["The wall's older than my grandma's grandma.", "It's kept out sandstorms, bandits and one very determined goat."],
		["Every evening the watch rings the gate bell, and the whole town climbs onto the roofs to see the sun go down."],
		["Mud, straw and sunshine. That's all a house needs.", "Well. And a door. Doors are nice."],
	],
	"copperpick": [
		["I dig holes for a living. Then I fill them back in.", "Job security."],
		["Mining tip: if the rock says 'ouch', it's not a rock. Apologise and walk away."],
	],
	"cogsworth": [
		["I invented a machine that makes tea!", "It also makes noise. Mostly noise. The tea is just a rumour."],
		["Everything in this city ticks. The clocks, the pipes, the trams...", "Even me, if I eat too many beans."],
		["Gearheart put a meter on the air. I've been holding my breath since Monday.", "...", "...okay that was a lie. Please don't tell him."],
	],
	"emberfall": [
		["Three trainers climbed to the shrine with my best flutes. All three came back asking for refunds. The dragon never stirred."],
		["The hot springs here cure everything!", "Except my fear of hot springs. Ironic, really."],
		["I boiled an egg in the spring once. It hatched. We're friends now. Awkward."],
	],
	"vinehollow": [
		["The jungle whispers secrets to those who listen.", "Mostly it whispers 'bring snacks'."],
		["I'm a vine. ...What? No, I'm a person. I've just been out here a long time."],
	],
	"riverbend": [
		["I've been fishing this river twenty years. Caught one fish.", "We're friends now. I let him go every Sunday, and he comes back every Monday."],
		["Did you know rivers only flow one way? I've been checking. Still one way."],
	],
	"gravenmoor": [
		["Spooky? Nah. The ghosts here are lovely.", "One of them helps me with my crosswords. It knows every word for 'ominous'."],
		["I'm not scared of the Legion.", "I'm scared of the gravedigger's soup. He calls it 'Surprise'. It's never a nice surprise."],
	],
}

## Dustwell's talk about Sheriff Grubb: while the three trainers are missing he has gone north to Scaraba to look into
## it and sent word back that he found a lead (DUSTWELL_NEWS: one line added to every street villager's talk); once
## they are all home he is back at his jail (DUSTWELL_HOME: part of the town pool, dustwell_lines), with his niece and
## nephew in tow if the twins are home too.
const DUSTWELL_NEWS := [
	"Sheriff Grubb went up to Scaraba to look into our missing trainers. Word is he's found a lead there.",
	"Seen the posters? Three new trainers, gone off the roads. Sheriff Grubb's gone north to Scaraba over it, and he's found a lead.",
	"The sheriff's away in Scaraba, asking after our missing trainers. He's found a lead, folks say. Now we wait.",
	"Sheriff Grubb took the north road to Scaraba over those missing trainers. Left Deputy Rusk holding the jail on his own.",
	"He sent word back from Scaraba that he's found a lead on our missing trainers. I'd feel easier if the next word was that he's coming home.",
	"Three trainers missing, and the sheriff's gone to Scaraba to find out why. He's found a lead there, so the road says.",
	"Don't look for the sheriff to fix this. He's away in Scaraba, following up a lead on the missing trainers.",
	"Sheriff Grubb's in Scaraba asking after our missing trainers. He's found a lead, and the gate watch up there is helping him.",
]
const DUSTWELL_HOME := [
	["The sheriff's back! Came home from Scaraba and went straight to his jail. The missing trainers are home too.",
		"He can put his boots up at last."],
	["Sheriff Grubb's back in Dustwell. He went up to Scaraba over those missing trainers, found his lead, and brought them all home.",
		"Rusk's still guarding the cells. Some habits are hard to break."],
]
const DUSTWELL_TWINS := ["The sheriff's back from Scaraba with his niece and nephew in tow. Those two are polishing everything that stands still.",
	"The missing trainers are home too. Quietest the jail's been in a week."]

## Gravenmoor's weather and occupation, noticed by the people living in it.
## What Scaraba's residents say about the town's trouble, by ScarabaTown.state() (scaraba_town.gd): the first visit,
## after Valkoog, after the church and after Sable's battle. Read through scaraba_lines(), which fits the lines to
## the castle chapter's flags.
const SCARABA := {
	"first": ["Handbills on every post, calling the wind twins thieves. Tam and Saffi? They used to carry my shopping.",
		"Everyone's saying it, so I suppose it might be true. I can't make myself believe it. Such good kids, those two.",
		"A gust took Madam Hadiza's purse, they say. All those twins ever did to me was blow my hat off, and they brought it back.",
		"Three caravans gone in one week. Captain Dalton hasn't slept since Tuesday.",
		"Windcaller Sable runs the arena. It's her crest that gets you through the north gate.",
		"A sheriff from down south was asking about the twins. Polite old fellow. I haven't seen him lately.",
		"There's a crew in the south-east corner yard. We don't ask what they do, and they don't say."],
	"valkoog": ["The Jackals tore their own handbills down overnight. Funny how that works.",
		"Real wizards, living in the pyramid all this time! My grandad said so. Nobody believed him either.",
		"The wind off the pyramid has changed this week. My washing noticed first."],
	"church": ["The missing trainers are home! The gate bell rang for an hour.",
		"Sable's home and her arena lamps are lit again. You could see it from the market.",
		"The wind wizards have moved into our little temple. Very quiet neighbours. Very bald.",
		"The caravans are rolling again. The drivers still say their prayer twice, just in case."],
	"sable": ["Sable's arena is open again. You can hear the wind from the market.",
		"The north gate's open. The soldiers wave every caravan through now. They seem relieved.",
		"The sheriff's twins sent a postcard from Dustwell. It's mostly a drawing of a hat blowing away."],
}

# The Scaraba castle chapter (docs/scaraba-castle-plan.md): what its flags change in Scaraba's talk, the townsfolk's
# hints and Mom's tips. Each variant shows only once its flag is set (scaraba_lines, hints, mom_tips).

## (the four tunnels under the Dustwell church, church_chapter.gd GROUPS)
const TUNNEL_GROUPS := ["trainers", "wizards", "sheriff", "leader"]
## While Sable is missing (sable_missing): these stand in for every line above that puts her at her arena.
const SCARABA_SABLE_MISSING := [
	"Windcaller Sable's missing and her arena's shut. Nobody's seen her at the ringside in days.",
	"The Jackals say wind wizards are holding Sable out in the desert. That's the Jackals talking, mind.",
]
## Once twins_found, until Sable's rescue.
const SCARABA_TWINS_FOUND := "Two little ones came out of the castle behind a young trainer, chattering about wind. I haven't seen a thing."
## The castle museum and the Allweavers, once the chapter is under way (leader_missing)...
const SCARABA_CASTLE := [
	"Have you been round the castle museum? Buy a ticket at the desk. Five rooms, one for each Allweaver.",
	"Tielle the Allweaver ruled all Rubia from that castle, a thousand years ago. Now it's got a ticket desk.",
	"An Allweaver every thousand years, the guide says. My favourite's Juna, with the egg machine. My beast prefers Musa.",
]
## ...and once the player has been round it (museum_seen).
const SCARABA_MUSEUM_SEEN := [
	"Did you see the fifth placard? Blank as a plate. I stared at it for an hour, in case.",
	"Tielle got a whole crowd of quarrelling wizards to agree. I can't manage it with two cousins.",
]
const GRAVENMOOR_FOG := [
	["When did this fog roll into town? I've had the lamps lit since breakfast.", "If you're looking for Old Mort, he's over in the graveyard. He never seems to mind it."],
	["I can barely see the next lamp. I'm following their glow all the way home."],
	["I thought that shape in the fog was my neighbour. Then it floated through the fence.", "Old Mort knows what to do with ghosts. I'd ask him before going out on the moor."],
	["I used to hear the Beast Center's bell from here. Now I listen for Legion boots before I open my door."],
]
const GRAVENMOOR_PEACE := [
	["Still can't see the next lamp, but at least I can walk home without worrying about the Legion."],
	["That ghost's back at my fence. I think it likes the lamplight.", "I'll ask Old Mort what to feed it."],
]

## The Oasis Saloon: what its people say points at the story's next step (Story.saloon_lead). The room has no music
## unless the band plays, so nobody talks as though something is on.
## SALOON_LEADS is keyed by Story.next_goal(), one line each so no two people say the same thing. A step without an
## entry gets a SALOON_OPENERS line and then the townsfolk's own hint (HINTS).
const SALOON_LEADS := {
	"visit_rosa": ["Want to know where the water went? Ask Rosa. Her office is through the door behind the bar.",
		"Funny how the well dries up and Rosa has barrels to sell. I'd have a word with her, in her office.",
		"Two gold a cup! Somebody ought to go back to Rosa's office and ask about that well.",
		"Rosa knows more about that dry well than she lets on. Go through behind the bar and ask her."],
	"well_lock": ["The well's padlocked, and Deputy Rusk has the key. Try the jail.",
		"Lost a prisoner, I hear, that deputy. Offer him a hand and he might let you have the well key.",
		"Nobody gets down the well without a key. Deputy Rusk keeps it over at the jail.",
		"Rusk's at the jail, fretting. Go and see him. It's his padlock on the town well."],
	"well": ["Got the well key? Then what are you sitting here for? The well's out in the middle of town.",
		"That escaped prisoner went down the town well. If there's water to be found, it's down there too.",
		"I hear chewing down the well at night. Somebody should climb down and see. Somebody who isn't me.",
		"The answer to this drought is at the bottom of that well. Take your beasts and your flute."],
	"torrent": ["If the river's ever coming back, it'll take water magic. Folk say the mages hid in the Temple of Tides.",
		"The Temple of Tides is back past Kelpwick. They say something in the drained great hall still opens.",
		"A full well's lovely, but the lake's still dry. I'd go asking at the Temple of Tides.",
		"Water mages, out past Kelpwick. If I had your gift, that's where I'd be headed."],
	"sanctuary": ["Found a way into the mages' rooms? Go and speak to Keeper Nerine.",
		"Back at the Temple of Tides, behind that panel: that's who can teach you about water.",
		"Don't stop at the door. Keeper Nerine's the one with the lesson.",
		"The lake won't fill itself. See Keeper Nerine at the Temple of Tides."],
	"river": ["You can do water magic? Get to the rock shelf at the south end of the lake and cast Torrent!",
		"The lake's north of town, dry as a biscuit. The rock shelf at its south end is the place to fill it.",
		"Captain Reed's boat is sitting in the mud. Torrent from the lake's south end would float it.",
		"No river, no road north. You know the spell. Try it from the rock shelf by the lake."],
	"board_riverboat": ["Captain Reed's boat is afloat! Talk to the captain at the landing north of town.",
		"The far shore's where the Mesa Trail starts. The riverboat will take you across.",
		"Scaraba's where the sheriff went. Catch Captain Reed's boat and you can follow.",
		"Water's back and the road north is open. The landing's waiting on you."],
	"meet_dalton": ["Looking into those missing trainers? Captain Dalton of the Scaraba gate watch is the one to ask.",
		"Scaraba's north, over the Mesa Trail and the desert. Find Captain Dalton when you get there.",
		"The sheriff went to Scaraba and hasn't come back. Start with Captain Dalton at the gate.",
		"If I had news about those trainers, I'd take it to Captain Dalton up in Scaraba."],
	"desert_diamond": ["Rosa only tears up a debt for something shiny. A caravan buried a chest by a lone palm in the desert.",
		"Look a long way west of the five stone plates. There's a palm standing all alone, and a chest.",
		"The band owes three summers. A desert diamond would cover it, if somebody dug up that caravan's chest.",
		"Lone palm, west of the stone plates. That's where I'd dig if I wanted to square things with Rosa."],
	"desert_debt": ["Is that a diamond? Take it to Rosa's office, behind the bar, before you lose it.",
		"A stone like that would pay off the band's whole debt. Rosa's right through the back.",
		"Show Rosa that diamond and watch her find the contract in a hurry.",
		"You've got what Rosa wants. Go and settle the band's account."],
	"desert_band": ["Those musicians headed into the desert. You'll find them at the five stone plates.",
		"The band couldn't find their own feet out there. Go and help them at the stone pentagon.",
		"There's a tablet by those stone plates. Read it before you tell anyone where to stand.",
		"Five plates and five of you, counting yourself. Meet the band out at the pentagon."],
	"desert_trail": ["The pale track north of the stone plates runs to Scaraba. Stay on it.",
		"Scaraba's next. Follow the pale sand north from the plates.",
		"Don't wander the open dunes. Take the track from the stone plates to Scaraba's gate.",
		"The sheriff's trail leads to Scaraba, and the pale track leads you there."],
}
const SALOON_OPENERS := ["Pull up a chair. Word travels fast in a saloon.",
	"You look like somebody with somewhere to be.",
	"I hear all sorts, sitting here.",
	"Want a tip? It's cheaper than anything Rosa sells."]
## The deputy's side trail (Story.deputy_quest), told alongside the main lead while it's waiting on the player.
const SALOON_ASK_DUSTY := "Slim says he played cards all that night? Dusty writes down every hand. Ask him at the bar."
const SALOON_SHOW_RUSK := "That's Dusty's card ledger! Take it to Deputy Rusk at the jail. It clears Slim."
const SALOON_SEE_RUSK := "Deputy Rusk is over at the jail looking lost. I reckon he wants help finding the real culprit."
## The Rubywave Five backstage while Rosa holds their contract, in Rubywave.NAMES order: each adds a lead.
const SALOON_BAND := [
	["Rosa signed us for one summer. That was three summers ago.",
		"It's all in her ledger, rent and water. Until somebody settles it, we can't leave."],
	["I tried walking out once. Sand in every direction. I was back by supper."],
	["I've counted the boards on this ceiling. Two hundred and twelve. Tell me there's news from outside."],
	["If you ever find a way out of this saloon for us, tell us. We'll take it. Tonight."],
]


## Residents in houses.
const RESIDENTS := [
	["Oh! A visitor! Quick, everyone act natural!", "...I live alone. I panicked."],
	["Welcome to my home! Please wipe your feet. And your hands. And your opinions about my wallpaper."],
	["My grandpa merged a Clodhopper with a Hoobertus once. It had wings AND enormous feet!", "It couldn't fly. It just sort of... trotted majestically."],
	["Have you been up a Sky Tower? The big bird flies you anywhere you've been!", "I asked it to fly me to the moon. It gave me a look."],
	["My beast dropped an egg after a battle once. The Beast Center hatched it for free!", "Now I have two beasts and zero quiet mornings."],
	["I found a crystal shard behind the well. They say five of them make a shield!", "I made a very small hat out of mine instead. No regrets."],
	["Shh, the baby's sleeping.", "...The baby is my beast. It's twelve. It sleeps a LOT."],
	["Please don't open the cupboard. There's nothing in the cupboard.", "...", "Okay, there's a Pooflet in the cupboard. It pays rent."],
	["I'm learning the flute! Listen!", "♪ Fweeeee-HONK ♪", "...I'm learning."],
	["Earth beasts can protect the whole team. I always bring one along.", "Mostly to carry my snacks. Very sturdy snack carriers."],
	["You can stay for tea! I only have hot water and good intentions, though."],
]

## Named townsfolk at home (an interior's "npcs" role "folk", map_loader.gd _room_npc), keyed by room and then by the
## room's anchor digit: their name, what they wear over a random look, and what they say as the story goes on
## (folk_lines): "lines" while the town well is dry, "flowing" once Dale's Water has filled it, "freed" once the missing
## trainers are home (each falls back to the one before). Dustwell's cottage folk tell of the town and of the old church
## on the square: the elemental mages built it and kept the town's water, then scattered long ago, and the church stood
## empty till Hoss and Clem barred it.
const HOME_FOLK := {
	"dustwell_mint": {
		"1": {"name": "Granny Mae", "look": {"hair": "#e8e8f0", "shirt": "#8a6a9a", "pants": "#4a3a2a", "outfit": "coat"},
			"lines": ["Come in, come in, dear. Mind the sand. It follows everybody in.",
				"That old blue church on the square? The mages built it, long before this town had a name. My granny's granny swept its steps.",
				"They'd ring its bell when a sandstorm was coming, and the wind sign over the door would turn the dust right round the town.",
				"Then one summer the mages simply went away. Scattered, every last one of them. The church has stood empty ever since.",
				"Well. Empty till those two bandits moved in and barred the doors. Now they say wizards are snatching our young trainers. Hmph.",
				"Sheriff Grubb's gone up to Scaraba over those missing trainers, dear. Word came back that he's found a lead. I'll light a candle for him."],
			"flowing": ["Did you hear it? The well's singing again! First time since I was a girl.",
				"The mages kept this town's water, you know. They built that blue church on the square and rang its bell before every sandstorm.",
				"Then they scattered, long ago, and the church stood empty. Now those bandits sit in it telling folks wizards snatch trainers.",
				"Water doesn't come back on its own, dear. Somebody helped it. Mark my words.",
				"Sheriff Grubb's still away in Scaraba, looking into our missing trainers. They say he's found a lead there. I hope he's eating proper."],
			"freed": ["Those bandits had the missing trainers locked in the vaults under the church. Under the mages' own church! Shameful.",
				"All that talk of wizards stealing trainers was their own fib, to keep us all looking the wrong way.",
				"The church is empty again. I'd like to hear its bell before I go. Maybe the mages will come home and ring it."]},
		"2": {"name": "Wes", "look": {"hair": "#a06030", "shirt": "#c84040", "pants": "#2e3448"},
			"lines": ["Granny won't let me past the water trough till the missing trainers turn up.",
				"Clem told me there's tunnels under the church, cut from old stone. Then he said he never told me that.",
				"Gran says Sheriff Grubb's gone up to Scaraba to find the missing trainers, and he found a lead there and everything.",
				"She still won't let me past the trough till he's back."],
			"freed": ["The missing trainers came up out of the tunnels under the church! Right under our noses the whole time.",
				"I knew Clem wasn't fibbing about those tunnels. He's gone off to the mountains now. Said he'd write."]},
	},
	"dustwell_iris": {
		"1": {"name": "Hattie", "look": {"hair": "#5a3a20", "shirt": "#30a0a0", "pants": "#4a3a2a"},
			"lines": ["I teach the town's little ones their letters, and their history when they'll sit still for it.",
				"Lesson one: Dustwell grew up round an oasis pool, right where the well stands now. Every wagon on the Dune Road stopped to fill up.",
				"Lesson two: the pool shrank, so we dug the well. Then the well went dry too. Dust, well. Somebody had a sense of humour.",
				"Lesson three is the church, and I can't teach it properly. The bandits won't let my class in to see the old wind carvings.",
				"Sheriff Grubb's gone to Scaraba to investigate our missing trainers. Word is he's found a lead there. The children have been drawing his star all week."],
			"flowing": ["I've had to rewrite lesson two! The well's full again, and the children want to know who did it.",
				"Lesson three is still the church. The mages built it and kept our water flowing, then scattered long ago.",
				"I'd love to show my class the old wind carvings inside. The bandits won't open the doors for a schoolteacher.",
				"Sheriff Grubb's away in Scaraba over our missing trainers, and he's found a lead. I do hope he's back before the school term ends."],
			"freed": ["I've added a lesson four: the Jackals, the church vaults and the trainers who came home. The children call it 'the exciting one'.",
				"And at last I can take my class inside the church to see the wind carvings the mages left. We go on Tuesday."]},
		"2": {"name": "Cal", "look": {"hair": "#2a1a10", "shirt": "#e0a030", "pants": "#3a4a30", "hat": "#5a3a22"},
			"lines": ["I drove the freight wagon down the Dune Road till the trainers started going missing. Now the boss won't send anyone out alone.",
				"Funny thing. My last trip, I saw fresh wagon ruts turning off the road and out into the desert. Nobody I know drives that way.",
				"Sheriff Grubb's gone up to Scaraba to look into the missing trainers. Word came back that he's found a lead."],
			"freed": ["The trainers are home, and I'm back on the Dune Road. Never thought I'd miss the bumps.",
				"Those wagon ruts were the Jackals' all along. Glad somebody followed them further than I dared."]},
	},
	"dustwell_peach": {
		"1": {"name": "Old Amos", "look": {"hair": "#e8e8f0", "shirt": "#606060", "pants": "#4a3a2a", "hat": "#8a6a4a", "outfit": "coat"},
			"lines": ["Name's Amos. I dug half the wells in this valley, and the town well's the deepest of the lot.",
				"Funny thing. Way down, I broke through into old stonework. Steps, arches, a wind sign cut into a lintel.",
				"Mage work, the old folks said. Same hands that built the church. I reckon it's all joined up down there somehow.",
				"Then the water went, and folks say there's something with teeth at the bottom now. I'm retired. I'm staying retired.",
				"Sheriff Grubb went up to Scaraba over the missing trainers. Folk say he's found a lead there. Good. Somebody ought to be digging."],
			"flowing": ["Water's back in the well! Somebody cleared it out good and proper. Wasn't me. Retired.",
				"When I dug that well I broke into old mage stonework, way down. A wind sign, like the one on the church door.",
				"I always reckoned the well and the church were joined up down there somehow. Mages liked their tunnels.",
				"Sheriff Grubb's still up in Scaraba over those missing trainers. They say he's found a lead. I'd rather have him home, but a lead's a start."],
			"freed": ["So the bandits kept those poor youngsters in the old mage vaults under the church.",
				"I told folks it was all joined up down there! Nobody listens to a well-digger."]},
		"2": {"name": "Nell", "look": {"hair": "#c04030", "shirt": "#e07090", "pants": "#5a5a70"},
			"lines": ["Don't get Amos started on wells. He'll be at it till supper.",
				"The church? Our mother was married in it, back when the whole town used it for weddings and dances. Prettiest blue paint you ever saw.",
				"Sheriff Grubb's left town for Scaraba, looking into our missing trainers. I hear he's found a lead. I do hope it brings those youngsters home."],
			"freed": ["Hoss owned up to the whole thing, and the Jackals cleared out by nightfall.",
				"We'll have weddings and dances in the church again. Amos says he'll dance. Amos does not dance."]},
	},
}


## The Jackals have Sable and the player hasn't her crest yet (GameState.crests): her arena is shut.
static func sable_missing(flags: Dictionary, crests: Array) -> bool:
	return flags.get("leader_missing", false) and not flags.get("sable_rescued", false) and not crests.has(WorldDB.ARENAS["sundown"]["crest"])


## Scaraba's talk now: SCARABA[state] (ScarabaTown.state()), as the castle chapter has changed it.
static func scaraba_lines(state: String, flags: Dictionary, crests: Array) -> Array:
	var out: Array = (SCARABA[state] as Array).duplicate()
	if sable_missing(flags, crests):
		out = out.filter(func(line: String) -> bool: return not line.contains("Sable")) + SCARABA_SABLE_MISSING
	# (not once the trainers are home: an older save can have them home before Sable's welcome, game_state.gd)
	if flags.get("twins_found", false) and not flags.get("sable_rescued", false) and not flags.get("trainers_freed", false):
		out.append(SCARABA_TWINS_FOUND)
	if flags.get("leader_missing", false) or flags.get("museum_seen", false):
		out += SCARABA_CASTLE
	if flags.get("museum_seen", false):
		out += SCARABA_MUSEUM_SEEN
	return out


## What Dustwell's villagers say now: the town's own flavour, and once the trainers are home the sheriff's return.
static func dustwell_lines(flags: Dictionary) -> Array:
	var out: Array = (TOWNS["dustwell"] as Array).duplicate()
	if flags.get("trainers_freed", false):
		out += DUSTWELL_HOME
		if flags.get("twins_home", false):
			out.append(DUSTWELL_TWINS)
	return out


## The townsfolk's hints for a step of the story (HINTS, by Story.next_goal()), as the castle chapter has changed them.
static func hints(goal: String, flags: Dictionary, crests: Array) -> Array:
	var out: Array = HINTS.get(goal, [])
	# (the caves under the church: how many of the four are found so far, on every line)
	if goal == "castle_tunnels":
		var found := TUNNEL_GROUPS.filter(func(g: String) -> bool: return bool(flags.get("tunnel_%s_freed" % g, false))).size()
		out = out.map(func(line: String) -> String: return "%s (%d of 4 found.)" % [line, found])
	return out


## Mom's tips for a step of the story (MOM_TIPS), changed the same way.
static func mom_tips(goal: String, _flags: Dictionary, _crests: Array) -> Array:
	return MOM_TIPS.get(goal, [])


## What one of HOME_FOLK says now, from the story's flags (a flag id -> bool lookup, as map_loader.gd has them).
static func folk_lines(folk: Dictionary, flags: Dictionary) -> Array:
	var stage := ["lines"]
	if flags.get("well_restored", false):
		stage.push_front("flowing")
	if flags.get("trainers_freed", false):
		stage.push_front("freed")
	for key in stage:
		if folk.has(key):
			return folk[key]
	return folk["lines"]


## Permanent residents behind the red exterior doors, keyed by saved building
## identity so revisiting or rearranging a town never changes who answers.
const DOOR_VOICES := {
	"caccoon#4": ["Shh! I'm teaching a crab to knock. It keeps applauding itself."],
	"tidewater#7": ["I'm baking a cake shaped like the ferry!", "It won't fit through the door. Neither will the captain."],
	"shellhaven#5": ["I ordered a sea view, but the sea keeps looking back. I'm closing the curtains!"],
	"dustwell#1": ["Can't open up! I'm sorting sand into indoor sand and outdoor sand."],
	"dustwell#6": ["My cactus needs a hug. I've made a terrible mistake."],
	# the old church, the bandits' now (Story CHURCH_BANDITS)
	"dustwell#8": ["Who's knocking? If you're a wizard, go away! If you ain't a wizard...", "...also go away. Church is closed."],
	"sundown#5": ["Quiet! I'm counting the beams in my ceiling. I lost my place at four hundred and twelve."],
	"sundown#10": ["I'm practising my dramatic entrance. Come back when I've learnt the exit."],
	"cogsworth#3": ["I built an automatic door opener!", "Unfortunately, it's on the other side of the door."],
	"cogsworth#6": ["My clockwork kettle learned to whistle. Now it wants a flute solo."],
	"vinehollow#6": ["I'm hiding from my houseplant. I promised it a bigger pot and it heard me."],
	"gravenmoor#0": ["The Umbral Legion is rehearsing its evil laugh!", "No, Trevor, that's a hiccup. From the top!"],
}

## Indoor red doors keep a reply tied to the room and its purpose, too. Puzzle
## stone doors use their existing inscriptions rather than these painted doors.
const ROOM_DOOR_VOICES := {
	"apothecary": "One moment! The soap says to lather, rinse, repeat. It never says when to stop!",
	"outfitter": "This hat fits perfectly! Now I just need a door that fits the hat.",
	"bookstore": "I'm alphabetising the dust jackets. The dust is refusing to cooperate.",
	"arena": "And the winner is... me! Sorry, still practising. Please clap through the door.",
	"cafe": "I ordered a small coffee. I'm waiting to become small enough to drink it.",
	"saloon": "I've shuffled so slowly I think these cards have learned patience.",
	"saloon_hall": "Five, six, seven, KICK! Don't open it, the door's in the kick line now.",
	"dojo": "These socks are training on their own. One just earned a black belt.",
	"museum": "The sign said don't feed the exhibits. Nobody said the exhibits couldn't feed ME!",
	"music_hall": "I'm warming up my voice. The mirror has asked for an encore.",
	"music_shop": "Three notes down! Only every other note in music left to learn.",
	"studio_a": "I'm singing a duet with the drain. It's got a lovely gurgle.",
	"studio_b": "My soup's too shy to simmer while anyone's watching.",
	"house_two": "I dropped my toast butter-side up. Nobody move! We're making history.",
	"house_up": "The radio said to turn up the beet. Now there's a vegetable on the table.",
	"house_up_hall": "I was going to get out of the bath, but my rubber duck called a meeting.",
	"uncle_home": "I polished the kettle with flute polish. Now it only boils in tune.",
	"home": "The biscuits are cooling! Stop knocking, you'll make them nervous.",
	"home_hall": "I'm teaching the dripping tap a rhythm. It's got excellent timing.",
	"electronics": "I'm fixing the hand dryer. It keeps applauding before I'm finished.",
	"hotel_lobby": "Room service! Wait... I'm in the kitchen. Why am I announcing myself?",
	"hotel_suite": "I'm folding the towels into beasts. One of them wants its own room.",
	"ceo_1": "This meeting could have been a note. The note could have been a nap.",
	"ceo_2": "I'm filing the files about filing. Please file your complaint under 'files'.",
	"ceo_3": "I labelled every spare cog. Now none of them will turn without a name badge.",
}
const STAFF_DOOR_VOICES := {
	"apothecary": "I'm counting remedies. Every time I sneeze, I have to start over!",
	"outfitter": "Staff only! Unless you're a coat hanger. We're terribly short of coat hangers.",
	"bookstore": "I'm repairing a book about glue. It's become rather attached to me.",
	"arena": "I'm polishing the trophies. My reflection just challenged me to a rematch.",
	"cafe": "I'm teaching the spoons to stir themselves. So far they've formed a band.",
	"dojo": "The training dummy is on its lunch break. It brought a wooden sandwich.",
	"museum": "I'm dating a fossil. Not like THAT! I'm finding out how old it is!",
	"music_hall": "The curtain's stuck. We're calling it a very long intermission.",
	"music_shop": "I'm tuning a triangle. It's a surprisingly complicated instrument.",
	"electronics": "The spare parts have gone missing. I suspect they're building something.",
	"saloon": "I'm cleaning the glasses. This one keeps saying it can see perfectly well!",
	"jail": "I'm checking the bars. One of them is a very convincing breadstick.",
	"skytower": "I'm ironing the windsock. The wind keeps putting the wrinkles back.",
	"cathedral": "I'm dusting the cobwebs. The spiders say it's their day off.",
}

## Fallback for new authored houses; the shipped red doors each have their own voice above.
const LOCKED_DOOR := [
	["Can't come to the door! I'm three notes into a sixteen-note Battle Hymn and my fingers are SWEATING."],
	["Nobody's home!", "...This is a recording. Beep."],
	["Go away, I'm in my pajamas! The ones with little beasts on them. They're very dignified."],
	["If you're selling eggs, I've already got forty-eight. One of them is wiggling. Send help."],
	["Shh! My beast JUST fell asleep. Knock again and you're babysitting."],
	["Can't talk, I'm in the middle of a merge!", "Oh no. Oh no, it has eight legs now. Come back later!"],
	["Mom? I SAID I'd tidy my room after this battle!", "...Oh. You're not Mom. Awkward."],
	["Is it the Umbral Legion? Tell them I already gave at the office!"],
	["Leave it on the step! Unless it's cake. If it's cake, slide it under the door. Slowly."],
	["Who's there?", "...No, see, YOU'RE meant to say who's there. Nobody knows how knocking works any more."],
	["I can't open up, my beast is guarding the door. He's very fierce. He's licking the doorknob right now."],
	["Sorry! I'm having a bubble bath with my water beast. It's mostly beast at this point."],
	["Is that {player}? Wait right there, I'll find a pen for an autograph!", "...", "...I can't find a pen. Bye!"],
	["No visitors! We have a very important nap scheduled. It's a family tradition."],
	["Not now! I've been on hold with the Sky Tower for three hours and the Hoobertus just picked up!"],
	["I can't find my key! I've looked everywhere except where I left it, which is probably where it is."],
]

## Shouted through the barred doors of Gravenmoor Cathedral.
const CATHEDRAL_DOOR := [
	["Go away! The Umbral Legion is closed for a very evil private event. Totally normal. Nothing to see."],
	["What's the password?", "...Wrong! It was 'please'. Nobody ever says please."],
	["We're not in! Leave a message after the spooky noise.", "OooOOOooooo... beep."],
	["Who dares knock upon the doors of shadow?!", "...Oh, it's a kid. Shoo! We're doing a ritual. It's very scary. There are candles."],
]

## Route trainers.
const OPENERS := [
	"Our eyes met! By ancient law, we must now battle!", "I've been training all day. Mostly napping. But training-adjacent!",
	"My beasts are itching for a fight! ...Literally. Do you have any ointment?", "Hey! Show me what your beasts can do!",
	"You look like a worthy opponent! Or a lost tourist. Let's find out!", "Battle me! I've been standing here for hours. My legs hurt.",
	"I've never lost a battle! ...Today. It's still early.", "Prepare yourself! I practised a cool pose for this!",
]
const DEFEATS := [
	"Wow, you're strong! Can I have your autograph? On my sad little face?", "I need more training... and possibly a nap.",
	"Your beasts work so well together! Mine just argue.", "Good battle! I'm going to go stand dramatically in the rain now.",
	"I lost? But I did the cool pose!", "Defeated by a beginner... I'll tell everyone you were a professional.",
]

## Mascots doing mascot things ("%s" is the mascot's name).
## Townsfolk on their mascot's signature move (see MoveDB.SIGNATURE): {mascot}, {move} and {lv} are filled in.
const MASCOT_MOVE := [
	"Read the plaque on our statue? Our {mascot} teaches {move} to any {mascot} of Lv {lv}. My {mascot} is Lv 3. We're working on it.",
	"I asked our {mascot} to teach ME {move}. It looked at me like I'd asked a fish to climb a ladder. Only another {mascot} can learn it.",
	"Rumour has it our {mascot} knows {move}. It only shows a fellow {mascot}, and only one of Lv {lv} or more. Very exclusive club.",
	"A {mascot} at Lv {lv} can learn {move} from ours. It's the strongest move a {mascot} will ever know. Ours mostly uses it to open coconuts.",
	"Our mascot won't teach {move} to just anyone. It has to be a {mascot}, Lv {lv} or better. I tried a fake moustache. It didn't fall for it.",
	"Every town's mascot has a secret move for its own kind. Ours is {move}. Bring a Lv {lv} {mascot} and watch the fireworks!",
]
const MASCOT := [
	"The %s chases its own tail. It's winning.",
	"The %s yawns, stretches, and pretends you don't exist. Classic mascot.",
	"The %s sniffs your bag suspiciously. It is convinced you have snacks.",
	"The %s strikes a heroic pose for the tourists. There are no tourists.",
	"The %s chirps happily. It seems to be this town's beloved mascot.",
	"The %s does a little dance. Nobody asked. Everybody's glad.",
]


## Casual hints about what to do next, by Story.next_goal(): townsfolk add one to whatever else they say, so what they
## talk about moves on as soon as you've done it.
const HINTS := {
	# The castle chapter's steps (Story._castle_goal); each first line is the journal's objective.
	"castle_gate": ["New in Scaraba? Talk to people. The warden at the south gate sees everyone who comes and goes.",
		"Handbills on every post and nobody sure they believe them. Ask around before you make up your mind."],
	"castle_sheriff": ["Ask around town after the sheriff from Dustwell. He was headed for the castle museum at the north end.",
		"That sheriff went north toward the castle. The people at the museum desk see everyone who goes in."],
	"castle_dungeon": ["Look in the storage room past the museum's staff door. The sheriff went in and never came out.",
		"A man can't walk into a storage room and vanish. Feel around for a draught."],
	"castle_stones": ["Tam and Saffi need wind stones. Two very old bevers in the castle dungeons are sitting on them.",
		"Old bevers hoard anything that hums. There are two ancient ones under the castle."],
	"castle_temple": ["Take Tam and Saffi to Valkoog, out through Scaraba's west wall, and climb to the dragon's door.",
		"Valkoog's doors only ever answered to the wind. You'd need two wind stones, and someone to blow."],
	"castle_dragon": ["Face the wind dragon beyond Valkoog's great hall.",
		"My grandad said the dragon in Valkoog isn't cross, only unanswered. Take your flute."],
	"castle_pinwheel": ["Use the dragon's stone on the great pinwheel in Valkoog's great hall, and find the hidden door.",
		"Valkoog's great pinwheel hasn't turned in a thousand years. You'd need a very particular stone."],
	"castle_wizards": ["Learn from the wind wizards behind Valkoog's great hall.",
		"If there are wizards in that pyramid, they'll be behind the door nobody can find."],
	"castle_jail": ["The sheriff is locked in his own jail, and Sable with him. Ride the gate wagon to Dustwell and try the jail.",
		"The gate wagon runs to Dustwell. I'd look in at that jail, if I were you."],
	"castle_tunnels": ["Find the trainers, the wizards, the sheriff and Sable in the caves under the Dustwell church.",
		"Lanterns going down under the old church in Dustwell, all night. That's no choir practice.",
		"Those beavers from the well are poking about under the church. Say hello. Nothing made of wood stops them."],
	"castle_square": ["Everyone is found. Go back up to Dustwell's square.",
		"There's a crowd gathering on Dustwell's square. I think they're waiting for you."],
	"castle_crest": ["Sable is home in Scaraba. Challenge her at the arena for the Spur Crest.",
		"Sable's back at the ringside. Win her crest and the north gate's yours."],
	"dustwell_arrival": ["Follow the Dune Road north from Bellerive to Dustwell Oasis."],
	"desert_diamond": ["Look a long way west of the five stone plates for a lone palm. A caravan buried a chest there."],
	"desert_debt": ["Take the diamond to Rosa's office at the Oasis Saloon. It can pay the Rubywave Five's debt."],
	"desert_band": ["Find the Rubywave Five at the stone pentagon. Follow the tablet to assign the four musicians, then step on the last plate."],
	"desert_trail": ["Follow the pale track north from the stone plates to reach Scaraba."],
	"visit_rosa": ["Rosa sells water at the Oasis Saloon. Ask her where the well water went."],
	"well_lock": ["The town well's padlocked. Deputy Rusk has the key. You'll find him at the jail."],
	"well_planks": ["Pebble's planks should mend the broken rope bridge east of the well's great chamber."],
	"well_nub": ["A beaver called Nub lives past the mended bridge, up on a ledge. Climb the ladder."],
	"well_door": ["Nub's key opens the boarded door off the well's great chamber, on its second floor."],
	"well_rope": ["Dibble's rope can mend the two rope bridges further down the great chamber."],
	"well_crumb": ["Cross the mended bridge in the side cave off the great chamber's third floor. Crumb is waiting."],
	"well_ladder": ["Set Crumb's ladder where the old one fell, down to the great chamber's bottom floor."],
	"well_velvet": ["The last beaver keeps watch past the long hall at the bottom of the great chamber."],
	"well_wizard": ["Velvet says a wizard lives past the last beaver's cave. Go and meet him, gently."],
	"water_stone": ["Dale says a stone would channel your gift. The water mages keep them in the Temple of Tides, past Kelpwick."],
	"dale": ["Talk to the wizard again. He has more to say."],
	"sanctuary": ["Step through the open panel and speak to Keeper Nerine."],
	"meet_dalton": ["Find Captain Dalton at the Scaraba gate and ask about the Jackals."],
	"grubb": ["There's a sheriff from Dustwell in town. Grubb, I think. He stands outside a little house by the west wall, asking after the missing trainers.",
		"The twins on those handbills? Somebody said they're Inspector Grubb's niece and nephew. Ask him."],
	"twins": ["Grubb's house sits right on top of the old cistern, they say. Kids love a cistern.",
		"If the twins are hiding anywhere, it's under Grubb's house. Go gently. They're only eight."],
	"board_riverboat": ["Captain Reed's riverboat crosses the north landing's lake. From the far shore, the Mesa Trail runs north into the Scaraba Desert."],
	"well": ["Dustwell's well went dry years back, and the river with it. Folk say there's something living down that well. Something with teeth.",
		"Nobody can get north of Dustwell till the river's back. Have a look down the old well in the middle of town."],
	"torrent": ["Folk say water mages once hid in the Temple of Tides, back past Kelpwick. The stone that channels a water gift is kept in their sanctuary, behind the panel in the drained great hall."],
	"river": ["Captain Reed's boat needs the lake back. Cast Torrent from the rock shelf at the lake's south end."],
	"demo_freeplay": ["The river's back! Captain Reed can show you the credits, or you can stay and keep exploring."],
	"egg": ["Elder Rowan's waiting in the plaza with a beast egg for you. She's been polishing it all morning. It's very shiny now.",
		"Big day, huh? Go and see Elder Rowan in the plaza. She's got something round and important for you.",
		"I'd hurry to the plaza if I were you. Last time Elder Rowan waited, she knitted a whole sweater. For a Dracomni."],
	"hatch": ["An egg! Nurse Clover at the Beast Center can hatch that for you. It's right across from the square: the little stone temple with the red paw print over the door.",
		"Eggs don't hatch in your pocket, you know! The Beast Center's the little stone temple by the square, with the paw-print sign.",
		"The Beast Center's cradle stone is warm and cosy. Your egg would love it. Just across the road from the statue: the little stone temple with the crystal on its roof."],
	"world_map": ["Pick up a free map from Librarian Quill before you go. The library's just west of the square."],
	"path": ["Heading down the Coastal Path? The trainers out there teach every newcomer how battling works. Listen to them!",
		"Talk to Scout Bram on the east road. The trainers along the trail will show you the ropes.",
		"My first battles were on the Coastal Path. A camper taught me everything. Then a fisher taught me everything again, but slower.",
		"The footbridge on the Coastal Path washed out. Old Hal the builder lives in the log cabin by the creek. Ask him about it!"],
	"bridge": ["Old Hal's lending you his logs? They're stacked by his door. Lay them across the footbridge's old posts.",
		"Logs don't lay themselves! Take Hal's to the footbridge's posts by the creek.",
		"Once that footbridge on the Coastal Path is mended, Bellerive's just a stroll away."],
	"builder_egg": ["You mended the footbridge? Go and tell Old Hal! He's been talking about an egg he found after the storm.",
		"Hal the builder never forgets a favour. Pop into his cabin by the creek before you head on."],
	"flute": ["Bellerive's at the far end of the Coastal Path. Rafe's house is the one with the golden flute sign, by the west entrance.",
		"I hear Rafe in Bellerive has been polishing a reed flute for years. Waiting for someone, maybe? Someone like you?",
		"Rafe in Bellerive says he's keeping a flute for somebody's child. He won't say whose."],
	"rafe": ["Rafe's lessons are worth finishing. A trainer without songs is just a person with a pet.",
		"Rafe's got songs to teach, if you ask him. He hums them in the street. It's very distracting."],
	"arena": ["Bellerive's arena gives every new trainer battle lessons before they face Tide Captain Marina. Coach Rory and Coach Ondine wait just inside the door. You can't miss them. They won't let you.",
		"Want to sail to the Isle of Tides? Captain Gull only takes trainers with Marina's Wave Crest. Start with the arena's coaches!",
		"Coach Rory yells a lot, but he knows teamwork. Coach Ondine knows elements. Between them, Marina won't know what hit her."],
	"marina": ["Tide Captain Marina's waiting in the arena's ring. Her beasts are all water... and water hates earth.",
		"Win Marina's Wave Crest and Captain Gull will happily sail you to the Isle of Tides.",
		"Marina's beasts are all water. Bring something airy. Or something with a lot of confidence."],
	"ferry": ["Captain Gull's riverboat sails from Bellerive's steamboat pier to the Isle of Tides. The islanders are having a terrible squabble, I hear.",
		"The Isle of Tides! Take the riverboat from the pier. Bring a sweater. And a referee: Shellhaven and Kelpwick are at each other's throats.",
		"Tried your flute on a wild beast yet? Weaken it, beat it, and it might leave you an egg. Then catch the riverboat from the pier. The island's waiting."],
	"chiefs": ["The resort folk only tell one side. Chief Coralie in Kelpwick, east along the Isle Trail, tells the other.",
		"Kelpwick walled off the reef, and Shellhaven's furious about it. Go and hear Chief Coralie out, along the Isle Trail."],
	"warden": ["Kelpwick's villagers only let real trainers through to the reef. Beat Reef Warden Nerissa in the great hut and they'll know you're no tourist.",
		"Nerissa's beasts are all water, and water is weak to earth. The great hut has a machine to restore your beasts, too."],
	"temple": ["The reef path past Kelpwick is open! The Temple of Tides is out across the reef. Its guardian keeps the sea, and some say the desert winds, all riled up.",
		"Calm the Temple of Tides and the sandstorms on the Dune Road might settle. That's what my aunt says. She's usually right about weather.",
		"Past Kelpwick and over the reef stands the Temple of Tides. Bring waterproof courage."],
	"desert": ["The Dune Road north of Bellerive is open again! Dustwell Oasis is lovely. Scaraba beyond it is... more walls than lovely. And bandits.",
		"The sandstorms have settled! Head north from Bellerive into the desert. I hear the captain of Scaraba's watch could use a hand."],
	"bandits": ["The Jackals hole up in a hideout in the Scaraba Desert. Somebody ought to give them what for.",
		"Captain Dalton's watch can't chase the Jackals across the dunes alone. You look like you could."],
	"winds": ["With the Jackals gone, the Scaraba Desert is safe to cross. They say Valkoog, the old air temple, stands out in those dunes.",
		"North of Scaraba, through Riposo Valley, lies Copperpick. And somewhere in the dunes, Valkoog."],
	"north_gate": ["The watch won't let anyone through Scaraba's north gate unless they've beaten Windcaller Sable. The beasts in Riposo Valley are that strong.",
		"Want to reach Copperpick? Win Sable's crest in the Scaraba Arena, and the soldiers at the north gate will stand aside."],
	"mine": ["The Mine Road out of Copperpick is closed without a Miner's Pass. Foreman Gorran signs them if you beat him at the Copperpick Arena.",
		"Want to reach Cogsworth? You'll need a Miner's Pass. Copperpick's arena is where you earn one."],
	"gearhart": ["Gearheart's robots are taking trainers. Climb his tower in Cogsworth and find the freight cages.",
		"Gearheart Tower is crawling with robot sentries. Beat every one on a floor and the stairs open up."],
	"rescue": ["Gearheart's defeated, but the trainers still need you! Use the Freight Lock Control on his tower's top floor.",
		"The top-floor console opens the freight cages with Gearheart's command seal. Don't leave those trainers behind!"],
	"flame": ["The Caldera Road's open now that Gearheart's beaten! The Temple of Flame waits on the way to Emberfall. Bring a water beast for the lava.",
		"Past Cogsworth, up the Caldera Road, the Temple of Flame. Sunscreen recommended."],
	"jungle": ["Over the Summit Pass lies Vinehollow, deep in the jungle. Their shaman's been looking for a capable trainer.",
		"Vinehollow sells the finest gear in the land. And their shaman has a job for someone brave."],
	"relics": ["Shaman Ayo needs the Sun, Moon and Earth relics. They're scattered far and wide. Keep your eyes peeled!",
		"Found any relics yet? The shaman in Vinehollow is counting on you."],
	"roots": ["The ritual raised the Temple of Roots on the Jungle Trail! Go and see it before the vines take it back.",
		"There's a temple on the Jungle Trail that wasn't there last week. You should probably go and poke it."],
	"gravenmoor": ["Past Riverbend, the Moor Road leads to Gravenmoor, the Umbral Legion's town. Old Mort the gravedigger knows a song that soothes ghosts.",
		"Commander Nyx guards Gravenmoor Cathedral. Bring strong, merged beasts. Ghosts have no weakness."],
	"vexmora": ["General Vexmora waits in the crypt beneath the cathedral. This is it. Go and get him!",
		"The Legion's general is down in the crypt. Everyone's counting on you. No pressure!"],
	"done": ["You saved us all! Now, about that sweater I knitted you...",
		"The whole land's talking about you. Mostly good things. One bad thing, about your hat."],
}

## What Mom passes on when you call her from a phone away from home (phone.gd call_mom), by Story.next_goal(): one tip
## a call, taking turns. Each is something she saw on the TV news, something Grandma wants you to know, or a call from
## someone who saw you do something you've already done, with advice for the road ahead. Each tip is its lines.
const MOM_TIPS := {
	"castle_gate": [["I was watching TV, and the news said Scaraba's covered in wanted handbills. Talk to the people there, and hear what they think."],
		["Grandma wants you to know that a handbill is just somebody's side of the story. Read it, but think."]],
	"castle_sheriff": [["I was watching TV, and the news said a sheriff from Dustwell hasn't been seen in Scaraba lately. Ask around, sweetie. The castle museum, maybe."],
		["Grandma wants you to know that when somebody goes missing, you ask whoever watches the doors."]],
	"castle_dungeon": [["Old castles have dungeons, dear. If you go past the staff door, take a full bag of potions."],
		["Grandma wants you to know that a cold draught in a storage room usually means there's more house behind it."]],
	"castle_stones": [["Two children and two very old bevers? Look after those twins, and be polite to your elders. Then win."],
		["Grandma wants you to know that old bevers bite hard. Heal up before you knock on either of them."]],
	"castle_temple": [["I was watching TV, and the news said there's sand blowing off Valkoog's doors. It's out past Scaraba's west wall."],
		["Grandma wants you to know that air beasts are weak to fire. Take a fire beast into Valkoog."]],
	"castle_dragon": [["Uncle Rafe called me. He says an old dragon wants a song more than a fight, so tire it out and play."],
		["Grandma wants you to know that you should heal everybody before a dragon. Everybody."]],
	"castle_pinwheel": [["A pinwheel as tall as you? Hold your new stone up to it, dear, and don't stand too close."],
		["Grandma wants you to know that when one door opens, you look for the draught from the next."]],
	"castle_wizards": [["Wizards! Real ones! Mind your manners, and don't mention their heads."],
		["Grandma wants you to know that a good teacher is worth a long climb."]],
	"castle_jail": [["I was watching TV, and the news said the sheriff's been locked in his own jail. The gate wagon goes to Dustwell."],
		["Grandma wants you to know that a jail with no sheriff is a fine place for an ambush. Go in healed."]],
	"castle_tunnels": [["Caves under a church? Take your time, look down every passage, and don't leave anybody behind."],
		["Grandma wants you to know that the people you find will be hungry. She'd have packed sandwiches."],
		["Grandma wants you to know that a shut wooden door is nothing to a beaver. Make friends with any you meet down there."]],
	"castle_square": [["You found them all! Go up and see them on the square, sweetie. Let people thank you."],
		["Grandma wants you to know that it isn't over until everyone's had something to eat."]],
	"castle_crest": [["I was watching TV, and the news said Windcaller Sable's back at her arena. Her crest opens the north gate."],
		["Grandma wants you to know that Sable's air beasts are weak to fire. Heal up before you challenge her."]],
	"dustwell_arrival": [["Follow the Dune Road north from Bellerive to Dustwell Oasis."],
		["Grandma packed a second canteen the last time she took the Dune Road. That was before the drought, too."]],
	"desert_diamond": [["A caravan left a chest next to a lone palm, a long walk west of the five stone plates."],
		["If you get turned around, follow the pale track to the plates first. The palm is due west of there."]],
	"desert_debt": [["Take that diamond to Rosa at the Oasis Saloon. She can use it to clear the band's debt."],
		["Rosa is usually in her office. The door is behind the bar at the Oasis Saloon."]],
	"desert_band": [["Ask the musicians what happened at the stone pentagon. Then read the tablet beside the plates."],
		["Start at the diamond on the tablet. Have the musicians take the first four points along the carving, then take the last point yourself."]],
	"desert_trail": [["Stay on the pale track all the way to Scaraba. The open dunes will lead you in circles if you stray."],
		["The track forks just before Scaraba's gate. The town is straight on."]],
	"visit_rosa": [["Rosa sells water at the Oasis Saloon. Ask her where the well water went."],
		["I heard a fiddle the whole time I was on the phone to Dustwell. Rosa had better let those musicians stop for supper."]],
	"well_lock": [["A padlock on a well? Ask that deputy at the jail for the key, sweetie. Say please."],
		["Grandma says deputies keep keys. She won't say how she knows."]],
	"well_planks": [["A beaver gave you planks? Grandma says a beaver's planks are the best planks. Go and mend that bridge."],
		["I saw a programme about beavers on TV. They build bridges, dams, everything. Except ladders. Or do they?"]],
	"well_nub": [["There's another beaver up a ledge past that bridge, sweetie. Climb up and say hello."],
		["Grandma wants to know if the beavers are friendly. Tell her they're the third strongest. She'll understand."]],
	"well_door": [["A key! There was a locked door in that big cave, wasn't there? Try it there."],
		["Your father says to always knock first. Even on a beaver's door. Especially on a beaver's door."]],
	"well_rope": [["Rope mends rope bridges, dear. You found two broken ones, didn't you?"],
		["Grandma says to test a mended bridge with one foot first. She learned that the hard way."]],
	"well_crumb": [["One more beaver behind that bridge, sweetie. Be polite. They're all the third strongest."],
		["I saw on the news that beavers can hold their breath for fifteen minutes. That's longer than your father."]],
	"well_ladder": [["Put that new ladder where the old one fell, dear, and you can get to the very bottom."],
		["Hold the ladder with both hands. Grandma always says that and she's never once been wrong about ladders."]],
	"well_velvet": [["Down at the bottom there's a long hall. I'd wager the last beaver is past it."],
		["Your father found a beaver tooth in the garden once. We still don't know how it got there."]],
	"well_wizard": [["A wizard? Down a well? Be nice to him, sweetie. People who live down wells usually have their reasons."],
		["Grandma says to bring him something. A scone, maybe. Wizards always like scones."]],
	"water_stone": [["A stone that channels magic? Go and ask the mages nicely, dear. The temple's past Kelpwick."],
		["The stones on water beasts' heads have always looked like little gems to me. Grandma has a brooch just like one."]],
	"dale": [["Go back and see the wizard, sweetie. It sounds like he wasn't finished."],
		["Grandma asks if the wizard is single. I told her to mind her own business."]],
	"sanctuary": [["Step through the open panel and speak to Keeper Nerine."],
		["Grandma wants to know who lives behind that door. Go introduce yourself before she takes the ferry and does it for you."]],
	"meet_dalton": [["The Scaraba gate watch wants to hear from visiting trainers. Ask for Captain Dalton."],
		["They showed those Jackals on the news again. Stop at the gate watch before you go looking for them."]],
	"grubb": [["I was watching TV, and the news showed a sheriff from Dustwell in Scaraba. Inspector Grubb. He looked like he wanted to tell somebody something."],
		["Grandma wants you to know that a handbill is just somebody's side of the story. Find out who those twins really are."]],
	"twins": [["Grandma wants you to know that scared children hide somewhere close to home. Look under Inspector Grubb's house."],
		["I was watching TV, and the news said the Jackals' bounty on those twins went up again. Find them before the Jackals do."]],
	"board_riverboat": [["Captain Reed's riverboat crosses the north landing's lake. From the far shore, the Mesa Trail runs north into the Scaraba Desert."],
		["Captain Reed rang the saloon to say his boat is afloat. You can board when you're ready, dear."]],
	"well": [["I saw Dustwell on the TV news, sweetie. A drought! The town well's been dry for years. Maybe have a look down it?"],
		["Grandma says a dry well is never just a dry well. There's always something at the bottom. Usually a cat."]],
	"torrent": [["I saw a programme about the Temple of Tides, sweetie. They say water mages hid there once, behind a panel that opens to a hand that can ask water to move."],
		["Grandma says to look in the chamber with the waterfalls after you've drained it. Old temples love a secret door."]],
	"river": [["Try Torrent from the rock shelf over the lake's south end, north of Dustwell, sweetie. Then go and see the captain."],
		["Captain Reed's boat is stuck in the mud. Bring the river back and he'll have you across in time for supper."]],
	"demo_freeplay": [["The river's back? I saw it on the news! Board with Captain Reed to see the credits whenever you're ready."],
		["There's still time to train your beasts, try the arenas or explore the roads you've visited."]],
	"egg": [["I was watching TV, and the news said trainer season starts today! Elder Rowan's giving out eggs in the plaza. That's you, sweetie. Go and see her!"],
		["Grandma wants you to know that every egg is different. Fire beasts hit hard, water beasts heal, earth beasts protect and air beasts play tricks.", "Pick the one that feels like you."],
		["Scout Bram called me. He said he saw you set off from home this morning, all grown up!", "He wanted you to know that if you ever want to get past him on the east road, you'll need a beast of your own. Elder Rowan has an egg for you."]],
	"hatch": [["Grandma wants you to know that eggs don't hatch in a pocket. Nurse Clover keeps an incubator beside her counter at the Beast Center.", "That's the little stone temple with the paw print over the door."],
		["Elder Rowan called me. She said she saw you choose your egg, and she's ever so proud!", "She wanted you to know that if your beasts ever need healing, the font at any Beast Center is free."],
		["I was watching TV, and the news said Scout Bram won't let anyone onto the Coastal Path without a beast of their own. So hatch that egg first, sweetie."]],
	"world_map": [
		["Don't forget your map, sweetie. Librarian Quill has one for you at the library beside the square."],
		["I got turned around on my first trip out of the Cove. Go see Quill at the library for a map before you head out."],
	],
	"path": [["I was watching TV, and the news said the trainers on the Coastal Path give every new trainer a lesson.", "You can't lose a lesson, so just listen and do what they say."],
		["Nurse Clover called me. She said she saw you hatch your very first beast!", "She wanted you to know that if your beasts are ever worn out, the healing font at the Beast Center is free, any time."],
		["Grandma wants you to know that a storm washed out the footbridge on the Coastal Path. Old Hal the builder lives in the log cabin by the creek.", "She says he's grumpy, but ask him nicely."]],
	"bridge": [["Old Hal called me. He said he liked the look of you when you came by his cabin.", "He wanted you to know that if you ever need logs, they're stacked by his door. Lay them across the footbridge's old posts."],
		["I was watching TV, and the news said the footbridge on the Coastal Path is the only way through to Bellerive. Lay Hal's logs across its old posts and you're away!"],
		["Grandma wants you to know: always leave a road better than you found it. Mend that footbridge, sweetie."]],
	"builder_egg": [["Old Hal called me. He said he saw you mend his footbridge, good as new!", "He wanted you to know that if you're ever passing, pop back into his cabin. He's got something round for you."],
		["Grandma wants you to know that a good deed always comes back to you. Go and see Old Hal before you head on."],
		["I was watching TV, and the news said the footbridge on the Coastal Path is open again! The builder's looking for whoever mended it."]],
	"flute": [["I was watching TV, and the news said Bellerive's at the far end of the Coastal Path. Your uncle Rafe's house is the one with the golden flute sign over the door."],
		["Picnicker Mae called me. Mae saw you pass every lesson on the Coastal Path!", "Mae wanted you to know that if you ever get lost in Bellerive, Neighbor Nell by the west entrance knows where everyone lives."],
		["Grandma wants you to know that your father's flute is waiting with Uncle Rafe in Bellerive. She says Rafe was always the patient one. Mostly."]],
	"rafe": [["Grandma wants you to know: finish Rafe's lesson. Play Weaken on a wild beast, then beat it. Sometimes they leave an egg behind."],
		["Neighbor Nell called me! Nell saw you go into Rafe's house.", "Nell wanted you to know that if you ever need to brush up on a song, you can practise it on the Flute page of your Start book."],
		["I was watching TV, and the news said wild beasts are out on the roads again now trainer season's here.", "Creep up on one from behind and you'll catch it napping!"]],
	"arena": [["I was watching TV, and the news said Bellerive's arena gives every new trainer lessons before they can face Tide Captain Marina.", "Coach Rory and Coach Ondine are just inside the door."],
		["Uncle Rafe called me. He said he heard you play Weaken like you were born to it!", "He wanted you to know that if you ever want more eggs, there's a park full of wild beasts on the way to the arena."],
		["Grandma wants you to know that air is weak to fire, fire to water, water to earth, and earth to air. She's written it on a tea towel for you."]],
	"marina": [["I was watching TV, and the news said Tide Captain Marina's beasts are water beasts, and water is weak to earth. Put an earth beast on the side facing her!"],
		["Uncle Rafe called me. He said that little Codex of yours never stops talking!", "He wanted you to know that if you ever need to protect yourself, keep the middle beast of the side facing the foe standing. If it falls, the other trainer can hit you."],
		["Grandma wants you to know that Marina's beasts are tougher than anything on the Coastal Path.", "Win some battles in Bellerive's park first, and take plenty of potions."]],
	"ferry": [["I was watching TV, and the news said Captain Gull's riverboat sails from Bellerive's steamboat pier to the Isle of Tides. Show him your Wave Crest."],
		["Tide Captain Marina called me! She said she saw you win her Wave Crest.", "She wanted you to know that if you ever need to get somewhere quickly, the great bird on Bellerive's Sky Tower flies you to any town you've visited."],
		["Grandma wants you to know that the two villages on the Isle of Tides are squabbling. Hear both sides before you pick one."]],
	"chiefs": [["Grandma wants you to know that a feud always has two sides. Chief Marlo's in Shellhaven and Chief Coralie's in Kelpwick, along the Isle Trail."],
		["I was watching TV, and the news said thorny brambles have grown across the Isle Trail. A fire beast can burn them, or an air beast can slice them down."],
		["Captain Gull called me. He said he saw you sail over without turning green once!", "He wanted you to know that if you ever take up fishing, you can buy Wriggly Worms on the islands. They bring the bigger water beasts."]],
	"warden": [["I was watching TV, and the news said Kelpwick has sealed off the Temple of Tides because tourists keep pocketing bits of it. Shameful!"],
		["Grandma wants you to know that Reef Warden Nerissa's beasts are water beasts, and water is weak to earth."],
		["Chief Coralie called me. Coralie saw you listen to both sides, like a proper grown-up.", "Coralie wanted you to know that the great hut has a machine to restore your beasts, so heal up before you face Nerissa."]],
	"temple": [["I was watching TV, and the news said Kelpwick has opened the reef path at last. The Temple of Tides is out across the reef."],
		["Grandma wants you to know that a temple's guardian can't be beaten, only captured.", "The stones inside teach you its song: wear the guardian down, then play it."],
		["Chief Coralie called me! Coralie heard you beat Nerissa fair and square.", "Coralie wanted you to know that if you ever want more beasts, wild ones sometimes leave an egg behind after a battle. Any Beast Center can hatch it."]],
	"desert": [["I was watching TV, and the news said the sandstorms on the Dune Road have died down. It runs north from Bellerive to Dustwell Oasis."],
		["Grandma wants you to know that there's a cliff on the Dune Road with a rope ladder coiled at the top. A beast with wings can fly up and drop it down for you.",
			"If the rope bridge on Mesa Trail is still out, take the switchbacks around the canyon. The bridgeman works on the far bank."],
		["Uncle Rafe called me. He said he heard you captured the guardian of the Temple of Tides!", "He wanted you to know that if you ever need help in a tough battle, play the temple's song and the guardian will come. It costs a shield point."]],
	"bandits": [["I was watching TV, and the news said the Jackal gang is holed up in a hideout in the Scaraba Desert. The captain of the watch is asking for help."],
		["Captain Dalton in Scaraba called me. He saw you walk through the gate like a real hero,", "and wanted you to know that if you ever need potions for the Jackals, Scaraba's apothecary has plenty."],
		["Grandma wants you to know that bandits fight dirty. Heal your beasts before you go into that hideout, and bring your strongest team."]],
	"winds": [["I was watching TV, and the news said the Scaraba Desert is safe to cross now the Jackals are gone. Valkoog, the old air temple, stands out in those dunes."],
		["Grandma wants you to know that air beasts are weak to fire. Take a fire beast into Valkoog."],
		["Captain Dalton in Scaraba called me! He saw you send the Jackals packing,", "and wanted you to know that if you ever want more beasts in your ring, every arena crest you win opens another slot."]],
	"north_gate": [["I was watching TV, and the news said the soldiers at Scaraba's north gate only let through trainers who've beaten Windcaller Sable."],
		["Grandma wants you to know that Sable's air beasts are weak to fire. Heal up before you challenge her."]],
	"mine": [["I was watching TV, and the news said the Mine Road out of Copperpick is closed to anyone without a Miner's Pass.", "Foreman Gorran signs them, but only for trainers who beat him in his arena."],
		["Grandma wants you to know that Foreman Gorran brings earth and fire beasts. Air beats earth and water beats fire, so take a bit of both."],
		["Uncle Rafe called me. He said he heard you captured the guardian of Valkoog!", "He wanted you to know that if you ever want new songs, flute trainers will teach you theirs: beat them, then play the song back without a single mistake."]],
	"gearhart": [["I was watching TV, and the news said trainers have been going missing, and folk in Cogsworth blame the robots at Gearheart Tower."],
		["Grandma wants you to know that in Gearheart Tower, the stairs only open once every robot sentry on that floor is beaten."],
		["Foreman Gorran called me. He said he saw you win your Miner's Pass fair and square!", "He wanted you to know that if you ever need a stronger beast, Kennel Keeper Pip's barns out on the roads have beasts other trainers left behind, waiting for a home."]],
	"rescue": [["I was watching TV, and the news said Gearheart's been beaten! But the missing trainers are still locked in his freight cages."],
		["Grandma wants you to know that the Freight Lock Control is on the top floor of Gearheart's tower. His command seal opens the cages."],
		["A lady from Cogsworth called me. She said she saw you beat Gearheart!", "She wanted you to know that if you ever need more shield points, Volt at Sparkwire Electronics in Bellerive sells them for crystal shards."]],
	"flame": [["I was watching TV, and the news said the Caldera Road's open now Gearheart's beaten. There's a stream of lava across it, but a water beast can cool it."],
		["Grandma wants you to know that fire beasts are weak to water. Take a water beast into the Temple of Flame."],
		["One of the trainers you freed called me! They saw you open the freight cages.", "They wanted you to know that if you ever need MP back in a hurry, apothecaries sell Spirit Drops, and cafés make Mint Tea."]],
	"jungle": [["I was watching TV, and the news said Vinehollow, over the Summit Pass, sells the finest gear in the land. And their shaman's looking for a capable trainer."],
		["Grandma wants you to know that on the Summit Pass, the ice blocks slide until they hit something. Think before you push!"],
		["A hiker on the Caldera Road called me. He said he saw you come out of the Temple of Flame with its guardian!", "He wanted you to know that once you have an air beast of Lv 40, you can fly from anywhere outdoors. Just pick a town on the Map in your Start book."]],
	"relics": [["Grandma wants you to know that the Sun Relic is hidden in Vinehollow itself, the Moon Relic is on the Summit Pass, and the Earth Relic is on the Jungle Trail."],
		["I was watching TV, and the news said the ritual in Vinehollow needs all three relics on the old shrine. Then something big is meant to happen!"],
		["Shaman Ayo called me. She said she saw you take on her quest without blinking.", "She wanted you to know that if you ever lose track, she'll tell you which relics are still out there."]],
	"roots": [["I was watching TV, and the news said a temple rose right out of the ground on the Jungle Trail! It was on the evening news."],
		["Grandma wants you to know that earth beasts are weak to air. Take an air beast into the Temple of Roots."],
		["Shaman Ayo called me! She said she saw you finish the ritual.", "She wanted you to know that if you ever need a beast to grow past its level limit, merge two final-form beasts at their limit on a Beast Center's altar."]],
	"gravenmoor": [["I was watching TV, and the news said a fog bank has rolled over the Moor Road. An air beast can blow it away."],
		["Grandma wants you to know that ghosts have no weakness. Old Mort the gravedigger in Gravenmoor knows a song that soothes them."],
		["A lady in Riverbend called me. She said she saw you come out of the Temple of Roots with its guardian!", "She wanted you to know that if you ever face Commander Nyx, bring strong, merged beasts."]],
	"vexmora": [["I was watching TV, and the news said Commander Nyx has fallen! General Vexmora's hiding in the crypt beneath the cathedral."],
		["Grandma wants you to know that the crypt has a guardian too, a ghost called Nocthrax. The crypt's stones teach its song, just like the temples."],
		["Old Mort called me. Mort saw you beat Commander Nyx!", "Mort wanted you to know that if you ever beat a ghost, it may leave a Shadow Egg, and Nurse Clover can hatch it."]],
	"done": [["I was watching TV, and you were on the news! The whole land's talking about you, sweetie."],
		["Grandma wants you to know she's knitting you a sweater with your face on it. Act surprised."],
		["The receptionist at Bellerive's arena called me. She said she saw you on the news!", "She wanted you to know that if you ever want a challenge, every arena's ladder has twelve ranks of trainers to beat."]],
}

## Where your next battles are, by Story.next_goal(), for what Mom makes of your beasts' levels when there are no wild
## beasts where you are (phone.gd level_advice): a road (WorldDB.ROUTES), an arena master (WorldDB.ARENAS, by town) or
## a room with wild beasts (InteriorMaps.ROOMS). Nothing before the flute: the Coastal Path has only its teachers.
const MOM_AHEAD := {
	"demo_freeplay": "route3", "well_lock": "well_main", "well": "well_main", "well_planks": "well_main", "well_nub": "well_main", "well_door": "well_main",
	"well_rope": "well_main", "well_crumb": "well_main", "well_ladder": "well_main", "well_velvet": "well_main",
	"well_wizard": "well_main", "water_stone": "well_main", "dale": "well_main",
	"rafe": "route1", "arena": "tidewater", "marina": "tidewater", "ferry": "route2", "chiefs": "route2", "warden": "kelpwick",
	"temple": "reef", "desert": "route3", "bandits": "route4", "grubb": "route5", "twins": "route5", "winds": "valkoog_road", "north_gate": "sundown", "mine": "copperpick",
	"gearhart": "route6", "rescue": "route6", "flame": "route7", "jungle": "route8", "relics": "route9", "roots": "route9",
	"gravenmoor": "route10", "vexmora": "crypt_1",
	"castle_gate": "route4", "castle_sheriff": "route4",
	"castle_dungeon": "route5", "castle_stones": "route5", "castle_temple": "valkoog_road", "castle_dragon": "valkoog_road",
	"castle_pinwheel": "valkoog_road", "castle_wizards": "valkoog_road", "castle_jail": "route5", "castle_tunnels": "route5",
	"castle_square": "route5", "castle_crest": "sundown",
}


static func pick(list: Array, rng: RandomNumberGenerator) -> Variant:
	return list[rng.randi_range(0, list.size() - 1)]


static func fill(lines: Array, player: String) -> Array:
	var out := []
	for l in lines:
		out.append(String(l).replace("{player}", player))
	return out
