// The ground's natural wander: every vertex of the ground and its water is pushed sideways a little, so paths, turf
// edges, banks and cliffs wind instead of running along the tile grid. The same sum as ground_warp.gd offset().
// `warp` is 0 (off) unless terrain_mesh.gd turns it on, with its mask of where the ground is held still.
uniform float warp = 0.0;
uniform sampler2D warp_mask : hint_default_white, filter_linear, repeat_disable;
uniform vec2 warp_origin = vec2(0.0);
uniform vec2 warp_cells = vec2(1.0);

// The sideways push at world (x, z) p, in world units.
vec2 ground_warp(vec2 p) {
	return vec2(sin(p.y * 1.45 + sin(p.x * 0.63) * 1.7), sin(p.x * 1.31 + 2.1 + sin(p.y * 0.57) * 1.7)) * 0.14
		+ vec2(sin((p.x + p.y) * 2.6 + 0.7), sin((p.x - p.y) * 2.3 + 4.2)) * 0.035
		// (a long slow swing, so a bank or a cliff many tiles long never runs ruled straight)
		+ vec2(sin(p.y * 0.43 + 1.3 + sin(p.x * 0.19) * 2.0), sin(p.x * 0.47 + 4.0 + sin(p.y * 0.23) * 2.0)) * 0.07;
}

// (two mask texels per tile, the first on the margined map's corner)
vec2 ground_warp_at(vec2 p) {
	if (warp <= 0.0) {
		return vec2(0.0);
	}
	vec2 uv = ((p - warp_origin) * 2.0 + 0.5) / warp_cells;
	return ground_warp(p) * warp * textureLod(warp_mask, uv, 0.0).r;
}
