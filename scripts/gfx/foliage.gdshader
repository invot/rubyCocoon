shader_type spatial;
render_mode cull_back;
// The leaves of the trees, bushes and grass tufts (voxel_assets.gd gives it to every plant). The packs colour a plant
// from a palette: one flat green for a whole crown. Here the crown wears a painted leaf texture (foliage.png, laid on
// from the world's three sides so it never stretches), sunlit on top and deeper underneath, and every plant takes a
// shade of its own from where it stands: warmer or cooler, lighter or darker, so no two side by side match.
// Trunks and branches (the palette's browns) only take a little of the texture, as bark.
// Kept cheap for phones: three texture reads a pixel (the palette, and the leaves from two sides), and a plant's
// own shade is worked out in the vertex shader.

// the plant's own palette
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
// the leaf texture: grey, 0.5 on average
uniform sampler2D leaves : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
// leaf texture repeats per world unit
uniform float leaf_scale = 0.95;
// how far plants' colours stray from the palette's (0 = all alike)
uniform float vary = 1.0;
// Optional straw palette for the same solid grass blades in dry climates.
uniform vec4 straw : source_color = vec4(0.0);
// how far a plant's top leans downwind at the strongest gust, as a share of the plant's height (0 = still)
uniform float wind_strength = 0.0;
uniform float wind_base = 0.0;
uniform float wind_height = 1.0;

varying vec3 wpos;
varying vec3 wnorm;
// this plant's own shade, the same all over it
varying flat vec3 shade;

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

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// where this plant stands (its own place in a batch of them)
	vec3 plant = MODEL_MATRIX[3].xyz;
	vec2 id = floor(plant.xz * 16.0);
	float warmth = hash(id);
	float bright = hash(id + vec2(31.7, 5.3));
	// (and the land's: lighter and darker stretches of a wood)
	float drift = vnoise(plant.xz * 0.11 + vec2(3.0, 8.0));
	vec3 tint = mix(vec3(0.72, 0.93, 1.08), vec3(1.1, 1.0, 0.66), warmth * 0.75 + drift * 0.25);
	shade = mix(vec3(0.9), tint * mix(0.72, 1.0, bright), vary);
	if (wind_strength > 0.0) {
		// One wind for the whole map: every plant bends along the same line, mostly downwind (only a little back past
		// upright between gusts). Broad, slow gusts roll across the map, so a wood ripples one way, and a quicker
		// flutter rides on them.
		vec3 direction = vec3(0.8, 0.0, 0.6);
		float along = dot(plant, direction);
		float gust = 0.4 + sin(TIME * 0.9 - along * 0.16) * 0.45
			+ sin(TIME * 2.3 - along * 0.5) * 0.15;
		// The painted texture uses the rest pose above so it follows the bend.
		float height = clamp((VERTEX.y - wind_base) / wind_height, 0.0, 1.0);
		// (the lean is a share of the plant's own height in the world, so tall trees bend as much as tufts do)
		float tall = length(MODEL_MATRIX[1].xyz) * wind_height;
		vec3 axis_x = MODEL_MATRIX[0].xyz;
		vec3 axis_z = MODEL_MATRIX[2].xyz;
		vec2 local_direction = vec2(dot(direction, axis_x) / dot(axis_x, axis_x),
			dot(direction, axis_z) / dot(axis_z, axis_z));
		VERTEX.xz += local_direction * (gust * wind_strength * tall * height * height);
	}
}

void fragment() {
	vec3 base = texture(atlas, UV).rgb;
	// green is leaf, the rest wood
	float leafy = clamp((base.g - max(base.r * 1.02, base.b * 1.1)) * 10.0, 0.0, 1.0);
	base = mix(base, straw.rgb * mix(0.54, 1.0, base.g), straw.a);
	vec3 p = wpos * leaf_scale;
	// (the slopes are taken before a plane is chosen, so no line shows where the choice changes)
	vec3 dx = dFdx(p);
	vec3 dy = dFdy(p);
	// Laid on from the world's sides, but only the two each face looks most to: less the third one's share, which
	// makes the change from one pair to another seamless.
	vec3 n = abs(wnorm);
	bool no_x = n.x <= n.y && n.x <= n.z;
	bool no_z = !no_x && n.z <= n.y;
	n *= n;
	n *= n;
	n -= min(n.x, min(n.y, n.z)) * 0.99;
	vec2 share = vec2(no_x ? n.y : n.x, no_z ? n.y : n.z);
	vec2 a = no_x ? p.xz : p.zy;
	vec2 b = no_z ? p.xz : p.xy;
	vec4 slope_a = vec4(no_x ? dx.xz : dx.zy, no_x ? dy.xz : dy.zy);
	vec4 slope_b = vec4(no_z ? dx.xz : dx.xy, no_z ? dy.xz : dy.xy);
	// wood reads them stretched, as grain
	if (leafy < 0.5) {
		a = vec2(p.x + p.z, p.y * 0.3) * 1.4;
		b = a;
		slope_a = vec4(dx.x + dx.z, dx.y * 0.3, dy.x + dy.z, dy.y * 0.3) * 1.4;
		slope_b = slope_a;
	}
	float grain = dot(share, vec2(textureGrad(leaves, a, slope_a.xy, slope_a.zw).r,
		textureGrad(leaves, b, slope_b.xy, slope_b.zw).r)) / (share.x + share.y);
	// (the texture is soft and close to mid grey: drawn out to full light and shade)
	float t = smoothstep(0.3, 0.7, grain);
	// (the palette's greens are very bright: eased a little towards grey, and never lightened past them)
	vec3 leaf = mix(base, vec3(dot(base, vec3(0.3, 0.6, 0.1))), 0.14) * shade;
	// sunlit on top, yellower in the lightest leaves, deeper underneath
	float up = clamp(wnorm.y * 0.5 + 0.5, 0.0, 1.0);
	leaf *= mix(0.62, 1.14, t) * mix(0.74, 1.06, up);
	leaf *= mix(vec3(1.0), vec3(1.12, 1.07, 0.8), smoothstep(0.55, 0.85, t) * up * 0.6);
	ALBEDO = mix(base * mix(0.84, 1.1, grain), leaf, leafy);
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
