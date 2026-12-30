// 인물 그림(붓그림): 종이에 곱하기로 얹고, 말하면 입이, 가끔은 눈이 움직인다.
// alt = 같은 얼굴에서 눈을 감고 입을 벌린 그림(얼굴 자리만 잘라 둔 것). 입·눈 자리만 부드럽게 바꿔 끼운다.
uniform sampler2D alt : filter_linear_mipmap;
uniform float has_alt = 0.0;
uniform vec4 alt_rect = vec4(0.2, 0.15, 0.6, 0.46);   // 그림(0~1) 속 자리 x, y, 너비, 높이
uniform vec4 eyes = vec4(0.42, 0.30, 0.16, 0.04);
uniform vec4 lips = vec4(0.42, 0.40, 0.43, 0.04);      // 벌린 입 안쪽: 가운데 x, 위 y, 아래 y, 반너비
uniform float lip_line = 0.41;                         // 다문 입술의 높이
uniform float open_ = 0.0;                             // 0 다문 입 → 1 활짝 벌린 입
uniform float round_ = 0.0;                            // 1 오므린 입(오·우) · -1 옆으로 벌린 입(이·에)
uniform float blink = 0.0;
uniform vec4 crop = vec4(0.0, 0.0, 1.0, 1.0);          // 그림에서 보여 줄 곳
uniform vec4 paper : source_color = vec4(0.937, 0.902, 0.824, 1.0);
uniform vec4 ink : source_color = vec4(0.118, 0.110, 0.102, 1.0);
uniform float shade = 0.0;      // 1 = 누군지 모르는 사람(먹 그림자)
uniform float unveil = 0.0;     // 0 → 1 먹 그림자가 걷히며 얼굴이 드러남(shade = 1일 때)
uniform float gray = 0.0;       // 1 = 세상을 떠난 사람(색이 빠짐)
uniform float reveal = 1.0;     // 0 → 1 먹이 번지며 드러남
uniform float edge = 0.0;       // 가장자리가 종이로 스미는 너비(0~0.5)
uniform float see = 0.0;        // 1 = 흰 바탕을 비움(그림 위에 얹을 때)
uniform float aspect = 1.0;     // 보여 주는 칸의 가로 ÷ 세로
varying vec4 vcol;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// 한 토막을 다른 길이로 늘이거나 줄인다
float seg(float v, float a0, float a1, float b0, float b1) { return b0 + (v - a0) * (b1 - b0) / max(a1 - a0, 1e-5); }

// 입 모양: 활짝 벌린 그림(alt) 한 장을 눌러 조금 연 입을, 옆으로 줄여 오므린 입을 만든다. 돌려줌 = alt에서 읽을 자리, 섞는 정도
vec3 mouth_at(vec2 p) {
	float h = lips.z - lips.y;
	float w = lips.w;
	float yc = clamp(lip_line, lips.y, lips.z);
	float sy = 0.14 + 0.86 * open_;
	float sx = 1.0 - 0.31 * max(round_, 0.0) + 0.10 * max(-round_, 0.0);
	float t = yc + (lips.y - yc) * sy - h * 0.05 * max(round_, 0.0);
	float b = yc + (lips.z - yc) * sy + h * 0.10 * max(round_, 0.0);
	float l0 = lips.x - w * 1.75, r0 = lips.x + w * 1.85;
	float lx = lips.x - w * 1.34, rx = lips.x + w * 1.62;     // 옆으로 당기는 것은 턱선 앞까지만
	float u0 = lips.y - h * 1.25, d0 = lips.z + h * 2.3;
	vec2 q = p;
	if (p.x > l0 && p.x < r0 && p.y > u0 && p.y < d0) {
		float l1 = lips.x - w * sx, r1 = lips.x + w * sx;
		// 입꼬리는 통째로 옮기고, 그 바깥 살이 부드럽게 늘어난다
		if (p.x < l1)
			q.x = p.x - w * (1.0 - sx) * (1.0 - smoothstep(0.0, 1.0, (l1 - p.x) / (l1 - lx)));
		else if (p.x > r1)
			q.x = p.x + w * (1.0 - sx) * (1.0 - smoothstep(0.0, 1.0, (p.x - r1) / (rx - r1)));
		else
			q.x = lips.x + (p.x - lips.x) / sx;
		q.y = p.y < t ? seg(p.y, u0, t, u0, lips.y) : (p.y > b ? seg(p.y, b, d0, lips.z, d0) : seg(p.y, t, b, lips.y, lips.z));
		// 옆으로는 입꼬리 밖에서, 위아래로는 턱에서 스러지게(턱선·수염이 끌려오거나 금이 가지 않게)
		float fx = smoothstep(l0, lips.x - w * 1.02, p.x) * (1.0 - smoothstep(lips.x + w * 1.02, r0, p.x));
		float fy = smoothstep(u0, lips.y - h * 0.70, p.y) * (1.0 - smoothstep(b + h * 0.75, b + h * 1.60, p.y));
		q = p + (q - p) * vec2(fy, fx);
	}
	vec2 e = abs(vec2((p.x - lips.x) / (w * 2.15), (p.y - (lips.y + lips.z) * 0.5 - h * 0.45) / (h * 1.85)));
	float m = 1.0 - smoothstep(0.66, 1.0, pow(pow(e.x, 2.6) + pow(e.y, 2.6), 1.0 / 2.6));
	return vec3(q, m * smoothstep(0.02, 0.18, open_));
}

void vertex() { vcol = COLOR; }

void fragment() {
	vec2 uv = crop.xy + UV * crop.zw;
	vec3 c = texture(TEXTURE, uv).rgb;
	if (has_alt > 0.5) {
		vec2 q = (uv - alt_rect.xy) / alt_rect.zw;
		float e = 1.0 - smoothstep(0.62, 1.0, length((uv - eyes.xy) / eyes.zw));
		c = mix(c, texture(alt, q).rgb, e * blink);
		vec3 k = mouth_at(uv);
		vec2 kq = (k.xy - alt_rect.xy) / alt_rect.zw;
		vec2 in_ = smoothstep(vec2(0.0), vec2(0.05), min(kq, 1.0 - kq));       // 조각의 가장자리는 스미게
		c = mix(c, texture(alt, kq).rgb, k.z * in_.x * in_.y);
	}
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c, vec3(mix(0.35, 1.0, lum)), gray * 0.85);
	// 먹 그림자: 사람 꼴만 먹빛으로(얼굴은 알아볼 수 없게)
	float body = 1.0 - smoothstep(0.93, 0.985, min(c.r, min(c.g, c.b)));
	float n = vnoise(uv * 9.0) * 0.6 + vnoise(uv * 27.0) * 0.4;
	vec3 sil = mix(vec3(1.0), ink.rgb * 1.5 + 0.22 * n, max(body, 0.0));
	// 그림자가 걷히는 자리: 얼굴에서 바깥으로 번지고, 번지는 끝은 젖은 먹처럼 짙다
	float ud = length((UV - vec2(0.5, 0.36)) * vec2(aspect, 1.0));
	float uf = unveil * 1.55 - ud - (n - 0.5) * 0.42;
	float veil = shade * (1.0 - smoothstep(0.0, 0.10, uf));
	c = mix(c, sil, veil);
	c *= 1.0 - 0.42 * shade * step(0.001, unveil) * smoothstep(0.0, 0.05, uf) * (1.0 - smoothstep(0.05, 0.24, uf)) * max(body, 0.0);
	float a_out = mix(1.0, clamp((1.0 - min(c.r, min(c.g, c.b))) * 9.0, 0.0, 1.0), see);
	// 먹이 번지며 드러남
	float rd = length((UV - vec2(0.5, 0.42)) * vec2(aspect, 1.0));
	float rv = smoothstep(0.0, 0.16, reveal * 1.25 - rd - (n - 0.5) * 0.30);
	c = mix(vec3(1.0), c, rv);
	a_out *= mix(1.0, rv, see);
	// 가장자리는 마른 붓처럼 종이로 스민다
	if (edge > 0.0) {
		vec2 d = min(UV, 1.0 - UV) * vec2(aspect, 1.0);
		float k = smoothstep(0.0, edge, min(d.x, d.y) - (vnoise(UV * vec2(aspect, 1.0) * 14.0) - 0.35) * edge * 0.9);
		c = mix(vec3(1.0), c, k);
		a_out *= mix(1.0, k, see);
	}
#ifdef MUL
	COLOR = vec4(mix(vec3(1.0), c, vcol.a), 1.0);
#else
	COLOR = vec4(c * paper.rgb, a_out) * vcol;
#endif
}
