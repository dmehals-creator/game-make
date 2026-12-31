// 병사(MultiMesh) — 사람 모델을 셰이더에서 직접 움직인다(GPU 스킨).
// 메시: VERTEX = 쉬는 자세(T자) 위치, CUSTOM0 = 뼈 번호 4개, CUSTOM1 = 무게 4개, COLOR = (바탕색 sRGB, a = 편 색 비율), UV.x = 무늬 번호
// 뼈 행렬 그림(anim_tex): 가로 = 뼈마다 3칸(3×4 행렬의 행), 세로 = 구운 장면(mannequin.gd bake)
// 인스턴스 INSTANCE_CUSTOM = (동작, 동작 시간, 무작위, 편 + 번쩍임 0~0.99)
// 동작: 0 서기, 1 걷기, 2 공격, 3 맞음, 4 쓰러짐, 5 패주, 6 날아감, 7 병기를 민다(쇠뇌병은 재기)
// clip[동작] = (첫 줄, 장면 수, 길이 초, 방식) — 방식 0 스스로 되풀이, 1 시간값으로 되풀이, 2 한 번(시간값 0~1)
// clip2[동작] = (끝 비율, 타격 때(동작 비율), 타격 때(게임 비율), -) — 한 번 하는 동작을 게임 시간에 맞춰 늘이고 줄임
// UV = (무늬 번호, 묶음: 1 무기 — 달아날 때 버림 · 2~4 머리쓰개 갈래 — 병사마다 하나만 남긴다), UV2 = 겉면 좌표(무늬마다 뜻이 다름, garb.gd)
// 편 색을 받는 정점(COLOR.a > 0)은 바탕색의 붉은 값 / 0.6이 밝기의 곱이다(겹친 자리의 그늘)
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, cull_disabled;

#include "res://src/render/relief.gdshaderinc"
#ifdef INK_HULL
#include "res://src/render/ink_hull.gdshaderinc"
#endif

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
uniform float riderless = 0.0;             // 1이면 말만 그린다(일기토: 탄 사람은 장수 인형)
uniform float horse_from = 1000000.0;      // 이 번호부터는 말의 뼈: 쉬는 자리를 모델 공간에서 서 있는 말(미터)로 바꾼다
uniform vec4 shield_line : source_color = vec4(0.10, 0.07, 0.06, 1.0);
uniform float stow = 0.0;                  // 1이면 병기를 미는 동안(7) 무기를 내려놓는다
uniform float lively = 1.0;                // 움직임의 결(12법칙): 0이면 옛 움직임 그대로(tests/visual/motion_view.gd)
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
			if (lively > 0.5) {
				// 당긴 자세에 머물다 맞는 순간에 가장 빠르게, 치고 나서 잠깐 머문다. 맞는 때(c2.z)는 그대로
				float a = u / c2.z;
				float b = (u - c2.z) / (1.0 - c2.z);
				u = u < c2.z ? pow(a, 1.7) * c2.z : c2.z + mix(b, b * b * (3.0 - 2.0 * b), 0.75) * (1.0 - c2.z);
			}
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
	if (lively > 0.5) {
		// 뼈가 아니라 몸 통째로 눌리고 늘어나고(부피는 그대로) 기운다: 발은 땅에 붙고 위로 갈수록 크게
		float sy = 1.0;
		float lean = 0.0;       // 앞(+Z)으로
		float side = 0.0;
		float who = 0.7 + 0.6 * fract(rnd * 17.3);
		if (ai == 0) {
			float w = TIME * (0.55 + 0.3 * fract(rnd * 5.7)) + rnd * 40.0;
			side = 0.016 * sin(w) + 0.006 * sin(w * 2.7);
			sy = 1.0 + 0.007 * sin(TIME * 1.9 + rnd * 31.0);
			lean = 0.012 * sin(w * 0.73 + 2.0);
		} else if (ai == 1 || ai == 5) {
			float ph = f / n * 12.5663706;
			sy = 1.0 + 0.020 * sin(ph) * who;
			lean = (ai == 5 ? 0.13 : 0.055) * who + 0.012 * sin(ph + 1.2);
			if (no_flip > 0.5) {
				// 말: 뻗을 때 길고 낮게, 모을 때 짧고 높게
				float g = sin(f / n * 6.2831853);
				sy = 1.0 + 0.030 * g;
				v.z *= 1.0 - 0.045 * g;
				lean = 0.02;
			}
		} else if (ai == 2) {
			float u = clamp(t, 0.0, 1.0);
			float hitu = max(clip2[ai].z, 0.3);
			float pre = smoothstep(0.0, 0.32, u) * (1.0 - smoothstep(hitu * 0.72, hitu, u));      // 움츠림
			float post = smoothstep(hitu * 0.80, hitu, u) * (1.0 - smoothstep(hitu + 0.10, 1.0, u));      // 내지름
			sy = 1.0 - 0.055 * pre * who + 0.035 * post;
			lean = (-0.085 * pre + 0.115 * post) * who * (no_flip > 0.5 ? 0.35 : 1.0);
		} else if (ai == 3) {
			float u = clamp(t, 0.0, 1.0);
			sy = 1.0 - 0.115 * sin(u * 9.0) * exp(-u * 3.6);
			lean = -0.16 * sin(3.14159265 * pow(u, 0.6)) * who * (no_flip > 0.5 ? 0.3 : 1.0);
		} else if (ai == 4) {
			sy = 1.0 - 0.10 * exp(-pow((clamp(t, 0.0, 1.0) - 0.82) * 14.0, 2.0));
		} else if (ai == 6) {
			// 날아가는 동안 몸이 늘어났다가 떨어지는 순간 납작
			float u = clamp(t, 0.0, 1.0);
			float air = sin(3.14159265 * u);
			sy = 1.0 + 0.07 * air - 0.12 * smoothstep(0.90, 0.985, u) * (1.0 - smoothstep(0.985, 1.0, u));
		}
		float up = max(v.y, 0.0);
		v.y *= sy;
		v.xz *= 1.0 / sqrt(sy);
		v.z += lean * up * (0.6 + 0.25 * up);
		v.x += side * up;
	}
	if ((ai == 5 || ai == 7 && stow > 0.5) && UV.y > 0.5 && UV.y < 1.5) {
		v = vec3(0.0);  // 달아나는 병사는 무기를 버렸다. 병기를 미는 병사는 내려놓았다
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
	vec3 dye = tc * mix(0.62, 1.12, v_rnd.y) * mix(vec3(1.0), vec3(1.10, 0.98, 0.90), v_rnd.z * 0.6);
	dye = mix(dye, vec3(dot(dye, vec3(0.3, 0.55, 0.15))) * vec3(1.15, 1.0, 0.86), 0.12 * v_rnd.x);          // 바랜 만큼도 저마다 다르다
	dye *= mix(vec3(1.0), vec3(0.47, 0.64, 0.76), smoothstep(0.10, 0.35, tc.r - tc.g));          // 꼭두서니로 물들인 깊은 붉은빛(잿빛을 섞으면 분홍으로 뜬다)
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
	if (riderless > 0.5 && CUSTOM0.x < horse_from - 0.5) {
		VERTEX = vec3(0.0);          // 한 점으로 모아 지운다
	}
#ifdef INK_HULL
	POSITION = ink_hull(VERTEX, NORMAL, v_rest, MODELVIEW_MATRIX, VIEW_MATRIX, PROJECTION_MATRIX, VIEWPORT_SIZE.y, 0.0078, 1.15, 0.014);
	if (IN_SHADOW_PASS || PROJECTION_MATRIX[3][3] > 0.5 || CUSTOM0.x < horse_from - 0.5) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	}
#endif
}

// 흙먼지: 정강이와 밑단에 앉는다
vec3 dusty(vec3 c, vec3 p) {
	float k = smoothstep(0.86, 0.10, p.y) * mix(0.10, 0.62, v_rnd.x) * mix(0.55, 1.0, bp_noise(p.xy * 13.0 + p.zz * 9.0));
	return mix(c, vec3(0.30, 0.20, 0.12) * mix(0.55, 1.0, dot(c, vec3(1.2))), k * 0.40);
}

void fragment() {
#ifdef INK_HULL
	ALBEDO = INK_LINE;
	ROUGHNESS = 0.765;
#else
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
		// 아래로 갈수록 먹이 짙다: 무리가 붉은 덩어리로 뭉치지 않고 한 사람씩 갈라져 보인다
		float low = smoothstep(1.35, 0.35, v_rest.y);
		col *= mix(vec3(1.10), vec3(0.50, 0.42, 0.44), low * (id == 26 ? 0.3 : 0.80));
		if (id == 21) {
			// 옷자락의 주름: 허리에서 밑단으로 갈수록 깊게 패인 먹 골
			float fa = atan(v_rest.x, v_rest.z);
			float fold = bp_noise(vec2(fa * 7.0 + v_rnd.x * 30.0, v_rest.y * 1.6)) * 0.62 + bp_noise(vec2(fa * 17.0 + 9.0, v_rest.y * 2.4)) * 0.38;
			col *= mix(1.0, mix(0.42, 1.22, smoothstep(0.28, 0.66, fold)), smoothstep(1.10, 0.75, v_rest.y));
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
	// 빛: 영웅과 같은 법(sheen). 수백 명이므로 비늘의 도드라짐은 코앞에서만, 번쩍임은 영웅보다 낮게
	vec4 mat = SH_SKIN;
	vec2 tilt = vec2(0.0);
	vec3 n = NORMAL;
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	sh_tan = vec3(0.0);
	if (id >= 20) {
		float close = 1.0 - smoothstep(0.0045, 0.0105, sh_px(VERTEX, PROJECTION_MATRIX[1][1], VIEWPORT_SIZE.y));
		float h = gp_height(id, v_col, v_uv, v_rest, mat, tilt);
		if (close > 0.01) {
			n = sh_bump(n, VERTEX, h * close);
			n = normalize(n + vec3(tilt * close, 0.0));
		}
		mat.x *= mix(0.30, 0.72, close);
	} else if (id == 7) {
		mat = vec4(0.16, 0.30, 0.10, 0.0);          // 말의 털: 등과 엉덩이에 옅은 윤기
	}
	sh_mat = mat;
	NORMAL = n;
	AO = sh_dome(n, up);
	AO_LIGHT_AFFECT = 0.0;
	EMISSION = sh_rim(n, VIEW, up, col) * (id == 7 ? 0.40 : 0.78) + sh_env(n, VIEW, up, mat, col) * 0.7;
	// 확 밝았다가 빨리 꺼진다. 끝까지 하얗게 덮으면 갑옷이 지워져 석고상처럼 보인다
	ALBEDO = mix(col, mix(flash_col.rgb, col * 2.4, 0.45), v_flash * v_flash * 0.85);
	ROUGHNESS = rough;
#endif
}
