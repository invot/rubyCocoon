shader_type spatial;
// The overworld ground. Each tile has a ground layer (grass, path, plaza...); borders between layers wander like a
// hand-painted map, softly blended over a narrow band, and each layer is coloured per biome. All of that is baked into
// textures once per map (ground_bake.gd), so a pixel here is a few texture reads. Flat ground is mapped from above and
// slopes from the side. The cliff faces between levels are terrain_cliff.gdshader's.
//
// Keep it small: see ground_surface.gdshaderinc.

#include "res://scripts/gfx/ground_surface.gdshaderinc"

void fragment() {
	// (the camera's view only: the sun's shadow pass looks straight down its own orthographic view; and only ground
	// truly in front of the player, nearer the camera across the map: a cliff rising just behind them leans toward the
	// tilted camera, but must stay whole, or what's inside it shows through)
	if (hole.w > 0.5 && wpos.y > hole.y + 0.3 && PROJECTION_MATRIX[3][3] < 0.5
			&& length(wpos.xz - CAMERA_POSITION_WORLD.xz) < length(hole.xz - CAMERA_POSITION_WORLD.xz) - 0.4
			&& _dissolved(PROJECTION_MATRIX * vec4(VERTEX, 1.0), FRAGCOORD.xy, vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0))) {
		discard;
	}
	vec3 n = abs(wnorm);
	vec2 uv = n.y > 0.6 ? wpos.xz : (n.x > n.z ? vec2(wpos.z, -wpos.y) : vec2(wpos.x, -wpos.y));
	int own;
	vec3 col = _ground(gpos, uv, own);
	if (scaraba_trail_open && (own == 3 || own == 1) && gpos.y >= 0.0 && gpos.y <= scaraba_size.y) {
		float trail = texture(scaraba_trail, gpos / scaraba_size).r;
		vec3 pale_sand = texture(layers, vec3(uv * tex_scale, 3.0)).rgb * tints[3] * vec3(1.33, 1.50, 1.73);
		col = mix(col, pale_sand, trail);
	}
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.2;
}
