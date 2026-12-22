// 인물 그림(붓그림): 종이에 곱하기로 얹고, 말하면 입이, 가끔은 눈이 움직인다.
// alt = 같은 얼굴에서 눈을 감고 입을 벌린 그림(얼굴 자리만 잘라 둔 것). 입·눈 자리만 부드럽게 바꿔 끼운다.
uniform sampler2D alt : filter_linear_mipmap;
uniform float has_alt = 0.0;
uniform vec4 alt_rect = vec4(0.2, 0.15, 0.6, 0.46);   // 그림(0~1) 속 자리 x, y, 너비, 높이
uniform vec4 mouth = vec4(0.42, 0.42, 0.09, 0.05);     // 가운데 x, y, 반지름 x, y
uniform vec4 eyes = vec4(0.42, 0.30, 0.16, 0.04);
uniform float talk = 0.0;
uniform float blink = 0.0;
uniform vec4 crop = vec4(0.0, 0.0, 1.0, 1.0);          // 그림에서 보여 줄 곳
uniform vec4 paper : source_color = vec4(0.937, 0.902, 0.824, 1.0);
uniform vec4 ink : source_color = vec4(0.118, 0.110, 0.102, 1.0);
uniform float shade = 0.0;      // 1 = 누군지 모르는 사람(먹 그림자)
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

void vertex() { vcol = COLOR; }

void fragment() {
	vec2 uv = crop.xy + UV * crop.zw;
	vec3 c = texture(TEXTURE, uv).rgb;
	if (has_alt > 0.5) {
		vec2 q = (uv - alt_rect.xy) / alt_rect.zw;
		vec3 a = texture(alt, q).rgb;
		float m = 1.0 - smoothstep(0.55, 1.0, length((uv - mouth.xy) / mouth.zw));
		float e = 1.0 - smoothstep(0.62, 1.0, length((uv - eyes.xy) / eyes.zw));
		c = mix(c, a, clamp(m * talk + e * blink, 0.0, 1.0));
	}
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c, vec3(mix(0.35, 1.0, lum)), gray * 0.85);
	// 먹 그림자: 사람 꼴만 먹빛으로(얼굴은 알아볼 수 없게)
	float body = 1.0 - smoothstep(0.93, 0.985, min(c.r, min(c.g, c.b)));
	float n = vnoise(uv * 9.0) * 0.6 + vnoise(uv * 27.0) * 0.4;
	vec3 sil = mix(vec3(1.0), ink.rgb * 1.5 + 0.22 * n, max(body, 0.0));
	c = mix(c, sil, shade);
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
