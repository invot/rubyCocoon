shader_type spatial;
// Roofs for Cocoon Cove's kit houses (cove_buildings.gd): painted, weathered shingles (or the dock shacks' rusty
// corrugated tin), the detail all in the texture. The kit paints a roof one flat red; here the texture is laid from the
// world along each slope, courses level with the eaves, so it fits whatever the kit's UVs do.

// the kit's palette, and whether this surface is coloured from it (else `clay` alone)
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_atlas = true;
// the roof's paint
uniform vec4 clay : source_color = vec4(0.64, 0.26, 0.2, 1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
// world units one texture repeat covers, along the eave and down the slope
uniform vec2 span = vec2(1.9, 1.9);

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

uniform float building_opacity = 1.0;

void fragment() {
	// Screen-door coverage keeps the opaque pipeline and hides interior surfaces.
	if (fract(dot(floor(FRAGCOORD.xy), vec2(0.754877666, 0.569840296))) >= building_opacity) discard;
	vec3 base = use_atlas ? texture(atlas, UV).rgb : clay.rgb;
	// the kit's roof reds; anything else on this surface keeps its own colour
	float red = use_atlas ? clamp((base.r - max(base.g, base.b) * 1.6) * 6.0, 0.0, 1.0) : 1.0;
	vec3 n = normalize(wnorm);
	float flat_len = length(n.xz);
	// along the eave and down the slope (a level top is laid north to south)
	vec2 level = flat_len > 0.05 ? n.xz / flat_len : vec2(0.0, 1.0);
	vec3 across = vec3(-level.y, 0.0, level.x);
	vec3 slope = normalize(vec3(level.x * n.y, -flat_len, level.y * n.y));
	vec2 uv = vec2(dot(wpos, across), flat_len > 0.05 ? dot(wpos, slope) : wpos.z) / span;
	vec3 tex = texture(albedo_tex, uv).rgb;
	vec2 bump = texture(normal_tex, uv).xy * 2.0 - 1.0;
	// only faces that look up are roofed; edges and ends take the plain paint, a little deeper
	float roof = red * smoothstep(0.12, 0.3, n.y);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + (across * bump.x - slope * bump.y) * roof), 0.0)).xyz);
	ALBEDO = mix(mix(base, clay.rgb * 0.8, red), clay.rgb * tex * 1.15, roof);
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
}
