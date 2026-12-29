extends RefCounted
## The new beasts' models (assets/beasts/<form>.res, tools/import/import_new_beasts.gd) as beast_rig.gd builds them: what
## each one holds, how a merge of two is put together from their parts, and how a look (beast_looks.gd) sets the toon
## shader's colours.
## A merge: one parent gives the frame (the body, and every part the other doesn't give), the other some of its parts
## (head, arms, wings, tail, legs), each set where the frame's own was, or where it would grow out of the frame's body.
## The models are many overlapping pieces, their parts labelled by boxes, so for merging each part first takes the
## rest of the pieces it's most of (regions()): a claw its arm, a hoof its leg, a head its jaw.

const Looks = preload("res://scripts/data/beast_looks.gd")
const Races = preload("res://scripts/data/race_db.gd")
const MeshLods = preload("res://scripts/gfx/mesh_lods.gd")
const DIR := "res://assets/beasts/"
const PARTS := Looks.PARTS
## the parts a merge can take from the parent that doesn't give the frame
const GROUPS := {"head": ["head"], "arms": ["arm_l", "arm_r"], "wings": ["wing_l", "wing_r"], "tail": ["tail"],
	"legs": ["leg_fl", "leg_fr", "leg_bl", "leg_br"]}
## a part takes the rest of each piece of the model it's at least this much of (but not the piece the body's middle
## is in), and gives up its vertices on one it's less of, unless that's where most of it is
const GROW := 0.2
## how far above its top (as labelled) a leg grows, and how near the body a part that grew touches it
const LEG_GROW := 0.06
const TOUCH := 0.03
## how far into the frame's body a part given it is set (but legs), and how deep in its body a part's joint can be
## (attach())
const SINK := 0.03
const DEEP := 0.1
## what the labels still get wrong for merging, per form: "slight": groups too slight to give, or to swap for (the
## owl's head is only its ear tufts, its face being on its body; the cactus's legs are nubs under it; the dino's tail
## is only the tip of the one its body ends in); "move": [part, from, lo, hi]: the
## vertices of part `from` in that box are `part`'s (the beetle's beak is its head's, its hands are labelled feet
## and so is the ridge down its back; the crab's front legs are labelled back legs);
## "join": [part, lo, hi]: the pieces in that box are `part`'s (the dino's hands, labelled feet; the crab's legs'
## upper joints)
const FIX := {
	"dino_3": {"slight": ["tail"], "join": [["arm_l", Vector3(0.12, 0.1, -0.36), Vector3(0.4, 0.45, -0.1)],
		["arm_r", Vector3(0.12, 0.1, 0.1), Vector3(0.4, 0.45, 0.36)]]},
	"owl_3": {"slight": ["head"]},
	"cactus_3": {"slight": ["legs"]},
	"beetle_3": {"move": [["head", "body", Vector3(0.15, 0.5, -0.12), Vector3(0.4, 0.7, 0.12)],
		["arm_l", "leg_fl", Vector3(0.1, 0.1, -0.3), Vector3(0.3, 0.32, -0.1)],
		["arm_r", "leg_fr", Vector3(0.1, 0.1, 0.1), Vector3(0.3, 0.32, 0.3)],
		["body", "leg_fl", Vector3(-0.4, 0.0, -0.02), Vector3(-0.07, 0.7, 0.02)],
		["body", "leg_fr", Vector3(-0.4, 0.0, -0.02), Vector3(-0.07, 0.7, 0.02)]]},
	"crab_3": {"move": [["leg_fl", "leg_bl", Vector3(-0.17, -1.0, -1.0), Vector3(1.0, 1.0, 1.0)],
		["leg_fr", "leg_br", Vector3(-0.17, -1.0, -1.0), Vector3(1.0, 1.0, 1.0)]],
		"join": [["leg_fl", Vector3(-0.17, -0.01, -0.4), Vector3(0.05, 0.27, -0.05)],
		["leg_fr", Vector3(-0.17, -0.01, 0.05), Vector3(0.05, 0.27, 0.4)],
		["leg_bl", Vector3(-0.4, -0.01, -0.4), Vector3(-0.17, 0.27, -0.05)],
		["leg_br", Vector3(-0.4, -0.01, 0.05), Vector3(-0.17, 0.27, 0.4)]]},
}

## per form: {form, mesh, arrays, joints, parents, kind, lo, hi} (lo/hi: each part's bounds), and once it's merged,
## regions()
static var _forms := {}
## Appendages always follow fins < arms < wings; longer measured legs win.


## How a merge of a and b is put together: {frame, colours, head/arms/wings/tail/legs: the form each comes from}.
## The parent that isn't the frame gives two of its parts (three now and then; one if it has no more), bigger ones
## and ones the frame lacks likelier: a head only onto a frame with a head of its own (a face drawn on the body stays
## the body's), legs only onto legs. Which parent gives the frame turns round when that lets the other give more (or
## bigger); and the other mostly gives the colours too when it gives only one part. Everything in it is a String, so it keeps
## as it is (in a merged beast's genes).
static func merge_recipe(a: String, b: String, seed_n: int) -> Dictionary:
	a = Races.canonical_form(a)
	b = Races.canonical_form(b)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var frame := a if rng.randf() < 0.5 else b
	var other := b if frame == a else a
	var can := givable(info(other), info(frame))
	var back := givable(info(frame), info(other))
	if can.size() < mini(2, back.size()) or (can.size() == back.size() and weight(can) < 0.6 * weight(back)):
		var was := frame
		frame = other
		other = was
		can = back
	var want := mini(can.size(), 2 + (1 if rng.randf() < 0.35 else 0))
	var r := {"frame": frame, "colours": other if rng.randf() < (0.5 if want > 1 else 0.75) else frame}
	for i in want:
		var x := rng.randf() * weight(can)
		var pick: String = can.keys()[can.size() - 1]
		for g in can:
			x -= float(can[g])
			if x <= 0.0:
				pick = g
				break
		r[pick] = other
		can.erase(pick)
	inherit_limbs(r, info(frame), info(other))
	return r

## Side fins, arms and wings occupy one inherited appendage slot. The more capable
## pair always wins, independently of the randomly selected head, tail and colours.
## Empty donor strings explicitly remove inferior appendages from the frame.
static func inherit_limbs(recipe: Dictionary, fi: Dictionary, di: Dictionary) -> void:
	var fr := appendage_rank(fi)
	var dr := appendage_rank(di)
	var winner := di if dr > fr else fi
	var rank := maxi(fr, dr)
	if rank > 0:
		recipe["appendage"] = ["", "fins", "arms", "wings"][rank]
		recipe["locomotion"] = "fly" if rank == 3 else ("swim" if rank == 1 else "ground")
		recipe["arms"] = String(winner["form"]) if rank < 3 else ""
		recipe["wings"] = String(winner["form"]) if rank == 3 else ""
	# Keep the longer measured legs. They retain their proportions; pieces() lifts
	# the receiving torso instead of shortening the inherited legs to its old hips.
	if has_group(fi, "legs") and has_group(di, "legs"):
		if leg_length(di) * body_scale(fi, di) > leg_length(fi) + 0.001:
			recipe["legs"] = String(di["form"])
		else:
			recipe.erase("legs")

static func appendage_rank(fi: Dictionary) -> int:
	if has_group(fi, "wings"):
		return 3
	if has_group(fi, "arms"):
		return 1 if String(fi.get("appendage", "arms")) == "fins" else 2
	return 0

static func body_scale(fi: Dictionary, di: Dictionary) -> float:
	return clampf(sqrt(size(fi, "body") / maxf(size(di, "body"), 0.05)), 0.6, 1.6)

static func leg_length(fi: Dictionary) -> float:
	regions(fi)
	var length := 0.0
	for p in GROUPS["legs"]:
		if fi["clo"].has(p):
			length = maxf(length, (fi["cj"][p] as Vector3).y - (fi["clo"][p] as Vector3).y)
	return length

static func leg_lift(fi: Dictionary, di: Dictionary) -> float:
	var lift := 0.0
	var s := body_scale(fi, di)
	for p in GROUPS["legs"]:
		if not fi["clo"].has(p):
			continue
		var src := leg_from(p, di)
		if src != "":
			var reach := ((di["cj"][src] as Vector3).y - (di["clo"][src] as Vector3).y) * s
			lift = maxf(lift, reach - (fi["cj"][p] as Vector3).y)
	return lift

## Reapply the current limb rules to saved recipes while retaining their chosen
## head, tail and colours. Referenced forms include the colour donor, so an older
## random recipe cannot silently discard that parent's superior limbs.
static func normalize_recipe(recipe: Dictionary) -> Dictionary:
	var out := recipe.duplicate(true)
	var frame := Races.canonical_form(String(out.get("frame", "")))
	if frame == "":
		return out
	out["frame"] = frame
	var fi := info(frame)
	if not bool(fi.get("authored_materials", false)):
		return out
	var donors := [frame]
	for group in ["colours", "head", "arms", "wings", "tail", "legs"]:
		var form := Races.canonical_form(String(out.get(group, "")))
		if out.has(group):
			out[group] = form
		if form != "" and not form in donors:
			donors.append(form)
	if donors.size() == 1:
		return out # An ordinary form keeps all of its authored anatomy.
	var winner := fi
	var rank := appendage_rank(fi)
	# Retain a selected equal-rank appendage donor where the older recipe had one.
	for group in ["arms", "wings"]:
		var form := String(out.get(group, ""))
		if form != "":
			var di := info(form)
			var candidate := appendage_rank(di)
			if candidate >= rank and has_group(di, group):
				winner = di
				rank = candidate
	var leg_winner := fi
	var longest := leg_length(fi)
	for donor in donors:
		var di := info(donor)
		var candidate := appendage_rank(di)
		if candidate > rank:
			winner = di
			rank = candidate
		var length := leg_length(di) * body_scale(fi, di)
		if length > longest + 0.001:
			leg_winner = di
			longest = length
	inherit_limbs(out, fi, winner)
	if rank > 0:
		out["arms"] = String(winner["form"]) if rank < 3 else ""
		out["wings"] = String(winner["form"]) if rank == 3 else ""
	if has_group(fi, "legs") and leg_winner["form"] != frame:
		out["legs"] = leg_winner["form"]
	else:
		out.erase("legs")
	return out


## How much a givable() gives, all told.
static func weight(can: Dictionary) -> float:
	var sum := 0.0
	for g in can:
		sum += float(can[g])
	return sum


## Randomly inherited head/tail groups, weighted by their size against the donor's
## body. Appendages and legs follow inherit_limbs() separately.
static func givable(di: Dictionary, fi: Dictionary) -> Dictionary:
	var out := {}
	var slight_d: Array = FIX.get(di["form"], {}).get("slight", [])
	var slight_f: Array = FIX.get(fi["form"], {}).get("slight", [])
	for g in GROUPS:
		if g in ["arms", "wings", "legs"]:
			continue # These slots follow inherit_limbs(), never a random downgrade.
		if not has_group(di, g) or g in slight_d:
			continue
		var lacks: bool = not has_group(fi, g) or g in slight_f
		if lacks and g == "head":
			continue
		var big := 0.0
		for p in GROUPS[g]:
			big = maxf(big, size(di, p))
		out[g] = clampf(big / maxf(size(di, "body"), 0.05), 0.2, 1.2) * (1.5 if lacks else 1.0)
	return out


## Whether the donor's legs, stretched to the frame's (leg_stretch()), keep about their shape, and are no more than
## half as thin as the frame's (or they'd look like stilts).
static func legs_fit(fi: Dictionary, di: Dictionary) -> bool:
	var s := clampf(sqrt(size(fi, "body") / maxf(size(di, "body"), 0.05)), 0.6, 1.6)
	for p in GROUPS["legs"]:
		if fi["clo"].has(p):
			var src := leg_from(p, di)
			if src == "":
				return false
			var sy := leg_stretch(p, src, fi, di)
			if sy < 0.5 or sy > 2.0 or girth(di, src) * clampf(s, sy * 0.8, sy * 1.25) < 0.5 * girth(fi, p):
				return false
	return true


## Whether a form stands on its arms (by regions()): they reach the ground, and neither its body nor a leg does.
static func on_arms(fi: Dictionary) -> bool:
	var arms := false
	for p in fi["clo"]:
		var low: float = (fi["clo"][p] as Vector3).y
		if p.begins_with("arm_"):
			arms = arms or low < 0.03
		elif (p == "body" or p.begins_with("leg_")) and low < 0.03:
			return false
	return arms


## How thick a part is (by regions()): its larger measure across.
static func girth(fi: Dictionary, p: String) -> float:
	var e: Vector3 = fi["chi"][p] - fi["clo"][p]
	return maxf(e.x, e.z)


static func has_group(fi: Dictionary, g: String) -> bool:
	regions(fi)
	for p in GROUPS[g]:
		if fi["clo"].has(p):
			return true
	return false


static func info(f: String) -> Dictionary:
	f = Races.canonical_form(f)
	if _forms.has(f):
		return _forms[f]
	var original: ArrayMesh = load(DIR + f + ".res")
	var arrays := original.surface_get_arrays(0)
	var authored := bool(original.get_meta("authored_materials", false))
	var mesh := original if authored else preload("res://scripts/gfx/beast_eye_mesh.gd").attach(original, f, Looks.look(f).get("eyes", []))
	# (a beast far off draws a fraction of its 14,000 triangles; a form is read once, about 8 ms)
	mesh = MeshLods.of(mesh)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var lo := {}
	var hi := {}
	for i in verts.size():
		var p: String = PARTS[clampi(roundi(cols[i].r * 15.0), 0, PARTS.size() - 1)]
		if not lo.has(p):
			lo[p] = verts[i]
			hi[p] = verts[i]
		else:
			lo[p] = (lo[p] as Vector3).min(verts[i])
			hi[p] = (hi[p] as Vector3).max(verts[i])
	var d := {"form": f, "mesh": mesh, "arrays": arrays, "joints": original.get_meta("joints", {}),
		"parents": original.get_meta("parents", {}), "kind": String(original.get_meta("body", "quad")), "lo": lo, "hi": hi,
		"authored_materials": authored, "appendage": String(original.get_meta("appendage", "arms")),
		"locomotion": String(original.get_meta("locomotion", "ground"))}
	_forms[f] = d
	return d


## Each vertex's part for merging, in fi: "cut" (by the bone it's fixed to, so horns and eyes go with the part
## they're on), each part's bounds by it ("clo", "chi") and where it joins the body ("cj": its joint, or for a part
## that grew, the middle of where it touches the body).
## A part grows to the rest of each piece of the model it's at least GROW of, as the bat's wing tips to the arms they
## end, unless that's the body's middle piece (its middle in the piece's bounds); a piece two parts share goes
## vertex by vertex to the nearer. A leg grows only a little above its top (LEG_GROW), so it keeps its length: a
## haunch stays the body's.
static func regions(fi: Dictionary) -> void:
	if fi.has("cut"):
		return
	if bool(fi.get("authored_materials", false)):
		# Authored modules already have exact labels. Geometric overlap must not
		# turn fins, crystal tips or wing feathers back into a neighbouring part.
		var colours: PackedColorArray = fi["arrays"][Mesh.ARRAY_COLOR]
		var labels := PackedInt32Array()
		labels.resize(colours.size())
		for i in labels.size():
			labels[i] = clampi(roundi(colours[i].r * 15.0), 0, PARTS.size() - 1)
		fi["cut"] = labels
		fi["clo"] = fi["lo"].duplicate()
		fi["chi"] = fi["hi"].duplicate()
		fi["cj"] = joints(fi)
		return
	var arrays: Array = fi["arrays"]
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var n := verts.size()
	var lab := PackedInt32Array()
	lab.resize(n)
	var root := PackedInt32Array()
	root.resize(n)
	var blo := Vector3(INF, INF, INF)
	var bhi := -blo
	for i in n:
		lab[i] = bones[i * 4]
		root[i] = i
		if lab[i] == 0:
			blo = blo.min(verts[i])
			bhi = bhi.max(verts[i])
	var mid := (blo + bhi) / 2.0
	var fix: Dictionary = FIX.get(fi["form"], {})
	for fx in fix.get("move", []):
		var to := PARTS.find(fx[0])
		var from := PARTS.find(fx[1])
		for i in n:
			if lab[i] == from and verts[i].clamp(fx[2], fx[3]) == verts[i]:
				lab[i] = to
	# the pieces: vertices joined by triangles
	for t in range(0, idx.size(), 3):
		var top := []
		for k in 3:
			var a := idx[t + k]
			while root[a] != a:
				root[a] = root[root[a]]
				a = root[a]
			top.append(a)
		root[top[1]] = top[0]
		root[top[2]] = top[0]
	var piece := {}
	var cells := {}
	for i in n:
		var a := i
		while root[a] != a:
			a = root[a]
		root[i] = a
		if not piece.has(a):
			piece[a] = []
		piece[a].append(i)
		var c := Vector3i((verts[i] / TOUCH).floor())
		if not cells.has(c):
			cells[c] = []
		cells[c].append(i)
	# a piece in a box of "join" is that part's
	for fx in fix.get("join", []):
		for key in piece:
			var vs: Array = piece[key]
			var inside := true
			for i in vs:
				inside = inside and verts[i].clamp(fx[1], fx[2]) == verts[i]
			if inside:
				for i in vs:
					lab[i] = PARTS.find(fx[0])
	# each leg's top as labelled, and its joint: the middle of its top quarter (the models' own joints are where the
	# animation wants them, which for a leg can be anywhere along it)
	var leg_lo := {}
	var leg_hi := {}
	for i in n:
		if PARTS[lab[i]].begins_with("leg_"):
			leg_lo[lab[i]] = minf(leg_lo.get(lab[i], INF), verts[i].y)
			leg_hi[lab[i]] = maxf(leg_hi.get(lab[i], -INF), verts[i].y)
	var leg_at := {}
	var leg_n := {}
	for i in n:
		if leg_lo.has(lab[i]) and verts[i].y >= lerpf(leg_lo[lab[i]], leg_hi[lab[i]], 0.75):
			leg_at[lab[i]] = leg_at.get(lab[i], Vector3.ZERO) + verts[i]
			leg_n[lab[i]] = leg_n.get(lab[i], 0) + 1
	for k in leg_at:
		leg_at[k] = leg_at[k] / float(leg_n[k])
		leg_at[k].y = lerpf(leg_lo[k], leg_hi[k], 0.75)
	var total := {}
	for i in n:
		total[lab[i]] = total.get(lab[i], 0) + 1
	var cut := lab.duplicate()
	for key in piece:
		var vs: Array = piece[key]
		var count := {}
		var plo: Vector3 = verts[vs[0]]
		var phi := plo
		for i in vs:
			count[lab[i]] = count.get(lab[i], 0) + 1
			plo = plo.min(verts[i])
			phi = phi.max(verts[i])
		# a part's few vertices on a piece that's mostly another's (and that's not where most of the part is) are
		# that one's, and a leg's on the body's middle piece (the top of a thigh, in its hips) are the body's
		var most: int = count.keys()[0]
		for k in count:
			if count[k] > count[most]:
				most = k
		var middle := mid.clamp(plo, phi) == mid
		for i in vs:
			if count[lab[i]] < GROW * vs.size() and count[lab[i]] < 0.5 * total[lab[i]]:
				cut[i] = most
			elif middle and PARTS[lab[i]].begins_with("leg_") and count[lab[i]] < 0.5 * total[lab[i]]:
				cut[i] = 0
		if not count.has(0) or middle:
			continue
		var grow := []
		for k in count:
			if k != 0 and count[k] >= GROW * vs.size():
				grow.append(k)
		if grow.is_empty():
			continue
		for i in vs:
			if cut[i] != 0:
				continue
			var best: int = grow[0]
			if grow.size() > 1:
				var near := INF
				for j in vs:
					if lab[j] in grow and verts[i].distance_squared_to(verts[j]) < near:
						near = verts[i].distance_squared_to(verts[j])
						best = lab[j]
			if leg_hi.has(best) and verts[i].y > float(leg_hi[best]) + LEG_GROW:
				continue
			cut[i] = best
	# and a small piece of only body that touches a part but no other piece of the body (teeth in a claw, a fist on an
	# arm)
	for key in piece:
		var vs: Array = piece[key]
		if vs.size() > 0.1 * n:
			continue
		var touch := {}
		for i in vs:
			if cut[i] != 0:
				touch[-1] = true
				break
			var c := Vector3i((verts[i] / TOUCH).floor())
			for dx in [-1, 0, 1]:
				for dy in [-1, 0, 1]:
					for dz in [-1, 0, 1]:
						for j in cells.get(c + Vector3i(dx, dy, dz), []):
							if root[j] != key and verts[i].distance_to(verts[j]) < TOUCH:
								touch[cut[j]] = true
		if touch.size() == 1 and not touch.has(0) and not touch.has(-1):
			for i in vs:
				cut[i] = touch.keys()[0]
	# and a bit of a part on a piece of its own, away from the rest of it (a sliver of a seam), is what it touches
	var count := {}
	for i in n:
		count[cut[i]] = count.get(cut[i], 0) + 1
	for key in piece:
		var vs: Array = piece[key]
		var k: int = cut[vs[0]]
		if k == 0 or vs.size() >= 0.1 * count[k]:
			continue
		var touch := {}
		for i in vs:
			if cut[i] != k:
				touch.clear()
				touch[k] = 1
				break
			var c := Vector3i((verts[i] / TOUCH).floor())
			for dx in [-1, 0, 1]:
				for dy in [-1, 0, 1]:
					for dz in [-1, 0, 1]:
						for j in cells.get(c + Vector3i(dx, dy, dz), []):
							if root[j] != key and verts[i].distance_to(verts[j]) < TOUCH:
								touch[cut[j]] = touch.get(cut[j], 0) + 1
		if touch.has(k):
			continue
		var best := 0
		for q in touch:
			if touch[q] > touch.get(best, 0):
				best = q
		for i in vs:
			cut[i] = best
	var clo := {}
	var chi := {}
	var sum := {}
	var grown := {}
	for i in n:
		var p: String = PARTS[cut[i]]
		if not clo.has(p):
			clo[p] = verts[i]
			chi[p] = verts[i]
		clo[p] = (clo[p] as Vector3).min(verts[i])
		chi[p] = (chi[p] as Vector3).max(verts[i])
		sum[p] = sum.get(p, 0) + 1
		if cut[i] != bones[i * 4]:
			grown[p] = grown.get(p, 0) + 1
	# where the parts that grew touch what's left of the body: vertices less than TOUCH from it
	var near_body := {}
	for i in n:
		if cut[i] == 0:
			var c := Vector3i((verts[i] / TOUCH).floor())
			if not near_body.has(c):
				near_body[c] = []
			near_body[c].append(i)
	var cj := {}
	for p in clo:
		if p == "body":
			continue
		var k := PARTS.find(p)
		if leg_at.has(k):
			cj[p] = leg_at[k]
			continue
		if fi["joints"].has(p) and grown.get(p, 0) < 0.1 * float(sum[p]):
			cj[p] = fi["joints"][p]
			continue
		var at := Vector3.ZERO
		var m := 0
		var inner := Vector3.ZERO
		var closest := INF
		for i in n:
			if cut[i] != k:
				continue
			if verts[i].distance_to(mid) < closest:
				closest = verts[i].distance_to(mid)
				inner = verts[i]
			if touches(verts, verts[i], near_body):
				at += verts[i]
				m += 1
		cj[p] = at / float(m) if m >= 3 else inner
	fi["cut"] = cut
	fi["clo"] = clo
	fi["chi"] = chi
	fi["cj"] = cj


## Whether `v` is less than TOUCH from one of the vertices in `cells` (lists of them by their cell of TOUCH).
static func touches(verts: PackedVector3Array, v: Vector3, cells: Dictionary) -> bool:
	var c := Vector3i((v / TOUCH).floor())
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				for j in cells.get(c + Vector3i(dx, dy, dz), []):
					if v.distance_squared_to(verts[j]) < TOUCH * TOUCH:
						return true
	return false


## A part's size (its larger measure) by regions().
static func size(fi: Dictionary, p: String) -> float:
	regions(fi)
	if not fi["clo"].has(p):
		return 0.0
	var e: Vector3 = fi["chi"][p] - fi["clo"][p]
	return maxf(e.x, maxf(e.y, e.z))


## The frame's joints, where each of its parts meets its parent (those it lacks: its body's middle). For a merge,
## pieces() then sets those of the parts it's given.
static func joints(fi: Dictionary) -> Dictionary:
	var blo: Vector3 = fi["lo"].get("body", Vector3.ZERO)
	var bhi: Vector3 = fi["hi"].get("body", Vector3(0.2, 0.5, 0.2))
	var out := {}
	for p in PARTS:
		out[p] = fi["joints"].get(p, (blo + bhi) / 2.0)
	return out


## The meshes a beast (recipe: {frame}, or a merge_recipe()) is built from: [{mesh, face}], face: the form whose
## painted eyes it carries ("" for none: a piece without the face). For a merge it also moves frame_joints (joints())
## of the parts given to where each now joins the frame, so the bones built at them bend those parts there.
static func pieces(recipe: Dictionary, frame_joints: Dictionary) -> Array:
	var frame: String = recipe["frame"]
	var fi := info(frame)
	regions(fi)
	var given := {}
	var removed := {}
	for g in GROUPS:
		if not recipe.has(g) or recipe[g] == frame:
			continue
		var donor := String(recipe[g])
		if donor == "":
			for p in GROUPS[g]:
				removed[p] = true
			continue
		var di := info(donor)
		regions(di)
		for p in GROUPS[g]:
			var src: String = p
			if g == "legs":
				src = leg_from(p, di) if fi["clo"].has(p) else ""
			if di["clo"].has(src):
				given[p] = [donor, src]
	if given.is_empty() and removed.is_empty():
		return [{"mesh": fi["mesh"], "face": frame}]
	var lift := 0.0
	var leg_donor := String(recipe.get("legs", frame))
	if leg_donor != frame and leg_donor != "":
		var di := info(leg_donor)
		regions(di)
		lift = leg_lift(fi, di)
	if lift > 0.0:
		for p in frame_joints:
			frame_joints[p] += Vector3.UP * lift
	var keep := {}
	for p in PARTS:
		if not given.has(p) and not removed.has(p):
			keep[p] = true
	var out := []
	var mesh := cut(fi, keep, {})
	if mesh != null:
		out.append({"mesh": MeshLods.of(lifted_mesh(mesh, lift)), "face": frame if keep.has("head") or not fi["clo"].has("head") else ""})
	var donors := []
	for p in given:
		if not given[p][0] in donors:
			donors.append(given[p][0])
	for donor in donors:
		var di := info(donor)
		var moves := {}
		for p in given:
			if given[p][0] == donor:
				moves[p] = move(p, given[p][1], fi, di, lift)
				frame_joints[p] = moves[p][2]
		mesh = cut(di, {}, moves)
		if mesh != null:
			out.append({"mesh": MeshLods.of(mesh), "face": donor if moves.has("head") else ""})
	return out

static func lifted_mesh(mesh: ArrayMesh, lift: float) -> ArrayMesh:
	if lift <= 0.0:
		return mesh
	var arrays := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in vertices.size():
		vertices[i].y += lift
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var lifted := ArrayMesh.new()
	lifted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	lifted.surface_set_material(0, mesh.surface_get_material(0))
	return lifted

## The donor's leg set at the frame's leg p: the one on the same side, at the same end if it has one.
static func leg_from(p: String, di: Dictionary) -> String:
	if di["clo"].has(p):
		return p
	var o := p.replace("_f", "_b") if p.begins_with("leg_f") else p.replace("_b", "_f")
	return o if di["clo"].has(o) else ""


## Where a part the frame lacks would grow out of its body (by regions()), on its surface: arms from its sides
## at the shoulders, wings from its back, a tail from its rump, a head on top (for a body longer than it's tall:
## arms low at the front, wings on top).
static func socket(fi: Dictionary, p: String) -> Vector3:
	regions(fi)
	var blo: Vector3 = fi["clo"].get("body", Vector3.ZERO)
	var bhi: Vector3 = fi["chi"].get("body", Vector3(0.2, 0.5, 0.2))
	var c := (blo + bhi) / 2.0
	var e := bhi - blo
	var side := -1.0 if p.ends_with("_l") else 1.0
	var upright := e.y > e.x
	var at := c
	var out := Vector3.UP
	match p:
		"head":
			at = Vector3(lerpf(c.x, bhi.x, 0.5), c.y, 0.0)
		"arm_l", "arm_r":
			at = Vector3(lerpf(c.x, bhi.x, 0.3 if upright else 0.55), lerpf(blo.y, bhi.y, 0.62 if upright else 0.45),
				0.0)
			out = Vector3(0.0, 0.0, side)
		"wing_l", "wing_r":
			at = Vector3(c.x if upright else lerpf(c.x, blo.x, 0.15), lerpf(blo.y, bhi.y, 0.75) if upright else c.y,
				side * e.z * 0.25)
			out = Vector3.LEFT if upright else Vector3.UP
		"tail":
			at = Vector3(c.x, lerpf(blo.y, bhi.y, 0.3 if upright else 0.45), 0.0)
			out = Vector3.LEFT
		_:
			return c
	return surface(fi, at, out, maxf(e.x, maxf(e.y, e.z)))


## Where a form's part p joins the outside of its body (by regions()): out from its joint to the body's surface,
## sideways for arms and wings, up for a head, back for a tail (a leg, or a joint outside the body or deeper in it
## than DEEP, where that would be some other bit of it: the joint), so a part set from one form's onto another's sinks
## into the body as deep as it did.
static func attach(fi: Dictionary, p: String) -> Vector3:
	var j: Vector3 = fi["cj"][p]
	if p.begins_with("leg_"):
		return j
	var out := Vector3(0.0, 0.0, -1.0 if p.ends_with("_l") else 1.0)
	if p == "head" or p == "tail":
		out = Vector3.UP if p == "head" else Vector3.LEFT
	var at := surface(fi, j, out, size(fi, "body"))
	return at if (at - j).dot(out) > 0.0 and (at - j).dot(out) < DEEP else j


## A form's body surface (by regions()) out from `at` along `out`: its farthest vertex that way, near that line.
static func surface(fi: Dictionary, at: Vector3, out: Vector3, big: float) -> Vector3:
	var verts: PackedVector3Array = fi["arrays"][Mesh.ARRAY_VERTEX]
	var cut: PackedInt32Array = fi["cut"]
	for r in [0.06, 0.12, 0.25]:
		var far := -INF
		for i in verts.size():
			if cut[i] != 0:
				continue
			var d := verts[i] - at
			var along := d.dot(out)
			if along > far and (d - out * along).length() < r * big:
				far = along
		if far > -INF:
			return at + out * far
	return at


## How the donor's part `src` is set onto the frame's part `p` (where the frame's own joined it, or a socket() on its
## body): [src, from (where it joins the donor: attach()), to, scale]. Limbs, wings and tails keep their size
## against the body halfway (wings new to the frame a little bigger, to be seen, but never much bigger than they
## were), a head a little against the frame's head (but no bigger than its body), on its neck; legs are stretched
## to the frame's (leg_stretch()), their feet on the ground; and nothing else reaches into the ground: it's made
## smaller, then set higher.
static func move(p: String, src: String, fi: Dictionary, di: Dictionary, lift := 0.0) -> Array:
	var from := attach(di, src)
	var to := attach(fi, p) if fi["cj"].has(p) else socket(fi, p)
	to.y += lift
	var s := clampf(sqrt(size(fi, "body") / maxf(size(di, "body"), 0.05)), 0.6, 1.6)
	var low: float = (di["clo"][src] as Vector3).y
	if p == "head":
		var dh := maxf(size(di, "head"), 0.05)
		s = minf(clampf(pow(size(fi, "head") / dh, 0.3), 0.7, 1.4), 0.8 * size(fi, "body") / dh)
		# set on the neck, not hanging from it (a boar's, low in front of its chest)
		from.y = minf(from.y, lerpf(low, (di["chi"][src] as Vector3).y, 0.2))
	elif p.begins_with("wing_"):
		s = minf(s * (1.2 if not fi["clo"].has(p) else 1.0), 1.1)
	elif p.begins_with("leg_"):
		var sy := maxf(s, to.y / maxf(from.y - low, 0.02))
		return [src, from, Vector3(to.x, (from.y - low) * sy, to.z + apart(p, src, di, from.z, to.z, s)),
			Vector3(s, sy, s)]
	# a little into the body, so the seam's hidden
	var mid: Vector3 = (fi["clo"]["body"] + fi["chi"]["body"]) / 2.0 + Vector3.UP * lift
	to = to.move_toward(mid, SINK)
	to.z += apart(p, src, di, from.z, to.z, s)
	var reach := from.y - low
	if reach > 0.01 and to.y - reach * s < 0.01:
		s = maxf((to.y - 0.01) / reach, s * 0.7)
		to.y = maxf(to.y, 0.01 + reach * s)
	return [src, from, to, Vector3(s, s, s)]


## How far to the side to set the donor's part `src` on the frame's part p (at `to`, scaled by `sz` across) so it
## doesn't reach over the middle into its pair (a crab's claws, curled in, on a narrow body): at most a little.
static func apart(p: String, src: String, di: Dictionary, from: float, to: float, sz: float) -> float:
	if not p.ends_with("_l") and not p.ends_with("_r"):
		return 0.0
	var side := -1.0 if p.ends_with("_l") else 1.0
	var inner: float = (di["chi"][src] if side < 0.0 else di["clo"][src]).z
	return clampf(0.02 - side * (to + (inner - from) * sz), 0.0, 0.06) * side


## How much the donor's leg `src` is stretched up and down to be the frame's leg p: from its foot on the ground to
## the frame's joint for it, and at least up into the frame's body over it (hip()).
static func leg_stretch(p: String, src: String, fi: Dictionary, di: Dictionary) -> float:
	var from: Vector3 = di["cj"][src]
	var low: float = (di["clo"][src] as Vector3).y
	var top: float = (di["chi"][src] as Vector3).y
	var to: Vector3 = fi["cj"][p]
	return maxf(to.y / maxf(from.y - low, 0.02), (hip(fi, to) + 0.04) / maxf(top - low, 0.02))


## The underside of the frame's body over its leg's joint `at` (by regions(): its lowest vertex near above it), or
## the joint where the body is lower.
static func hip(fi: Dictionary, at: Vector3) -> float:
	var verts: PackedVector3Array = fi["arrays"][Mesh.ARRAY_VERTEX]
	var cut: PackedInt32Array = fi["cut"]
	for r in [0.04, 0.08, 0.15]:
		var low := INF
		for i in verts.size():
			if cut[i] == 0 and Vector2(verts[i].x - at.x, verts[i].z - at.z).length() < r:
				low = minf(low, verts[i].y)
		if low < INF:
			return maxf(low, at.y)
	return at.y


## The model cut down for a merge (by regions()): the frame keeps the parts in `keep` ({part: true}) as they are;
## a donor gives each in `moves` ({the frame's part: move()}), with the ring of triangles round it where it grew out
## of its own body (so the seam overlaps the frame's rather than gapes), set onto the frame and bent by the frame's
## bone for it, from where it joins (fixed) to a third of its size out (following it).
static func cut(di: Dictionary, keep: Dictionary, moves: Dictionary) -> ArrayMesh:
	var mesh_with_eyes: ArrayMesh = di["mesh"]
	var arrays := mesh_with_eyes.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var src_n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var src_c: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var src_u: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var src_u2: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var src_w: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	# Detect merge regions only on the original sculpt. Each added eye travels with the piece supplying the face.
	var original_labels: PackedInt32Array = di["cut"]
	var lab := original_labels.duplicate()
	lab.resize(verts.size())
	var face_part := PARTS.find("head") if di["clo"].has("head") else PARTS.find("body")
	for i in range(original_labels.size(), lab.size()):
		lab[i] = face_part
	var n := verts.size()
	var nv := PackedVector3Array()
	var nn := PackedVector3Array()
	var nc := PackedColorArray()
	var nu := PackedVector2Array()
	var nu2 := PackedVector2Array()
	var nb := PackedInt32Array()
	var nw := PackedFloat32Array()
	var ni := PackedInt32Array()
	var take := PackedInt32Array()
	take.resize(n)
	if moves.is_empty():
		for i in n:
			take[i] = -1
			if not keep.has(PARTS[lab[i]]):
				continue
			take[i] = nv.size()
			nv.append(verts[i])
			nn.append(src_n[i])
			nc.append(src_c[i])
			nu.append(src_u[i])
			nu2.append(src_u2[i])
			if keep.has(PARTS[bones[i * 4]]):
				for k in 4:
					nb.append(bones[i * 4 + k])
					nw.append(src_w[i * 4 + k])
			else:
				# (kept, though fixed to a part it gives up: now to what that part grew out of)
				nb.append_array([bones[i * 4 + 1], 0, 0, 0])
				nw.append_array([1.0, 0.0, 0.0, 0.0])
		for t in range(0, idx.size(), 3):
			if take[idx[t]] >= 0 and take[idx[t + 1]] >= 0 and take[idx[t + 2]] >= 0:
				ni.append_array([take[idx[t]], take[idx[t + 1]], take[idx[t + 2]]])
	for p in moves:
		var m: Array = moves[p]
		var part := PARTS.find(m[0])
		var from: Vector3 = m[1]
		var to: Vector3 = m[2]
		var sc: Vector3 = m[3]
		var bone := PARTS.find(p)
		var reach := maxf(size(di, m[0]) * 0.3, 0.02)
		take.fill(-1)
		for t in range(0, idx.size(), 3):
			if lab[idx[t]] != part and lab[idx[t + 1]] != part and lab[idx[t + 2]] != part:
				continue
			for k in 3:
				var i := idx[t + k]
				if take[i] < 0:
					take[i] = nv.size()
					var w := smoothstep(0.0, reach, verts[i].distance_to(from)) if lab[i] == part else 0.0
					nv.append(to + (verts[i] - from) * sc)
					nn.append((src_n[i] / sc).normalized())
					nc.append(src_c[i])
					nu.append(src_u[i])
					nu2.append(src_u2[i])
					nb.append_array([bone, 0, 0, 0])
					nw.append_array([w, 1.0 - w, 0.0, 0.0])
				ni.append(take[i])
	if ni.is_empty():
		return null
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = nv
	out[Mesh.ARRAY_NORMAL] = nn
	out[Mesh.ARRAY_COLOR] = nc
	out[Mesh.ARRAY_TEX_UV] = nu
	out[Mesh.ARRAY_TEX_UV2] = nu2
	out[Mesh.ARRAY_BONES] = nb
	out[Mesh.ARRAY_WEIGHTS] = nw
	out[Mesh.ARRAY_INDEX] = ni
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return mesh


## Apply the coat colours and the socket measurements of the form supplying this face.
static func paint(mat: ShaderMaterial, look: Dictionary, eyes: Array, face_stage: int) -> void:
	var col: Dictionary = look.get("col", {})
	var tips: Dictionary = look.get("tip", {})
	var stripes: Dictionary = look.get("stripes", {})
	var bands: Dictionary = look.get("bands", {})
	var belly: Array = look.get("belly", [])
	var body := Color(String(col.get("body", "#c8c8c8")))
	var pc := PackedVector3Array()
	var tc := PackedVector3Array()
	var sc := PackedVector3Array()
	var tf := PackedFloat32Array()
	var tt := PackedFloat32Array()
	var ts := PackedFloat32Array()
	var sn := PackedFloat32Array()
	var bn := PackedFloat32Array()
	var bo := PackedFloat32Array()
	for p in PARTS:
		var g: String = Looks.GROUP[p]
		var c := Color(String(col[g])) if col.has(g) else body
		pc.append(lin(c))
		var tip: Array = tips.get(g, [])
		tc.append(lin(Color(String(tip[0]))) if not tip.is_empty() else lin(c))
		tf.append(float(tip[1]) if not tip.is_empty() else 2.0)
		ts.append(float(tip[2]) if not tip.is_empty() else 0.0)
		tt.append(float(tip[3]) if tip.size() > 3 else 1.01)
		var st: Array = stripes.get(g, bands.get(g, []))
		sc.append(lin(Color(String(st[0]))) if not st.is_empty() else lin(c))
		sn.append(float(stripes[g][1]) if stripes.has(g) else 0.0)
		bn.append(float(bands[g][1]) if bands.has(g) else 0.0)
		bo.append(1.0 if belly.size() > 2 and g in belly[2] else 0.0)
	mat.set_shader_parameter("part_col", pc)
	mat.set_shader_parameter("tip_col", tc)
	mat.set_shader_parameter("tip_from", tf)
	mat.set_shader_parameter("tip_to", tt)
	mat.set_shader_parameter("tip_soft", ts)
	mat.set_shader_parameter("stripe_col", sc)
	mat.set_shader_parameter("stripes", sn)
	mat.set_shader_parameter("bands", bn)
	mat.set_shader_parameter("belly_on", bo)
	if belly.size() > 1:
		mat.set_shader_parameter("belly_col", lin(Color(String(belly[0]))))
		mat.set_shader_parameter("belly_from", float(belly[1]))
	var head := Color(String(col["head"])) if col.has("head") else body
	var lid := Color(String(look["lid"])) if look.has("lid") else head.darkened(0.3)
	mat.set_shader_parameter("lid_col", lin(lid))
	# Keep all socket coordinates in the donor face's bind space, including after a merge.
	var sockets := PackedVector4Array()
	var frames := PackedVector4Array()
	var lids := PackedVector2Array()
	sockets.resize(6)
	lids.resize(6)
	frames.resize(6)
	for i in eyes.size():
		var e: Array = eyes[i]
		sockets[i] = Vector4(e[0], e[1], e[2], e[3])
		lids[i] = Vector2(e[8], e[9])
		frames[i] = Vector4(e[4], e[5], e[6], e[7])
	mat.set_shader_parameter("sockets", sockets)
	mat.set_shader_parameter("lids", lids)
	mat.set_shader_parameter("lid_frames", frames)
	mat.set_shader_parameter("maturity", clampf((face_stage - 1) * 0.5, 0.0, 1.0))


static func lin(c: Color) -> Vector3:
	var l := c.srgb_to_linear()
	return Vector3(l.r, l.g, l.b)

