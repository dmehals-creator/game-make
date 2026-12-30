// 입체 얼굴을 붙인 머리의 살과 머리카락(12/30). 머리(body.gdshader)와 얼굴(face3d.gdshader)이 같은 셈을 써야 이음새가 보이지 않는다.
// p = 쉬는 자세의 자리(미터)

float hh_hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float hh_noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hh_hash(i), hh_hash(i + vec2(1, 0)), f.x), mix(hh_hash(i + vec2(0, 1)), hh_hash(i + vec2(1, 1)), f.x), f.y);
}

// 상투를 가운데에 둔 둘레를 n칸으로 나눈 잡음(한 바퀴를 돌아도 이음매가 없다)
float hh_ring(float a, float n, float y) {
	float x = (a / 6.2831853 + 0.5) * n;
	vec2 i = vec2(floor(x), floor(y)); vec2 f = vec2(fract(x), fract(y)); f = f * f * (3.0 - 2.0 * f);
	float i1 = mod(i.x + 1.0, n); i.x = mod(i.x, n);
	return mix(mix(hh_hash(i), hh_hash(vec2(i1, i.y)), f.x), mix(hh_hash(i + vec2(0, 1)), hh_hash(vec2(i1, i.y + 1.0)), f.x), f.y);
}

// 빗어 올린 머리의 결: 이마 · 귀 위 · 목덜미에서 상투로 모인다. x 잔 가닥 · y 가닥 · z 굵은 가닥(0~1). w = 화면 점 하나의 크기(점보다 잘아지면 거둔다)
vec3 hh_strand(vec3 p, float w) {
	vec2 q = vec2(p.x, p.z + 0.030);
	float r = max(length(q), 0.004);
	float a = atan(q.x, q.y) + 0.022 * sin(p.y * 41.0 + 3.0 * sin(q.x * 37.0));
	float c = 6.2831853 * r;          // 이 높이의 둘레: 상투 가까이에서는 가닥이 잘아진다
	float s0 = mix(0.5, hh_ring(a, 700.0, p.y * 24.0), 1.0 - smoothstep(0.35, 1.1, w * 700.0 / c));
	float s1 = mix(0.5, hh_ring(a, 210.0, p.y * 15.0 + 7.0), 1.0 - smoothstep(0.35, 1.1, w * 210.0 / c));
	float s2 = mix(0.5, hh_ring(a, 64.0, p.y * 9.0 + 3.0), 1.0 - smoothstep(0.35, 1.1, w * 64.0 / c));
	return vec3(s0, s1, s2);
}

// 가닥마다 다른 윤기: 공처럼 맺히지 않고 끊겨 흐른다
vec4 hh_shine(vec3 s) { return vec4(0.024 + 0.40 * s.y * s.x, 0.42, 0.05, 0.0); }

// 가닥이 뻗은 쪽(화면에서). p = 쉬는 자세의 자리, pos = 화면에서 본 자리
vec3 hh_way(vec3 p, vec3 pos, vec3 n, float jitter) {
	vec2 q = vec2(p.x, p.z + 0.030);
	vec3 px = dFdx(p);
	vec3 py = dFdy(p);
	vec3 t = dFdy(pos) * (q.y * px.x - q.x * px.z) - dFdx(pos) * (q.y * py.x - q.x * py.z);
	t -= n * dot(t, n);
	float l = length(t);
	return l > 1e-12 ? normalize(t / l + n * (jitter - 0.5) * 0.9) : vec3(0.0);
}

vec3 hh_hair(vec3 p, vec3 hair, float w) {
	vec3 s = hh_strand(p, w);
	float k = s.x * 0.34 + s.y * 0.38 + s.z * 0.28;
	return hair * mix(0.32, mix(1.50, 1.06, hair.g), smoothstep(0.24, 0.78, k));
}

// 머리카락이 난 자리(0~1): 이마 위 · 뒤통수 · 귀 위(귀 앞의 살쩍은 얼굴 그림에 있다). 가장자리는 가는 올로 풀린다
float hh_mask(vec3 p) {
	float x2 = p.x * p.x;
	float a = atan(p.x, p.y - 1.70);
	float wisp = (hh_noise(vec2(a * 120.0, 2.0)) - 0.5) * 0.010 + (hh_noise(vec2(a * 40.0, 5.0)) - 0.5) * 0.006;
	float line = 1.743 - 0.68 * x2 - 1400.0 * x2 * x2;
	float top = smoothstep(line - 0.003, line + 0.003, p.y + wisp);
	float na = atan(p.x, -p.z - 0.03);
	float nw = (hh_noise(vec2(na * 46.0, 7.0)) * 0.6 + hh_noise(vec2(na * 120.0, 9.0)) * 0.4 - 0.5) * 0.020;
	float behind = mix(-0.040, 0.004, smoothstep(1.594, 1.655, p.y));          // 목덜미로 갈수록 좁아진다
	float back = (1.0 - smoothstep(behind - 0.006, behind + 0.006, p.z + nw * 0.5)) * smoothstep(1.578, 1.604, p.y + nw);
	float sw = (hh_noise(vec2(p.z * 300.0, 1.0)) - 0.5) * 0.012;
	float ear = mix(1.694, 1.628, smoothstep(0.004, -0.024, p.z));          // 귀 뒤로는 비스듬히 내려간다
	float side = smoothstep(ear - 0.006, ear + 0.006, p.y + sw * 1.4) * (1.0 - smoothstep(0.050, 0.060, p.z));
	return max(top, max(back, side));
}

// 턱 밑과 목은 그늘지고 살짝 붉다
vec3 hh_skin(vec3 p, vec3 skin) {
	float k = smoothstep(1.520, 1.612, p.y + 0.10 * max(0.0, -p.z));
	return skin * mix(vec3(0.62, 0.55, 0.51), vec3(1.0), k);
}
