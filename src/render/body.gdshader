// 영웅 · 장수의 몸과 무기(Godot 스킨으로 움직임). 메시: COLOR = (바탕색 sRGB, a = 편 색 비율), CUSTOM0 = (쉬는 자세 위치, 무늬 번호), UV2 = 겉면 좌표(garb.gd)
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, cull_disabled;

#include "res://src/render/garb_pattern.gdshaderinc"
#include "res://src/render/drape.gdshaderinc"

uniform vec4 team_col : source_color = vec4(0.70, 0.15, 0.12, 1.0);
uniform float flash = 0.0;
uniform vec3 hair_col : source_color = vec3(0.10, 0.095, 0.09);

uniform vec3 skin_col : source_color = vec3(0.80, 0.62, 0.48);
uniform vec3 collar_col : source_color = vec3(0.45, 0.10, 0.12);
global uniform float near_k;
uniform float near_cut = 0.0;                                       // 카메라가 이보다 가까우면 걷는다(깃대가 한신을 가리지 않게)
uniform vec3 cord_col : source_color = vec3(0.45, 0.10, 0.12);      // 갑옷을 엮은 끈 · 비늘의 테 · 옷단의 가는 선

varying vec3 v_rest;
varying float v_pat;
varying vec2 v_uv;

void vertex() {
	v_rest = CUSTOM0.xyz;
	v_pat = CUSTOM0.w;
	v_uv = UV2;
	if (draped && v_pat > 19.5) {
		dr_place(v_rest, fract(v_pat), VERTEX, NORMAL);
	}
}

// 목의 살빛: 턱 밑은 그늘진다
vec3 neck_skin(vec3 p) {
	return skin_col * mix(0.66, 1.0, smoothstep(1.525, 1.605, p.y + 0.10 * max(0.0, -p.z)));
}

void fragment() {
	if (near_cut > 0.0 && !IN_SHADOW_PASS && -VERTEX.z < near_cut * near_k) {
		float n = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
		if (n >= smoothstep(near_cut * near_k * 0.8, near_cut * near_k, -VERTEX.z)) { discard; }
	}
	vec3 base = mix(bp_srgb(COLOR.rgb), team_col.rgb, COLOR.a);
	int id = int(v_pat + 0.5);
	vec3 col;
	if (id == 37) {
		col = gp_robe(base, v_uv, v_rest, collar_col, cord_col);
	} else if (id >= 20) {
		col = gp_fill(id, base, v_uv, v_rest, NORMAL, cord_col, cord_col, vec3(0.02, 0.016, 0.014));
	} else if (id == 6) {
		col = soldier_head(v_rest, base, hair_col);
	} else {
		col = body_pattern(base, v_rest, v_pat);
	}
	if (id >= 20 && !FRONT_FACING) {
		col *= 0.42;      // 치마와 소매의 안쪽은 어둡다
	}
	if (v_pat > 3.7 && v_pat < 3.9) {
		// 입체 얼굴을 붙인 머리: 이마 위 · 뒤통수 · 귀 위가 머리카락
		vec3 q = v_rest;
		float x2 = q.x * q.x;
		float line = 1.743 - 0.68 * x2 - 1400.0 * x2 * x2;          // 얼굴 그림의 위 테두리 밑까지 내려야 살빛 줄이 비치지 않는다
		float top = smoothstep(line - 0.002, line + 0.002, q.y);
		float back = (1.0 - smoothstep(-0.020, -0.012, q.z)) * smoothstep(1.592, 1.604, q.y);
		float side = smoothstep(1.692, 1.698, q.y) * (1.0 - smoothstep(0.050, 0.060, q.z));
		// 귀 앞으로 내려온 살쩍: 아래로 갈수록 가늘다
		float burn = smoothstep(0.012, 0.016, q.z - (1.700 - q.y) * 0.22) * smoothstep(1.650, 1.658, q.y) * (1.0 - smoothstep(0.050, 0.060, q.z));
		float comb = bp_noise(vec2(atan(q.x, q.y - 1.70) * 26.0, q.z * 9.0)) * 0.6 + bp_noise(vec2(atan(q.x, q.y - 1.70) * 70.0, q.z * 14.0)) * 0.4;
		col = mix(neck_skin(q), hair_col * mix(mix(0.55, 0.86, hair_col.g), mix(1.6, 1.0, hair_col.g), smoothstep(0.35, 0.80, comb)), max(max(top, burn), max(back, side)));
	}
	ALBEDO = gp_flash(col, flash);
	EMISSION = gp_glow(col, flash);
	ROUGHNESS = 0.8;
}
