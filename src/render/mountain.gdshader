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

uniform float tall = 100.0;                     // 고리의 높이(미터)
uniform float pines = 0.0;                      // 비탈과 산마루에 선 소나무의 몫(앞의 두 겹만)
uniform float crag = 1.0;                       // 바위 결의 세기

float hash(float x) { return fract(sin(x * 91.3458 + seed * 17.13) * 47453.5453); }
// 주기 p로 되풀이되는 매끈한 잡음
float n1p(float x, float p) {
	float i = floor(x); float f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(hash(mod(i, p)), hash(mod(i + 1.0, p)), f);
}
float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 3.7) * 43758.5453); }
// 가로로 p칸마다 되풀이되는 두 방향의 잡음
float n2p(vec2 x, float p) {
	vec2 i = floor(x); vec2 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	float a = mod(i.x, p); float b = mod(i.x + 1.0, p);
	return mix(mix(hash2(vec2(a, i.y)), hash2(vec2(b, i.y)), f.x), mix(hash2(vec2(a, i.y + 1.0)), hash2(vec2(b, i.y + 1.0)), f.x), f.y);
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

float crest(float u) { return height * (0.38 + ridge(u) * 0.8); }

// 소나무 한 칸: 층층이 벌어진 솔가지를 먹으로 찍는다. 뿌리는 산마루보다 아래에만 있다. 돌려주는 값 = 먹의 짙기
float pine(vec2 m, float around, float row) {
	const float W = 5.0; const float H = 3.2;
	float cells = floor(around / W);
	float w = around / cells;
	vec2 c = vec2(floor(m.x / w), floor(m.y / H) - row);
	float cx = mod(c.x, cells);
	float r1 = hash2(vec2(cx, c.y + 11.0));
	float r2 = hash2(vec2(cx + 71.0, c.y));
	vec2 root = vec2((c.x + 0.34 + 0.32 * r1) * w, (c.y + 0.5 * r2) * H);
	float grove = n2p(vec2(cx * 0.25, c.y * 0.42), floor(cells * 0.25));       // 숲은 무리 지어 선다
	if (r2 * 0.55 + grove < 0.96 - pines * 0.46 || root.y > crest(root.x / around) * tall) {
		return 0.0;
	}
	float h = 3.0 + 2.8 * r1;
	float t = (m.y - root.y) / h;
	if (t < 0.0 || t > 1.0) {
		return 0.0;
	}
	// 구름처럼 옆으로 누운 솔잎 덩이 셋: 좌우로 엇갈려 앉는다(전나무 같은 뾰족한 세모가 되지 않게)
	float lay = t * 3.0 + 0.25;
	float tier = fract(lay);
	float side = hash2(vec2(cx + 5.0, floor(lay))) - 0.5;
	float x = m.x - root.x - (r2 - 0.5) * sin(t * 3.0) * 1.3;          // 바람에 굽은 줄기
	float half_w = 0.13;
	if (t > 0.24) {
		x -= side * 1.1 * (1.0 - t);
		half_w = max(0.35 * (1.0 - t), (1.05 + 1.25 * (1.0 - t)) * sqrt(max(0.0, 1.0 - pow(tier * 2.0 - 0.75, 2.0))));
	}
	float px = max(fwidth(m.x), 0.02);
	return (1.0 - smoothstep(half_w - px, half_w + px, abs(x))) * (0.72 + 0.28 * tier);
}

void fragment() {
	float u = UV.x;
	float y = 1.0 - UV.y;
	float r = crest(u);
	float around = tall / aspect;               // 한 바퀴(미터)
	vec2 m = vec2(u * around, y * tall);
	float tree = 0.0;
	if (pines > 0.0 && y < r + 6.0 / tall) {
		tree = max(pine(m, around, 0.0), pine(m, around, 1.0));
	}
	if (y > r && tree < 0.5) {
		discard;
	}
	float down = max(r - y, 0.0);                         // 산마루에서 내려온 만큼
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
		// 바위: 비탈을 따라 갈라진 골과 도끼로 찍은 듯한 붓 자국(부벽준). 볕을 등진 면만 짙다
		float cells = floor(around / 9.0);
		vec2 q = vec2((u + g * min(down, 0.30) * aspect * 0.45) * cells, m.y / 11.0);
		float s1 = n2p(q, cells);
		float s2 = n2p(q * vec2(3.0, 2.6) + vec2(0.0, 5.0), cells * 3.0);
		float s3 = n2p(q * vec2(9.0, 4.0) + vec2(0.0, 9.0), cells * 9.0);
		float cleft = 1.0 - abs(s1 * 2.0 - 1.0);
		float chop = smoothstep(0.42, 0.72, s2 * 0.55 + s3 * 0.45);
		float rock = (smoothstep(0.62, 0.98, cleft) * 0.55 + chop * 0.46 - 0.30) * smoothstep(0.0, 0.05, down);
		// 옅은 먹을 먼저 한 겹 깔아 눈 덮인 산처럼 희지 않게
		k = max(k, 0.34 * smoothstep(0.85, 0.15, down));
		k += rock * crag * 0.62 * (0.45 + 0.55 * top);
		k += smoothstep(0.040, 0.0, down) * 0.12;          // 능선은 붓을 한 번 더 댄 듯 또렷하게
		k = clamp(k, 0.0, 1.0) * veil;
	}
	k = max(k, tree * (0.95 - fade * 0.75) * veil);
	// 산허리에 걸린 안개 띠: 가로로 길게 누워 아주 천천히 흐른다
	float bc = floor(around / 70.0);
	float band = n2p(vec2(u * bc + TIME * 0.006, y * 7.0), bc) * 0.62 + n2p(vec2(u * bc * 3.0 + TIME * 0.011, y * 15.0 + 4.0), bc * 3.0) * 0.38;
	k *= 1.0 - 0.80 * smoothstep(0.46, 0.70, band) * smoothstep(0.05, 0.24, down);
	ALBEDO = mix(mist.rgb, ink_col.rgb, k);
}
