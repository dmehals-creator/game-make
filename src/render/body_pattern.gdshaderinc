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

// 여인의 얼굴: 가는 눈썹, 눈꼬리가 긴 눈, 붉은 입술, 볼의 붉은 기
vec3 lady_marks(vec3 col, vec3 p) {
	float ax = abs(p.x);
	float front = smoothstep(0.045, 0.080, p.z);
	float eye = (1.0 - smoothstep(0.009, 0.013, abs(ax - 0.034))) * (1.0 - smoothstep(0.0036, 0.0058, abs(p.y - 1.689)));
	float lash = (1.0 - smoothstep(0.015, 0.019, abs(ax - 0.038))) * (1.0 - smoothstep(0.0014, 0.0030, abs(p.y - (1.6945 + (ax - 0.034) * 0.16))));
	float bk = (ax - 0.036) / 0.020;
	float brow = (1.0 - smoothstep(0.80, 1.05, abs(bk))) * (1.0 - smoothstep(0.0012, 0.0028, abs(p.y - (1.7145 - bk * bk * 0.0034))));
	vec2 lp = vec2(ax / 0.0150, (p.y - 1.6120) / 0.0056);
	float lips = 1.0 - smoothstep(0.75, 1.05, length(lp));
	float part = (1.0 - smoothstep(0.011, 0.014, ax)) * (1.0 - smoothstep(0.0006, 0.0014, abs(p.y - 1.6124)));
	float blush = 1.0 - smoothstep(0.004, 0.026, length(vec2(ax - 0.046, p.y - 1.652)));
	col = mix(col, vec3(0.66, 0.27, 0.22), 0.30 * blush * front);
	col = mix(col, vec3(0.52, 0.060, 0.050), lips * front);
	col = mix(col, vec3(0.20, 0.018, 0.018), part * front);
	return mix(col, vec3(0.012, 0.010, 0.010), max(max(eye, lash), brow * 0.85) * front);
}

// 여인의 머리: 가르마를 타 양옆으로 빗어 넘긴 머리선을 점마다 가른다. bare면 얼굴을 그리지 않는다(입체 얼굴을 붙임)
vec3 lady_head(vec3 skin, vec3 p, bool bare) {
	float ax = abs(p.x);
	float line = (bare ? 1.7490 : 1.7575) - 16.0 * ax * ax;
	float top = smoothstep(line - 0.0025, line + 0.0025, p.y);
	float back = (1.0 - smoothstep(-0.008, 0.004, p.z)) * smoothstep(1.594, 1.602, p.y + 0.4 * max(0.0, p.z));
	float side = smoothstep(0.0665, 0.0700, ax) * (1.0 - smoothstep(0.036, 0.046, p.z))
		* (bare ? smoothstep(1.684, 1.692, p.y + 0.35 * max(0.0, -p.z)) * step(0.050, ax) : smoothstep(1.640, 1.652, p.y));
	float hair = max(top, max(back, side));
	// 가르마와 빗질 결
	float part = (1.0 - smoothstep(0.0010, 0.0024, ax)) * smoothstep(0.0, 0.02, p.z + 0.03);
	// 결은 가르마에서 목덜미의 쪽으로 모인다
	float ray = atan(p.y - 1.640, p.z + 0.135);
	float comb = bp_noise(vec2(ray * 46.0, ax * 26.0)) * 0.6 + bp_noise(vec2(ray * 120.0, ax * 40.0)) * 0.4;
	vec3 black = mix(vec3(0.008, 0.007, 0.008), vec3(0.046, 0.043, 0.047), smoothstep(0.35, 0.80, comb));
	black = mix(black, skin * 0.55, part);
	return mix(bare ? skin : lady_marks(skin, p), black, hair);
}

// 여인의 윗옷: 인물의 왼쪽 깃이 오른쪽 위로 엇갈려 덮는다(우임). +x가 인물의 왼쪽. 깃 위는 살빛
vec3 gown_front(vec3 c, vec3 p, vec3 flesh) {
	vec3 white = vec3(0.74, 0.70, 0.60);
	vec3 line = vec3(0.03, 0.02, 0.02);
	float front = smoothstep(-0.050, -0.010, p.z);
	// 목을 두른 깃: 뒤가 높고 앞으로 내려간다
	float yc = mix(1.548, 1.518, front);
	float t = (yc - p.y) / 0.40;
	float over = mix(0.048, -0.088, clamp(t, 0.0, 1.0));
	float d1 = p.x - over;
	float d2 = p.x + over;
	if (front > 0.5) {
		float open = step(d1, 0.0) * step(0.0, d2) * step(t, 0.36);
		c = mix(c, vec3(0.47, 0.48, 0.49), open);
		c = mix(c, flesh, open * step(t, 0.13));
		float b2 = step(d1, 0.0) * step(t, 0.36);
		c = mix(c, white * 0.88, (1.0 - smoothstep(0.0150, 0.0162, abs(d2 + 0.004))) * b2);
		c = mix(c, line, (1.0 - smoothstep(0.0012, 0.0026, abs(abs(d2 + 0.004) - 0.0160))) * b2);
		float r = step(0.0, t) * step(t, 1.0);
		c = mix(c, white, (1.0 - smoothstep(0.0165, 0.0178, abs(d1))) * r);
		c = mix(c, line, (1.0 - smoothstep(0.0012, 0.0028, abs(abs(d1) - 0.0176))) * r);
	}
	float up = p.y - yc;
	c = mix(c, white, step(-0.016, up) * step(up, 0.014) * (1.0 - step(0.5, front) * step(abs(p.x), 0.040)));
	c = mix(c, flesh, step(0.014, up) + step(0.0, up) * step(0.5, front) * step(abs(p.x), 0.040));
	return c;
}

// 다듬은 수염: 입 위로 양끝이 처진 두 획, 볼 아래에서 턱으로 이어지는 그늘
vec3 beard_marks(vec3 col, vec3 p) {
	float ax = abs(p.x);
	float front = smoothstep(0.02, 0.05, p.z);
	float my = 1.628 - ax * ax * 9.0;
	float m = (1.0 - smoothstep(0.030, 0.037, ax)) * (1.0 - smoothstep(0.0045, 0.0075, abs(p.y - my)));
	float line = 1.590 + 1.5 * max(0.0, ax - 0.022);
	float jaw = 1.0 - smoothstep(line - 0.005, line + 0.005, p.y);
	return mix(col, vec3(0.016, 0.013, 0.012), max(m, jaw) * front);
}

// 병사 머리(무늬 6): 머리카락(또는 두건) 선을 점마다 가른다. skin = 살색, top = 머리카락·두건 색
vec3 head_color(vec3 p, vec3 skin, vec3 top) {
	float m1 = smoothstep(1.728, 1.742, p.y);
	float m2 = (1.0 - smoothstep(-0.012, 0.012, p.z)) * smoothstep(1.592, 1.608, p.y);
	float m3 = smoothstep(1.684, 1.696, p.y) * smoothstep(0.064, 0.076, abs(p.x));
	float hair = max(m1, max(m2, m3));
	return mix(face_marks(skin, p), top, hair);
}

// 빗질한 머리카락·수염: 아래로 흐르는 가는 결
vec3 hair_strands(vec3 base, vec3 p) {
	float a = atan(p.x, p.z + 0.02);
	float k = bp_noise(vec2(a * 34.0 + p.x * 160.0, p.y * 14.0)) * 0.6 + bp_noise(vec2(a * 80.0 + p.x * 420.0, p.y * 26.0)) * 0.4;
	return base * mix(0.45, 1.45, smoothstep(0.25, 0.78, k)) + vec3(0.03) * smoothstep(0.80, 0.95, k);
}

vec3 body_pattern(vec3 base, vec3 p, float pat, float plate_scale) {
	if (pat > 9.5) {
		// 털 깃: 짧은 털과 얼룩
		float spot = smoothstep(0.62, 0.74, bp_noise(p.xy * 62.0 + p.zz * 40.0));
		return mix(base * mix(0.7, 1.15, bp_hash(floor(p.xy * 420.0) + floor(p.zz * 420.0))), base * 0.16, spot);
	}
	if (pat > 8.5) {
		return hair_strands(base, p);
	}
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
	if (pat > 7.5) {
		return gown_front(cloth_folds(base, p), p, vec3(0.78, 0.60, 0.46));
	}
	if (pat > 3.3 && pat < 3.5) {
		return lady_head(base, p, false);
	}
	if (pat > 3.55 && pat < 3.7) {
		return lady_head(base, p, true);
	}
	if (pat > 2.5 && pat < 3.5) {
		vec3 face = face_marks(base, p);
		return pat > 3.1 ? beard_marks(face, p) : face;
	}
	if (pat > 4.5 && pat < 5.5) {
		return base * 1.25;
	}
	if (pat < 0.5) {
		return cloth_folds(base, p);
	}
	return base;
}
