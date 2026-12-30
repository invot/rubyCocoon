shader_type canvas_item;
// Drawn once per map (ground_bake.gd) over the tiles: everything about the ground that depends only on the tiles, so
// that terrain.gdshader has nothing to work out per pixel. UV is the spot on the map (world x, z).
render_mode blend_disabled;

uniform vec2 map_origin = vec2(0.0);
uniform vec2 map_size = vec2(1.0);
#include "res://scripts/gfx/ground_lookup.gdshaderinc"
#include "res://scripts/gfx/ground_noise.gdshaderinc"

// false: the grass's patches. true: the atlas of the tiles with a border in them; the quad's colour is then RGB the
// tile's three bare layers, A 1 where bare grounds blend by their height.
uniform bool atlas = false;
// per tile: how much of the grass there is the darker kind, softened (ground_warp.gd soften)
uniform sampler2D dark_map : hint_default_black, filter_linear, repeat_disable;
// Per tile (terrain_mesh.gd build): the level its ground stands on, R (on a diagonal, R its high half's and G its low
// half's). The grounds blend into one another only on one level: never over a cliff's edge.
uniform bool has_levels = false;
uniform sampler2D level_map : filter_nearest, repeat_disable;
// one atlas texel, in tiles
uniform float texel = 0.0416667;
// how far (in tiles) a border may wander
uniform float edge_noise = 0.28;
// how wide (in tiles) the soft blend across a wandering border is
uniform float edge_soft = 0.07;
// Spots per texel each way, looks round a spot for the bare grounds, and looks for bare ground beside a turf texel.
// (Uniforms, so a phone's compiler doesn't unroll the loops into one huge shader.)
uniform int spots = 3;
uniform int ring = 9;
uniform int beside = 8;

// How far round a point the bare grounds are looked for (tiles): the band they fade over is about twice this wide.
const float SOIL_REACH = 0.5;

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

// Whether the ground at a stands within `reach` of the level `level` (from _level_at).
bool _on_level(vec2 a, float level, float reach) {
	return !has_levels || abs(_level_at(a) - level) < reach;
}

// path, plaza, sand, paving: the bare grounds that run into each other (stone road to dirt, dirt to beach) over a
// ragged, soft band instead of along the tiles' square edges (ground_bake.gd SOIL_BITS)
bool _soil(int l) {
	return l == 1 || l == 2 || l == 3 || l == 7;
}

// grass, dark grass (VT.GRASS_LAYERS): the turf, a pillow above the ground with a crisp edge round it
bool _grassy(int l) {
	return l == 0 || l == 9;
}

// plaza, paving, ice (see VT.GROUND_LAYERS): their edges never wander into other ground
bool _laid(int l) {
	return l == 2 || l == 7 || l == 8;
}

// How a border at q wanders (in units of edge_noise * 2).
vec2 _edge_jitter(vec2 q) {
	vec2 j = vec2(vnoise(q * 1.6), vnoise(q * 1.6 + vec2(17.3, 41.9))) - 0.5;
	j += 0.5 * (vec2(vnoise(q * 4.1 + vec2(5.1, 2.7)), vnoise(q * 4.1 + vec2(29.0, 13.0))) - 0.5);
	return j;
}

// R: how much of the darker grass shows, which lies in soft, ragged drifts over the lawn (round the trees and hedges,
// where the long grass grows), never in squares. G: the lighter and darker patches: sunny, slightly yellower stretches
// and deeper, cooler ones.
vec4 _grass(vec2 q) {
	vec2 at = q + _edge_jitter(q) * edge_noise * 2.0;
	float dark = textureLod(dark_map, (at - map_origin) / map_size, 0.0).r + (vnoise(q * 0.9 + vec2(31.0, 5.0)) - 0.5) * 0.4;
	float m = vnoise(q * 0.21 + vec2(7.0, 3.0)) * 0.65 + vnoise(q * 0.8 + vec2(2.0, 11.0)) * 0.35;
	return vec4(smoothstep(0.2, 0.75, dark), smoothstep(0.22, 0.78, m), 0.0, 1.0);
}

// Whether the ground at p is turf. The grass top's outermost pixels can look a hair over its edge into the path's tile
// and come out as dirt, a thin light line round the turf; bare ground this close to grass is under the turf's overhang
// anyway, so it's grass (not grass down a cliff's edge from here, which would draw a green line along the top of it).
bool _turf(vec2 p) {
	if (_grassy(_layer_at(p))) {
		return true;
	}
	float level = has_levels ? _level_at(p) : 0.0;
	for (int k = 0; k < 4; k++) {
		vec2 o = vec2(k == 0 ? 0.03 : (k == 1 ? -0.03 : 0.0), k == 2 ? 0.03 : (k == 3 ? -0.03 : 0.0));
		if (_grassy(_layer_at(p + o)) && _on_level(p + o, level, 0.25)) {
			return true;
		}
	}
	return false;
}

// Which of the tile's three bare layers l is.
int _slot(int l, ivec3 kept, int other) {
	return l == kept.x ? 0 : (l == kept.y ? 1 : (l == kept.z ? 2 : other));
}

// Where bare grounds blend: how high each stands at q, before its texture's own light and dark. Each layer found round q
// (a jittered ring of looks and q itself) by its share of the looks and a patchy noise, as (height + 0.5) / 2; 0 where
// the layer isn't found. The shares are averaged over spots across the texel: a look crossing a tile's edge changes its
// share at once, which one spot a texel would step along the atlas's grid instead of following the ring's smooth curve.
vec3 _soil_heights(vec2 q, int own, ivec3 kept) {
	float level = has_levels ? _level_at(q) : 0.0;
	int mine = _slot(own, kept, 0);
	vec3 share = vec3(0.0);
	for (int y = 0; y < spots; y++) {
		for (int x = 0; x < spots; x++) {
			vec2 p = q + ((vec2(float(x), float(y)) + 0.5) / float(spots) - 0.5) * texel;
			vec2 c = p + (vec2(vnoise(p * 2.3 + vec2(3.1, 7.7)), vnoise(p * 2.3 + vec2(19.4, 1.3))) - 0.5) * 0.8;
			for (int k = 0; k < ring; k++) {
				vec2 o = k == 8 ? vec2(0.0) : vec2(cos(float(k) * 0.785398), sin(float(k) * 0.785398)) * SOIL_REACH;
				int l = _layer_at(c + o);
				// (grass, water and the rest stand apart: their own edges are drawn elsewhere; and ground up or down a
				// cliff is no neighbour)
				if (l != own && (!_soil(l) || !_on_level(c + o, level, 0.55))) {
					l = own;
				}
				share[_slot(l, kept, mine)] += 1.0;
			}
		}
	}
	share /= float(ring) * float(spots) * float(spots);
	vec3 high = vec3(0.0);
	for (int s = 0; s < 3; s++) {
		if (share[s] > 0.0 || s == mine) {
			float l = float(s == 0 ? kept.x : (s == 1 ? kept.y : kept.z));
			float h = share[s] + (vnoise(q * 1.7 + vec2(l * 7.1, 2.0)) - 0.5) * 0.45
				+ (vnoise(q * 5.3 + vec2(2.0, l * 3.7)) - 0.5) * 0.2;
			high[s] = (h + 0.5) * 0.5;
		}
	}
	return high;
}

// Elsewhere: the wandering border round q, each layer's share of four looks, as (share + 0.5) / 2. Its borders with the
// grounds round it wander, but only into ground on its own level.
vec3 _wander_heights(vec2 q, int own, ivec3 kept) {
	int mine = _slot(own, kept, 0);
	float amp = _laid(own) ? 0.12 : 1.0;
	vec3 share = vec3(0.0);
	for (int y = 0; y < spots; y++) {
		for (int x = 0; x < spots; x++) {
			vec2 p = q + ((vec2(float(x), float(y)) + 0.5) / float(spots) - 0.5) * texel;
			if (_layer_at(p) != own) {
				p = q;
			}
			float level = has_levels ? _level_at(p) : 0.0;
			vec2 at = p + _edge_jitter(p) * edge_noise * 2.0 * amp;
			for (int k = 0; k < 4; k++) {
				vec2 o = vec2(k == 0 || k == 2 ? -1.0 : 1.0, k < 2 ? -1.0 : 1.0) * edge_soft * 0.5;
				int l = _layer_at(at + o);
				if (l != own && (_laid(l) || l == 5 || l == 6 || _grassy(l) || !_on_level(at + o, level, 0.55))) {
					l = own;
				}
				share[_slot(l, kept, mine)] += 1.0;
			}
		}
	}
	share /= 4.0 * float(spots) * float(spots);
	// (every slot, at its share, so the filtering between texels stays a straight mix)
	return (share + 0.5) * 0.5;
}

// The texel's own layer and nothing else.
vec3 _own_heights(int own, ivec3 kept) {
	vec3 share = vec3(0.0);
	share[_slot(own, kept, 0)] = 1.0;
	return (share + 0.5) * 0.5;
}

// R: how much of the texel is turf. GBA: the three bare layers' heights.
vec4 _tile(vec2 spot, ivec3 kept, bool blends) {
	float turf = 0.0;
	for (int y = 0; y < spots; y++) {
		for (int x = 0; x < spots; x++) {
			if (_turf(spot + ((vec2(float(x), float(y)) + 0.5) / float(spots) - 0.5) * texel)) {
				turf += 1.0;
			}
		}
	}
	turf /= float(spots) * float(spots);
	// (a texel just over the turf's side of an edge: the bare pixels beside it take it in, so it holds theirs)
	vec2 q = spot;
	int own = _layer_at(q);
	for (int k = 0; k < beside && _grassy(own); k++) {
		q = spot + vec2(cos(float(k) * 0.785398), sin(float(k) * 0.785398)) * texel;
		own = _layer_at(q);
	}
	if (_grassy(own)) {
		return vec4(turf, 0.0, 0.0, 0.0);
	}
	// (the bare grounds only ever blend with one another: nothing wanders into them)
	if (_soil(own)) {
		return vec4(turf, blends ? _soil_heights(q, own, kept) : _own_heights(own, kept));
	}
	return vec4(turf, _wander_heights(q, own, kept));
}

void fragment() {
	ivec4 quad = ivec4(COLOR * 255.0 + 0.5);
	COLOR = atlas ? _tile(UV, quad.rgb, quad.a > 0) : _grass(UV);
}
