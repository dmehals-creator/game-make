// 먼 산: 산마루가 짙고 아래로 갈수록 안개에 풀리는 수묵 산수
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform vec4 ink_col : source_color = vec4(0.25, 0.24, 0.22, 1.0);
uniform vec4 mist : source_color = vec4(0.937, 0.902, 0.824, 1.0);
uniform float seed = 0.0;
uniform float height = 0.75;
uniform float rough = 1.0;
uniform float fade = 0.0;

float hash(float x) { return fract(sin(x * 91.3458) * 47453.5453); }
float n1(float x) {
	float i = floor(x); float f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(hash(i), hash(i + 1.0), f);
}
float ridge(float x) {
	float s = 0.0; float a = 0.5; float fr = 1.0;
	for (int i = 0; i < 5; i++) { s += n1(x * fr + seed * 13.0) * a; fr *= 2.1; a *= 0.5 * rough; }
	// 뾰족한 봉우리(산수화의 기암)
	float peak = 1.0 - abs(n1(x * 0.9 + seed * 3.0) * 2.0 - 1.0);
	return s * 0.75 + pow(peak, 3.0) * 0.45;
}

void fragment() {
	float x = UV.x * 6.0;
	float y = 1.0 - UV.y;
	// 양 끝은 낮아지며 안개 속으로 사라진다(사각형 가장자리가 보이지 않게)
	float ends = smoothstep(0.0, 0.18, UV.x) * smoothstep(1.0, 0.82, UV.x);
	float r = height * (0.38 + ridge(x) * 0.8) * ends;
	if (y > r) {
		discard;
	}
	float top = smoothstep(r - 0.35, r, y);
	// 주름(준법): 세로 붓질
	float tex = n1(UV.x * 140.0 + seed) * 0.5 + n1(UV.x * 37.0 + y * 6.0 + seed) * 0.5;
	float k = clamp(top * 0.85 + tex * 0.18 * top, 0.0, 1.0) * (1.0 - fade);
	// 산 아래쪽은 늘 안개로 풀린다(땅에 가려지는 직선 경계가 보이지 않게)
	k *= smoothstep(0.02, 0.38, y);
	ALBEDO = mix(mist.rgb, ink_col.rgb, k);
}
