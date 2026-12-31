// 영웅 · 장수의 몸과 무기(Godot 스킨으로 움직임). 메시: COLOR = (바탕색 sRGB, a = 편 색 비율), CUSTOM0 = (쉬는 자세 위치, 무늬 번호), UV2 = 겉면 좌표(garb.gd)
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, cull_disabled;

#include "res://src/render/relief.gdshaderinc"
#include "res://src/render/drape.gdshaderinc"
#include "res://src/render/hero_head.gdshaderinc"

uniform vec4 team_col : source_color = vec4(0.70, 0.15, 0.12, 1.0);
uniform float flash = 0.0;
uniform vec3 hair_col : source_color = vec3(0.10, 0.095, 0.09);

uniform vec3 skin_col : source_color = vec3(0.80, 0.62, 0.48);
uniform vec3 collar_col : source_color = vec3(0.45, 0.10, 0.12);
global uniform float near_k;
uniform float near_cut = 0.0;                                       // 카메라가 이보다 가까우면 걷는다(깃대가 한신을 가리지 않게)
uniform float sewn = 0.0;                                           // 옷단과 소맷부리에 금실로 수놓은 구름무늬(이름 있는 장수)
uniform vec3 cord_col : source_color = vec3(0.45, 0.10, 0.12);      // 갑옷을 엮은 끈 · 비늘의 테 · 옷단의 가는 선

// 블렌더로 빚어 구운 몸(tools/blender): 굴곡 · 그늘 · 닳은 자국. UV가 음수면 굽지 않은 자리(머리 · 손)
uniform bool baked = false;
uniform sampler2D bake_nrm : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D bake_mix : hint_default_white, filter_linear_mipmap_anisotropic;      // R 그늘 · G 밝기 · B 닳음 · A 끈과 금실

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

// 구운 몸의 빛깔과 재질. m = 구운 그림의 값
vec3 baked_col(int id, vec3 base, vec4 m, vec3 n, out vec4 mat) {
	float tone = m.g * 2.0;
	bool gold = base.r > base.b * 4.0 && base.g > base.r * 0.42;
	vec3 c;
	if (id == 23 || id == 24) {
		// 옻칠한 쇳조각: 모서리는 칠이 닳아 쇠가 드러나고, 붉은 끈이 조각을 엮는다
		c = base * tone * 1.22;
		c = mix(c, vec3(0.30, 0.285, 0.26) * tone, m.b * 0.80);
		c = mix(c, collar_col * 0.95 * (0.7 + 0.3 * tone), m.a * 0.92);
		mat = mix(mix(SH_LACQUER * vec4(0.30 + 0.36 * tone, 1.0, 1.0, 0.0), SH_STEEL * vec4(0.7, 1.0, 1.0, 0.0), m.b * 0.6), SH_CLOTH, m.a);
	} else if (id == 25 || (gold && (id == 21 || id == 38))) {
		// 금실로 마름모를 짠 비단 테두리
		// 못 박은 가죽 테두리(m.b): 쇠못과 닳은 가장자리
		c = mix(collar_col * 0.20, base * 0.80, m.a) * tone;
		c = mix(c, vec3(0.165, 0.150, 0.130) * tone, m.b * 0.90);
		mat = mix(SH_CLOTH, vec4(0.85, 0.50, 0.30, 0.0), max(m.a, m.b));
	} else if (id == 27 || id == 30) {
		c = base * tone;
		c = mix(c, c * 1.9 + vec3(0.012, 0.009, 0.006), m.b);
		mat = SH_LEATHER * vec4(1.6 - m.b, 1.0, 1.0, 0.0);
	} else if (id == 39 || id == 29) {
		c = gp_gilt(base, n) * mix(tone, 0.55, m.b * 0.6);
		mat = SH_GILT * vec4(1.0 - 0.6 * m.b, 1.0, 1.0, 0.0);
	} else if (id == 38) {
		c = gp_silk(base, v_uv) * tone;
		mat = SH_SILK;
	} else if (id == 32) {
		c = base * tone;
		mat = SH_HAIR;
	} else {
		c = base * tone;
		mat = SH_CLOTH;
	}
	return c;
}

void fragment() {
	if (near_cut > 0.0 && !IN_SHADOW_PASS && -VERTEX.z < near_cut * near_k) {
		float n = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
		if (n >= smoothstep(near_cut * near_k * 0.8, near_cut * near_k, -VERTEX.z)) { discard; }
	}
	vec3 base = mix(bp_srgb(COLOR.rgb), team_col.rgb, COLOR.a);
	int id = int(v_pat + 0.5);
	if (baked && id == 40 && UV.x < 0.0) { id = 41; }          // 구운 몸(assets/bodies)의 머리채는 옛 번호 40으로 적혀 있다(40은 고운 천 P_LINEN)
	vec3 col;
	vec4 bm = vec4(0.0);
	vec4 bmat = vec4(0.0);
	bool bk = baked && UV.x >= 0.0;
	vec3 bn = NORMAL;
	if (bk) {
		bm = texture(bake_mix, UV);
		vec2 t = texture(bake_nrm, UV).rg * 2.0 - 1.0;
		if (FRONT_FACING) {
			vec3 tu = normalize(TANGENT);
			bn = normalize(tu * t.x + cross(NORMAL, tu) * t.y + NORMAL * sqrt(max(0.02, 1.0 - dot(t, t))));
		}
		col = baked_col(id, base, bm, bn, bmat);
	} else if (id == 41) {
		// 빗어 올린 머리채(regalia.gd의 combed): 머리선은 한 올씩 성글게 풀린다(v_uv.y = 머리선에서 잰 길이)
		float a = v_uv.x * 6.2831853;
		float px = sh_px(VERTEX, PROJECTION_MATRIX[1][1], VIEWPORT_SIZE.y);
		float wisp = mix(0.5, hh_ring(a, 900.0, 1.0), 1.0 - smoothstep(0.0004, 0.0014, px)) * 0.65 + hh_ring(a, 230.0, 2.0) * 0.35;
		if (wisp > 0.16 + v_uv.y / 0.0125) { discard; }          // 머리선에서는 성글고 안으로 갈수록 빽빽하다
		col = hh_hair(v_rest, hair_col, sh_px(VERTEX, PROJECTION_MATRIX[1][1], VIEWPORT_SIZE.y));
	} else if (id == 37) {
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
	if (id >= 20 && id != 41 && !FRONT_FACING) {
		col *= 0.42;      // 치마와 소매의 안쪽은 어둡다
	}
	float hairy = 0.0;
	if (v_pat > 3.7 && v_pat < 3.9) {
		// 입체 얼굴을 붙인 머리: 얼굴의 둘레와 같은 셈(hero_head.gdshaderinc)
		hairy = hh_mask(v_rest);
		col = mix(hh_skin(v_rest, skin_col), hh_hair(v_rest, hair_col, sh_px(VERTEX, PROJECTION_MATRIX[1][1], VIEWPORT_SIZE.y)), hairy);
	}
	// 도드라짐과 재질: 가까울 때만 비늘 하나하나가 볼록하다(멀면 무늬의 빛으로 넉넉하다)
	vec4 mat = SH_CLOTH;
	vec2 tilt = vec2(0.0);
	vec3 n = NORMAL;
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	float close = 1.0 - smoothstep(0.0070, 0.0160, sh_px(VERTEX, PROJECTION_MATRIX[1][1], VIEWPORT_SIZE.y));
	sh_tan = vec3(0.0);
	if (bk) {
		n = bn;
		// 흙먼지: 장화와 옷단에 앉는다
		float dust = smoothstep(0.62, 0.10, v_rest.y) * smoothstep(0.35, 0.75, bp_noise(v_rest.xy * 17.0 + v_rest.zz * 13.0) * 0.6 + bm.r * 0.4);
		col = mix(col, vec3(0.20, 0.130, 0.075), dust * 0.42);
		mat = mix(mix(bmat, vec4(1.10, 0.58, 0.20, 0.0), gold), SH_CLOTH, dust * 0.7);
		col *= mix(0.42, 1.0, bm.r);
	} else if (id >= 20 && id != 41) {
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
		mat = mix(SH_SKIN, SH_HAIR, hairy);
	}
	if (id == 41 || hairy > 0.0) {
		// 머리카락의 빛은 공처럼 맺히지 않고 가닥을 따라 끊겨 흐른다
		float hk = id == 41 ? 1.0 : hairy;
		vec3 n0 = normalize(NORMAL);
		vec3 s = hh_strand(v_rest, sh_px(VERTEX, PROJECTION_MATRIX[1][1], VIEWPORT_SIZE.y));
		n = sh_bump(n, VERTEX, (s.x * 0.00035 + s.y * 0.0011 + s.z * 0.0016) * hk * close * smoothstep(0.12, 0.50, dot(n0, VIEW)));
		mat = mix(mat, hh_shine(s), hk);
		if (hk > 0.5) { sh_tan = hh_way(v_rest, VERTEX, n0, s.z); }
	}
	sh_mat = mat;
	NORMAL = n;
	AO = sh_dome(n, up) * (bk ? bm.r : 1.0);
	AO_LIGHT_AFFECT = 0.0;
	ALBEDO = gp_flash(col, flash);
	EMISSION = gp_glow(col, flash) + sh_rim(n, VIEW, up, col) + sh_env(n, VIEW, up, mat, col);
	ROUGHNESS = 0.8;
}
