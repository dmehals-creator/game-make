// 도시 모형의 색: 정점 색 + 다진 흙·기와의 잔 얼룩, 계절(작물 색·키), 눈.
// COLOR.a: 0 보통 · 0.5 작물 · 1 지붕(눈이 두껍게 쌓임)
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

global uniform float map_month;    // 0~12 (1월 = 0)
global uniform float map_snow;     // 0~1
global uniform vec2 map_south;     // 이 줄(z)의 남쪽으로는 눈이 드물다

varying vec3 lp;
varying float mark;
varying float wz;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// 달마다 작물의 키(0~1)와 색
float crop_h(float m) {
	// 겨울 그루터기 → 4월 싹 → 7월 무성 → 9월 익음 → 10월 베어 냄
	float up = smoothstep(2.6, 6.4, m);
	float cut = 1.0 - smoothstep(8.6, 9.3, m);
	return 0.10 + 0.90 * up * cut;
}
vec3 crop_c(float m) {
	vec3 bare = vec3(0.50, 0.40, 0.27);
	vec3 sprout = vec3(0.50, 0.62, 0.30);
	vec3 lush = vec3(0.30, 0.47, 0.22);
	vec3 gold = vec3(0.86, 0.66, 0.22);
	vec3 c = mix(bare, sprout, smoothstep(2.4, 3.4, m));
	c = mix(c, lush, smoothstep(4.0, 5.6, m));
	c = mix(c, gold, smoothstep(6.6, 8.0, m));
	c = mix(c, bare, smoothstep(8.6, 9.3, m));
	return c;
}

void vertex() {
	mark = COLOR.a;
	if (mark > 0.3 && mark < 0.7) {
		VERTEX.y = mix(0.2, VERTEX.y, VERTEX.y > 0.25 ? crop_h(map_month) : 1.0);
	}
	lp = VERTEX;
	wz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).z;
}

void fragment() {
	vec3 col = COLOR.rgb;
	float n = vnoise(lp.xz * 1.7 + lp.y * 2.3) * 0.6 + vnoise(lp.xz * 5.1 + lp.yx * 3.7) * 0.4;
	if (mark > 0.3 && mark < 0.7) {
		col = crop_c(map_month) * (0.82 + 0.36 * n);
	} else {
		col *= 0.86 + 0.28 * n;
	}
	vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float up = smoothstep(0.35, 0.75, wn.y);
	float s = map_snow * (1.0 - 0.92 * smoothstep(map_south.x, map_south.y, wz)) * up * (mark > 0.8 ? 0.92 : 0.62) * smoothstep(0.18, 0.5, n + map_snow * 0.35);
	col = mix(col, vec3(0.95, 0.96, 0.98), s);
	ALBEDO = pow(col, vec3(2.2));
	ROUGHNESS = 1.0;
}
