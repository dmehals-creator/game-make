// 바다와 호수의 물빛(sea.gdshader와, 물가에서 바다로 녹아드는 water.gdshader가 함께 쓴다)
uniform sampler2D shore_tex : filter_linear, repeat_disable;   // R 0.5 = 물가, 작을수록 먼바다 · G 호수
uniform float shore_r = 14.0;
uniform vec2 board = vec2(300.0, 216.0);

float s_hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float s_noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(s_hash(i), s_hash(i + vec2(1, 0)), f.x), mix(s_hash(i + vec2(0, 1)), s_hash(i + vec2(1, 1)), f.x), f.y);
}

// 비늘 물결 한 겹: 줄마다 반 칸씩 어긋난 활 모양. 돌려줌 = 줄의 진하기
float s_scales(vec2 p, float px) {
	float row = floor(p.y);
	vec2 q = vec2(fract(p.x + mod(row, 2.0) * 0.5) - 0.5, fract(p.y));
	float r = length(vec2(q.x, (q.y - 1.0) * 0.62));
	float d = 0.0;
	for (int k = 0; k < 2; k++) {
		float rr = 0.50 - float(k) * 0.16;
		d = max(d, 1.0 - smoothstep(0.012, 0.012 + px * 1.6, abs(r - rr)));
	}
	return d;
}

// 물가에서 바다 쪽으로 얼마나 들어왔나(뭍이면 음수)
float sea_in(vec2 p) {
	return (0.5 - texture(shore_tex, p / board + 0.5).r) * 2.0 * shore_r;
}

vec3 sea_color(vec2 p, float d, float px, float t, float snow) {
	float lake = texture(shore_tex, p / board + 0.5).g;
	float big = s_noise(p * 0.05 + 3.0);
	float mid = s_noise(p * 0.21 + vec2(t * 0.05, 0.0));
	float dn = d + (s_noise(p * 0.45) - 0.5) * 1.3;
	vec3 shoal = vec3(0.64, 0.77, 0.76);
	vec3 deep = vec3(0.37, 0.55, 0.62);
	vec3 col = mix(shoal, deep, smoothstep(0.0, mix(10.0, 2.6, lake), dn + (big - 0.5) * mix(6.0, 1.0, lake)));
	col *= 0.94 + 0.12 * mid;
	// 물가를 따라 도는 물결 줄 셋: 천천히 밀려왔다 물러난다(호수는 하나)
	float push = sin(t * 0.55 + big * 9.0) * 0.28;
	float lines = 0.0;
	for (int i = 0; i < 3; i++) {
		float at = 1.05 + float(i) * 1.15 + push * (1.0 - float(i) * 0.25);
		float brk = smoothstep(0.30, 0.52, s_noise(p * 0.55 + float(i) * 17.0));
		lines = max(lines, (1.0 - smoothstep(0.05, 0.05 + px * 1.5, abs(dn - at))) * brk * (1.0 - float(i) * 0.26) * (i > 0 ? 1.0 - lake : 1.0 - 0.45 * lake));
	}
	col = mix(col, vec3(0.93, 0.94, 0.89), lines * 0.85);
	// 젖은 먹 한 줄
	col = mix(col, vec3(0.22, 0.34, 0.40), (1.0 - smoothstep(0.10, 0.34, abs(dn - 0.42))) * 0.42);
	// 먼바다의 비늘 물결(멀리서는 자글거리지 않게 흐려진다)
	float open_sea = smoothstep(4.2, 8.0, dn) * smoothstep(0.30, 0.60, s_noise(p * 0.075 + 40.0)) * (1.0 - lake);
	vec2 sp = p / vec2(3.1, 1.55) + vec2(sin(t * 0.18 + p.y * 0.1) * 0.10, 0.0);
	col = mix(col, vec3(0.17, 0.28, 0.34), s_scales(sp, px / 1.9) * open_sea * 0.36 * (1.0 - smoothstep(0.10, 0.34, px)));
	return mix(col, vec3(0.86, 0.90, 0.92), snow * 0.12);
}
