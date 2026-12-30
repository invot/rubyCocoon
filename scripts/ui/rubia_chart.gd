extends RefCounted
## The map page loads these with the book, independently of world generation.
## Each transparent cutout's origin is relative to the chart's top left.
const CHART = preload("res://assets/ui/world_map/rubia/chart.png")
const WALKWAY = preload("res://assets/ui/world_map/rubia/walkway.png")
const TRAILS = preload("res://assets/ui/world_map/rubia/trails.png")
const STICKERS := {
	"caccoon": {"origin": Vector2(1, 694), "image": preload("res://assets/ui/world_map/rubia/caccoon.png")},
	"route1": {"origin": Vector2(142, 671), "image": preload("res://assets/ui/world_map/rubia/route1.png")},
	"tidewater": {"origin": Vector2(288, 613), "image": preload("res://assets/ui/world_map/rubia/tidewater.png")},
	"shellhaven": {"origin": Vector2(442, 852), "image": preload("res://assets/ui/world_map/rubia/shellhaven.png")},
	"route2": {"origin": Vector2(607, 866), "image": preload("res://assets/ui/world_map/rubia/route2.png")},
	"kelpwick": {"origin": Vector2(793, 855), "image": preload("res://assets/ui/world_map/rubia/kelpwick.png")},
	"reef": {"origin": Vector2(992, 883), "image": preload("res://assets/ui/world_map/rubia/reef.png")},
	"temple_water": {"origin": Vector2(1089, 832), "image": preload("res://assets/ui/world_map/rubia/temple_water.png")},
	"route3": {"origin": Vector2(263, 551), "image": preload("res://assets/ui/world_map/rubia/route3.png")},
	"dustwell": {"origin": Vector2(47, 466), "image": preload("res://assets/ui/world_map/rubia/dustwell.png")},
	"dustwell_channel": {"origin": Vector2(192, 446), "image": preload("res://assets/ui/world_map/rubia/dustwell_channel.png")},
	"route4": {"origin": Vector2(38, 348), "image": preload("res://assets/ui/world_map/rubia/route4.png")},
	"route5": {"origin": Vector2(44, 310), "image": preload("res://assets/ui/world_map/rubia/route5.png")},
	"sundown": {"origin": Vector2(239, 217), "image": preload("res://assets/ui/world_map/rubia/sundown.png")},
	"valkoog_road": {"origin": Vector2(163, 251), "image": preload("res://assets/ui/world_map/rubia/valkoog_road.png")},
	"valkoog": {"origin": Vector2(31, 241), "image": preload("res://assets/ui/world_map/rubia/valkoog.png")},
	"route5b": {"origin": Vector2(249, 173), "image": preload("res://assets/ui/world_map/rubia/route5b.png")},
	"copperpick": {"origin": Vector2(165, 155), "image": preload("res://assets/ui/world_map/rubia/copperpick.png")},
	"route6": {"origin": Vector2(258, 141), "image": preload("res://assets/ui/world_map/rubia/route6.png")},
	"cogsworth": {"origin": Vector2(528, 196), "image": preload("res://assets/ui/world_map/rubia/cogsworth.png")},
	"route7": {"origin": Vector2(578, 171), "image": preload("res://assets/ui/world_map/rubia/route7.png")},
	"temple_fire": {"origin": Vector2(733, 132), "image": preload("res://assets/ui/world_map/rubia/temple_fire.png")},
	"emberfall": {"origin": Vector2(498, 150), "image": preload("res://assets/ui/world_map/rubia/emberfall.png")},
	"route8": {"origin": Vector2(608, 88), "image": preload("res://assets/ui/world_map/rubia/route8.png")},
	"vinehollow": {"origin": Vector2(1041, 87), "image": preload("res://assets/ui/world_map/rubia/vinehollow.png")},
	"route9": {"origin": Vector2(1001, 193), "image": preload("res://assets/ui/world_map/rubia/route9.png")},
	"temple_earth": {"origin": Vector2(1091, 227), "image": preload("res://assets/ui/world_map/rubia/temple_earth.png")},
	"riverbend": {"origin": Vector2(859, 353), "image": preload("res://assets/ui/world_map/rubia/riverbend.png")},
	"route10": {"origin": Vector2(1021, 375), "image": preload("res://assets/ui/world_map/rubia/route10.png")},
	"gravenmoor": {"origin": Vector2(1189, 305), "image": preload("res://assets/ui/world_map/rubia/gravenmoor.png")},
	"mount_cinder": {"origin": Vector2(338, 42), "image": preload("res://assets/ui/world_map/rubia/mount_cinder.png")},
	"isle_of_tides": {"origin": Vector2(369, 819), "image": preload("res://assets/ui/world_map/rubia/isle_of_tides.png")},
	"river": {"origin": Vector2(822, 191), "image": preload("res://assets/ui/world_map/rubia/river.png")},
}
const FEATURES := {"river": "River", "mount_cinder": "Mount Cinder", "isle_of_tides": "Isle of Tides"}
const TEMPLES := {"valkoog": "air", "temple_water": "water", "temple_fire": "fire", "temple_earth": "earth"}

## Settlements use the same descriptions as the rest of the game (WorldDB.TOWNS).
const NOTES := {
	"route1": "Scout Bram watches the road out of the Cove. Trainers along the coast teach new travelers how to battle.",
	"route2": "This trail crosses the island between the two villages. Thorny brambles grow over the path.",
	"reef": "The reef lies off Kelpwick's eastern shore. Its shallows lead to the Temple of Tides.",
	"route3": "The road climbs out of Bellerive into the desert. Look for the rope ladder at the top of the cliff.",
	"dustwell_channel": "North of the oasis, Captain Reed's riverboat crosses the lake to the foot of Mesa Trail.",
	"route4": "From the far shore of Dustwell's lake, the path winds north between the mesas and into open sand.",
	"route5": "Palm pools and the Dune Supply Stop offer a break on the long crossing to Scaraba's south gate.",
	"valkoog_road": "Leave Scaraba to the west and follow the dunes to the staircase at the foot of the pyramid.",
	"route5b": "Sand gives way to grass beyond Scaraba's north gate. Crayon statues stand in the narrow pass.",
	"route6": "The mine checkpoint stands between Copperpick and the city. Ask Foreman Gorran about a Miner's Pass.",
	"route7": "Beyond the steam gate, a lava flow cuts across the road to Emberfall. The Temple of Flame stands along this road.",
	"route8": "A frozen pond interrupts the mountain crossing. Ice blocks slide until something stops them.",
	"route9": "The Jungle Warden guards the crossing between the treetop village and the river. The Temple of Roots lies nearby.",
	"route10": "Fog rolls across the road beyond Riverbend. Watch for a Legion sentinel on the way to Gravenmoor.",
	"temple_water": "Beyond Kelpwick's reef, water pours through the temple halls. The singing stones lie deep inside.",
	"valkoog": "Gusts sweep the stair halls of this desert pyramid. Listen to the pillars in the great hall.",
	"temple_fire": "The volcano's shrine stands on the climb to Emberfall. Its singing stones hold the guardian's tune.",
	"temple_earth": "A hidden sanctuary on the Jungle Trail. The shaman in Vinehollow knows the ritual that reveals it.",
	"mount_cinder": "Smoke rises above Emberfall's hot springs. Caldera Road climbs the volcano's slopes from Cogsworth.",
	"isle_of_tides": "Take the ferry from Bellerive to Shellhaven. Isle Trail leads across the island to Kelpwick and the reef.",
	"river": "The river winds out of the jungle, under Riverbend's bridge and into the bay. Moor Road heads east from the crossing.",
}
