// 백성(MultiMesh): 병사(soldier.gdshader)와 같은 방식으로 뼈 행렬 그림을 읽어 움직인다. 옷감의 빛깔 · 머리 모양 · 수염과 앞치마 · 들고 가는 것이 사람마다 다르다.
// 싸움터(folk.gdshader): INSTANCE_CUSTOM = (동작 번호, 걸음(0~1 한 바퀴) 또는 어긋남, 무작위 0~1, 들고 가는 것) — 자리와 걸음을 people.gd가 매 순간 적는다
// 지도(folk_map.gdshader, FOLK_MAP): INSTANCE_CUSTOM = (오가는 거리(m, 0이면 제자리), 빠르기(m/초), 무작위 0~1, 동작 + 32 × 들고 가는 것) — 한 번 적어 두면 시간만으로 오간다
// COLOR.a = 물들이는 자리: 1 저고리 · 0.7 치마와 바지 · 0.4 머릿수건과 띠 · 0.15 머리카락 · 0 제 빛깔
// UV = (무늬 번호, 묶음: 2~4 머리 갈래 · 5 수염과 앞치마 · 10+n 들고 가는 것 n)
#include "res://src/render/garb_pattern.gdshaderinc"

uniform sampler2D anim_tex : filter_nearest, repeat_disable;
uniform vec4 clip[24];                     // (첫 줄, 장면 수, 길이 초, 걸음에 맞추면 1)
uniform vec3 top_dye[8];
uniform vec3 low_dye[8];
uniform vec3 acc_dye[8];
uniform vec3 mix_head = vec3(0.5, 0.8, 0.5);
uniform vec4 hair_col : source_color = vec4(0.07, 0.06, 0.06, 1.0);
uniform float tall = 1.0;
uniform float big_head = 1.0;
uniform float head_bone = 0.0;
uniform int chest_bone = 0;
uniform float slim = 0.0;                  // 어깨를 좁힌다(미터)
uniform float small_hand = 1.0;
uniform int kind = 0;                      // 0 남정네 · 1 아낙 · 2 노인 · 3 아이
#ifdef FOLK_MAP
uniform float stride[24];                  // 걸음 한 바퀴에 나아가는 거리(m)
#endif

varying vec3 v_rest;
varying vec3 v_col;
varying flat float v_pat;
varying flat vec3 v_rnd;
varying flat vec3 v_acc;
varying flat float v_beard;
varying vec2 v_uv;

mat4 bone_mat(int b, int row) {
	vec4 r0 = texelFetch(anim_tex, ivec2(b * 3, row), 0);
	vec4 r1 = texelFetch(anim_tex, ivec2(b * 3 + 1, row), 0);
	vec4 r2 = texelFetch(anim_tex, ivec2(b * 3 + 2, row), 0);
	return mat4(vec4(r0.x, r1.x, r2.x, 0.0), vec4(r0.y, r1.y, r2.y, 0.0), vec4(r0.z, r1.z, r2.z, 0.0), vec4(r0.w, r1.w, r2.w, 1.0));
}

void vertex() {
	float rnd = INSTANCE_CUSTOM.z;
#ifdef FOLK_MAP
	float act = mod(INSTANCE_CUSTOM.w + 0.25, 32.0);
	float prop = floor((INSTANCE_CUSTOM.w + 0.25) / 32.0);
	float dist = INSTANCE_CUSTOM.x;
	float gone = TIME * INSTANCE_CUSTOM.y + rnd * 40.0;            // 걸은 거리
	float lap = fract(gone / max(dist * 2.0, 0.1));                // 가고 오는 한 바퀴
	float u_turn = lap < 0.5 ? 1.0 : -1.0;
	float along = dist > 0.05 ? (lap < 0.5 ? lap * 2.0 : 2.0 - lap * 2.0) - 0.5 : 0.0;
	int ai = clamp(int(act), 0, 23);
	vec4 c = clip[ai];
	float beat = c.w > 0.5 ? gone / max(stride[ai], 0.1) : rnd * 9.0;
#else
	float prop = INSTANCE_CUSTOM.w;
	vec4 c = clip[clamp(int(INSTANCE_CUSTOM.x + 0.5), 0, 23)];
	float beat = INSTANCE_CUSTOM.y;
#endif
	float n = max(c.y, 1.0);
	float f = (c.w > 0.5 ? fract(beat) : fract(TIME / max(c.z, 0.01) + beat)) * n;
	float f0 = floor(f);
	float fr = f - f0;
	int r0 = int(c.x + f0 + 0.5);
	int r1 = int(c.x + mod(f0 + 1.0, n) + 0.5);
	ivec4 bi = ivec4(CUSTOM0 + 0.5);
	vec4 bw = CUSTOM1;
	mat4 m = mat4(0.0);
	float on_head = 0.0;
	for (int k = 0; k < 4; k++) {
		if (bw[k] > 0.001) {
			m += (bone_mat(bi[k], r0) * (1.0 - fr) + bone_mat(bi[k], r1) * fr) * bw[k];
			on_head += abs(float(bi[k]) - head_bone) < 0.5 ? bw[k] : 0.0;
		}
	}
	v_rest = VERTEX;
	v_uv = UV2;
	vec3 neck = vec3(0.0, 1.545, -0.040);
	vec3 p = mix(VERTEX, neck + (VERTEX - neck) * big_head, on_head);
	float g = UV.y;
	float ax = abs(p.x);
	if (g < 9.5 && ax > 0.74) {
		vec3 wrist = vec3(sign(p.x) * 0.74, 1.434, -0.066);
		p = wrist + (p - wrist) * small_hand;
	}
	vec3 v = (m * vec4(p, 1.0)).xyz;
	if (g < 9.5 && on_head < 0.5) {
		// 팔을 가슴 쪽으로 조금 들여 어깨를 좁힌다
		float arm = smoothstep(0.075, 0.19, ax) * max(smoothstep(1.30, 1.40, p.y), step(0.29, ax));
		vec3 across = vec3(texelFetch(anim_tex, ivec2(chest_bone * 3, r0), 0).x, texelFetch(anim_tex, ivec2(chest_bone * 3 + 1, r0), 0).x, texelFetch(anim_tex, ivec2(chest_bone * 3 + 2, r0), 0).x);
		v -= across * sign(p.x) * slim * arm;
	}
	vec3 nr = mat3(m) * NORMAL;
	v_rnd = vec3(fract(rnd * 7.31 + 0.11), fract(rnd * 13.73 + 0.37), fract(rnd * 29.17 + 0.71));
	if (g > 9.5) {
		if (abs(g - 10.0 - prop) > 0.5) {
			v = vec3(0.0);
		}
	} else if (g > 4.5) {
		if (v_rnd.y > mix_head.z) {
			v = vec3(0.0);
		}
	} else if (g > 1.5) {
		float pick = v_rnd.x < mix_head.x ? 2.0 : (v_rnd.x < mix_head.y ? 3.0 : 4.0);
		if (abs(g - pick) > 0.5) {
			v = vec3(0.0);
		}
	}
	v *= tall * vec3(mix(0.96, 1.05, v_rnd.z), mix(0.95, 1.05, v_rnd.y), mix(0.96, 1.05, v_rnd.z));
#ifdef FOLK_MAP
	if (dist > 0.05) {
		v.xz *= u_turn;
		nr.xz *= u_turn;
		v.z += along * dist;
	}
#endif
	VERTEX = v;
	NORMAL = normalize(nr);
	v_pat = UV.x;
	v_beard = kind == 0 && v_rnd.y <= mix_head.z ? 1.0 : 0.0;
	vec3 top = bp_srgb(top_dye[int(fract(rnd * 5.17 + 0.23) * 7.999)]);
	vec3 low = bp_srgb(low_dye[int(fract(rnd * 11.9 + 0.57) * 7.999)]);
	v_acc = bp_srgb(acc_dye[int(fract(rnd * 17.3 + 0.41) * 7.999)]);
	float lit = COLOR.r / 0.6;
	float a = COLOR.a;
	v_col = bp_srgb(COLOR.rgb);
	if (a > 0.85) {
		v_col = top * lit;
	} else if (a > 0.55) {
		v_col = low * lit;
	} else if (a > 0.27) {
		v_col = v_acc * lit;
	} else if (a > 0.08) {
		v_col = hair_col.rgb * lit;
	}
	if (v_pat > 21.5 && v_pat < 22.5) {
		v_col = low * lit;
	}
}

// 흙먼지: 밑단과 발에 앉는다
vec3 dusty(vec3 c, vec3 p) {
	float k = smoothstep(0.70, 0.06, p.y) * mix(0.15, 0.60, v_rnd.x) * mix(0.5, 1.0, bp_noise(p.xy * 13.0 + p.zz * 9.0));
	return mix(c, vec3(0.36, 0.27, 0.17) * mix(0.55, 1.0, dot(c, vec3(1.2))), k * 0.60);
}

// 얼굴: 병사와 같은 붓 자국(눈 · 눈썹 · 입)에 나이와 사람됨을 조금 더한다
vec3 folk_face(vec3 skin, vec3 p) {
	float ax = abs(p.x);
	float front = smoothstep(0.05, 0.085, p.z);
	float young = kind == 3 ? 1.0 : 0.0;
	float lady = kind == 1 ? 1.0 : 0.0;
	float old = kind == 2 ? 1.0 : 0.0;
	float eye = (1.0 - smoothstep(0.008, 0.012 + 0.002 * young, abs(ax - 0.034))) * (1.0 - smoothstep(0.0035 + 0.0025 * young, 0.006 + 0.0035 * young, abs(p.y - 1.688)));
	float brow_y = 1.712 + (ax - 0.034) * mix(0.18, -0.10, max(max(lady, old), young)) + lady * 0.003 - 14.0 * lady * pow(ax - 0.034, 2.0);
	float thick = mix(1.0, 0.55, max(lady, young));
	float brow = (1.0 - smoothstep(0.013, 0.018, abs(ax - 0.036))) * (1.0 - smoothstep(0.0022 * thick, 0.0040 * thick + 0.0004, abs(p.y - brow_y)));
	float mouth = (1.0 - smoothstep(mix(0.013, 0.009, max(lady, young)), mix(0.019, 0.013, max(lady, young)), ax)) * (1.0 - smoothstep(0.0015 + 0.002 * lady, 0.003 + 0.0025 * lady, abs(p.y - 1.612 + 0.8 * young * ax * ax * 20.0)));
	vec3 c = skin;
	// 볼의 붉은 기(아이와 젊은 여인)
	float cheek = (1.0 - smoothstep(0.008, 0.026, length(vec2(ax - 0.050, p.y - 1.648)))) * front;
	c = mix(c, vec3(0.56, 0.20, 0.13), cheek * (0.30 * young + 0.16 * lady));
	// 노인의 주름: 눈가와 이마
	float line = (1.0 - smoothstep(0.0008, 0.0022, abs(p.y - 1.733 - 0.3 * ax * ax * 8.0))) * (1.0 - smoothstep(0.030, 0.040, ax));
	line = max(line, (1.0 - smoothstep(0.0008, 0.0022, abs(p.y - 1.640 + (ax - 0.030) * 1.3))) * smoothstep(0.022, 0.026, ax) * (1.0 - smoothstep(0.044, 0.050, ax)));
	c = mix(c, c * 0.62, line * old * front);
	vec3 brow_c = old > 0.5 ? hair_col.rgb * 0.8 : vec3(0.012, 0.010, 0.010);
	c = mix(c, brow_c, brow * front);
	c = mix(c, vec3(0.012, 0.010, 0.010), eye * front);
	c = mix(c, mix(c * 0.45, vec3(0.36, 0.055, 0.045), lady * 0.85), mouth * front);
	// 콧수염
	float mus = (1.0 - smoothstep(0.022, 0.030, ax)) * (1.0 - smoothstep(0.004, 0.008, abs(p.y - 1.626 + ax * 0.25)));
	c = mix(c, hair_col.rgb, mus * front * max(v_beard, old) * 0.85);
	return c;
}

vec3 folk_head(vec3 p) {
	vec3 skin = bp_srgb(vec3(0.72, 0.575, 0.435)) * mix(0.86, 1.10, v_rnd.z) * (kind == 1 || kind == 3 ? 1.12 : 1.0);
	float ax = abs(p.x);
	float h;
	if (kind == 1) {
		float line = 1.7490 - 16.0 * ax * ax;
		float top = smoothstep(line - 0.0025, line + 0.0025, p.y);
		float back = (1.0 - smoothstep(-0.008, 0.004, p.z)) * smoothstep(1.594, 1.602, p.y + 0.4 * max(0.0, p.z));
		float side = smoothstep(0.0665, 0.0700, ax) * (1.0 - smoothstep(0.036, 0.046, p.z)) * smoothstep(1.684, 1.692, p.y + 0.35 * max(0.0, -p.z));
		h = max(top, max(back, side));
	} else {
		float line = 1.744 - 9.0 * ax * ax + (kind == 3 ? -0.004 : 0.0) + (kind == 2 ? 0.014 : 0.0);
		float top = smoothstep(line - 0.003, line + 0.003, p.y);
		float back = (1.0 - smoothstep(-0.016, -0.004, p.z - max(0.0, 1.66 - p.y) * 0.35)) * smoothstep(1.606, 1.616, p.y);
		float side = smoothstep(0.062, 0.068, ax) * smoothstep(1.652, 1.664, p.y) * (1.0 - smoothstep(0.024, 0.034, p.z));
		h = max(top, max(back, side));
	}
	vec3 face = folk_face(skin, p);
	face *= mix(0.62, 1.0, smoothstep(1.555, 1.600, p.y)) * mix(0.86, 1.0, 1.0 - smoothstep(0.040, 0.080, ax) * (1.0 - smoothstep(1.66, 1.70, p.y)));
	vec3 strand = hair_col.rgb * mix(0.7, 1.6, smoothstep(0.30, 0.80, bp_noise(vec2(atan(p.x, p.y - 1.70) * 24.0, p.z * 12.0))));
	if (kind == 1) {
		strand = mix(strand, skin * 0.55, (1.0 - smoothstep(0.0010, 0.0026, ax)) * smoothstep(0.0, 0.02, p.z + 0.01));      // 가르마
	}
	return mix(face, strand, h);
}

void fragment() {
	vec3 col;
	int id = int(v_pat + 0.5);
	if (id == 20) {
		col = gp_tunic(v_col, v_rest, v_uv, mix(v_acc, v_col * 0.45, kind == 1 ? 0.0 : 0.6), vec3(0.62, 0.55, 0.43), vec3(0.45, 0.28, 0.15));
	} else if (id == 37) {
		col = dusty(gp_linen(v_col, v_uv), v_rest);
	} else if (id >= 21) {
		col = gp_fill(id, v_col, v_uv, v_rest, NORMAL, v_col * 0.5, vec3(0.42, 0.28, 0.11), vec3(0.06, 0.05, 0.04));
		if (id == 21 || id == 22 || id == 30 || id == 40) {
			col = dusty(col, v_rest);
		}
	} else if (id == 6) {
		col = folk_head(v_rest);
	} else {
		col = v_col;
	}
	if (!FRONT_FACING) {
		col *= 0.42;
	}
	ALBEDO = col;
#ifdef FOLK_MAP
	ALBEDO = col * 1.18;
	ROUGHNESS = 0.07;          // 지도의 먹선(map_post)을 거의 빼라는 표시: 손톱만 한 사람이 먹 덩이가 되지 않게
#else
	ROUGHNESS = 0.8;
#endif
}
