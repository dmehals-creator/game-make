// 병사(MultiMesh) — 사람 모델을 셰이더에서 직접 움직인다(GPU 스킨).
// 메시: VERTEX = 쉬는 자세(T자) 위치, CUSTOM0 = 뼈 번호 4개, CUSTOM1 = 무게 4개, COLOR = (바탕색 sRGB, a = 편 색 비율), UV.x = 무늬 번호
// 뼈 행렬 그림(anim_tex): 가로 = 뼈마다 3칸(3×4 행렬의 행), 세로 = 구운 장면(mannequin.gd bake)
// 인스턴스 INSTANCE_CUSTOM = (동작, 동작 시간, 무작위, 편 + 번쩍임 0~0.99)
// 동작: 0 서기, 1 걷기, 2 공격, 3 맞음, 4 쓰러짐, 5 패주, 6 날아감
// clip[동작] = (첫 줄, 장면 수, 길이 초, 방식) — 방식 0 스스로 되풀이, 1 시간값으로 되풀이, 2 한 번(시간값 0~1)
// clip2[동작] = (끝 비율, 타격 때(동작 비율), 타격 때(게임 비율), -) — 한 번 하는 동작을 게임 시간에 맞춰 늘이고 줄임
// UV = (무늬 번호, 무기면 1: 달아날 때 버림)
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, cull_disabled;

#include "res://src/render/body_pattern.gdshaderinc"

uniform sampler2D anim_tex : filter_nearest, repeat_disable;
uniform vec4 clip[8];
uniform vec4 clip2[8];
uniform vec4 han_col : source_color = vec4(0.70, 0.16, 0.12, 1.0);
uniform vec4 zhao_col : source_color = vec4(0.93, 0.91, 0.86, 1.0);
// 찰갑 색: 한은 검은 옻칠, 조는 바랜 가죽빛(멀리서 흰 옷과 검은 갑옷이 얼룩져 보이지 않게)
uniform vec4 han_armor : source_color = vec4(0.12, 0.11, 0.10, 1.0);
uniform vec4 zhao_armor : source_color = vec4(0.40, 0.38, 0.34, 1.0);
uniform vec4 flash_col : source_color = vec4(1.0, 0.96, 0.88, 1.0);
uniform float plate_scale = 1.5;
uniform float head_style = 1.0;   // 1 = 두건(편 색), 0 = 맨머리(갓 아래 머리카락)
uniform vec4 hair_col : source_color = vec4(0.07, 0.06, 0.06, 1.0);
uniform float no_flip = 0.0;      // 1 = 기병(날아갈 때 통째로 구르지 않음)

varying vec3 v_rest;
varying vec3 v_col;
varying flat float v_flash;
varying flat float v_pat;
varying flat vec3 v_tc;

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
	v_rest = VERTEX;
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
	if (ai == 5 && UV.y > 0.5) {
		v = vec3(0.0);  // 달아나는 병사는 무기를 버렸다
	}
	VERTEX = v;
	NORMAL = normalize(nr);
	vec3 tc = team < 0.5 ? han_col.rgb : zhao_col.rgb;
	v_tc = tc;
	v_col = mix(bp_srgb(COLOR.rgb), tc, COLOR.a);
	v_pat = UV.x;
	if (v_pat > 0.5 && v_pat < 1.5) {
		v_col = team < 0.5 ? han_armor.rgb : zhao_armor.rgb;
	}
	if (v_pat > 6.5) {
		// 말 털빛: 밤색 · 검은빛 · 잿빛 · 누런빛
		vec3 coat = rnd < 0.45 ? vec3(0.105, 0.047, 0.023) : (rnd < 0.7 ? vec3(0.022, 0.018, 0.016) : (rnd < 0.86 ? vec3(0.19, 0.175, 0.155) : vec3(0.2, 0.115, 0.05)));
		v_col = coat;
		v_pat = 0.0;
	}
}

void fragment() {
	vec3 col;
	if (v_pat > 5.5) {
		col = head_color(v_rest, v_col, head_style > 0.5 ? v_tc * 0.92 : hair_col.rgb);
	} else {
		col = body_pattern(v_col, v_rest, v_pat, plate_scale);
	}
	// 확 밝았다가 빨리 꺼진다. 끝까지 하얗게 덮으면 갑옷이 지워져 석고상처럼 보인다
	ALBEDO = mix(col, mix(flash_col.rgb, col * 2.4, 0.45), v_flash * v_flash * 0.85);
	ROUGHNESS = 0.8;
}
