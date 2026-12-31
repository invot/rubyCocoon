shader_type canvas_item;
render_mode unshaded;

// Extend the cutout quad, keeping the illustration aligned with the printed sheet.
uniform vec4 ink : source_color = vec4(1.0, 0.73, 0.16, 1.0);
uniform float paper_scale = 1.0;
// 0 lies flat on the sheet, 1 is fully lifted (a touch over while it springs up).
uniform float lift = 1.0;
uniform sampler2D fog : hint_default_transparent, filter_linear, repeat_disable;
// Where this cutout sits on the sheet, in the fog's UVs.
uniform vec2 fog_origin = vec2(0.0);
uniform vec2 fog_span = vec2(1.0);

#include "res://scripts/ui/map_fog.gdshaderinc"

void vertex() {
	vec2 margin = (UV * 2.0 - 1.0) * 14.0;
	VERTEX += margin;
	UV += margin * TEXTURE_PIXEL_SIZE / paper_scale;
}

float coverage(vec2 uv, float alpha) {
	if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) {
		return 0.0;
	}
	return alpha;
}

void fragment() {
	vec2 pixel = TEXTURE_PIXEL_SIZE / paper_scale;
	float edge = 0.0;
	float glow = 0.0;
	for (int i = 0; i < 12; i++) {
		float angle = float(i) * TAU / 12.0;
		vec2 d = vec2(cos(angle), sin(angle)) * pixel;
		vec2 border = UV + d * 2.5;
		vec2 inner = UV + d * 6.0;
		vec2 outer = UV + d * 11.0;
		edge = max(edge, coverage(border, texture(TEXTURE, border).a));
		glow += coverage(inner, texture(TEXTURE, inner).a) + coverage(outer, texture(TEXTURE, outer).a) * 0.45;
	}
	vec4 paper = texture(TEXTURE, UV);
	paper.a = coverage(UV, paper.a);
	vec4 rim = mix(vec4(ink.rgb, clamp(glow * 0.115, 0.0, 0.94)), vec4(1.0, 0.97, 0.83, 1.0), edge);
	float fogged = texture(fog, fog_origin + clamp(UV, 0.0, 1.0) * fog_span).a * FOG_OPACITY;
	vec3 art = mix(paper.rgb * (1.0 + 0.05 * lift), fog_wash(paper.rgb), fogged);
	COLOR = mix(rim, vec4(art, 1.0), paper.a);
	// Fade the illustration and its glow together as the sticker settles onto the print.
	COLOR.a *= clamp(lift, 0.0, 1.0);
}
