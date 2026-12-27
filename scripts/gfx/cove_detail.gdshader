shader_type spatial;
// Cocoon Cove's building detail (cove_details.gd): a tileable colour and normal map laid over the world from three
// sides, tinted by the mesh's vertex colour. One shader for tiles, stone, timber, tin, leaves and lamp glass.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
// repeats per world unit
uniform float uv_scale = 0.8;
uniform float bump = 1.0;
uniform float rough = 0.9;
uniform float glow = 0.0;
// 1 for the building kit's vertex colours, authored as sRGB
uniform float linearize = 0.0;
uniform float building_opacity = 1.0;
// for meshes without vertex colours
uniform vec4 tint : source_color = vec4(1.0);

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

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
	vec2 tx = (texture(normal_tex, ux).xy * 2.0 - 1.0) * bump;
	vec2 ty = (texture(normal_tex, uy).xy * 2.0 - 1.0) * bump;
	vec2 tz = (texture(normal_tex, uz).xy * 2.0 - 1.0) * bump;
	vec3 bent = normalize(n + vec3(0.0, tx.y, tx.x) * w.x + vec3(ty.x, 0.0, -ty.y) * w.y + vec3(tz.x, tz.y, 0.0) * w.z);
	NORMAL = normalize((VIEW_MATRIX * vec4(bent, 0.0)).xyz);
	ALBEDO = mix(COLOR.rgb, pow(COLOR.rgb, vec3(2.2)), linearize) * tint.rgb * tex;
	EMISSION = COLOR.rgb * glow;
	ROUGHNESS = rough;
	SPECULAR = 0.2;
}
