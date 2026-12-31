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

// 붓으로 빗어 올린 머리채(brush.gdshaderinc): x 농담 · y 희게 남은 올(0~1). 짙은 먹 사이로 가는 올이 무리 지어 남는다
vec2 hh_brushed(vec3 p, float w) {
	vec2 q = vec2(p.x, p.z + 0.030);
	float r = max(length(q), 0.004);
	float a = atan(q.x, q.y) + 0.030 * sin(p.y * 41.0 + 3.0 * sin(q.x * 37.0));
	float c = 6.2831853 * r;
	float lock = hh_ring(a, 27.0, p.y * 6.0 + 2.0);
	float mid = mix(0.5, hh_ring(a, 96.0, p.y * 11.0 + 5.0), 1.0 - smoothstep(0.4, 1.2, w * 96.0 / c));
	float f = 1.0 - smoothstep(0.45, 1.3, w * 300.0 / c);
	float fine = smoothstep(0.70, 0.90, hh_ring(a, 300.0, p.y * 13.0));
	float tuft = smoothstep(0.42, 0.72, lock) * smoothstep(0.35, 0.60, mid);
	return vec2(1.05 - 0.42 * smoothstep(0.35, 0.85, mid * 0.6 + lock * 0.4), mix(0.16, fine, f) * tuft);
}

// 머리선에서 이마로 내려온 붓자국의 끝: a = 둘레의 자리(0~1), up = 머리선에서 위로 잰 길이(미터). 거짓이면 살이 보인다
bool hh_tip(float a, float up) {
	for (int k = 0; k < 2; k++) {
		float n = k == 0 ? 168.0 : 109.0;
		float x = a * n + float(k) * 0.37;
		float h = hh_hash(vec2(floor(x), 3.0 + float(k)));
		float s = abs(fract(x) - 0.5 + (h - 0.5) * 0.3 * up / 0.012) * 2.0;
		if (up > (0.0015 + 0.0125 * h) * pow(min(s, 1.0), 1.5) + 0.004 * hh_hash(vec2(floor(x), 9.0)) - 0.001) { return true; }
	}
	return false;
}

// 앞에서 비춘 얼굴 그림(brush.gdshaderinc의 bw_front)에 귀밑머리 너머를 이어 칠한 것. 그림의 귀는 귀(wardrobe.gd의 _ear_leaf)에만 앉아야 하므로,
// 귀밑머리의 가운데부터 귀까지는 머리채와 같은 붓자국으로, 귀밑머리가 끝난 아래(수염이 없는 사람)는 살로 잇는다. more = x 농담 · y 흰 올
vec4 hh_plate(vec3 p, float px, vec3 hair, vec3 skin, out vec2 more) {
	vec4 c = bw_front(p, 0.0);
	more = vec2(1.0, 0.0);
	float jag = hh_noise(vec2(p.z * 260.0, p.y * 30.0)) - 0.5;
	float side = mix(front_side.x, front_side.y, step(0.0, p.x)) + (clamp(p.y, 1.60, 1.73) - 1.67) * front_side.z;
	float far = smoothstep(side - 0.0050, side - 0.0030, abs(p.x) + jag * 0.0020) * front_k;
	if (far > 0.0) {
		vec2 s = hh_brushed(p, px);
		// 귀밑머리의 끝: 앞에서 귀 쪽으로 비스듬히 내려가며 뾰족해지고, 올마다 길이가 조금씩 다르다
		float tip = hh_noise(vec2(p.z * 620.0, 3.0)) * 0.6 + hh_noise(vec2(p.z * 1500.0, 8.0)) * 0.4 - 0.5;
		float burn = smoothstep(front_burn - 0.0016, front_burn + 0.0016, p.y + tip * 0.010 + 0.36 * clamp(0.060 - p.z, 0.0, 0.075));
		// 그 아래의 살은 그림의 볼 빛을 그대로 이어 간다(귀 쪽으로 옅은 그늘)
		vec4 cheek = textureLod(front_face, vec2((sign(p.x) * (side - 0.017) + 0.12) / 0.24, (1.86 - p.y) / 0.40), 4.0);
		vec3 own = mix(skin * vec3(0.94, 0.84, 0.77), cheek.rgb, cheek.a * smoothstep(0.30, 0.50, dot(cheek.rgb, vec3(0.3, 0.59, 0.11)))) * mix(vec3(1.0), vec3(0.92, 0.84, 0.78), smoothstep(0.050, -0.020, p.z));
		c.rgb = mix(c.rgb, mix(own, hair * 0.42, burn), far);
		more = mix(more, vec2(mix(1.0, s.x, burn), 0.2 * s.y * burn), far);
		c.a = max(c.a, far * smoothstep(-0.040, -0.028, p.z));
	}
	return c;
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
