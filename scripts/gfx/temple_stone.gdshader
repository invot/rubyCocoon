shader_type spatial;
// The Beast Center's age (beast_temple.gd): its own shape and vertex colours, gently weathered (cozy, never gritty).
// Grey and pale stone takes a faint grain, the odd crack and streak and a little moss low on the walls; painted and
// gilded parts (anything with a strong colour) only take the grain, so the dome, banners and door stay clear.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float uv_scale = 0.75;

varying vec3 wpos;
varying vec3 wnorm;
varying vec3 lpos;

void vertex() {
	lpos = VERTEX;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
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
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// thin wandering lines between scattered cells, only here and there
float cracks(vec2 p) {
	p += vec2(vnoise(p * 2.3), vnoise(p * 2.3 + 7.0)) * 0.7;
	vec2 i = floor(p);
	float first = 8.0;
	float second = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = i + vec2(float(x), float(y));
			float d = distance(p, c + vec2(hash(c), hash(c + 17.0)));
			if (d < first) {
				second = first;
				first = d;
			} else {
				second = min(second, d);
			}
		}
	}
	return (1.0 - smoothstep(0.0, 0.035, second - first)) * smoothstep(0.52, 0.72, vnoise(p * 0.8 + 3.0));
}

uniform float building_opacity = 1.0;

void fragment() {
	// Screen-door coverage keeps the opaque pipeline and hides interior surfaces.
	if (fract(dot(floor(FRAGCOORD.xy), vec2(0.754877666, 0.569840296))) >= building_opacity) discard;
	vec3 n = normalize(wnorm);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec2 ux = vec2(wpos.z, -wpos.y) * uv_scale;
	vec2 uy = wpos.xz * uv_scale;
	vec2 uz = vec2(wpos.x, -wpos.y) * uv_scale;
	vec3 tex = texture(albedo_tex, ux).rgb * w.x + texture(albedo_tex, uy).rgb * w.y + texture(albedo_tex, uz).rgb * w.z;
	vec2 tx = texture(normal_tex, ux).xy * 2.0 - 1.0;
	vec2 ty = texture(normal_tex, uy).xy * 2.0 - 1.0;
	vec2 tz = texture(normal_tex, uz).xy * 2.0 - 1.0;
	vec3 bent = normalize(n + (vec3(0.0, tx.y, tx.x) * w.x + vec3(ty.x, 0.0, -ty.y) * w.y + vec3(tz.x, tz.y, 0.0) * w.z) * 0.35);
	NORMAL = normalize((VIEW_MATRIX * vec4(bent, 0.0)).xyz);

	// the vertex colour as authored (sRGB)
	vec3 authored = COLOR.rgb;
	float spread = max(authored.r, max(authored.g, authored.b)) - min(authored.r, min(authored.g, authored.b));
	float stone = 1.0 - smoothstep(0.14, 0.24, spread);
	vec3 base = pow(authored, vec3(2.2)) * mix(vec3(1.0), tex * 1.08, 0.15 + 0.25 * stone);

	// a warm, uneven patina
	float patch_ = vnoise(vec2(wpos.x + wpos.z, wpos.y) * 1.3);
	base *= mix(vec3(1.0), mix(vec3(0.97, 0.93, 0.85), vec3(1.14, 1.08, 0.96), patch_), stone);
	float face = vec2(wpos.x + wpos.z * 1.7, wpos.y).x;
	// rain streaks down the walls
	float streak = smoothstep(0.55, 0.85, vnoise(vec2(face * 5.0, wpos.y * 0.7))) * (1.0 - abs(n.y));
	base *= 1.0 - streak * 0.08 * stone;
	float crack = max(cracks(vec2(face, wpos.y) * 1.5), 0.0) * (1.0 - abs(n.y));
	base *= 1.0 - crack * 0.2 * stone;
	// moss creeping up from the ground and settling on the ledges
	float grow = vnoise(wpos.xz * 2.6 + wpos.y * 1.9) * 0.65 + vnoise(wpos.xz * 9.0 + wpos.y * 8.0) * 0.35;
	float low = (1.0 - smoothstep(0.15, 1.5, lpos.y)) * 0.3 + max(n.y, 0.0) * 0.08;
	// none on the doorstep: underfoot it reads as turf
	float moss = smoothstep(0.7, 0.84, grow + low - 0.12) * stone * smoothstep(0.22, 0.4, lpos.y);
	vec3 green = mix(vec3(0.07, 0.14, 0.03), vec3(0.2, 0.33, 0.07), vnoise(wpos.xz * 14.0 + wpos.y * 11.0));
	ALBEDO = mix(base, green * tex, moss);
	ROUGHNESS = 0.93;
	SPECULAR = 0.15;
}
