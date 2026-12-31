// 영웅 · 장수 · 병사 · 망토가 함께 쓰는 빛(12/29 운영자: "전장 그래픽을 고급지게"). 그림 재료 없이 셈으로만 결을 낸다.
// - 도드라짐: 무늬의 높이로 면의 방향을 틀어, 비늘과 쇳조각이 정말 볼록하게 빛을 받는다(sh_bump)
// - 재질: 쇠 · 옻칠 · 비단 · 머리카락마다 번쩍임의 세기와 날카로움이 다르다(sh_mat)
// - 테두리 빛: 해를 받는 가장자리와 하늘빛이 도는 어깨 — 먹선 안쪽에 가는 빛이 둘러 몸이 바탕에서 떠오른다
// 쓰는 셰이더는 render_mode에서 specular_disabled를 빼지 않아도 된다(번쩍임도 여기서 더한다)

// 붓으로 칠하는 몸(brush.gdshaderinc)은 이 글을 부르기 앞에 #define BRUSH_ON을 적는다. 쓰지 않는 셰이더(병사 · 깃발)에 그 varying이 끼면
// 채우지 않은 자리만큼 다른 varying이 밀려 빛깔이 깨진다(12/31에 겪음)
#ifdef BRUSH_ON
#include "res://src/render/brush.gdshaderinc"
#endif

global uniform vec4 rim_sky;          // 테두리에 도는 하늘빛(weather.gd). a = 세기

varying vec4 sh_mat;          // x 번쩍임의 세기 · y 날카로움(0~1) · z 비단처럼 비껴 볼 때 도는 윤기 · w 뒤에서 비치는 빛(얇은 천)
varying vec3 sh_tan;          // 머리카락 · 비단의 결 방향(화면에서). 없으면 0

const vec4 SH_CLOTH = vec4(0.05, 0.12, 0.22, 0.0);
const vec4 SH_SILK = vec4(0.30, 0.34, 0.60, 0.0);
const vec4 SH_IRON = vec4(0.95, 0.62, 0.10, 0.0);
const vec4 SH_LACQUER = vec4(0.95, 0.70, 0.16, 0.0);
const vec4 SH_STEEL = vec4(1.70, 0.86, 0.10, 0.0);
const vec4 SH_GILT = vec4(1.45, 0.70, 0.14, 0.0);
const vec4 SH_LEATHER = vec4(0.22, 0.36, 0.10, 0.0);
const vec4 SH_SKIN = vec4(0.12, 0.22, 0.24, 0.0);
const vec4 SH_HAIR = vec4(0.30, 0.42, 0.05, 0.0);

// 높이 h(미터)를 면의 방향에 옮긴다. pos = 화면에서 본 자리(VERTEX)
vec3 sh_bump(vec3 n, vec3 pos, float h) {
	vec3 dx = dFdx(pos);
	vec3 dy = dFdy(pos);
	vec3 r1 = cross(dy, n);
	vec3 r2 = cross(n, dx);
	float det = dot(dx, r1);
	vec3 g = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	return normalize(max(abs(det), 0.0000001) * n - g);
}

// 이 자리의 점 하나가 몇 미터인가: 비늘이 점보다 잘아지면 도드라짐을 거둔다(반짝이며 어른거리지 않게)
float sh_px(vec3 pos, float zoom, float high) {
	return -pos.z * 2.0 / max(abs(zoom) * high, 1.0);          // 엔진이 위아래를 뒤집어 그려 zoom이 음수로 온다(12/30까지 부호를 놓쳐 가까운 결이 모두 꺼져 있었다)
}

// 하늘은 밝고 땅은 어둡다: 아래를 보는 면이 그늘진다(그늘 속에서도 몸의 둥긂이 남는다). up = 화면에서 본 하늘 쪽
float sh_dome(vec3 n, vec3 up) {
	return mix(0.52, 1.10, smoothstep(-0.75, 0.75, dot(n, up)));
}

// 하늘빛이 도는 가장자리(그늘 쪽도). 아래로 갈수록 약하다
vec3 sh_rim(vec3 n, vec3 v, vec3 up, vec3 col) {
	float e = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 3.2);
	return rim_sky.rgb * rim_sky.a * e * smoothstep(-0.35, 0.65, dot(n, up)) * mix(vec3(1.0), col / max(max(col.r, max(col.g, col.b)), 0.02), 0.45);
}

// 하늘이 비친다: 옻칠 · 쇠 · 금은 해를 등진 쪽에서도 하늘빛을 담는다
vec3 sh_env(vec3 n, vec3 v, vec3 up, vec4 mat, vec3 col) {
	float k = dot(reflect(-v, n), up);
	float f = 0.42 + 0.58 * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 3.0);
	float band = smoothstep(-0.10, 0.45, k) * 0.45 + smoothstep(0.45, 0.85, k) * 0.55;
	vec3 tint = mix(vec3(1.0), col / max(max(col.r, max(col.g, col.b)), 0.02), 0.55);
	return rim_sky.rgb * band * f * mat.x * smoothstep(0.35, 0.75, mat.y) * 0.24 * tint;
}

void light() {
#ifdef BRUSH_ON
	if (brushed > 0.5) {
		// 붓으로 칠한 몸(brush.gdshaderinc): 해는 세 단의 농담으로, 횃불은 그 위에 빛깔만 얹는다
		if (LIGHT_IS_DIRECTIONAL) {
			DIFFUSE_LIGHT += LIGHT_COLOR / PI * 0.56 * bw_paint(bw_pig, bw_line, bw_px, NORMAL, LIGHT, ATTENUATION) / max(ALBEDO, vec3(0.004));
		} else {
			DIFFUSE_LIGHT += LIGHT_COLOR / PI * ATTENUATION * smoothstep(-0.30, 0.60, dot(NORMAL, LIGHT)) * 0.8;
		}
	} else {
#endif
	float nl = dot(NORMAL, LIGHT);
	float nv = max(dot(NORMAL, VIEW), 0.0);
	// 붓으로 칠한 듯한 두 단: 밝은 면은 고르게 밝고, 그늘로 넘어가는 자리가 부드럽되 또렷하다
	float lit = mix(max(0.0, (nl + 0.8) / 3.24), smoothstep(-0.30, 0.62, nl) * 0.64, 0.72);
	vec3 l = LIGHT_COLOR / PI * ATTENUATION;
	// 그늘로 넘어가는 자리는 살짝 따뜻하다(먹에 스민 붉은 기)
	float edge = smoothstep(-0.34, 0.02, nl) * (1.0 - smoothstep(0.02, 0.46, nl));
	DIFFUSE_LIGHT += l * lit * mix(vec3(1.0), vec3(1.16, 0.97, 0.86), edge);
	// 얇은 천: 해를 등지면 빛이 비쳐 든다
	DIFFUSE_LIGHT += l * sh_mat.w * smoothstep(-0.05, 0.85, -nl) * (0.35 + 0.65 * pow(max(dot(-VIEW, LIGHT), 0.0), 2.0));
	// 번쩍임: 제 빛깔을 머금은 흰빛
	vec3 h = normalize(LIGHT + VIEW);
	float nh = max(dot(NORMAL, h), 0.0);
	float sharp = exp2(2.0 + 5.5 * sh_mat.y);
	float s = pow(nh, sharp) * (0.35 + 0.65 * sh_mat.y);
	if (dot(sh_tan, sh_tan) > 0.01) {
		float th = dot(normalize(sh_tan), h);
		s = pow(sqrt(max(0.0, 1.0 - th * th)), sharp * 1.6) * 0.8;
	}
	s *= smoothstep(-0.05, 0.25, nl) * sh_mat.x;
	// 비단과 살갗은 비껴 볼수록 윤기가 돈다. 쇠도 가장자리에서 해를 받는다
	float graze = pow(1.0 - nv, 3.0) * smoothstep(-0.10, 0.45, nl);
	// 역광: 해를 마주 보고 서면 투구와 어깨의 가장자리에 가는 빛이 돈다
	graze += pow(1.0 - nv, 4.0) * smoothstep(-0.25, 0.60, -dot(VIEW, LIGHT)) * smoothstep(-0.45, 0.20, nl) * 1.1;
	vec3 tint = mix(vec3(1.0), ALBEDO / max(max(ALBEDO.r, max(ALBEDO.g, ALBEDO.b)), 0.02), 0.55);
	vec3 shine = (vec3(s) + graze * (sh_mat.z + 0.10)) * tint * l;
	DIFFUSE_LIGHT += shine / max(ALBEDO, vec3(0.012));
#ifdef BRUSH_ON
	}
#endif
}
