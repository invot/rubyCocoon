shader_type spatial;
// The cliff faces between the levels of the overworld ground (terrain.gdshader), and the pieces drawn with them: the
// rounded lip of the ground above, the soil under a turf's edge and the shadow the turf lays at its foot.

#include "res://scripts/gfx/ground_surface.gdshaderinc"
#include "res://scripts/gfx/ground_lookup.gdshaderinc"
#include "res://scripts/gfx/ground_noise.gdshaderinc"

// (terrain_mesh.gd build) the biome's rock (WorldDB.CLIFF_LOOKS) in cliff_tint, darker towards the foot (COLOR.r: 0 at
// the rock's top, 1 at its foot), under a rounded lip of the ground above (COLOR.g 1; COLOR.ba the way the face looks).
// The turf's edges (COLOR.g 0.5) show the soil under the grass, and lay a shadow on the ground at their foot (COLOR.g
// 0.2: COLOR.r 1 at the foot, 0 where it fades out). UV runs along the cliff and down from its top, in units. Retaining
// walls (no cliff_tex) are the rock_layer ground texture instead.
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

void fragment() {
	// (the see-through patch, as on the ground)
	if (hole.w > 0.5 && wpos.y > hole.y + 0.3 && PROJECTION_MATRIX[3][3] < 0.5
			&& length(wpos.xz - CAMERA_POSITION_WORLD.xz) < length(hole.xz - CAMERA_POSITION_WORLD.xz) - 0.4
			&& _dissolved(PROJECTION_MATRIX * vec4(VERTEX, 1.0), FRAGCOORD.xy, vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0))) {
		discard;
	}
	vec3 n = abs(wnorm);
	vec2 uv = n.y > 0.6 ? wpos.xz : (n.x > n.z ? vec2(wpos.z, -wpos.y) : vec2(wpos.x, -wpos.y));
	if (COLOR.g > 0.5) {
		// the lip (and the flat cap over a bare edge): the ground just back from the edge, coloured exactly as that
		// ground is, mapped from above, rolling over the top (back far enough to be on the top past the lip's reach)
		int own;
		vec3 col = _ground(gpos - (COLOR.ba * 2.0 - 1.0) * 0.32, wpos.xz, own);
		// its underside, turned away from the sky, a little darker
		ALBEDO = col * mix(0.72, 1.0, clamp(wnorm.y * 1.5 + 0.5, 0.0, 1.0));
	} else if (COLOR.g > 0.25) {
		// the soil under the turf's edge: darker in under the lip, a little uneven
		ALBEDO = turf_soil * (0.8 + 0.3 * vnoise(vec2(cuv.x * 6.0, wpos.y * 4.0))) * mix(0.7, 1.0, COLOR.r);
	} else if (COLOR.g > 0.1) {
		// the turf's shadow on the ground at its foot: the ground as it is, darker towards the turf
		int own = _layer_at(gpos);
		vec3 col = texture(layers, vec3(uv * tex_scale, float(own))).rgb * tints[own];
		ALBEDO = col * mix(1.0, 0.62, smoothstep(0.0, 1.0, COLOR.r));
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
	// The original cliff texture stays visible through the fall, with just a cool wet lift on that face.
	if (COLOR.g > 0.04 && COLOR.g < 0.1) {
		ALBEDO = mix(ALBEDO * 1.08, vec3(0.16, 0.32, 0.46), 0.12);
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.2;
}
