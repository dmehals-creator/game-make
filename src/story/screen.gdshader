// 그림자극의 막: 뒤에서 등불이 비치는 종이. 해(달)·먹 산 세 겹·물을 붓으로 그린다. 외부 그림 없음.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform vec4 paper : source_color = vec4(0.955, 0.895, 0.770, 1.0);
uniform vec4 edge : source_color = vec4(0.47, 0.315, 0.175, 1.0);
uniform vec4 ink : source_color = vec4(0.10, 0.092, 0.085, 1.0);
uniform vec4 sun_col : source_color = vec4(0.74, 0.19, 0.13, 1.0);
uniform vec2 glow = vec2(0.5, 0.45);   // 등불 자리(0~1)
uniform float glow_r = 0.75;
uniform vec3 sun = vec3(0.72, 0.30, 0.06);   // 자리와 반지름(높이를 1로)
uniform float sun_a = 1.0;
uniform float hills = 1.0;      // 산의 진하기
uniform float horizon = 0.66;   // 산이 내려앉는 높이(위가 0)
uniform float amp = 0.22;       // 산의 높이
uniform float seed = 1.0;
uniform float water = 0.0;      // 물결의 진하기
uniform float night = 0.0;
uniform float aspect = 1.7778;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	float s = 0.0; float a = 0.5;
	for (int i = 0; i < 5; i++) { s += a * vnoise(p); p = p * 2.03 + 17.1; a *= 0.5; }
	return s;
}

void fragment() {
	vec2 uv = UV; vec2 p = vec2(uv.x * aspect, uv.y);
	float d = length((uv - glow) * vec2(aspect * 0.72, 1.0)) / glow_r;
	float flick = 1.0 + 0.012 * sin(TIME * 7.3) + 0.010 * sin(TIME * 11.9 + 1.7);
	float g = exp(-d * d * 1.5 / flick);
	vec3 pap = mix(paper.rgb, vec3(0.50, 0.50, 0.47), night);
	vec3 edg = mix(edge.rgb, vec3(0.095, 0.095, 0.105), night);
	vec3 c = mix(edg, pap, clamp(g * 1.12, 0.0, 1.0));
	// 종이 결과 얼룩
	c *= 0.95 + 0.07 * fbm(p * vec2(9.0, 60.0)) + 0.05 * fbm(p * 5.0 + 3.0);
	// 해·달: 붓으로 둥글게 채운 자국
	vec2 sp = p - vec2(sun.x * aspect, sun.y);
	float sr = length(sp) + (fbm(sp * 40.0 + seed) - 0.5) * 0.007;
	float disc = 1.0 - smoothstep(sun.z - 0.004, sun.z + 0.003, sr);
	float dry = 0.86 + 0.14 * fbm(sp * vec2(30.0, 160.0));
	vec3 moon = vec3(0.95, 0.92, 0.80);
	float lunar = smoothstep(0.25, 0.5, night);
	c = mix(c, mix(sun_col.rgb, moon, lunar), disc * dry * sun_a);
	c += mix(vec3(0.10, 0.02, 0.0), vec3(0.16, 0.15, 0.12), lunar) * exp(-max(0.0, sr - sun.z) * 11.0) * sun_a;
	// 산 세 겹: 등성이가 진하고 아래로 갈수록 안개에 묻힌다
	for (int i = 0; i < 3; i++) {
		float k = float(i);
		float n = fbm(vec2(p.x * (1.5 + k * 0.7) + seed * 7.3 + k * 31.0, seed + k * 5.0));
		float ridge = fbm(vec2(p.x * 7.0 + k * 13.0 + seed, 2.0)) * 0.05;
		float y = horizon - amp * (1.15 - k * 0.36) * smoothstep(0.24, 0.78, n) - ridge * amp * 2.2;
		float in_h = smoothstep(-0.0015, 0.0035, uv.y - y);
		float fall = exp(-max(0.0, uv.y - y) * (6.5 - k * 1.2));
		float tex = 0.72 + 0.5 * fbm(vec2(p.x * 26.0, uv.y * 14.0 + k * 9.0));
		c = mix(c, ink.rgb, in_h * fall * tex * (0.20 + 0.16 * k) * hills);
	}
	// 물결: 가로로 길게 그은 마른 붓
	if (water > 0.0) {
		float wy = smoothstep(horizon - 0.01, horizon + 0.08, uv.y);
		float w = vnoise(vec2(p.x * 3.2 - TIME * 0.05, uv.y * 85.0 + sin(p.x * 3.0 + TIME * 0.35) * 0.7));
		c = mix(c, ink.rgb, smoothstep(0.60, 0.92, w) * wy * 0.40 * water);
	}
	ALBEDO = c;
}
