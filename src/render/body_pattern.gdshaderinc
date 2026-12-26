// 사람 몸 무늬: 쉬는 자세(T자) 위치 p와 무늬 번호 pat으로 찰갑·각반·얼굴을 그린다.
// 1 작은 찰갑(투구에 드린 목가리개), 3.6 여인의 머리, 5 금속(밝게), 9 머리카락과 수염, 10 털 깃
// 병사와 장수의 옷감 · 갑옷(20부터)은 garb_pattern.gdshaderinc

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

// 여인의 머리: 가르마를 타 양옆으로 빗어 넘긴 머리선을 점마다 가른다. 얼굴은 비워 둔다(입체 얼굴을 붙임)
vec3 lady_head(vec3 skin, vec3 p) {
	float ax = abs(p.x);
	float line = 1.7490 - 16.0 * ax * ax;
	float top = smoothstep(line - 0.0025, line + 0.0025, p.y);
	float back = (1.0 - smoothstep(-0.008, 0.004, p.z)) * smoothstep(1.594, 1.602, p.y + 0.4 * max(0.0, p.z));
	float side = smoothstep(0.0665, 0.0700, ax) * (1.0 - smoothstep(0.036, 0.046, p.z))
		* smoothstep(1.684, 1.692, p.y + 0.35 * max(0.0, -p.z)) * step(0.050, ax);
	float hair = max(top, max(back, side));
	// 가르마와 빗질 결
	float part = (1.0 - smoothstep(0.0010, 0.0024, ax)) * smoothstep(0.0, 0.02, p.z + 0.03);
	// 결은 가르마에서 목덜미의 쪽으로 모인다
	float ray = atan(p.y - 1.640, p.z + 0.135);
	float comb = bp_noise(vec2(ray * 46.0, ax * 26.0)) * 0.6 + bp_noise(vec2(ray * 120.0, ax * 40.0)) * 0.4;
	vec3 black = mix(vec3(0.008, 0.007, 0.008), vec3(0.046, 0.043, 0.047), smoothstep(0.35, 0.80, comb));
	black = mix(black, skin * 0.55, part);
	skin *= mix(0.66, 1.0, smoothstep(1.525, 1.605, p.y + 0.10 * max(0.0, -p.z)));      // 턱 밑의 그늘
	return mix(skin, black, hair);
}

// 빗질한 머리카락·수염: 아래로 흐르는 가는 결
vec3 hair_strands(vec3 base, vec3 p) {
	float a = atan(p.x, p.z + 0.02);
	float k = bp_noise(vec2(a * 34.0 + p.x * 160.0, p.y * 14.0)) * 0.6 + bp_noise(vec2(a * 80.0 + p.x * 420.0, p.y * 26.0)) * 0.4;
	return base * mix(mix(0.45, 0.80, base.g), mix(1.45, 1.02, base.g), smoothstep(0.25, 0.78, k)) + vec3(0.03) * smoothstep(0.80, 0.95, k);      // 센 머리는 결이 얕다
}

vec3 body_pattern(vec3 base, vec3 p, float pat) {
	if (pat > 9.5) {
		// 털 깃: 짧은 털과 얼룩
		float spot = smoothstep(0.62, 0.74, bp_noise(p.xy * 62.0 + p.zz * 40.0));
		return mix(base * mix(0.7, 1.15, bp_hash(floor(p.xy * 420.0) + floor(p.zz * 420.0))), base * 0.16, spot);
	}
	if (pat > 8.5) {
		return hair_strands(base, p);
	}
	if (pat > 0.5 && pat < 1.5) {
		float pw = 0.042;
		float ph = 0.048;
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
		col = mix(base * 0.3, col, smoothstep(0.0012, 0.0035, edge));
		// 못: 위쪽 두 모서리
		vec2 r1 = vec2((f.x - 0.25) * pw, (f.y - 0.74) * ph);
		vec2 r2 = vec2((f.x - 0.75) * pw, (f.y - 0.74) * ph);
		float stud = 1.0 - smoothstep(0.0028, 0.0048, min(length(r1), length(r2)));
		return mix(col, vec3(0.32, 0.20, 0.08), stud);
	}
	if (pat > 3.55 && pat < 3.7) {
		return lady_head(base, p);
	}
	if (pat > 4.5 && pat < 5.5) {
		return base * 1.25;
	}
	if (pat < 0.5) {
		return cloth_folds(base, p);
	}
	return base;
}
