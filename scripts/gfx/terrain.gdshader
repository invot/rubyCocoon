shader_type spatial;
// The overworld ground. Each tile has a ground layer (grass, path, plaza...) in `kind_map`; the shader looks it up
// with a little noise so the borders between layers wander like a hand-painted map, softly blended over a narrow
// band, and colours each layer per biome. Flat ground is mapped from above and slopes from the side. The same
// shader draws the cliff faces between levels (see "cliff"). The vertices wander sideways off the tile grid
// (ground_warp.gdshaderinc); every lookup into the tile maps uses the spot each was authored at (gpos).

#include "res://scripts/gfx/ground_warp.gdshaderinc"

uniform sampler2DArray layers : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
// R = layer index / 255, one texel per tile, starting at `map_origin` (world x, z). On a diagonal cliff's tile
// (elevation.gd "/" or a backslash), B is its code (5-8: which half is high), R its high half's layer and G its low half's.
// On a tile with cut or filled corners (terrain_mesh.gd _prepare_corners: the grass's corners chamfered where a path
// bends round them, a path's corners filled where it bends inside the grass), B is 16 + the corners' bits (NW 1, NE 2,
// SE 4, SW 8) and G the layer in those corners.
uniform sampler2D kind_map : filter_nearest, repeat_disable;
uniform vec2 map_origin = vec2(0.0);
uniform vec2 map_size = vec2(1.0);
uniform vec3 tints[10];
// how far (in tiles) a border may wander
uniform float edge_noise = 0.28;
// texture repeats per world unit
uniform float tex_scale = 0.25;
// per tile: how much of the grass there is the darker kind, softened (ground_warp.gd soften)
uniform sampler2D dark_map : hint_default_black, filter_linear, repeat_disable;
// how wide (in tiles) the soft blend across a border is
uniform float edge_soft = 0.07;
// cliff faces (terrain_mesh.gd): the biome's rock (WorldDB.CLIFF_LOOKS) in cliff_tint, darker towards the foot
// (COLOR.r: 0 at the rock's top, 1 at its foot), under a rounded lip of the ground above (COLOR.g 1; COLOR.ba the way
// the face looks). The turf's edges (COLOR.g 0.5) show the soil under the grass, and lay a shadow on the ground at
// their foot (COLOR.g 0.2: COLOR.r 1 at the foot, 0 where it fades out). UV runs along the cliff and down from its top, in units. Retaining walls (no cliff_tex) are the
// rock_layer ground texture instead.
uniform bool cliff = false;
uniform vec3 cliff_tint = vec3(1.0);
uniform int rock_layer = 4;
uniform bool cliff_textured = false;
uniform sampler2D cliff_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
// texture repeats per unit along the cliff and down it
uniform vec2 cliff_scale = vec2(0.5);
// strata: rgb a second (linear) colour laid in level bands, a how strongly
uniform vec4 cliff_band = vec4(0.0);
// the soil under the grass's edge (linear), where its turf stands above a path (terrain_mesh.gd _face)
uniform vec3 turf_soil = vec3(0.16, 0.1, 0.06);
// the see-through patch (world.gd): xyz the player's feet, w 1 while it's on. Ground higher than their feet that
// stands between the camera and them dissolves in a dither over their shape, so high ground never hides them.
uniform vec4 hole = vec4(0.0);
// Scaraba's sand trail stores the paint blend in R and the shallow depression in G.
uniform bool scaraba_trail_open = false;
uniform sampler2D scaraba_trail : filter_linear, repeat_disable;
uniform vec2 scaraba_size = vec2(1.0);
uniform float scaraba_depth = 0.0;
// Per tile (terrain_mesh.gd build): the level its ground stands on, R (on a diagonal, R its high half's and G its low
// half's). The grounds blend into one another only on one level: never over a cliff's edge.
uniform bool has_levels = false;
uniform sampler2D level_map : filter_nearest, repeat_disable;

varying vec3 wpos;
varying vec3 wnorm;
varying vec2 cuv;
varying vec2 gpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	gpos = wpos.xz;
	vec2 push = ground_warp_at(gpos);
	// (world to the mesh's own space: the desert's saved sections are turned)
	VERTEX += vec3(push.x, 0.0, push.y) * mat3(MODEL_MATRIX);
	wpos.xz += push;
	if (scaraba_trail_open && gpos.y >= 0.0 && gpos.y <= scaraba_size.y) {
		vec2 q = gpos / scaraba_size;
		float depth = textureLod(scaraba_trail, q, 0.0).g;
		vec2 step_uv = vec2(0.25) / scaraba_size;
		float dx = textureLod(scaraba_trail, q + vec2(step_uv.x, 0.0), 0.0).g - textureLod(scaraba_trail, q - vec2(step_uv.x, 0.0), 0.0).g;
		float dz = textureLod(scaraba_trail, q + vec2(0.0, step_uv.y), 0.0).g - textureLod(scaraba_trail, q - vec2(0.0, step_uv.y), 0.0).g;
		VERTEX.y -= scaraba_depth * depth;
		wpos.y -= scaraba_depth * depth;
		NORMAL = normalize(NORMAL + vec3(dx, 0.0, dz) * (scaraba_depth * 2.0));
	}
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	cuv = UV;
}

float hash(vec2 p) {
	// (whole numbers, so two cells agree on the corner they share: a sine hash leaves squares on some GPUs)
	uvec2 u = uvec2(ivec2(floor(p))) * uvec2(1597334673u, 3812015801u);
	return float((u.x ^ u.y) * 1597334673u) * (1.0 / 4294967295.0);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

int _layer_at(vec2 p) {
	ivec2 t = clamp(ivec2(floor(p - map_origin)), ivec2(0), ivec2(map_size) - 1);
	vec4 k = texelFetch(kind_map, t, 0);
	int code = int(k.b * 255.0 + 0.5);
	if (code >= 16) {
		// corners cut or filled: the corner out to the middles of the tile's sides, beyond a quarter circle round the
		// tile's middle (terrain_mesh.gd CORNER_ARC), takes the other layer
		int mask = code - 16;
		vec2 f = p - floor(p);
		// (A: the corners along a diagonal edge, which cut straight across instead)
		int along = int(k.a * 255.0 + 0.5);
		int bit = f.x < 0.5 ? (f.y < 0.5 ? 1 : 8) : (f.y < 0.5 ? 2 : 4);
		vec2 g = abs(f - 0.5);
		bool corner = (mask & bit) != 0 && ((along & bit) != 0 ? g.x + g.y > 0.5 : length(g) > 0.5);
		return int((corner ? k.g : k.r) * 255.0 + 0.5);
	}
	if (code >= 5) {
		// a diagonal: the half p is on (map_origin is whole tiles, so p's fraction is its place in the tile)
		vec2 f = p - floor(p);
		bool high = code == 5 ? f.x + f.y <= 1.0 : (code == 6 ? f.x + f.y >= 1.0 : (code == 7 ? f.x >= f.y : f.x <= f.y));
		return int((high ? k.r : k.g) * 255.0 + 0.5);
	}
	return int(k.r * 255.0 + 0.5);
}

// The level of the ground at p (level_map; on a diagonal, of the half p is on).
float _level_at(vec2 p) {
	ivec2 t = clamp(ivec2(floor(p - map_origin)), ivec2(0), ivec2(map_size) - 1);
	vec2 lv = texelFetch(level_map, t, 0).rg;
	if (lv.r == lv.g) {
		return lv.r;
	}
	vec4 k = texelFetch(kind_map, t, 0);
	int code = int(k.b * 255.0 + 0.5);
	if (code < 5) {
		return lv.r;
	}
	vec2 f = p - floor(p);
	if (code >= 16) {
		// (a cliff's corner cut or filled: G is its level, over the same part of the tile as in _layer_at)
		int bit = f.x < 0.5 ? (f.y < 0.5 ? 1 : 8) : (f.y < 0.5 ? 2 : 4);
		vec2 g = abs(f - 0.5);
		bool corner = ((code - 16) & bit) != 0 && ((int(k.a * 255.0 + 0.5) & bit) != 0 ? g.x + g.y > 0.5 : length(g) > 0.5);
		return corner ? lv.g : lv.r;
	}
	bool high = code == 5 ? f.x + f.y <= 1.0 : (code == 6 ? f.x + f.y >= 1.0 : (code == 7 ? f.x >= f.y : f.x <= f.y));
	return high ? lv.r : lv.g;
}

// Whether the ground at a stands on the level `level` (from _level_at): a border may blend on one level, never over a
// cliff's edge.
bool _same_level_to(vec2 a, float level) {
	return !has_levels || abs(_level_at(a) - level) < 0.55;
}

// Whether the ground at a and at b are on one level (a ramp, half way up, counts as on both its ends').
bool _same_level(vec2 a, vec2 b) {
	return !has_levels || _same_level_to(a, _level_at(b));
}

// plaza, paving, ice (see VT.GROUND_LAYERS)
bool _laid(int l) {
	return l == 2 || l == 7 || l == 8;
}

// grass, dark grass (VT.GRASS_LAYERS): the turf, a pillow above the ground with a crisp edge round it
bool _grassy(int l) {
	return l == 0 || l == 9;
}

// path, plaza, sand, paving: the bare grounds that run into each other (stone road to dirt, dirt to beach) over a
// ragged, soft band instead of along the tiles' square edges
bool _soil(int l) {
	return l == 1 || l == 2 || l == 3 || l == 7;
}

// How far round a point the bare grounds are looked for (tiles): the band they fade over is about twice this wide.
const float SOIL_REACH = 0.5;

// The bare ground at q, blended with its neighbours': each layer found round q (a jittered ring of eight looks and
// q itself) stands as high as its share of the looks, its texture's own light and dark (stones stand proud of
// their mortar, the dirt fills in round them) and a patchy noise; the highest show, softly.
vec3 _soil_mix(vec2 q, vec2 uv, int own) {
	vec2 jq = vec2(vnoise(q * 2.3 + vec2(3.1, 7.7)), vnoise(q * 2.3 + vec2(19.4, 1.3))) - 0.5;
	vec2 c = q + jq * 0.8;
	int found[3] = int[](own, -1, -1);
	float share[3] = float[](0.0, 0.0, 0.0);
	// (q's level is looked up once, only if some neighbour is a different soil type)
	float own_level = 0.0;
	bool have_own_level = false;
	for (int k = 0; k < 9; k++) {
		vec2 o = k == 8 ? vec2(0.0) : vec2(cos(float(k) * 0.785398), sin(float(k) * 0.785398)) * SOIL_REACH;
		int l = _layer_at(c + o);
		// (grass, water and the rest stand apart: their own edges are drawn elsewhere; and ground up or down a cliff
		// is no neighbour)
		// (a neighbour on the tile's own layer is kept whether or not it is on the same level, so only a different
		// soil layer needs the level check: most looks in a road or plaza return here without touching level_map)
		if (l != own) {
			if (!_soil(l)) {
				l = own;
			} else if (has_levels) {
				if (!have_own_level) {
					own_level = _level_at(q);
					have_own_level = true;
				}
				if (!_same_level_to(c + o, own_level)) {
					l = own;
				}
			}
		}
		for (int s = 0; s < 3; s++) {
			if (found[s] == l || found[s] == -1) {
				found[s] = l;
				share[s] += 1.0 / 9.0;
				break;
			}
		}
	}
	if (found[1] == -1) {
		return texture(layers, vec3(uv * tex_scale, float(own))).rgb * tints[own];
	}
	vec3 cols[3];
	float hts[3];
	float top = -10.0;
	for (int s = 0; s < 3; s++) {
		if (found[s] == -1) {
			hts[s] = -10.0;
			cols[s] = vec3(0.0);
			continue;
		}
		vec3 t = texture(layers, vec3(uv * tex_scale, float(found[s]))).rgb;
		float lum = dot(t, vec3(0.3, 0.55, 0.15));
		cols[s] = t * tints[found[s]];
		hts[s] = share[s] + (lum - 0.5) * 0.3 + (vnoise(q * 1.7 + vec2(float(found[s]) * 7.1, 2.0)) - 0.5) * 0.45
			+ (vnoise(q * 5.3 + vec2(2.0, float(found[s]) * 3.7)) - 0.5) * 0.2;
		top = max(top, hts[s]);
	}
	vec3 col = vec3(0.0);
	float sum = 0.0;
	for (int s = 0; s < 3; s++) {
		float wgt = max(hts[s] - (top - 0.16), 0.0);
		col += cols[s] * wgt;
		sum += wgt;
	}
	return col / max(sum, 0.0001);
}

// lighter and darker patches across the grass: sunny, slightly yellower stretches and deeper, cooler ones
vec3 _mottle(vec2 q) {
	float m = vnoise(q * 0.21 + vec2(7.0, 3.0)) * 0.65 + vnoise(q * 0.8 + vec2(2.0, 11.0)) * 0.35;
	return mix(vec3(0.85, 0.9, 0.9), vec3(1.15, 1.12, 0.92), smoothstep(0.22, 0.78, m));
}

// 4x4 ordered dither threshold at a screen pixel
float bayer(vec2 px) {
	int i = int(mod(px.x, 4.0)) + int(mod(px.y, 4.0)) * 4;
	float m[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[i] + 0.5) / 16.0;
}

// Only ground branches that actually use the wandering boundary calculate it.
vec2 _edge_at(vec2 q, int own) {
	vec2 j = vec2(vnoise(q * 1.6), vnoise(q * 1.6 + vec2(17.3, 41.9))) - 0.5;
	j += 0.5 * (vec2(vnoise(q * 4.1 + vec2(5.1, 2.7)), vnoise(q * 4.1 + vec2(29.0, 13.0))) - 0.5);
	float amp = _laid(own) ? 0.12 : 1.0;
	return q + j * edge_noise * 2.0 * amp;
}

// The ground's colour at q (layer `own` there), textured at uv; top: the ground faces up (bare grounds blend softly
// only there). Its borders with the grounds round it wander, but only into ground on its own level.
vec3 _ground(vec2 q, vec2 uv, int own, bool top) {
	vec3 col;
	if (_grassy(own)) {
		vec2 at = _edge_at(q, own);
		// the darker grass (round the trees and hedges, where the long grass grows) lies in soft, ragged drifts
		// over the lawn, never in squares
		float dark = textureLod(dark_map, (at - map_origin) / map_size, 0.0).r
			+ (vnoise(q * 0.9 + vec2(31.0, 5.0)) - 0.5) * 0.4;
		col = texture(layers, vec3(uv * tex_scale, 0.0)).rgb * mix(tints[0], tints[9], smoothstep(0.2, 0.75, dark));
		col *= _mottle(q);
	} else if (_soil(own) && top) {
		// Soil blending has its own boundary search; the generic one never contributes to its result.
		col = _soil_mix(q, uv, own);
	} else {
		vec2 at = _edge_at(q, own);
		int ls[4];
		for (int k = 0; k < 4; k++) {
			vec2 o = vec2(k % 2 == 0 ? -1.0 : 1.0, k < 2 ? -1.0 : 1.0) * edge_soft * 0.5;
			int l = _layer_at(at + o);
			ls[k] = ((_laid(l) || l == 5 || l == 6 || _grassy(l) != _grassy(own) || !_same_level(at + o, q)) && l != own) ? own : l;
		}
		int layer = ls[0];
		bool border = ls[1] != layer || ls[2] != layer || ls[3] != layer;
		if (border) {
			col = vec3(0.0);
			for (int k = 0; k < 4; k++) {
				col += texture(layers, vec3(uv * tex_scale, float(ls[k]))).rgb * tints[ls[k]];
			}
			col *= 0.25;
		} else {
			col = texture(layers, vec3(uv * tex_scale, float(layer))).rgb * tints[layer];
		}
	}
	return col;
}

void fragment() {
	// (the camera's view only: the sun's shadow pass looks straight down its own orthographic view)
	if (hole.w > 0.5 && wpos.y > hole.y + 0.3 && PROJECTION_MATRIX[3][3] < 0.5) {
		vec3 feet = (VIEW_MATRIX * vec4(hole.xyz, 1.0)).xyz;
		// only ground truly in front of them, nearer the camera across the map (a cliff rising just behind them leans
		// toward the tilted camera, but must stay whole, or what's inside it shows through)
		if (length(wpos.xz - CAMERA_POSITION_WORLD.xz) < length(hole.xz - CAMERA_POSITION_WORLD.xz) - 0.4) {
			vec4 f = PROJECTION_MATRIX * vec4(feet, 1.0);
			vec4 hd = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(hole.xyz + vec3(0.0, 1.9, 0.0), 1.0));
			vec4 g = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
			vec2 asp = vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);
			vec2 a = f.xy / f.w * asp;
			vec2 up = hd.xy / hd.w * asp - a;
			float tall = max(length(up), 0.0001);
			up /= tall;
			vec2 rel = g.xy / g.w * asp - a;
			// along the body (0 at the feet, 1 at the head) and out to the side, in body heights
			float along = dot(rel, up) / tall;
			float side = abs(dot(rel, vec2(-up.y, up.x))) / tall;
			float r = max(side / 0.48, (along - 0.9) / 0.4);
			if (along > -0.02 && r < 1.0 && smoothstep(1.0, 0.55, r) > bayer(FRAGCOORD.xy)) {
				discard;
			}
		}
	}
	vec2 q = gpos;
	int own = _layer_at(q);
	// The grass top's outermost pixels can look a hair over its edge into the path's tile and come out as dirt, a thin
	// light line round the turf. Bare ground this close to grass is under the turf's overhang anyway, so it's grass
	// (not grass down a cliff's edge from here, which would draw a green line along the top of the cliff).
	if (!cliff && !_grassy(own)) {
		for (int k = 0; k < 4; k++) {
			vec2 o = vec2(k == 0 ? 0.03 : (k == 1 ? -0.03 : 0.0), k == 2 ? 0.03 : (k == 3 ? -0.03 : 0.0));
			int l = _layer_at(q + o);
			// (measured from the pixel's own height: half way up a ramp counts as on both its ends' levels)
			if (_grassy(l) && (!has_levels || abs(_level_at(q + o) - wpos.y) < 0.25)) {
				own = l;
				break;
			}
		}
	}
	vec3 n = abs(wnorm);
	vec2 uv = n.y > 0.6 ? wpos.xz : (n.x > n.z ? vec2(wpos.z, -wpos.y) : vec2(wpos.x, -wpos.y));
	if (cliff && COLOR.g > 0.1 && COLOR.g < 0.25) {
		// the turf's shadow on the ground at its foot: the ground as it is, darker towards the turf
		vec3 col = texture(layers, vec3(uv * tex_scale, float(own))).rgb * tints[own];
		ALBEDO = col * mix(1.0, 0.62, smoothstep(0.0, 1.0, COLOR.r));
	} else if (cliff) {
		vec2 face = COLOR.ba * 2.0 - 1.0;
		if (COLOR.g > 0.5) {
			// the lip (and the flat cap over a bare edge): the ground just back from the edge, coloured exactly as that
			// ground is, mapped from above, rolling over the top (back far enough to be on the top past the lip's reach)
			vec2 back = gpos - face * 0.32;
			vec3 col = _ground(back, wpos.xz, _layer_at(back), true);
			// its underside, turned away from the sky, a little darker
			ALBEDO = col * mix(0.72, 1.0, clamp(wnorm.y * 1.5 + 0.5, 0.0, 1.0));
		} else if (COLOR.g > 0.25) {
			// the soil under the turf's edge: darker in under the lip, a little uneven
			ALBEDO = turf_soil * (0.8 + 0.3 * vnoise(vec2(cuv.x * 6.0, wpos.y * 4.0))) * mix(0.7, 1.0, COLOR.r);
		} else if (cliff_textured) {
			float down = COLOR.r;
			vec3 rock = texture(cliff_tex, vec2(cuv.x, cuv.y) * cliff_scale).rgb;
			// faint upright streaks between the texture's own
			rock *= 0.92 + 0.16 * vnoise(vec2(cuv.x * 5.0, wpos.y * 0.6));
			vec3 tint = cliff_tint;
			if (cliff_band.a > 0.0) {
				float b = sin(wpos.y * 6.2832 / 0.55 + vnoise(vec2(cuv.x * 0.8, wpos.y * 0.5)) * 2.5);
				tint = mix(tint, cliff_band.rgb / 0.71, cliff_band.a * smoothstep(0.35, 0.8, b));
			}
			vec3 col = rock * tint;
			// in the lip's shadow at the top, and darker towards the foot
			float shade = mix(1.0, 0.62, smoothstep(0.0, 1.0, down)) * mix(0.78, 1.0, smoothstep(0.0, 0.18, cuv.y));
			ALBEDO = col * shade;
		} else {
			vec3 col = texture(layers, vec3(uv * tex_scale, float(rock_layer))).rgb;
			ALBEDO = col * cliff_tint * mix(1.0, 0.6, COLOR.r);
		}
	} else {
		vec3 col = _ground(q, uv, own, n.y > 0.6);
		if (scaraba_trail_open && (own == 3 || own == 1) && q.y >= 0.0 && q.y <= scaraba_size.y) {
			float trail = texture(scaraba_trail, q / scaraba_size).r;
			vec3 pale_sand = texture(layers, vec3(uv * tex_scale, 3.0)).rgb * tints[3] * vec3(1.33, 1.50, 1.73);
			col = mix(col, pale_sand, trail);
		}
		ALBEDO = col;
	}
	// The original cliff texture stays visible through the fall, with just a cool wet lift on that face.
	if (cliff && COLOR.g > 0.04 && COLOR.g < 0.1) {
		ALBEDO = mix(ALBEDO * 1.08, vec3(0.16, 0.32, 0.46), 0.12);
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.2;
}
