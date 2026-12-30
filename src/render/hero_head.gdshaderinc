// 입체 얼굴을 붙인 머리의 살과 머리카락(12/30). 머리(body.gdshader)와 얼굴(face3d.gdshader)이 같은 셈을 써야 이음새가 보이지 않는다.
// p = 쉬는 자세의 자리(미터)

float hh_hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float hh_noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hh_hash(i), hh_hash(i + vec2(1, 0)), f.x), mix(hh_hash(i + vec2(0, 1)), hh_hash(i + vec2(1, 1)), f.x), f.y);
}

// 빗어 올린 머리: 이마에서 상투 쪽으로 흐르는 가는 결. w = 화면 점 하나의 크기(멀면 결을 거둔다)
vec3 hh_hair(vec3 p, vec3 hair, float w) {
	float a = atan(p.x, p.y - 1.70);
	float fine = hh_noise(vec2(a * 150.0, p.z * 11.0));
	float lock = hh_noise(vec2(a * 34.0 + 3.0, p.z * 7.0));
	float k = mix(0.5, fine, 1.0 - smoothstep(0.0008, 0.0030, w)) * 0.55 + lock * 0.45;
	return hair * mix(0.62, mix(1.42, 1.0, hair.g), smoothstep(0.22, 0.80, k));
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
	float back = (1.0 - smoothstep(-0.026, -0.014, p.z + nw * 0.5)) * smoothstep(1.578, 1.604, p.y + nw);
	float sw = (hh_noise(vec2(p.z * 300.0, 1.0)) - 0.5) * 0.012;
	float side = smoothstep(1.688, 1.698, p.y + sw) * (1.0 - smoothstep(0.050, 0.060, p.z));
	return max(top, max(back, side));
}

// 턱 밑과 목은 그늘지고 살짝 붉다
vec3 hh_skin(vec3 p, vec3 skin) {
	float k = smoothstep(1.520, 1.612, p.y + 0.10 * max(0.0, -p.z));
	return skin * mix(vec3(0.62, 0.55, 0.51), vec3(1.0), k);
}
