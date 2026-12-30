// The tile map of ground layers and the lookup into it, for ground_bake.gdshader and the cliffs' turf shadow
// (terrain_cliff.gdshader). The ground itself reads only what was baked from it (ground_surface.gdshaderinc). Declare
// map_origin and map_size before including this.

// R = layer index / 255, one texel per tile, starting at `map_origin` (world x, z). On a diagonal cliff's tile
// (elevation.gd "/" or a backslash), B is its code (5-8: which half is high), R its high half's layer and G its low half's.
// On a tile with cut or filled corners (terrain_mesh.gd _prepare_corners: the grass's corners chamfered where a path
// bends round them, a path's corners filled where it bends inside the grass), B is 16 + the corners' bits (NW 1, NE 2,
// SE 4, SW 8) and G the layer in those corners.
uniform sampler2D kind_map : filter_nearest, repeat_disable;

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
