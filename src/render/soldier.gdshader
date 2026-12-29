// 병사(MultiMesh) — 사람 모델을 셰이더에서 직접 움직인다(GPU 스킨).
// 메시: VERTEX = 쉬는 자세(T자) 위치, CUSTOM0 = 뼈 번호 4개, CUSTOM1 = 무게 4개, COLOR = (바탕색 sRGB, a = 편 색 비율), UV.x = 무늬 번호
// 뼈 행렬 그림(anim_tex): 가로 = 뼈마다 3칸(3×4 행렬의 행), 세로 = 구운 장면(mannequin.gd bake)
// 인스턴스 INSTANCE_CUSTOM = (동작, 동작 시간, 무작위, 편 + 번쩍임 0~0.99)
// 동작: 0 서기, 1 걷기, 2 공격, 3 맞음, 4 쓰러짐, 5 패주, 6 날아감
// clip[동작] = (첫 줄, 장면 수, 길이 초, 방식) — 방식 0 스스로 되풀이, 1 시간값으로 되풀이, 2 한 번(시간값 0~1)
// clip2[동작] = (끝 비율, 타격 때(동작 비율), 타격 때(게임 비율), -) — 한 번 하는 동작을 게임 시간에 맞춰 늘이고 줄임
// UV = (무늬 번호, 묶음: 1 무기 — 달아날 때 버림 · 2~4 머리쓰개 갈래 — 병사마다 하나만 남긴다), UV2 = 겉면 좌표(무늬마다 뜻이 다름, garb.gd)
// 편 색을 받는 정점(COLOR.a > 0)은 바탕색의 붉은 값 / 0.6이 밝기의 곱이다(겹친 자리의 그늘)
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, cull_disabled;

#include "res://src/render/garb_pattern.gdshaderinc"

uniform sampler2D anim_tex : filter_nearest, repeat_disable;
uniform vec4 clip[8];
uniform vec4 clip2[8];
uniform vec4 han_col : source_color = vec4(0.70, 0.16, 0.12, 1.0);
uniform vec4 zhao_col : source_color = vec4(0.93, 0.91, 0.86, 1.0);
// 찰갑 색: 한은 검은 옻칠, 조는 바랜 가죽빛(멀리서 흰 옷과 검은 갑옷이 얼룩져 보이지 않게)
uniform vec4 han_armor : source_color = vec4(0.12, 0.11, 0.10, 1.0);
uniform vec4 zhao_armor : source_color = vec4(0.40, 0.38, 0.34, 1.0);
uniform vec4 flash_col : source_color = vec4(1.0, 0.96, 0.88, 1.0);
uniform vec4 hair_col : source_color = vec4(0.07, 0.06, 0.06, 1.0);
uniform float no_flip = 0.0;      // 1 = 기병(날아갈 때 통째로 구르지 않음)
uniform vec2 head_mix = vec2(0.4, 0.75);   // 머리쓰개 세 갈래의 몫(누적)
uniform float horse_from = 1000000.0;      // 이 번호부터는 말의 뼈: 쉬는 자리를 모델 공간에서 서 있는 말(미터)로 바꾼다
uniform vec4 shield_line : source_color = vec4(0.10, 0.07, 0.06, 1.0);
uniform float rough = 0.8;                // 지도의 군사는 0.07(먹선을 거의 뺀다 — map_post.gdshader)

varying vec3 v_rest;
varying vec3 v_col;
varying flat float v_flash;
varying flat float v_pat;
varying flat vec3 v_tc;
varying flat vec3 v_rnd;      // 병사마다 다른 값 셋

varying vec2 v_uv;

mat4 bone_mat(int b, int row) {
	vec4 r0 = texelFetch(anim_tex, ivec2(b * 3, row), 0);
	vec4 r1 = texelFetch(anim_tex, ivec2(b * 3 + 1, row), 0);
	vec4 r2 = texelFetch(anim_tex, ivec2(b * 3 + 2, row), 0);
	return mat4(vec4(r0.x, r1.x, r2.x, 0.0), vec4(r0.y, r1.y, r2.y, 0.0), vec4(r0.z, r1.z, r2.z, 0.0), vec4(r0.w, r1.w, r2.w, 1.0));
}

mat3 rot_x(float a) {
	float c = cos(a);
	float s = sin(a);
	return mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, c, s), vec3(0.0, -s, c));
}

mat3 rot_z(float a) {
	float c = cos(a);
	float s = sin(a);
	return mat3(vec3(c, s, 0.0), vec3(-s, c, 0.0), vec3(0.0, 0.0, 1.0));
}

void vertex() {
	float anim = INSTANCE_CUSTOM.x;
	float t = INSTANCE_CUSTOM.y;
	float rnd = INSTANCE_CUSTOM.z;
	float team = floor(INSTANCE_CUSTOM.w + 0.001);
	v_flash = fract(INSTANCE_CUSTOM.w + 0.001);
	int ai = clamp(int(anim + 0.5), 0, 7);
	if (t < -0.5) {
		t = clamp(fract(TIME / 2.4 - t) * 1.7, 0.0, 1.0);          // 지도의 병영: 구령에 맞춰 되풀이한다(-1 - 어긋남)
	}
	vec4 c = clip[ai];
	float n = max(c.y, 1.0);
	float mode = c.w;
	float f;
	if (mode < 0.5) {
		f = fract(TIME / max(c.z, 0.01) + rnd) * n;
	} else if (mode < 1.5) {
		f = fract(t) * n;
	} else {
		float u = clamp(t, 0.0, 1.0);
		vec4 c2 = clip2[ai];
		if (c2.z > 0.0) {
			u = u < c2.z ? u / c2.z * c2.y : c2.y + (u - c2.z) / (1.0 - c2.z) * (c2.x - c2.y);
		} else {
			u *= c2.x;
		}
		f = u * (n - 1.0);
	}
	float f0 = floor(f);
	float fr = f - f0;
	float f1 = mode < 1.5 ? mod(f0 + 1.0, n) : min(f0 + 1.0, n - 1.0);
	int r0 = int(c.x + f0 + 0.5);
	int r1 = int(c.x + f1 + 0.5);
	ivec4 bi = ivec4(CUSTOM0 + 0.5);
	vec4 bw = CUSTOM1;
	mat4 m = mat4(0.0);
	for (int k = 0; k < 4; k++) {
		if (bw[k] > 0.001) {
			m += (bone_mat(bi[k], r0) * (1.0 - fr) + bone_mat(bi[k], r1) * fr) * bw[k];
		}
	}
	v_rest = CUSTOM0.x > horse_from - 0.5 ? vec3(VERTEX.x, VERTEX.z, -VERTEX.y) * 31.0 : VERTEX;
	v_uv = UV2;
	vec3 v = (m * vec4(VERTEX, 1.0)).xyz;
	vec3 nr = mat3(m) * NORMAL;
	if (ai == 6 && no_flip < 0.5) {
		// 날아감: 허리를 축으로 뒤로 한 바퀴 구르고(땅에 닿을 때 제자리), 옆으로 조금 비튼다
		float u = clamp(t, 0.0, 1.0);
		vec3 base = vec3(0.0, 0.9, 0.0);
		mat3 rb = rot_x(-6.2831853 * u) * rot_z(sin(3.14159265 * u) * (rnd - 0.5) * 1.2);
		v = rb * (v - base) + base;
		nr = rb * nr;
	}
	if (ai == 5 && UV.y > 0.5 && UV.y < 1.5) {
		v = vec3(0.0);  // 달아나는 병사는 무기를 버렸다
	}
	v_rnd = vec3(fract(rnd * 7.31 + 0.11), fract(rnd * 13.73 + 0.37), fract(rnd * 29.17 + 0.71));
	if (UV.y > 1.5) {
		float pick = v_rnd.x < head_mix.x ? 2.0 : (v_rnd.x < head_mix.y ? 3.0 : 4.0);
		if (abs(UV.y - pick) > 0.5) {
			v = vec3(0.0);
		}
	}
	if (no_flip < 0.5) {
		v *= vec3(mix(0.975, 1.045, v_rnd.z), mix(0.960, 1.045, v_rnd.y), mix(0.975, 1.045, v_rnd.z));
	}
	VERTEX = v;
	NORMAL = normalize(nr);
	vec3 tc = team < 0.5 ? han_col.rgb : zhao_col.rgb;
	v_tc = tc;
	v_pat = UV.x;
	// 옷은 병사마다 물이 조금씩 다르게 들었다
	vec3 dye = tc * mix(0.80, 1.10, v_rnd.y) * mix(vec3(1.0), vec3(1.10, 0.98, 0.90), v_rnd.z * 0.6);
	v_col = mix(bp_srgb(COLOR.rgb), dye * (COLOR.r / 0.6), COLOR.a);
	vec3 plate = team < 0.5 ? han_armor.rgb : zhao_armor.rgb;
	if (v_pat > 22.5 && v_pat < 24.5) {
		v_col = plate * (COLOR.r / 0.6) * mix(0.85, 1.15, v_rnd.y);
	}
	if (v_pat > 21.5 && v_pat < 22.5) {
		// 바지: 물들이지 않은 삼베 · 흙빛 · 쪽물 · 잿빛
		vec3 hemp = v_rnd.z < 0.40 ? vec3(0.30, 0.24, 0.165) : (v_rnd.z < 0.66 ? vec3(0.155, 0.110, 0.072) : (v_rnd.z < 0.84 ? vec3(0.070, 0.085, 0.105) : vec3(0.175, 0.165, 0.150)));
		v_col = hemp * (COLOR.r / 0.6);
	}
	if (v_pat > 6.5 && v_pat < 7.5) {
		// 말 털빛: 밤색 · 검은빛 · 잿빛 · 누런빛
		vec3 coat = rnd < 0.45 ? vec3(0.105, 0.047, 0.023) : (rnd < 0.7 ? vec3(0.022, 0.018, 0.016) : (rnd < 0.86 ? vec3(0.19, 0.175, 0.155) : vec3(0.2, 0.115, 0.05)));
		v_col = coat;
	}
}

// 흙먼지: 정강이와 밑단에 앉는다
vec3 dusty(vec3 c, vec3 p) {
	float k = smoothstep(0.86, 0.10, p.y) * mix(0.10, 0.62, v_rnd.x) * mix(0.55, 1.0, bp_noise(p.xy * 13.0 + p.zz * 9.0));
	return mix(c, vec3(0.36, 0.27, 0.17) * mix(0.55, 1.0, dot(c, vec3(1.2))), k * 0.62);
}

void fragment() {
	vec3 col;
	int id = int(v_pat + 0.5);
	if (id >= 20) {
		vec2 s = v_uv;
		if (id == 20) {
			col = gp_tunic(v_col, v_rest, s, mix(v_tc * 0.20, vec3(0.030, 0.022, 0.018), 0.5), vec3(0.62, 0.55, 0.43), vec3(0.45, 0.28, 0.15));
			if (v_pat > 20.2) {
				// 살통 끈: 오른 어깨에서 왼 허리로 몸을 한 바퀴 두른다
				float d = abs(0.805 * v_rest.x + 0.593 * v_rest.y - 0.781);
				col = mix(col, vec3(0.040, 0.024, 0.016) * mix(0.8, 1.5, bp_noise(s * 60.0)), 1.0 - smoothstep(0.0165, 0.0180, d));
				col *= mix(0.55, 1.0, smoothstep(0.0, 0.007, abs(d - 0.0200)));
			}
		} else if (id == 26) {
			col = gp_shield(v_col, shield_line.rgb, vec2(v_rest.x - 0.60, v_rest.z + 0.07), s.x);
		} else {
			col = gp_fill(id, id == 30 ? v_col * mix(0.72, 1.25, v_rnd.x) : v_col, s, v_rest, NORMAL, v_tc * 0.80, vec3(0.42, 0.28, 0.11), shield_line.rgb);
			if (id == 21 || id == 22 || id == 30) {
				col = dusty(col, v_rest);
			}
		}
		if (!FRONT_FACING) {
			col = id == 26 ? vec3(0.105, 0.062, 0.036) * mix(0.7, 1.15, bp_noise(vec2(v_rest.x * 70.0, v_rest.z * 7.0))) : col * 0.42;      // 방패의 뒤는 나무, 치마와 소매의 안쪽은 어둡게
		}
	} else if (id == 7) {
		col = gp_coat(v_col, v_rest, v_rnd);
	} else if (id == 6) {
		col = soldier_head(v_rest, v_col * mix(0.80, 1.10, v_rnd.z), hair_col.rgb);
	} else {
		col = v_col;
	}
	// 확 밝았다가 빨리 꺼진다. 끝까지 하얗게 덮으면 갑옷이 지워져 석고상처럼 보인다
	ALBEDO = mix(col, mix(flash_col.rgb, col * 2.4, 0.45), v_flash * v_flash * 0.85);
	ROUGHNESS = rough;
}
