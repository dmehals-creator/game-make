// 새 옷과 갑옷의 무늬(번호 20부터, garb.gd와 같은 값). p = 쉬는 자세 위치, s = 겉면 좌표, w = 병사마다 다른 값
// 멀어서 무늬가 점보다 잘아지면 고른 빛으로 바꾼다(반짝이며 어른거리지 않게)
#include "res://src/render/body_pattern.gdshaderinc"

// 번쩍임(맞을 때 · 피할 때 · 벼를 때): 하얗게 지우지 않고 제 빛깔을 밝힌다 — 갑옷과 옷의 무늬가 그대로 남는다
vec3 gp_flash(vec3 c, float k) {
	return mix(c, mix(vec3(1.0, 0.96, 0.88), c * 2.4, 0.5), k * 0.80);
}

vec3 gp_glow(vec3 c, float k) {
	return mix(vec3(1.0, 0.95, 0.85) * 0.22, c * 1.5, 0.5) * k;
}

float gp_fade(vec2 s, float a, float b) {
	vec2 w = fwidth(s);
	return smoothstep(a, b, max(w.x, w.y));
}

// 천 주름: 길이(s.y) 쪽으로 흐르는 붓 자국. 굵은 골과 잔 골
vec3 gp_cloth(vec3 base, vec2 s) {
	float k = bp_noise(vec2(s.x * 17.0, s.y * 3.1)) * 0.60 + bp_noise(vec2(s.x * 43.0 + 7.0, s.y * 6.5)) * 0.40;
	float v = mix(0.60, 1.08, smoothstep(0.26, 0.66, k));
	return base * mix(v, 0.92, gp_fade(s * 30.0, 0.7, 2.2));
}

// 찰갑: 세로로 선 쇳조각을 줄 맞춰 엮었다(병마용처럼 위아래 줄을 끈이 잇는다). 아래 끝이 빛을 받고 위는 윗줄의 그늘
vec3 gp_plate(vec3 base, vec2 s, vec3 cord) {
	vec2 f = fract(s);
	vec2 id = floor(s);
	float h = bp_hash(id);
	vec3 lit = base * mix(0.80, 2.35, smoothstep(0.10, 0.96, f.y)) * mix(0.80, 1.20, h);
	// 조각은 가운데가 볼록하다
	lit *= 1.0 - 0.34 * pow(abs(f.x - 0.42) * 2.0, 2.0);
	float gx = min(f.x, 1.0 - f.x);
	float edge = smoothstep(0.02, 0.085, gx) * smoothstep(0.0, 0.07, f.y) * (1.0 - smoothstep(0.94, 1.0, f.y) * 0.80);
	vec3 c = mix(base * 0.20, lit, edge);
	// 위아래 줄을 잇는 끈
	float cy = min(f.y, 1.0 - f.y);
	float lace = (1.0 - smoothstep(0.060, 0.095, abs(f.x - 0.5))) * (1.0 - smoothstep(0.15, 0.20, cy));
	c = mix(c, cord * mix(0.70, 1.0, smoothstep(0.0, 0.10, cy)), lace);
	return mix(c, base * 1.15 + cord * 0.03, gp_fade(s, 0.32, 0.85));
}

// 어린갑: 아래가 둥근 비늘. 윗줄이 아랫줄을 덮는다
vec3 gp_scale(vec3 base, vec2 s, vec3 rim) {
	float row = floor(s.y);
	float fy = s.y - row;
	float dx = fract(s.x + 0.5 * mod(row, 2.0)) - 0.5;
	float yb = 0.42 + 0.52 * sqrt(max(0.0, 1.0 - 4.0 * dx * dx));
	float d = yb - fy;
	vec2 id = vec2(floor(s.x + 0.5 * mod(row, 2.0)), row);
	float inside = step(0.0, d);
	if (d < 0.0) {
		id = vec2(floor(s.x + 0.5 * mod(row + 1.0, 2.0)), row + 1.0);
	}
	float h = bp_hash(id);
	float t = inside > 0.5 ? fy : fy - 1.0;
	vec3 c = base * mix(1.0, 2.2, smoothstep(-0.55, 0.85, t)) * mix(0.84, 1.16, h);
	c = mix(c, rim, inside * smoothstep(0.0, 0.03, d) * (1.0 - smoothstep(0.07, 0.13, d)) * 0.75);
	c *= mix(0.22, 1.0, smoothstep(0.0, 0.045, abs(d)));
	c *= mix(1.0, 0.62, (1.0 - inside) * (1.0 - smoothstep(0.0, 0.20, -d)));
	return mix(c, base * 1.25, gp_fade(s, 0.32, 0.85));
}

// 갑옷 테두리: 굵은 실을 빗겨 엮은 띠
vec3 gp_braid(vec3 base, vec2 s) {
	float t = abs(fract(s.x + s.y * 0.6) - 0.5) * 2.0;
	vec3 c = base * mix(0.78, 1.10, smoothstep(0.10, 0.50, t));
	return mix(c, base * 0.97, gp_fade(s, 0.25, 0.6));
}

// 소용돌이 하나: 가운데 c, 크기 r, 감는 방향 dir. 선 위면 1
float gp_curl(vec2 p, float r, float dir) {
	float d = length(p) / r;
	float a = atan(p.y, p.x) / 6.2831853 * dir;
	float k = abs(fract(d * 2.1 - a) - 0.5);
	return (1.0 - smoothstep(0.10, 0.17, k)) * (1.0 - smoothstep(0.92, 1.0, d)) * smoothstep(0.02, 0.10, d);
}

// 방패의 옻칠 그림: 테두리 두 줄, 가운데 등줄기, 좌우로 마주 본 구름무늬. x 옆 · y 위(미터), t = 가운데 0 … 테두리 1
vec3 gp_shield(vec3 ground, vec3 line, vec2 v, float t) {
	float ax = abs(v.x);
	float ink = 0.0;
	vec2 m = vec2(ax, v.y);
	ink = max(ink, gp_curl(m - vec2(0.105, 0.225), 0.082, 1.0));
	ink = max(ink, gp_curl(m - vec2(0.105, 0.045), 0.074, -1.0));
	ink = max(ink, gp_curl(m - vec2(0.105, -0.125), 0.078, 1.0));
	ink = max(ink, gp_curl(m - vec2(0.080, -0.275), 0.060, -1.0));
	// 구름을 잇는 줄기
	float stem = abs(m.x - 0.034 - 0.016 * sin(v.y * 19.0));
	ink = max(ink, (1.0 - smoothstep(0.004, 0.008, stem)) * step(abs(v.y), 0.31));
	ink *= step(t, 0.80);
	float ring = 1.0 - smoothstep(0.010, 0.018, abs(t - 0.845));
	ring = max(ring, 1.0 - smoothstep(0.006, 0.012, abs(t - 0.800)));
	vec3 c = mix(ground * (0.86 + 0.22 * bp_noise(v * 26.0)), line, max(ink, ring));
	c = mix(c, vec3(0.020, 0.016, 0.014), smoothstep(0.885, 0.900, t));
	return c;
}

vec3 gp_wood(vec3 base, vec2 s) {
	float g = bp_noise(vec2(s.x * 60.0, s.y * 5.0)) * 0.6 + bp_noise(vec2(s.x * 150.0, s.y * 11.0)) * 0.4;
	return base * mix(0.66, 1.16, g);
}

// 감은 천: 비스듬한 겹
vec3 gp_wraps(vec3 base, vec2 s) {
	float k = fract(s.y * 25.0 + s.x * 1.6);
	vec3 c = base * mix(0.58, 1.10, smoothstep(0.03, 0.22, k)) * mix(0.88, 1.08, bp_noise(vec2(s.x * 30.0, s.y * 60.0)));
	return mix(c, base * 0.94, gp_fade(s * 25.0, 0.5, 1.2));
}

// 고운 천(문사의 긴 옷): 길게 흐르는 잔잔한 주름. 밝은 옷에서도 얼룩져 보이지 않게 골이 얕다
vec3 gp_linen(vec3 base, vec2 s) {
	float k = bp_noise(vec2(s.x * 24.0, s.y * 1.5)) * 0.65 + bp_noise(vec2(s.x * 61.0 + 5.0, s.y * 3.0)) * 0.35;
	return base * mix(0.80, 1.05, smoothstep(0.30, 0.62, k));
}

vec3 gp_hair(vec3 base, vec2 s) {
	float k = bp_noise(vec2(s.x * 190.0, s.y * 16.0)) * 0.6 + bp_noise(vec2(s.x * 420.0, s.y * 30.0)) * 0.4;
	return base * mix(0.55, 1.5, smoothstep(0.25, 0.78, k)) + vec3(0.026) * smoothstep(0.78, 0.94, k);
}

// 웃옷 몸통: 앞에서 엇갈린 깃(오른섶 — 인물의 왼쪽 자락이 위로 온다). collar 겉깃 · inner 속깃
vec3 gp_tunic(vec3 cloth, vec3 p, vec2 s, vec3 collar, vec3 inner, vec3 skin) {
	vec3 c = gp_cloth(cloth, vec2(s.x * 1.05, s.y));
	if (p.z > -0.02 && p.y > 1.02) {
		float lean = 0.050 + (p.y - 1.545) * 0.60;
		float da = p.x - lean;
		float db = -p.x - lean;
		vec3 b = mix(c, collar, step(db, 0.026));
		b = mix(b, inner, step(db, 0.0));
		b = mix(b, skin * 0.72, step(db, -0.014));
		b *= mix(0.45, 1.0, smoothstep(0.0008, 0.0028, abs(db - 0.026)) * smoothstep(0.0008, 0.0026, abs(db)));
		vec3 a = mix(c, collar, step(da, 0.026));
		a = mix(a, inner, step(da, 0.0));
		a *= mix(0.45, 1.0, smoothstep(0.0008, 0.0028, abs(da - 0.026)) * smoothstep(0.0008, 0.0026, abs(da)) * smoothstep(0.0008, 0.0026, abs(da + 0.014)));
		c = mix(b, a, step(-0.014, da));
	}
	return c;
}

// 병사 머리(무늬 6): 머리선 · 살쩍 · 목덜미를 점마다 가른다. 얼굴은 예전 그대로(face_marks)
vec3 soldier_head(vec3 p, vec3 skin, vec3 hair) {
	float ax = abs(p.x);
	float line = 1.744 - 9.0 * ax * ax;
	float top = smoothstep(line - 0.003, line + 0.003, p.y);
	float back = (1.0 - smoothstep(-0.016, -0.004, p.z - max(0.0, 1.66 - p.y) * 0.35)) * smoothstep(1.606, 1.616, p.y);
	float side = smoothstep(0.062, 0.068, ax) * smoothstep(1.652, 1.664, p.y) * (1.0 - smoothstep(0.024, 0.034, p.z));
	float h = max(top, max(back, side));
	vec3 face = face_marks(skin, p);
	// 볼과 턱 밑의 그늘
	face *= mix(0.62, 1.0, smoothstep(1.555, 1.600, p.y)) * mix(0.84, 1.0, 1.0 - smoothstep(0.040, 0.080, ax) * (1.0 - smoothstep(1.66, 1.70, p.y)));
	vec3 strand = hair * mix(0.7, 1.7, smoothstep(0.30, 0.80, bp_noise(vec2(atan(p.x, p.y - 1.70) * 24.0, p.z * 12.0))));
	return mix(face, strand, h);
}

// 말의 몸빛: 다리 아래와 주둥이는 검고(말마다), 배와 옆구리는 밝다. 이마의 흰 점과 흰 발목도 말마다. p = 서 있는 말(미터)
vec3 gp_coat(vec3 coat, vec3 p, vec3 rnd) {
	float n = bp_noise(p.zy * vec2(3.4, 4.6) + p.xx * 2.0);
	vec3 c = coat * mix(0.80, 1.22, n);
	c *= mix(1.0, 1.30, smoothstep(1.18, 0.92, p.y) * smoothstep(0.62, 0.40, abs(p.z)));                 // 배
	c *= 1.0 - 0.30 * smoothstep(0.075, 0.0, abs(p.z - 0.46 - (p.y - 1.2) * 0.22)) * step(0.95, p.y) * step(p.y, 1.55);      // 어깨 뒤의 골
	c *= 1.0 - 0.26 * smoothstep(0.070, 0.0, abs(p.z + 0.44 + (p.y - 1.1) * 0.35)) * step(0.88, p.y) * step(p.y, 1.42);      // 넓적다리 앞의 골
	vec3 dark = vec3(0.016, 0.013, 0.012);
	float low = (1.0 - smoothstep(0.46, 0.70, p.y + n * 0.10)) * step(0.25, rnd.y);
	c = mix(c, dark, low * 0.86);
	float muzzle = smoothstep(1.40, 1.52, p.z) * step(1.45, p.y);
	c = mix(c, dark, muzzle * 0.70);
	vec3 white = vec3(0.60, 0.55, 0.47);
	float sock = (1.0 - smoothstep(0.24, 0.29, p.y + n * 0.05)) * step(0.62, rnd.z) * step(0.0, p.x * p.z * (rnd.x > 0.5 ? 1.0 : -1.0));
	c = mix(c, white, sock * 0.85);
	float blaze = (1.0 - smoothstep(0.022, 0.032, abs(p.x))) * smoothstep(1.24, 1.27, p.z) * step(1.70, p.y) * step(0.55, rnd.x);
	c = mix(c, white, blaze * 0.85);
	// 눈
	vec2 e = vec2((p.y - 1.905) / 0.021, (p.z - 1.205) / 0.030);
	float eye = (1.0 - smoothstep(0.75, 1.0, length(e))) * step(0.10, abs(p.x));
	c = mix(c, vec3(0.010, 0.008, 0.007), eye);
	c = mix(c, vec3(0.55), (1.0 - smoothstep(0.15, 0.30, length(e - vec2(0.35, 0.25)))) * step(0.10, abs(p.x)));
	return c;
}

// 말의 가죽끈: 청동 징을 박았다
vec3 gp_strap(vec3 base, vec2 s) {
	float t = abs(fract(s.x) - 0.5);
	vec3 c = base * mix(1.15, 0.62, smoothstep(0.06, 0.20, t));
	vec2 q = vec2((fract(s.x) - 0.5) * 0.090, (fract(s.y * 17.0) - 0.5) / 17.0);
	float stud = 1.0 - smoothstep(0.0095, 0.0125, length(q));
	return mix(mix(c, vec3(0.42, 0.28, 0.10), stud), base, gp_fade(s * vec2(1.0, 17.0), 0.5, 1.2));
}

// 언치(안장 천): 편 색 바탕에 검은 테두리와 금빛 줄, 마름모 무늬
vec3 gp_saddle(vec3 base, vec2 s, vec3 line, vec3 p) {
	float ex = 1.0 - abs(s.x);
	float ez = 1.0 - abs(s.y * 2.0 - 1.0);
	vec2 g = vec2(p.z, (1.0 - ex) * 0.62) * 11.0;
	vec2 d = abs(fract(vec2(g.x + g.y, g.x - g.y) * 0.5) - 0.5);
	vec3 c = base * mix(0.70, 1.02, smoothstep(0.02, 0.06, min(d.x, d.y))) * mix(0.85, 1.1, bp_noise(p.zy * 22.0));
	float e = min(ex * 0.62, ez * 0.37);
	c = mix(c, line, step(e, 0.052));
	c = mix(c, vec3(0.40, 0.27, 0.10), step(abs(e - 0.030), 0.0055));
	return c;
}

// 겹마름모를 짠 비단. s = 미터
vec3 gp_silk(vec3 base, vec2 s) {
	vec2 g = s * vec2(34.0, 22.0);
	vec2 d = abs(fract(g) - 0.5);
	float m = d.x + d.y;
	float weave = max(1.0 - smoothstep(0.035, 0.075, abs(m - 0.36)), 1.0 - smoothstep(0.09, 0.13, m));
	float fold = mix(0.70, 1.08, smoothstep(0.25, 0.70, bp_noise(vec2(s.x * 15.0, s.y * 4.0))));
	return base * fold * mix(1.0 + 0.42 * weave, 1.08, gp_fade(g, 0.30, 0.80));
}

// 금동 장식: 빛을 받는 모서리와 어두운 골이 또렷하다. n = 화면에서 본 면의 방향
vec3 gp_gilt(vec3 base, vec3 n) {
	float k = dot(normalize(n), normalize(vec3(-0.35, 0.80, 0.48)));
	return base * mix(0.40, 1.25, smoothstep(-0.25, 0.75, k)) + vec3(0.36, 0.30, 0.18) * smoothstep(0.86, 0.97, k);
}

// 문사의 긴 옷자락(곡거): 앞섶에서 시작한 넓은 깃이 오른쪽으로 몸을 한 바퀴 감아 내려오고, 밑단도 같은 띠로 두른다
vec3 gp_robe(vec3 base, vec2 s, vec3 p, vec3 band, vec3 line) {
	vec3 c = gp_linen(base, s);
	float a = atan(p.x, p.z);
	float turn = fract((0.45 - a) / 6.2831853);
	float d = abs(p.y - mix(1.02, 0.20, pow(turn, 0.85))) * 0.86;
	c = mix(c, gp_silk(band, vec2(a * 0.25, p.y)), max(step(d, 0.034), step(p.y, 0.205)));
	float l = max(1.0 - smoothstep(0.0022, 0.0040, abs(d - 0.034)), 1.0 - smoothstep(0.0022, 0.0040, abs(p.y - 0.205)));
	return mix(c, line, l * 0.8);
}

vec3 gp_leather(vec3 base, vec2 s) {
	return base * mix(0.72, 1.14, bp_noise(s * vec2(26.0, 40.0)) * 0.7 + bp_noise(s * vec2(80.0, 90.0)) * 0.3);
}

// 번호에 맞는 무늬(병사와 장수가 함께 쓴다). cord = 찰갑을 엮은 끈 · rim = 비늘의 테 · dark = 검은 테두리 · n = 화면에서 본 면의 방향
vec3 gp_fill(int id, vec3 base, vec2 s, vec3 p, vec3 n, vec3 cord, vec3 rim, vec3 dark) {
	if (id == 20 || id == 21 || id == 22 || id == 33) {
		return gp_cloth(base, s);
	}
	if (id == 23) {
		return gp_plate(base, s, cord);
	}
	if (id == 24) {
		return gp_scale(base, s, rim);
	}
	if (id == 25) {
		return gp_braid(base, s);
	}
	if (id == 27) {
		return gp_leather(base, s);
	}
	if (id == 28) {
		return gp_wood(base, s);
	}
	if (id == 30) {
		return gp_wraps(base, s);
	}
	if (id == 31) {
		return gp_plate(base, s, base * 0.35);
	}
	if (id == 32) {
		// 윤기: 비스듬히 위를 보는 띠에서 가닥마다 빛난다
		float ring = 1.0 - smoothstep(0.0, 0.36, abs(n.y - 0.52));
		return gp_hair(base, s) + vec3(0.030, 0.032, 0.038) * ring * smoothstep(0.42, 0.78, bp_noise(vec2(s.x * 150.0 + 7.0, s.y * 9.0)));
	}
	if (id == 34) {
		// 등은 어둡고 날은 희다. 몸통에는 겹마름모의 은은한 무늬(월왕 구천의 검처럼 담금질로 새긴 암문)
		float w = abs(cos(6.2831853 * s.x));
		float dm = abs(fract(s.y * 24.0) - 0.5) * 2.0;
		float mesh = 1.0 - smoothstep(0.05, 0.13, abs(abs(dm - w * 1.25) - 0.16));
		mesh *= step(w, 0.80) * (1.0 - gp_fade(vec2(s.y * 24.0, w), 0.14, 0.34));
		return base * mix(0.62, 1.45, smoothstep(0.35, 0.95, w)) * (1.0 - 0.34 * mesh);
	}
	if (id == 35) {
		return gp_strap(base, s);
	}
	if (id == 36) {
		return gp_saddle(base, s, dark, p);
	}
	if (id == 38) {
		return gp_silk(base, s);
	}
	if (id == 39) {
		return gp_gilt(base, n);
	}
	if (id == 40) {
		return gp_linen(base, s);
	}
	return base;
}
