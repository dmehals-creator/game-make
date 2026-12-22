// 영웅·장수 몸(Godot 스킨으로 움직임). 메시: COLOR = (바탕색 sRGB, a = 편 색 비율), CUSTOM0 = (쉬는 자세 위치, 무늬 번호)
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, cull_disabled;

#include "res://src/render/body_pattern.gdshaderinc"

uniform vec4 team_col : source_color = vec4(0.70, 0.15, 0.12, 1.0);
uniform float flash = 0.0;

varying vec3 v_rest;
varying float v_pat;

void vertex() {
	v_rest = CUSTOM0.xyz;
	v_pat = CUSTOM0.w;
}

void fragment() {
	vec3 base = mix(bp_srgb(COLOR.rgb), team_col.rgb, COLOR.a);
	vec3 col = body_pattern(base, v_rest, v_pat, 1.0);
	ALBEDO = mix(col, vec3(1.0, 0.96, 0.88), flash * 0.5);
	EMISSION = vec3(1.0, 0.95, 0.85) * flash * 0.8;
	ROUGHNESS = 0.8;
}
