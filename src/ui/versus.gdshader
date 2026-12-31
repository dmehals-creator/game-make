// 일기토의 대치 화면(src/battle/duel_show.gd): 빗금 하나로 갈라진 종이 두 장이 부딪친다. 왼쪽은 우리 빛깔, 오른쪽은 적의 빛깔로 번진다.
shader_type canvas_item;
uniform vec4 paper : source_color = vec4(0.937, 0.902, 0.824, 1.0);
uniform vec4 ink : source_color = vec4(0.118, 0.110, 0.102, 1.0);
uniform vec4 ca : source_color = vec4(0.70, 0.15, 0.12, 1.0);
uniform vec4 cb : source_color = vec4(0.05, 0.45, 0.42, 1.0);
uniform vec2 px = vec2(1920.0, 1080.0);
uniform float lean = 150.0;       // 빗금이 기운 만큼(위는 오른쪽)
uniform float gap = 1.0;          // 두 장이 벌어진 만큼(1 = 화면 밖)
uniform float drift = 0.0;        // 번진 빛깔이 천천히 흐른다

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = UV * px;
	float line = px.x * 0.5 + lean * (1.0 - 2.0 * UV.y);
	float off = gap * px.x * 0.66;
	float rag = (vnoise(vec2(p.y * 0.021, 3.0)) - 0.5) * 24.0 + (vnoise(vec2(p.y * 0.17, 9.0)) - 0.5) * 9.0;
	float in_l = line - off + rag - p.x;
	float in_r = p.x - line - off - rag;
	bool left = in_l > in_r;
	float inside = max(in_l, in_r);
	vec2 q = left ? vec2(p.x + off, p.y) : vec2(px.x - (p.x - off), p.y);          // 저마다의 종이 위 자리(바깥 가장자리가 0)
	vec3 col = left ? ca.rgb : cb.rgb;
	// 아래와 바깥으로 갈수록 짙은 붓질: 빗금과 나란한 결
	vec2 dir = normalize(vec2(1.0, left ? -0.34 : -0.34));
	vec2 r = vec2(dot(q, dir), dot(q, vec2(-dir.y, dir.x)));
	float streak = vnoise(vec2(r.x * 0.0030 + drift, r.y * 0.030)) * 0.55 + vnoise(vec2(r.x * 0.008 + drift * 2.0, r.y * 0.16)) * 0.30 + vnoise(r * 0.5) * 0.15;
	float deep = smoothstep(0.50, 1.02, UV.y) * 1.05 + smoothstep(px.x * 0.20, -px.x * 0.02, q.x) * 0.55;
	float wash = smoothstep(0.30, 0.62, deep * 0.80 + (streak - 0.5) * 0.62);
	vec3 pap = paper.rgb * (0.985 + 0.03 * vnoise(p * vec2(0.02, 0.3)) - 0.03 * vnoise(p * 0.011));
	vec3 c = mix(pap, col * (0.80 + 0.30 * streak), wash * 0.95);
	// 물이 마른 테: 번진 자리의 가장자리가 짙다
	c *= 1.0 - 0.16 * smoothstep(0.02, 0.20, wash) * (1.0 - smoothstep(0.20, 0.60, wash));
	// 부딪친 자리의 먹 한 획: 가운데가 굵고 끝이 갈라진다
	float w = mix(5.0, 21.0, pow(1.0 - abs(UV.y - 0.5) * 2.0, 0.7)) * (0.75 + 0.5 * vnoise(vec2(p.y * 0.012, 41.0)));
	float dry = vnoise(vec2(p.x * 0.35, p.y * 0.012)) * 0.6 + vnoise(vec2(p.x * 0.9, p.y * 0.05)) * 0.4;
	float edge = 1.0 - smoothstep(w - 3.0, w + 3.0, inside + dry * 11.0);
	c = mix(c, ink.rgb, edge);
	COLOR = vec4(c, smoothstep(0.0, 1.5, inside + 1.5));
}
