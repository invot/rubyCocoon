shader_type canvas_item;
render_mode unshaded;

uniform sampler2D walkway : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D trails : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D fog : filter_linear_mipmap, repeat_disable;
const float UNEXPLORED_OPACITY = 0.5;

void fragment() {
	// The chart already contains the illustrations. Fade the whole print, including the dotted paths, once.
	vec4 bridge = texture(walkway, UV);
	vec4 paths = texture(trails, UV);
	COLOR.rgb = mix(COLOR.rgb, bridge.rgb, bridge.a);
	COLOR.rgb = mix(COLOR.rgb, paths.rgb, paths.a);
	// The cutouts include pale paper and sea around the ink. Keep those continuous across their edges.
	float ink = 1.0 - smoothstep(0.55, 0.79, dot(COLOR.rgb, vec3(0.299, 0.587, 0.114)));
	COLOR.a *= mix(1.0, UNEXPLORED_OPACITY, texture(fog, UV).a * ink);
}
