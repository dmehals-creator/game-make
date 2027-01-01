// 강물(M4-12에 다시 지음): 깊은 가운데와 얕은 물가 · 흐름을 따라 흘러가는 물결과 하늘빛 · 안쪽 굽이의 모래톱 · 물가의 포말.
// 황하와 위수는 황토가 풀려 누렇다(한나라 때에도 "강물 한 섬에 진흙이 여섯 말"이라 했다 — 『한서』 구혁지)
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
global uniform float map_snow;
global uniform vec2 map_south;
uniform vec2 half_board = vec2(80.0, 58.0);
uniform float south_room = 6.5;      // 옛 지도: 남쪽 끝을 따라 흐르는 장강이 끊기지 않게
uniform bool on_map = true;          // 지도 끝에서 사라진다. 싸움터의 물(vista.gd)은 끈다
uniform float sea_k = 0.0;           // 1 = 바다와 호수가 있는 지도: 물가에서 바다 빛으로 녹아든다
#include "sea.gdshaderinc"
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
const vec3 INLAND = vec3(0.62, 0.64, 0.66);      // 강은 바다보다 조금 짙게
varying vec3 wp;
varying vec3 mud;          // r 황토 · g 굽이(0.5 = 곧음, 1 = a가 0인 쪽이 안쪽) · b 너비(1 = 큰 강)
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; mud = on_map ? COLOR.rgb : vec3(0.12, 0.5, 0.7); }

// 물결의 높이: 크고 느린 것 위에 잘고 빠른 것. 가운데가 빨리 흐른다
float swell(float a, float r, float t) {
	float w = a * 3.2;
	return vnoise(vec2(w * 1.3 + 7.0, r * 0.42 - t * 0.34)) * 0.55
		+ vnoise(vec2(w * 2.6 + vnoise(vec2(r * 0.3, a * 2.0)) * 1.4, r * 0.95 - t * 0.62)) * 0.30
		+ vnoise(vec2(w * 5.5, r * 2.1 - t * 1.05)) * 0.15;
}

void fragment() {
	float a = UV.x; float r = UV.y;
	vec2 fe = vec2(half_board.x - abs(wp.x), wp.z > 0.0 ? half_board.y + south_room - wp.z : half_board.y + wp.z);
	// 지도 끝에서는 마른 붓처럼 갈라지며 사라진다
	if (on_map && min(fe.x, fe.y) + (vnoise(wp.xz * 0.35) - 0.5) * 5.0 + (vnoise(vec2(a * 14.0, r * 0.7)) - 0.5) * 7.0 < 4.5) discard;
	float px = fwidth(r);
	float near = 1.0 - smoothstep(0.18, 0.70, px);          // 멀리서는 잔물결이 자글거리지 않게 흐린다
	float gate = smoothstep(0.15, 0.75, a < 0.5 ? UV2.x : UV2.y);      // 다른 물길이 드나드는 물가
	// 물가까지의 거리(0 = 물가). 굽이의 바깥은 깊고 안쪽은 얕다
	float shift = (mud.g - 0.5) * 0.34;
	float side = min(a, 1.0 - a) + gate * 0.25 + (vnoise(vec2(a * 3.0, r * 0.8)) - 0.5) * 0.055 + (vnoise(vec2(a * 2.0 + 9.0, r * 0.22)) - 0.5) * 0.05;
	float deep_k = smoothstep(0.17, 0.43, side + (a - 0.5) * shift * 1.5);
	float silt = mud.r;
	vec3 deep = mix(vec3(0.17, 0.35, 0.43), vec3(0.50, 0.43, 0.29), silt);
	vec3 mid = mix(vec3(0.31, 0.52, 0.56), vec3(0.64, 0.56, 0.39), silt);
	vec3 shoal = mix(vec3(0.56, 0.70, 0.66), vec3(0.76, 0.69, 0.52), silt);
	vec3 col = mix(shoal, mid, smoothstep(0.0, 0.5, deep_k));
	col = mix(col, deep, smoothstep(0.35, 1.0, deep_k) * 0.85);
	// 물빛이 고르지 않다: 짙은 물과 옅은 물이 흐름을 따라 길게 섞인다
	float streak = vnoise(vec2(a * 5.0 + vnoise(vec2(r * 0.13, 2.0)) * 2.0, r * 0.10 - TIME * 0.09));
	col *= 0.90 + 0.22 * streak;
	// 물결의 비탈: 북서쪽 하늘을 받는 쪽은 밝고 등진 쪽은 어둡다
	float h0 = swell(a, r, TIME);
	float e = 0.10 + px;
	float ha = swell(a + e * 0.16, r, TIME) - h0;
	float hr = swell(a, r + e, TIME) - h0;
	vec2 dx = dFdx(wp.xz); vec2 dy = dFdy(wp.xz);
	float det = dx.x * dy.y - dx.y * dy.x;
	vec2 along = vec2(dFdx(r) * dy.y - dFdy(r) * dx.y, dFdy(r) * dx.x - dFdx(r) * dy.x) / (abs(det) > 1e-9 ? det : 1e-9);
	along = length(along) > 1e-4 ? normalize(along) : vec2(0.0, 1.0);
	vec2 slope = (along * hr + vec2(-along.y, along.x) * ha) / e;
	float lit = dot(slope, normalize(vec2(0.62, 0.78)));
	col += vec3(0.20, 0.22, 0.21) * clamp(lit, -0.7, 0.9) * 0.42 * near * mix(0.55, 1.0, deep_k);
	// 하늘이 비치는 결: 흐름을 가로지르는 옅은 빛줄
	float glide = smoothstep(0.56, 0.80, h0) * near;
	col = mix(col, mix(vec3(0.78, 0.86, 0.86), vec3(0.88, 0.83, 0.70), silt), glide * 0.38);
	// 볕이 부서지는 반짝임
	float spark = smoothstep(0.83, 0.95, vnoise(vec2(a * 34.0, r * 3.6 - TIME * 1.3))) * smoothstep(0.48, 0.62, h0);
	col = mix(col, vec3(0.98, 0.97, 0.91), spark * 0.75 * near * deep_k);
	// 큰 강의 안쪽 굽이에 드러난 모래톱
	float inner = smoothstep(0.16, 0.40, abs(mud.g - 0.5)) * mud.b;
	float ia = mud.g > 0.5 ? a : 1.0 - a;
	float bar = smoothstep(0.30, 0.22, ia + (vnoise(vec2(r * 0.55, 3.0)) - 0.5) * 0.14) * smoothstep(0.40, 0.58, vnoise(vec2(r * 0.16, 8.0))) * inner * (1.0 - gate);
	vec3 sand = mix(vec3(0.83, 0.77, 0.62), vec3(0.80, 0.70, 0.50), silt) * (0.93 + 0.12 * vnoise(wp.xz * 3.0));
	col = mix(col, sand * 0.80, smoothstep(0.05, 0.35, bar));
	col = mix(col, sand, smoothstep(0.35, 0.75, bar));
	// 물가: 젖은 흙 한 줄, 그 안쪽에 밀려왔다 물러나는 포말
	float push = sin(TIME * 0.8 + r * 0.9 + vnoise(vec2(r * 0.4, a * 2.0)) * 6.0) * 0.012;
	float foam = (1.0 - smoothstep(0.010, 0.030 + px * 0.05, abs(side - 0.235 - push))) * smoothstep(0.34, 0.62, vnoise(vec2(r * 1.5 - TIME * 0.25, a * 6.0)));
	col = mix(col, mix(vec3(0.20, 0.30, 0.33), vec3(0.36, 0.29, 0.19), silt), smoothstep(0.225, 0.16, side) * 0.55 * (1.0 - bar));
	col = mix(col, vec3(0.95, 0.95, 0.90), foam * 0.62 * (1.0 - bar));
	col = mix(col, vec3(0.80, 0.85, 0.88), map_snow * 0.45 * (1.0 - 0.92 * smoothstep(map_south.x, map_south.y, wp.z)));
	float k = 0.0;
	if (sea_k > 0.5) {
		float d = sea_in(wp.xz);
		float dn = d + (vnoise(wp.xz * 0.6) - 0.5) * 1.4;
		if (dn > 0.9) discard;          // 물이 다 섞인 곳부터는 바다가 이어받는다
		k = smoothstep(-2.6, 0.9, dn);
		if (k > 0.0) col = mix(col, sea_color(wp.xz, d, max(fwidth(wp.x), fwidth(wp.z)), TIME, map_snow), k);
	}
	ALBEDO = pow(col, vec3(2.2));
	if (on_map) {
		// 띠에는 법선이 없다: 위를 보게 하고, 바다로 들면서 바다의 밝기가 된다
		NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
		ALBEDO *= mix(INLAND, vec3(1.0), k);
	}
	ROUGHNESS = 1.0;
}
