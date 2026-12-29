// 싸움터의 건물과 살림살이(막사 · 목책 · 성벽 · 문루 · 수레): 무늬 번호에 따라 다진 흙 · 삼베 · 기와 · 이엉 · 통나무를 그린다(그림 파일 없음)
// 메시(works.gd): COLOR = (바탕색 sRGB, a = 편 색을 받는 만큼), UV = 겉면 좌표(미터), UV2 = (무늬 번호, 바람에 흔들리는 폭 미터)
// 여러 개를 한꺼번에 놓을 때(MultiMesh): INSTANCE_CUSTOM = (편 색 sRGB, 하나마다 다른 값 0.01~1)
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, cull_disabled;

#include "res://src/render/garb_pattern.gdshaderinc"

uniform vec4 team : source_color = vec4(0.70, 0.16, 0.12, 1.0);
uniform float snow = 0.0;
uniform float wet = 0.0;
uniform float wind = 1.0;
uniform float lamp = 0.0;          // 안에 켜 둔 불(밤 1)
uniform float burn = 0.0;          // 타 버린 것
global uniform float near_k;
uniform float near_cut = 0.0;      // 카메라에 이보다 가까운 것은 성기게 비운다(싸움을 가리지 않게)
uniform float cut_wide = 0.0;      // 0 = 화면 한복판만 비운다(옆에 걸친 집이 모래알처럼 부서져 보이지 않게) · 1 = 화면 끝까지

varying flat vec3 v_team;
varying flat float v_seed;
varying vec3 v_base;
varying float v_tint;
varying flat float v_pat;
varying vec2 v_uv;
varying vec3 v_wn;
varying vec3 v_wp;

void vertex() {
	bool many = INSTANCE_CUSTOM.a > 0.001;
	v_seed = many ? INSTANCE_CUSTOM.a : 0.37;
	v_team = many ? bp_srgb(INSTANCE_CUSTOM.rgb) : team.rgb;
	v_base = bp_srgb(COLOR.rgb);
	v_tint = COLOR.a;
	v_pat = UV2.x;
	v_uv = UV;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (UV2.y > 0.0) {
		float t = TIME * 1.7 + v_seed * 40.0;
		float k = sin(t + wp.x * 0.9 + wp.z * 0.7) * 0.6 + sin(t * 2.3 + wp.x * 2.1 - wp.y * 1.7) * 0.4;
		VERTEX += NORMAL * k * UV2.y * wind;
	}
	v_wp = wp;
	v_wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

float wk_far(vec2 s, float period, float a, float b) {
	vec2 w = fwidth(s) / period;
	return smoothstep(a, b, max(w.x, w.y));
}

// 다진 흙(판축): 널을 대고 한 켜씩 다져 올린 벽. s = (벽을 따라, 땅에서 잰 높이)
vec3 wk_earth(vec3 base, vec2 s, float seed) {
	float y = s.y + (bp_noise(vec2(s.x * 0.33 + seed * 40.0, s.y * 1.1)) - 0.5) * 0.24;
	float lift = 0.47;
	float row = floor(y / lift);
	float fy = fract(y / lift) * lift;
	float far = wk_far(s, 1.0, 0.03, 0.13);
	vec3 c = base * mix(0.94, 1.05, bp_hash(vec2(row, 3.0)));
	// 절굿공이로 다진 얇은 켜와 흙 알갱이
	float thin = bp_noise(vec2(s.x * 0.5 + row * 7.0, y * 11.0)) * 0.6 + bp_noise(vec2(s.x * 1.7, y * 24.0)) * 0.4;
	c *= mix(mix(0.83, 1.11, thin), 1.0, far);
	c *= mix(mix(0.90, 1.07, bp_noise(s * vec2(11.0, 15.0) + seed * 9.0)), 1.0, far);
	// 켜 사이의 금: 끊겼다 이어졌다 한다
	float edge = min(fy, lift - fy);
	float gap = (1.0 - smoothstep(0.004, 0.066, edge)) * smoothstep(0.40, 0.70, bp_noise(vec2(s.x * 0.8, row * 5.3)));
	c *= 1.0 - gap * mix(0.34, 0.15, far);
	// 널을 받치던 가로대가 빠진 구멍
	if (mod(row, 4.0) < 0.5 && row > 2.0) {
		float hx = (fract((s.x + bp_hash(vec2(row, 9.0)) * 2.0) / 2.6) - 0.5) * 2.6;
		float d = length(vec2(hx, fy - lift * 0.5));
		float drip = (1.0 - smoothstep(0.03, 0.07, abs(hx))) * step(fy, lift * 0.5);
		c *= 1.0 - drip * 0.18;
		c = mix(c, base * 0.10, (1.0 - smoothstep(0.055, 0.075, d)) * (1.0 - far));
	}
	// 빗물이 흘러내린 자국과 허물어진 자리
	float run = bp_noise(vec2(s.x * 1.7, s.y * 0.09 + 3.0)) * 0.6 + bp_noise(vec2(s.x * 4.9, s.y * 0.20)) * 0.4;
	c *= 1.0 - 0.26 * smoothstep(0.52, 0.80, run);
	float bite = smoothstep(0.66, 0.735, bp_noise(s * vec2(0.42, 0.62) + 9.0 + seed * 20.0));
	c = mix(c, base * mix(0.80, 1.18, bp_noise(s * 6.5)), bite * 0.62);
	// 밑동은 축축하고 짙다
	c *= mix(0.70, 1.0, smoothstep(0.05, 1.5, s.y + (bp_noise(vec2(s.x * 1.2, 1.7)) - 0.5) * 0.9));
	return c;
}

// 삼베: 반 미터 너비의 천을 잇댔다. s = (솔기를 가로질러, 땅에서 잰 높이)
vec3 wk_canvas(vec3 base, vec2 s, float seed) {
	float strip = floor(s.x / 0.50);
	float fx = fract(s.x / 0.50) * 0.50;
	float px = fwidth(s.x);
	vec3 c = base * mix(0.93, 1.05, bp_hash(vec2(strip, floor(seed * 97.0))));
	float seam = 1.0 - smoothstep(0.004 + px * 0.4, 0.012 + px, min(fx, 0.5 - fx));
	c *= 1.0 - seam * 0.30 * (1.0 - smoothstep(0.02, 0.09, px));
	// 늘어진 주름(붓 자국)
	float fold = bp_noise(vec2(s.x * 1.9 + seed * 9.0, s.y * 0.5)) * 0.60 + bp_noise(vec2(s.x * 5.3, s.y * 0.9 + 4.0)) * 0.40;
	c *= mix(0.80, 1.06, smoothstep(0.24, 0.66, fold));
	// 비 맞은 얼룩과 덧댄 조각
	c *= 1.0 - 0.16 * smoothstep(0.58, 0.72, bp_noise(s * 1.3 + seed * 31.0));
	vec2 pc = floor(s / vec2(0.5, 0.6));
	if (bp_hash(pc + floor(seed * 53.0)) > 0.965) {
		vec2 pf = abs(fract(s / vec2(0.5, 0.6)) - 0.5);
		float in_ = step(max(pf.x, pf.y), 0.36);
		c = mix(c, base * vec3(0.78, 0.72, 0.62), in_ * 0.8);
		c *= 1.0 - (step(max(pf.x, pf.y), 0.385) - in_) * 0.5;
	}
	// 땅에 끌린 자락의 흙물
	float mud = 1.0 - smoothstep(0.08, 0.72, s.y + (bp_noise(vec2(s.x * 2.7, seed * 11.0)) - 0.5) * 0.34);
	return mix(c, vec3(0.205, 0.145, 0.090), mud * 0.62);
}

// 기와: 둥근 수키와 줄과 오목한 암키와. s = (처마를 따라, 용마루에서 내려온 거리)
vec3 wk_tile(vec3 base, vec2 s) {
	vec2 per = vec2(0.36, 0.42);
	vec2 g = s / per;
	vec2 f = fract(g);
	vec2 id = floor(g);
	float d = abs(f.x - 0.5) * 2.0;
	float back = 1.0 - smoothstep(0.52, 0.60, d);
	float hump = sqrt(max(0.0, 1.0 - d * d / 0.34));
	float lit = mix(mix(0.36, 0.72, smoothstep(0.60, 1.0, d)), mix(0.62, 1.55, hump), back);
	float lip = smoothstep(0.0, 0.16, f.y);
	vec3 c = base * lit * mix(0.80, 1.18, bp_hash(id + step(0.5, back) * 31.0)) * mix(0.55, 1.0, lip);
	c *= mix(0.86, 1.10, bp_noise(s * 0.55));
	c = mix(c, vec3(0.085, 0.100, 0.050), 0.45 * smoothstep(0.62, 0.78, bp_noise(s * vec2(0.8, 1.4) + 5.0)) * (1.0 - back));
	return mix(c, base * 0.88, wk_far(g, 1.0, 0.28, 0.75));
}

// 처마 끝의 막새: 둥근 와당이 줄지어 박혔다. s = (처마를 따라, 0 위 … 1 아래)
vec3 wk_eave(vec3 base, vec2 s) {
	float x = (fract(s.x / 0.36) - 0.5) * 0.36;
	float r = length(vec2(x, (s.y - 0.46) * 0.24));
	vec3 c = base * 0.34;
	c = mix(c, base * 1.35, 1.0 - smoothstep(0.092, 0.104, r));
	float ring = 1.0 - smoothstep(0.006, 0.013, abs(r - 0.076));
	float a = atan(x, s.y - 0.46);
	float cloud = smoothstep(0.2, 0.7, abs(sin(a * 4.0))) * step(0.030, r) * step(r, 0.064);
	c *= 1.0 - 0.55 * max(ring, cloud * 0.8);
	return mix(c, base * 0.62, wk_far(s, 0.36, 0.28, 0.75));
}

// 이엉: 짚을 겹겹이 이었다. s = (처마를 따라, 내려온 거리)
vec3 wk_thatch(vec3 base, vec2 s) {
	float k = bp_noise(vec2(s.x * 34.0, s.y * 2.6)) * 0.55 + bp_noise(vec2(s.x * 90.0 + 3.0, s.y * 5.0)) * 0.45;
	float y = s.y + (bp_noise(vec2(s.x * 7.0, floor(s.y / 0.46))) - 0.5) * 0.12;
	float f = fract(y / 0.46);
	float far = wk_far(s, 0.10, 0.3, 1.2);
	vec3 c = base * mix(mix(0.55, 1.22, k), 0.95, far);
	c *= mix(0.62, 1.05, smoothstep(0.0, 0.34, f)) * mix(1.0, 1.14, smoothstep(0.7, 1.0, f));
	return c * mix(0.80, 1.10, bp_noise(s * 0.8 + 2.0));
}

// 회벽: 처마 밑의 그늘, 갈라진 금, 밑의 흙탕물. s = (가로, 높이)
vec3 wk_plaster(vec3 base, vec2 s, float seed) {
	vec3 c = base * mix(0.86, 1.05, bp_noise(s * 1.1 + seed * 20.0)) * mix(0.95, 1.03, bp_noise(s * 9.0));
	float cr = abs(bp_noise(s * vec2(1.6, 2.2) + seed * 7.0) - 0.5);
	c *= 1.0 - (1.0 - smoothstep(0.004, 0.012, cr)) * 0.30 * smoothstep(0.55, 0.75, bp_noise(s * 0.7 + 3.0));
	float run = bp_noise(vec2(s.x * 3.1, s.y * 0.25));
	return c * (1.0 - 0.16 * smoothstep(0.55, 0.85, run));
}

// 세로 살창. s = 미터
vec3 wk_lattice(vec3 base, vec2 s) {
	float f = abs(fract(s.x / 0.15) - 0.5) * 0.15;
	float bar = 1.0 - smoothstep(0.024, 0.031, f);
	vec3 c = mix(vec3(0.010, 0.008, 0.007), base * mix(0.7, 1.15, bp_noise(vec2(s.x * 40.0, s.y * 3.0))), bar);
	return mix(c, base * 0.42, wk_far(s, 0.15, 0.3, 0.8));
}

// 통나무 껍질과 켠 널. s = (둘레, 길이)
vec3 wk_bark(vec3 base, vec2 s) {
	float k = bp_noise(vec2(s.x * 26.0, s.y * 2.2)) * 0.6 + bp_noise(vec2(s.x * 70.0, s.y * 7.0)) * 0.4;
	vec3 c = base * mix(0.50, 1.22, smoothstep(0.20, 0.80, k));
	c *= 1.0 - 0.35 * smoothstep(0.72, 0.80, bp_noise(s * vec2(9.0, 1.7) + 4.0));       // 옹이
	return mix(c, base * 0.92, wk_far(s, 0.06, 0.5, 1.6));
}

vec3 wk_rings(vec3 base, vec2 s) {
	float r = length(s) + (bp_noise(s * 20.0) - 0.5) * 0.012;
	return base * mix(0.70, 1.12, smoothstep(0.2, 0.8, abs(fract(r * 42.0) - 0.5) * 2.0));
}

// 널판: 너비 0.24m. s = (널을 가로질러, 널을 따라)
vec3 wk_boards(vec3 base, vec2 s) {
	float n = floor(s.x / 0.24);
	float f = fract(s.x / 0.24) * 0.24;
	float px = fwidth(s.x);
	vec3 c = base * mix(0.78, 1.14, bp_hash(vec2(n, 5.0)));
	c *= mix(0.72, 1.12, bp_noise(vec2(s.x * 48.0, s.y * 2.6 + n * 9.0)) * 0.7 + bp_noise(vec2(s.x * 120.0, s.y * 8.0)) * 0.3);
	c *= 1.0 - (1.0 - smoothstep(0.004 + px * 0.3, 0.011 + px, min(f, 0.24 - f))) * 0.72 * (1.0 - smoothstep(0.05, 0.14, px));
	return c;
}

vec3 wk_wicker(vec3 base, vec2 s) {
	vec2 g = s / vec2(0.085, 0.040);
	vec2 id = floor(g);
	vec2 f = fract(g) - 0.5;
	float over = mod(id.x + id.y, 2.0);
	float lit = over > 0.5 ? 1.16 - abs(f.x) * 0.9 : 0.78 - abs(f.y) * 0.5;
	return base * mix(lit, 0.85, wk_far(g, 1.0, 0.35, 0.9)) * mix(0.85, 1.1, bp_noise(s * 5.0));
}

vec3 wk_sack(vec3 base, vec2 s) {
	float k = bp_noise(s * vec2(6.0, 4.0)) * 0.6 + bp_noise(s * 15.0) * 0.4;
	vec3 c = base * mix(0.66, 1.10, smoothstep(0.22, 0.72, k));
	vec2 w = fract(s / 0.022);
	return c * mix(0.88 + 0.16 * step(0.5, w.x) * step(0.5, w.y), 1.0, wk_far(s, 0.022, 0.3, 0.8));
}

vec3 wk_straw(vec3 base, vec2 s) {
	float k = bp_noise(vec2(s.x * 60.0 + s.y * 22.0, s.y * 6.0)) * 0.5 + bp_noise(vec2(s.x * 11.0 - s.y * 40.0, s.x * 7.0)) * 0.5;
	return base * mix(0.50, 1.28, smoothstep(0.22, 0.78, k));
}

// 파 올린 흙과 자갈. s = 땅 위의 자리(미터)
vec3 wk_soil(vec3 base, vec2 s) {
	float k = bp_noise(s * 2.3) * 0.5 + bp_noise(s * 7.1) * 0.3 + bp_noise(s * 19.0) * 0.2;
	vec3 c = base * mix(0.62, 1.20, smoothstep(0.22, 0.78, k));
	return mix(c, base * 1.35, smoothstep(0.80, 0.86, bp_noise(s * 5.7 + 11.0)) * 0.7);
}

vec3 wk_stone(vec3 base, vec2 s) {
	float row = floor(s.y / 0.42);
	vec2 g = vec2(s.x / 0.86 + 0.5 * mod(row, 2.0) + bp_hash(vec2(row, 2.0)) * 0.2, s.y / 0.42);
	vec2 f = fract(g);
	float e = min(min(f.x, 1.0 - f.x) * 0.86, min(f.y, 1.0 - f.y) * 0.42);
	vec3 c = base * mix(0.80, 1.14, bp_hash(floor(g))) * mix(0.84, 1.10, bp_noise(s * 5.0));
	return c * mix(0.40, 1.0, smoothstep(0.008, 0.030 + fwidth(s.x), e));
}

// 옻칠한 기둥: 한쪽이 번들거린다
vec3 wk_lacquer(vec3 base, vec2 s, vec3 n) {
	vec3 c = base * mix(0.84, 1.08, bp_noise(vec2(s.x * 12.0, s.y * 1.4)));
	float k = dot(normalize(n), normalize(vec3(-0.45, 0.35, 0.82)));
	c *= mix(0.55, 1.12, smoothstep(-0.2, 0.75, k));
	return mix(c * mix(0.62, 1.0, smoothstep(0.02, 0.34, s.y)), base * 1.6 + 0.05, smoothstep(0.90, 0.985, k) * 0.45);
}

// 휘장의 드림(垂幔): 한 자락씩 걷어 올려 끈으로 묶었다 — 자락은 아래로 불룩하고, 묶은 자리마다 끈이 두 갈래로 늘어진다.
// s = (처마를 따라, 0 위 … 1 아래)
vec3 wk_valance(vec3 base, vec2 s, out float keep) {
	float span = 1.06;
	float f = fract(s.x / span) - 0.5;
	float e = 1.0 - 4.0 * f * f;
	float low = 0.36 + 0.46 * e;
	float k = s.y / low;                                         // 자락 안에서의 자리(1 = 밑단)
	float px = fwidth(s.x);
	vec3 pale = vec3(0.66, 0.53, 0.31);
	// 묶은 자리로 모이는 휜 주름
	float fold = sin(k * 17.0 + bp_noise(vec2(floor(s.x / span) * 3.0, k * 3.0)) * 4.0) * 0.5 + 0.5;
	vec3 c = base * mix(mix(0.58, 1.12, fold), 0.92, smoothstep(0.05, 0.22, px));
	c = mix(c, base * 0.42, smoothstep(0.84, 0.86, k));
	c = mix(c, pale, (1.0 - smoothstep(0.012, 0.022 + px * 0.3, abs(k - 0.82))) * 0.8);
	c = mix(c, base * 0.36, 1.0 - smoothstep(0.050, 0.060, s.y));            // 위의 띠
	c = mix(c, pale, (1.0 - smoothstep(0.012, 0.024, abs(s.y - 0.075))) * 0.8);
	keep = step(k, 1.0);
	// 끈
	float d = (0.5 - abs(f)) * span;
	float tail = 0.040 + 0.030 * smoothstep(0.30, 1.0, s.y);
	float cut = 0.99 - 0.10 * (1.0 - smoothstep(0.0, 0.05, d));
	if (d < tail && s.y > 0.05 && s.y < cut) {
		c = mix(pale, base * 1.25 + 0.03, 0.35) * mix(0.60, 1.05, smoothstep(0.0, 0.028, d));
		c *= mix(1.0, 0.5, 1.0 - smoothstep(0.012, 0.030, abs(s.y - 0.30)));      // 매듭
		keep = 1.0;
	}
	return c;
}

// 드리운 휘장: 길게 흐르는 부드러운 주름, 밑단의 띠
vec3 wk_drape(vec3 base, vec2 s) {
	float k = bp_noise(vec2(s.x * 7.0, s.y * 0.35)) * 0.65 + bp_noise(vec2(s.x * 19.0, s.y * 0.7 + 3.0)) * 0.35;
	vec3 c = base * mix(0.70, 1.08, smoothstep(0.24, 0.68, k));
	float h = s.y - 0.30;
	c = mix(c, base * 0.40, smoothstep(0.26, 0.24, h));
	return mix(c, vec3(0.62, 0.50, 0.29), (1.0 - smoothstep(0.012, 0.024 + fwidth(s.y) * 0.4, abs(h - 0.285))) * 0.75);
}

// 성벽과 처마에 드리운 천: 두 줄 테두리와 느슨한 주름. s = (가로 0~1 + 2 × 열 배 한 길이비, 세로 0 위 … 1 아래)
vec3 wk_banner(vec3 base, vec2 s) {
	float tall = floor(s.x * 0.5 + 0.02) * 0.1;
	s.x -= tall * 20.0;
	float k = bp_noise(vec2(s.x * 4.6 + s.y * 1.1, s.y * 1.7)) * 0.7 + bp_noise(vec2(s.x * 11.0, s.y * 3.0 + 5.0)) * 0.3;
	vec3 c = base * mix(0.76, 1.08, smoothstep(0.24, 0.70, k));
	float side = min(s.x, 1.0 - s.x);
	float low = (1.0 - s.y) * tall;
	float e = min(side, low);
	float px = fwidth(s.x) * 0.5;
	c = mix(c, base * 0.48, 1.0 - smoothstep(0.105, 0.115 + px, e));
	c = mix(c, vec3(0.62, 0.50, 0.29), (1.0 - smoothstep(0.012, 0.022 + px, abs(e - 0.128))) * 0.85);
	return c;
}

// 성문의 문짝: 두꺼운 널, 쇠띠, 청동 못. s = 미터
vec3 wk_door(vec3 base, vec2 s) {
	vec3 c = wk_boards(base, s);
	float by = abs(fract(s.y / 1.55) - 0.5) * 1.55;
	c = mix(c, vec3(0.030, 0.028, 0.027) * mix(0.8, 1.6, bp_noise(s * 14.0)), 1.0 - smoothstep(0.115, 0.125, by));
	vec2 q = vec2((fract(s.x / 0.42) - 0.5) * 0.42, (fract(s.y / 1.55) - 0.5) * 1.55);
	float r = length(q);
	float lit = smoothstep(0.075, -0.05, q.x - q.y);
	return mix(c, vec3(0.42, 0.28, 0.11) * mix(0.45, 1.5, lit), 1.0 - smoothstep(0.066, 0.076, r));
}

// 북 가죽: s = 가운데에서 잰 자리(미터). 테두리에 못이 두 줄
vec3 wk_hide(vec3 base, vec2 s, float rim) {
	float r = length(s) / rim;
	vec3 c = base * mix(0.86, 1.06, bp_noise(s * 9.0));
	c *= mix(0.72, 1.0, smoothstep(0.02, 0.36, r));          // 채가 닿는 한가운데가 닳았다
	float a = atan(s.y, s.x);
	vec2 q = vec2((fract(a / 6.2831853 * 26.0) - 0.5) * 6.2831853 / 26.0 * r, r - 0.93);
	c = mix(c, base * 0.52, smoothstep(0.86, 0.88, r));
	return mix(c, vec3(0.30, 0.20, 0.08), 1.0 - smoothstep(0.026, 0.036, length(q)));
}

void fragment() {
	if (near_cut > 0.0 && !IN_SHADOW_PASS) {
		float side = abs(SCREEN_UV.x - 0.5) * 2.0;
		float lim = near_cut * near_k * mix(mix(1.0, 0.2, smoothstep(0.40, 0.66, side)), 1.0, cut_wide);
		if (-VERTEX.z < lim) {
			float n = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
			if (n >= smoothstep(lim * 0.72, lim, -VERTEX.z)) { discard; }
		}
	}
	int id = int(v_pat + 0.5);
	vec3 base = mix(v_base, v_team * (v_base.r + v_base.g + v_base.b) * 0.667, v_tint);
	vec2 s = v_uv;
	vec3 c = base;
	float glow = 0.0;
	float damp = 1.0;
	switch (id) {
		case 1: c = wk_earth(base, s, v_seed); break;
		case 2: c = wk_bark(base, s); break;
		case 3: c = wk_canvas(base, s, v_seed); break;
		case 4: c = wk_tile(base, s); break;
		case 5: c = wk_eave(base, s); break;
		case 6: c = wk_thatch(base, s); break;
		case 7: c = wk_plaster(base, s, v_seed); break;
		case 8: c = wk_lattice(base, s); break;
		case 9: c = wk_lacquer(base, s, NORMAL); break;
		case 10: c = wk_stone(base, s); break;
		case 11: c = wk_boards(base, s); break;
		case 12: c = gp_wood(base, s * vec2(0.5, 0.35)); break;
		case 13: c = wk_rings(base, s); break;
		case 14: c = wk_wicker(base, s); break;
		case 15: c = wk_sack(base, s); break;
		case 16: c = wk_straw(base, s); break;
		case 17: c = wk_soil(base, s); break;
		case 18: c = vec3(0.006, 0.005, 0.005); damp = 0.0; break;
		case 19: c = mix(vec3(0.010, 0.008, 0.007), vec3(0.96, 0.52, 0.17), lamp); glow = lamp; damp = 0.0; break;
		case 20: c = gp_gilt(base, NORMAL); break;
		case 21: c = base * mix(0.55, 1.15, abs(fract(s.y * 22.0 + s.x * 1.5) - 0.5) * 2.0); break;
		case 22: c = wk_hide(base, s, 0.62); break;
		case 23: {
			float keep = 1.0;
			c = wk_valance(base, s, keep);
			if (keep < 0.5) { discard; }
			break;
		}
		case 24: c = gp_shield(base, vec3(0.42, 0.30, 0.15), s, clamp(max(abs(s.x) / 0.27, abs(s.y) / 0.43), 0.0, 1.0)); break;
		case 25: c = wk_door(base, s); break;
		case 26: c = mix(vec3(0.012, 0.010, 0.009), vec3(0.10, 0.09, 0.08), smoothstep(0.45, 0.85, bp_noise(s * vec2(30.0, 9.0)))); damp = 0.3; break;
		case 27: c = gp_cloth(base, s); break;
		case 28: c = gp_silk(base, s); break;
		case 29: c = wk_drape(base, s); break;
		case 30: c = wk_banner(base, s); break;
	}
	if (!FRONT_FACING) {
		c *= 0.40;            // 천의 안쪽
		if (id == 3 || id == 27) { glow = lamp * 0.10; }
	}
	// 눈과 비
	float up = smoothstep(0.30, 0.78, v_wn.y) * damp;
	if (snow > 0.0) {
		float n = bp_noise(v_wp.xz * 1.6) * 0.6 + bp_noise(v_wp.xz * 5.0) * 0.4;
		c = mix(c, vec3(0.80, 0.82, 0.86), snow * up * smoothstep(0.14, 0.44, n) * 0.92);
	}
	c *= 1.0 - wet * 0.30 * damp;
	if (burn > 0.0) {
		float k = bp_noise(v_wp.xy * 3.1 + v_wp.z * 2.3) * 0.6 + bp_noise(v_wp.xz * 9.0 + v_wp.y * 7.0) * 0.4;
		c = mix(c, mix(vec3(0.012, 0.010, 0.009), vec3(0.075, 0.066, 0.058), smoothstep(0.45, 0.80, k)), burn * smoothstep(0.10, 0.34, k + 0.12));
	}
	ALBEDO = c;
	EMISSION = c * glow * 0.9;
	ROUGHNESS = id == 21 ? 0.25 : 1.0;        // 가는 줄에는 먹선을 두르지 않는다
}
