// 사람 몸 무늬: 쉬는 자세(T자) 위치 p와 무늬 번호 pat으로 찰갑·각반·얼굴을 그린다.
// 1 찰갑(옻칠한 작은 쇳조각, 반 칸씩 어긋난 줄, 못), 2 각반(비스듬히 감은 천), 3 얼굴(눈·눈썹·입), 5 금속(밝게)

float bp_hash(vec2 v) {
	return fract(sin(dot(v, vec2(127.1, 311.7))) * 43758.5453);
}

float bp_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(bp_hash(i), bp_hash(i + vec2(1.0, 0.0)), f.x), mix(bp_hash(i + vec2(0.0, 1.0)), bp_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// 옷 주름: 몸을 따라 내려 그은 먹 번짐
vec3 cloth_folds(vec3 base, vec3 p) {
	float a = atan(p.x, p.z + 0.01);
	float k = bp_noise(vec2(a * 5.5, p.y * 2.6)) * 0.62 + bp_noise(vec2(a * 13.0 + 3.0, p.y * 5.0)) * 0.38;
	return base * mix(0.52, 1.10, smoothstep(0.26, 0.68, k));
}

vec3 bp_srgb(vec3 c) {
	return pow(max(c, vec3(0.0)), vec3(2.2));
}

// 얼굴(눈·눈썹·입). p = 쉬는 자세 위치
vec3 face_marks(vec3 col, vec3 p) {
	float ax = abs(p.x);
	float front = smoothstep(0.05, 0.085, p.z);
	float eye = (1.0 - smoothstep(0.008, 0.012, abs(ax - 0.034))) * (1.0 - smoothstep(0.0035, 0.006, abs(p.y - 1.69)));
	float brow_y = 1.711 + (ax - 0.034) * 0.18;
	float brow = (1.0 - smoothstep(0.013, 0.018, abs(ax - 0.036))) * (1.0 - smoothstep(0.0022, 0.004, abs(p.y - brow_y)));
	float mouth = (1.0 - smoothstep(0.013, 0.019, ax)) * (1.0 - smoothstep(0.0015, 0.003, abs(p.y - 1.612)));
	col = mix(col, vec3(0.012, 0.01, 0.01), max(eye, brow) * front);
	return mix(col, col * 0.45, mouth * front);
}

// 병사 머리(무늬 6): 머리카락(또는 두건) 선을 점마다 가른다. skin = 살색, top = 머리카락·두건 색
vec3 head_color(vec3 p, vec3 skin, vec3 top) {
	float m1 = smoothstep(1.728, 1.742, p.y);
	float m2 = (1.0 - smoothstep(-0.012, 0.012, p.z)) * smoothstep(1.592, 1.608, p.y);
	float m3 = smoothstep(1.684, 1.696, p.y) * smoothstep(0.064, 0.076, abs(p.x));
	float hair = max(m1, max(m2, m3));
	return mix(face_marks(skin, p), top, hair);
}

vec3 body_pattern(vec3 base, vec3 p, float pat, float plate_scale) {
	if (pat > 0.5 && pat < 1.5) {
		float pw = 0.042 * plate_scale;
		float ph = 0.048 * plate_scale;
		float u = atan(p.x, p.z + 0.02) * 0.16 / pw;
		float v = p.y / ph;
		float row = floor(v);
		u += 0.5 * mod(row, 2.0);
		vec2 cell = vec2(floor(u), row);
		vec2 f = vec2(fract(u), fract(v));
		float edge = min(min(f.x, 1.0 - f.x) * pw, min(f.y, 1.0 - f.y) * ph);
		vec3 col = base * (0.85 + 0.3 * bp_hash(cell));
		// 아래 테(겹친 쇳조각 가장자리가 빛을 받음)
		col += base * 0.9 * smoothstep(0.08, 0.2, f.y) * (1.0 - smoothstep(0.2, 0.3, f.y));
		col = mix(base * 0.3, col, smoothstep(0.0012, 0.0035 * plate_scale, edge));
		// 못: 위쪽 두 모서리
		vec2 r1 = vec2((f.x - 0.25) * pw, (f.y - 0.74) * ph);
		vec2 r2 = vec2((f.x - 0.75) * pw, (f.y - 0.74) * ph);
		float stud = 1.0 - smoothstep(0.0028 * plate_scale, 0.0048 * plate_scale, min(length(r1), length(r2)));
		return mix(col, vec3(0.32, 0.20, 0.08), stud);
	}
	if (pat > 1.5 && pat < 2.5) {
		float cx = p.x > 0.0 ? 0.095 : -0.095;
		float a = atan(p.x - cx, p.z) / 6.2832;
		float s = fract(p.y * 26.0 + a);
		return base * (0.7 + 0.45 * smoothstep(0.08, 0.22, s) * (1.0 - smoothstep(0.78, 0.92, s)));
	}
	if (pat > 2.5 && pat < 3.5) {
		return face_marks(base, p);
	}
	if (pat > 4.5 && pat < 5.5) {
		return base * 1.25;
	}
	if (pat < 0.5) {
		return cloth_folds(base, p);
	}
	return base;
}
