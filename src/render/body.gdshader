// 영웅 · 장수의 몸과 무기(Godot 스킨으로 움직임). 메시: COLOR = (바탕색 sRGB, a = 편 색 비율), CUSTOM0 = (쉬는 자세 위치, 무늬 번호), UV2 = 겉면 좌표(garb.gd)
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, cull_disabled;

#include "res://src/render/relief.gdshaderinc"
#include "res://src/render/drape.gdshaderinc"

uniform vec4 team_col : source_color = vec4(0.70, 0.15, 0.12, 1.0);
uniform float flash = 0.0;
uniform vec3 hair_col : source_color = vec3(0.10, 0.095, 0.09);

uniform vec3 skin_col : source_color = vec3(0.80, 0.62, 0.48);
uniform vec3 collar_col : source_color = vec3(0.45, 0.10, 0.12);
global uniform float near_k;
uniform float near_cut = 0.0;                                       // 카메라가 이보다 가까우면 걷는다(깃대가 한신을 가리지 않게)
uniform float sewn = 0.0;                                           // 옷단과 소맷부리에 금실로 수놓은 구름무늬(이름 있는 장수)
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
	float gold = 0.0;
	if (id == 21 && sewn > 0.5 && FRONT_FACING) {
		vec3 q = v_rest;
		if (abs(q.x) < 0.36 && q.y > 0.500 && q.y < 0.640) {
			// 옷자락: 금실 두 줄 사이에 구름이 돈다
			float a = atan(q.x, q.z) * 0.245;
			float cell = 0.0963;          // 둘레를 열여섯으로
			vec2 g = vec2(mod(a + 0.5 * cell, cell) - 0.5 * cell, q.y - 0.563);
			float dir = mod(floor((a + 0.5 * cell) / cell), 2.0) > 0.5 ? 1.0 : -1.0;
			gold = gp_curl(g, 0.030, dir);
			gold = max(gold, 1.0 - smoothstep(0.0026, 0.0044, abs(abs(q.y - 0.563) - 0.041)));
			vec2 dot2 = vec2(abs(g.x) - 0.5 * cell, g.y);
			gold = max(gold, 1.0 - smoothstep(0.0050, 0.0072, length(dot2)));
		} else if (abs(q.x) > 0.485 && abs(q.x) < 0.580 && q.y > 1.20) {
			// 소맷부리: 마름모를 엮은 띠
			float t = abs(q.x) - 0.533;
			float a = atan(q.y - 1.42, q.z + 0.03) / 6.2831853 * 12.0;
			float d = abs(abs(fract(a) - 0.5) * 0.052 + abs(t) - 0.018);
			gold = 1.0 - smoothstep(0.0022, 0.0040, d);
			gold = max(gold, 1.0 - smoothstep(0.0020, 0.0036, abs(abs(t) - 0.026)));
		}
		gold *= 1.0 - gp_fade(q.xy * 120.0, 0.9, 1.9);
		col = mix(col, cord_col * mix(0.72, 1.12, step(0.5, fract((q.x + q.y + q.z) * 230.0))), gold * 0.92);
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
	// 도드라짐과 재질: 가까울 때만 비늘 하나하나가 볼록하다(멀면 무늬의 빛으로 넉넉하다)
	vec4 mat = SH_CLOTH;
	vec2 tilt = vec2(0.0);
	vec3 n = NORMAL;
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	float close = 1.0 - smoothstep(0.0070, 0.0160, sh_px(VERTEX, PROJECTION_MATRIX[1][1], VIEWPORT_SIZE.y));
	sh_tan = vec3(0.0);
	if (id >= 20) {
		float h = gp_height(id, base, v_uv, v_rest, mat, tilt);
		if (close > 0.01) {
			n = sh_bump(n, VERTEX, h * close);
			n = normalize(n + vec3(tilt * close, 0.0));
		}
		mat.x *= mix(0.55, 1.0, close);
		mat = mix(mat, vec4(1.10, 0.58, 0.20, 0.0), gold);
	} else if (id == 9) {
		mat = SH_HAIR;
	} else if (id == 5) {
		mat = SH_GILT;
	} else if (id == 0) {
		mat = COLOR.r > COLOR.b * 1.25 && COLOR.a < 0.5 ? SH_SKIN : SH_CLOTH;
	} else {
		mat = SH_SKIN;
	}
	sh_mat = mat;
	NORMAL = n;
	AO = sh_dome(n, up);
	AO_LIGHT_AFFECT = 0.0;
	ALBEDO = gp_flash(col, flash);
	EMISSION = gp_glow(col, flash) + sh_rim(n, VIEW, up, col) + sh_env(n, VIEW, up, mat, col);
	ROUGHNESS = 0.8;
}
