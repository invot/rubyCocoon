shader_type canvas_item;
render_mode unshaded;

#include "res://scripts/ui/map_fog.gdshaderinc"

// TEXTURE is world_map.gd's fog sheet: the unexplored cutouts, gathered so overlaps don't darken twice.
void fragment() {
	vec4 art = texture(TEXTURE, UV);
	COLOR = vec4(fog_wash(art.rgb), art.a * FOG_OPACITY);
}
