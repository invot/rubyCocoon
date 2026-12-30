// What the overworld ground (terrain.gdshader) and its cliffs (terrain_cliff.gdshader) share: the wandering vertices,
// the see-through patch, and the ground's colour as baked (ground_bake.gd).
//
// Keep the fragment work here small. A phone draws this over most of the screen, and on the Adreno 618 (Samsung A71,
// Vulkan) a large ground shader doesn't link at all ("PSEUDOIMUL32 must not be seen here"): anything that only depends
// on the tiles belongs in ground_bake.gdshader.

// the vertices wander sideways off the tile grid; every lookup into the tile maps uses the spot each was authored at
#include "res://scripts/gfx/ground_warp.gdshaderinc"

uniform vec2 map_origin = vec2(0.0);
uniform vec2 map_size = vec2(1.0);
uniform sampler2DArray layers : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tints[10];
// texture repeats per world unit
uniform float tex_scale = 0.25;
// Baked once per map from the tile maps and the noise (ground_bake.gd).
// R how much of the darker grass shows, G the lighter and darker patches across it
uniform sampler2D ground_patch : hint_default_black, filter_linear, repeat_disable;
// two texels per tile. The first: R its layer; G 0 if that lies all over it, else it has a block of ground_atlas (BA)
// and G is 1 where borders wander, 2 where bare grounds blend by their height. The second: RGB the block's bare layers.
uniform sampler2D ground_index : hint_default_transparent, filter_nearest, repeat_disable;
// R how much is turf, GBA how high each of the block's three bare layers stands
uniform sampler2D ground_atlas : hint_default_transparent, filter_linear, repeat_disable;
// texels per tile in the atlas, and one atlas texel in its UV
uniform float ground_texels = 24.0;
uniform vec2 ground_atlas_texel = vec2(0.001);
// the see-through patch (world.gd): xyz the player's feet, w 1 while it's on. Ground higher than their feet that
// stands between the camera and them dissolves in a dither over their shape, so high ground never hides them.
uniform vec4 hole = vec4(0.0);
// Scaraba's sand trail stores the paint blend in R and the shallow depression in G.
uniform bool scaraba_trail_open = false;
uniform sampler2D scaraba_trail : filter_linear, repeat_disable;
uniform vec2 scaraba_size = vec2(1.0);
uniform float scaraba_depth = 0.0;
varying vec3 wpos;
varying vec3 wnorm;
varying vec2 cuv;
varying vec2 gpos;
// the player on screen (NDC, x by the screen's aspect): their feet, and the way to their head over its length squared;
// the same at every vertex
varying vec2 hole_feet;
varying vec2 hole_up;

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
	vec2 asp = vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);
	vec4 feet = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(hole.xyz, 1.0));
	vec4 head = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(hole.xyz + vec3(0.0, 1.9, 0.0), 1.0));
	hole_feet = feet.xy / feet.w * asp;
	vec2 up = head.xy / head.w * asp - hole_feet;
	hole_up = up / max(dot(up, up), 0.00000001);
}

// 4x4 ordered dither threshold at a screen pixel
float bayer(vec2 px) {
	vec2 p = floor(mod(px, 4.0));
	vec2 fine = mod(p, 2.0);
	vec2 coarse = floor(p * 0.5);
	return (mod(2.0 * fine.x + 3.0 * fine.y, 4.0) * 4.0 + mod(2.0 * coarse.x + 3.0 * coarse.y, 4.0) + 0.5) / 16.0;
}

// Whether the pixel at clip position `at` falls in the patch dissolved round the player's figure.
bool _dissolved(vec4 at, vec2 px, vec2 asp) {
	vec2 rel = at.xy / at.w * asp - hole_feet;
	// along the body (0 at the feet, 1 at the head) and out to the side, in body heights
	float along = dot(rel, hole_up);
	float side = abs(dot(rel, vec2(-hole_up.y, hole_up.x)));
	float r = max(side / 0.48, (along - 0.9) / 0.4);
	return along > -0.02 && r < 1.0 && smoothstep(1.0, 0.55, r) > bayer(px);
}

// One of a blend's bare layers: its colour, and in A how high it stands (as baked, plus its texture's own light and
// dark by `grain`: stones stand proud of their mortar, the dirt fills in round them).
vec4 _bare(float layer, vec2 uv, float baked, float grain) {
	int l = int(layer * 255.0 + 0.5);
	vec3 t = texture(layers, vec3(uv * tex_scale, float(l))).rgb;
	return vec4(t * tints[l], baked * 2.0 - 0.5 + (dot(t, vec3(0.3, 0.55, 0.15)) - 0.5) * grain);
}

// The ground's colour at q (an authored spot), textured at uv. own: the tile's ground layer, 0 where it's turf.
vec3 _ground(vec2 q, vec2 uv, out int own) {
	vec2 p = q - map_origin;
	ivec2 t = clamp(ivec2(floor(p)), ivec2(0), ivec2(map_size) - 1);
	vec4 tile = texelFetch(ground_index, ivec2(t.x + t.x, t.y), 0) * 255.0;
	own = int(tile.r + 0.5);
	bool turf = own == 0 || own == 9;
	bool plain = tile.g < 0.5;
	vec4 baked = vec4(0.0);
	if (!plain) {
		// (only the tile's own texels, never filtered with the margin's: the ground over its edge may be a cliff's
		// drop away)
		vec2 inside = clamp((p - floor(p)) * ground_texels, vec2(0.5), vec2(ground_texels - 0.5));
		vec2 at = floor(tile.ba + 0.5) * (ground_texels + 2.0) + 1.0 + inside;
		baked = textureLod(ground_atlas, at * ground_atlas_texel, 0.0);
		turf = baked.r > 0.5;
	}
	if (turf) {
		own = 0;
		vec2 patch = textureLod(ground_patch, p / map_size, 0.0).rg;
		return texture(layers, vec3(uv * tex_scale, 0.0)).rgb * mix(tints[0], tints[9], patch.r)
				* mix(vec3(0.85, 0.9, 0.9), vec3(1.15, 1.12, 0.92), patch.g);
	}
	if (plain) {
		return texture(layers, vec3(uv * tex_scale, float(own))).rgb * tints[own];
	}
	// bare grounds meeting: where they blend by height the highest show, softly; a wandering border mixes by each
	// ground's share (a share of 0 is 0.25 as baked)
	vec4 ids = texelFetch(ground_index, ivec2(t.x + t.x + 1, t.y), 0);
	bool heights = tile.g > 1.5;
	float grain = heights ? 0.3 : 0.0;
	float found = heights ? 0.002 : 0.253;
	vec4 a = vec4(0.0, 0.0, 0.0, -10.0);
	vec4 b = a;
	vec4 c = a;
	if (baked.g > found) {
		a = _bare(ids.r, uv, baked.g, grain);
	}
	if (baked.b > found) {
		b = _bare(ids.g, uv, baked.b, grain);
	}
	if (baked.a > found) {
		c = _bare(ids.b, uv, baked.a, grain);
	}
	vec3 high = vec3(a.a, b.a, c.a);
	vec3 w = max(high - (heights ? max(high.x, max(high.y, high.z)) - 0.16 : 0.0), vec3(0.0));
	return (a.rgb * w.x + b.rgb * w.y + c.rgb * w.z) / max(w.x + w.y + w.z, 0.0001);
}
