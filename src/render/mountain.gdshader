// 먼 산: 산마루가 짙고 아래로 갈수록 안개에 풀리는 수묵 산수.
// 전장을 빙 두른 고리에 그린다. 고리는 끝이 없어야 하므로 무늬가 한 바퀴에 꼭 맞게 되풀이된다.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform vec4 ink_col : source_color = vec4(0.25, 0.24, 0.22, 1.0);
uniform vec4 mist : source_color = vec4(0.937, 0.902, 0.824, 1.0);
uniform float seed = 0.0;
uniform float height = 0.75;
uniform float rough = 1.0;
uniform float fade = 0.0;
// 한 바퀴에 들어가는 큰 산줄기 수(정수)
uniform float freq = 24.0;
uniform float aspect = 0.05;                    // 고리의 높이 / 둘레: 산비탈의 진짜 기울기를 알기 위해
uniform vec2 sun_xz = vec2(-0.74, 0.30);        // 해가 있는 쪽(weather.gd의 _air가 준다): 볕을 받는 비탈은 옅다

float hash(float x) { return fract(sin(x * 91.3458 + seed * 17.13) * 47453.5453); }
// 주기 p로 되풀이되는 매끈한 잡음
float n1p(float x, float p) {
	float i = floor(x); float f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(hash(mod(i, p)), hash(mod(i + 1.0, p)), f);
}
float ridge(float u) {
	float s = 0.0; float a = 0.5; float fr = 1.0;
	for (int i = 0; i < 5; i++) {
		float p = freq * fr;
		s += n1p(u * p, p) * a;
		fr *= 2.0; a *= 0.5 * rough;
	}
	// 뾰족한 봉우리(산수화의 기암)
	float pk = freq * 0.5;
	float peak = 1.0 - abs(n1p(u * pk + 0.37, pk) * 2.0 - 1.0);
	return s * 0.75 + pow(peak, 3.0) * 0.45;
}

void fragment() {
	float u = UV.x;
	float y = 1.0 - UV.y;
	float r = height * (0.38 + ridge(u) * 0.8);
	if (y > r) {
		discard;
	}
	float down = r - y;                         // 산마루에서 내려온 만큼
	float top = mix(smoothstep(0.60, 0.0, down), smoothstep(0.30, 0.0, down), 0.45);
	// 산 아래쪽은 늘 안개로 풀린다(땅에 가려지는 직선 경계가 보이지 않게)
	float veil = smoothstep(0.02, 0.38, y) * (1.0 - fade);
	float k = 0.0;
	if (top * veil > 0.004) {
		// 비탈의 기울기: 주름(준법)이 봉우리에서 부챗살로 갈라져 내려오고, 볕을 등진 비탈이 짙다
		float e = 0.11 / freq;
		float g = clamp((ridge(u + e) - ridge(u - e)) / (2.0 * e) * 0.8 * height * aspect, -1.3, 1.3);
		float v = u + g * down * aspect * 1.5;
		float tp = freq * 9.0;
		float fold = n1p(v * tp, tp) * 0.5 + n1p(v * tp * 3.0 + y * 5.0, tp * 3.0) * 0.3 + n1p(v * tp * 8.0, tp * 8.0) * 0.2;
		float a = u * 6.2831853;
		float lit = clamp(dot(sun_xz, vec2(sin(a), -cos(a))) * g * 1.5, -1.0, 1.0);
		k = top * (0.92 + (fold - 0.5) * 0.52 * smoothstep(0.0, 0.10, down) - lit * 0.22);
		k += smoothstep(0.040, 0.0, down) * 0.12;          // 능선은 붓을 한 번 더 댄 듯 또렷하게
		k = clamp(k, 0.0, 1.0) * veil;
	}
	ALBEDO = mix(mist.rgb, ink_col.rgb, k);
}
