// 천하 지도의 땅: 종이빛 바탕에 옅은 채색, 산은 비탈을 따라 내려 그은 먹 붓질(준), 골짜기는 안개로 비운다.
// COLOR.r 산 정도, COLOR.g 강가, COLOR.b 등성이, COLOR.a 땅의 결(0 서북의 누런 흙 · 0.5 보통 · 1 물 많은 남쪽).
// territory: 나라의 색(rgb)과 다스림이 미치는 정도(a), rim: 나라의 경계까지의 거리(0 경계 · 1 여덟 칸 안쪽). 땅은 옅게 물들이고 경계 안쪽에 짙은 띠와 먹선을 두른다.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

global uniform float map_month;
global uniform float map_snow;
global uniform vec2 map_south;      // 이 줄(z)의 남쪽으로는 눈이 드물다
uniform vec2 board = vec2(160.0, 116.0);
uniform sampler2D territory : filter_linear, repeat_disable;      // 이 셰이더는 색을 화면의 색으로 셈하므로 풀지 않고 읽는다
uniform sampler2D rim : filter_linear, repeat_disable, hint_default_white;
uniform float terr_mix = 0.75;
uniform float terr_line = 0.8;
uniform vec4 paper : source_color = vec4(0.925, 0.882, 0.785, 1.0);
uniform vec4 back = vec4(0.925, 0.882, 0.785, 1.0);   // 배경 종이(가장자리가 녹아드는 색)

varying vec3 wp;
varying float mnt;
varying float bank;
varying float ridge;
varying float clime;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float s = 0.0; float a = 0.5;
	for (int i = 0; i < 4; i++) { s += vnoise(p) * a; p = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 2.03; a *= 0.5; }
	return s;
}

// 달마다 들판 색(옅은 담채)
vec3 season(float m) {
	vec3 winter = vec3(0.80, 0.75, 0.66);
	vec3 spring = vec3(0.73, 0.78, 0.58);
	vec3 summer = vec3(0.60, 0.68, 0.46);
	vec3 autumn = vec3(0.84, 0.71, 0.46);
	vec3 c = mix(winter, spring, smoothstep(1.6, 3.2, m));
	c = mix(c, summer, smoothstep(4.0, 5.6, m));
	c = mix(c, autumn, smoothstep(7.2, 8.8, m));
	c = mix(c, winter, smoothstep(9.6, 11.0, m));
	return c;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	mnt = COLOR.r;
	bank = COLOR.g;
	ridge = COLOR.b;
	clime = COLOR.a;
}

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec2 p = wp.xz;
	float big = fbm(p * 0.055);
	float mid = fbm(p * 0.22 + 7.0);
	float fine = vnoise(p * 2.1);

	// 들판: 종이빛에 철 따라 옅은 색
	vec3 grass = season(map_month);
	float south = smoothstep(0.55, 1.0, clime);
	float loess = 1.0 - smoothstep(0.0, 0.45, clime);
	grass = mix(grass, vec3(0.62, 0.71, 0.50), south * 0.55);
	grass = mix(grass, vec3(0.86, 0.72, 0.50), loess * 0.62);
	vec3 col = mix(paper.rgb, grass, 0.34 + 0.40 * smoothstep(0.35, 0.65, big));
	col *= 0.93 + 0.10 * mid + 0.05 * fine;

	// 산: 비탈을 따라 내려 긋는 붓질. 세계의 두 방향(동서·남북)을 비탈이 보는 쪽에 맞춰 섞는다.
	float slope = 1.0 - n.y;
	float warp = (mid - 0.5) * 2.2;
	float kx = smoothstep(0.32, 0.68, abs(n.x) / (abs(n.x) + abs(n.z) + 0.0001));
	float s1 = mix(vnoise(vec2(p.x * 1.9 + warp, wp.y * 0.55 + big * 4.0)), vnoise(vec2(p.y * 1.9 + warp, wp.y * 0.55 + 3.0)), kx);
	float s2 = mix(vnoise(vec2(p.x * 5.2 - warp, wp.y * 1.2)), vnoise(vec2(p.y * 5.2 - warp, wp.y * 1.2 + 9.0)), kx);
	float st = s1 * 0.6 + s2 * 0.4;
	float rock = smoothstep(0.04, 0.34, slope) * smoothstep(0.02, 0.22, mnt);
	// 산색: 기슭은 옅은 풀빛, 허리는 청록(석록), 마루는 먹
	vec3 foot = mix(grass * 0.92, vec3(0.56, 0.62, 0.50), 0.5 - 0.35 * loess);
	vec3 body = mix(vec3(0.36, 0.48, 0.44), vec3(0.58, 0.47, 0.34), loess * 0.65);
	vec3 top = vec3(0.24, 0.29, 0.31);
	vec3 hill = mix(foot, body, smoothstep(0.10, 0.42, mnt));
	hill = mix(hill, top, smoothstep(0.50, 0.98, mnt) * 0.8);
	vec3 stroke = hill * mix(1.28, 0.62, smoothstep(0.34, 0.68, st));
	col = mix(col, hill, smoothstep(0.03, 0.20, mnt) * 0.72);
	col = mix(col, stroke, rock * 0.80);
	// 마루금: 등성이에 짙은 먹선
	float crest = smoothstep(0.30, 0.85, ridge + (s2 - 0.5) * 0.5) * smoothstep(0.12, 0.40, mnt);
	col = mix(col, vec3(0.17, 0.19, 0.20), crest * 0.62);
	// 먹점(이끼)
	float dots = smoothstep(0.80, 0.90, vnoise(p * 3.3 + 11.0)) * smoothstep(0.10, 0.34, mnt);
	col = mix(col, vec3(0.20, 0.25, 0.22), dots * 0.45);
	// 골안개: 산기슭을 종이로 비운다
	float mist = smoothstep(0.02, 0.12, mnt) * (1.0 - smoothstep(0.12, 0.36, mnt)) * (1.0 - ridge);
	mist *= 0.25 + 0.75 * vnoise(p * 0.13 + vec2(TIME * 0.03, TIME * 0.012));
	col = mix(col, paper.rgb * 1.03, mist * 0.66);

	// 강가: 젖은 땅
	col = mix(col, vec3(0.58, 0.55, 0.46), smoothstep(0.45, 1.0, bank) * 0.55);

	// 눈
	float s = map_snow * (1.0 - 0.92 * smoothstep(map_south.x, map_south.y, wp.z)) * smoothstep(0.42, 0.80, n.y) * smoothstep(0.22, 0.58, mid + 0.25 * mnt + 0.35 * map_snow - 0.12);
	col = mix(col, vec3(0.95, 0.955, 0.97), s * 0.88);

	// 나라의 색(눈 위에도): 안쪽은 옅게, 경계 안쪽은 짙은 띠, 경계는 붓이 떨린 먹선
	vec4 t = texture(territory, UV);
	float q = texture(rim, UV).r * 8.0 + (vnoise(p * 0.7) - 0.5) * 0.8 + (fine - 0.5) * 0.25;
	float band = 1.0 - smoothstep(0.9, 5.0, q);
	vec3 wash = t.rgb * (0.40 + 0.82 * dot(col, vec3(0.30, 0.59, 0.11)));
	col = mix(col, wash, clamp(t.a * terr_mix * mix(0.50, 0.95, band) * (1.0 - 0.28 * rock), 0.0, 1.0));
	col = mix(col, vec3(0.13, 0.11, 0.10), (1.0 - smoothstep(0.20, 0.60, q)) * t.a * terr_line);

	// 지도 가장자리는 그리다 만 그림처럼 종이로 사라진다(빛을 받지 않는 종이색으로)
	vec2 e = min(UV, 1.0 - UV) * board / 116.0;
	float edge = smoothstep(0.012, 0.085, min(e.x, e.y) + (big - 0.5) * 0.07 + (mid - 0.5) * 0.03);
	ALBEDO = pow(clamp(col, 0.0, 1.0), vec3(2.2)) * edge;
	EMISSION = pow(back.rgb, vec3(2.2)) * (1.0 - edge);
	ROUGHNESS = 1.0;
}
