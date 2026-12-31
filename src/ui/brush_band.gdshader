// 종이 띠: 붓으로 한 번에 그은 듯한 거친 가장자리. 오른쪽에서 들어와 왼쪽으로 지나간다.
shader_type canvas_item;
uniform vec4 paper : source_color = vec4(0.937, 0.902, 0.824, 1.0);
uniform vec4 ink : source_color = vec4(0.118, 0.110, 0.102, 1.0);
uniform vec4 line : source_color = vec4(0.702, 0.149, 0.118, 1.0);
uniform float head = 1.0;     // 0 → 1 들어온 만큼(오른쪽부터)
uniform float tail = 0.0;     // 0 → 1 지나간 만큼(오른쪽부터 사라짐)
uniform vec2 px = vec2(1920.0, 380.0);
uniform float seed = 0.0;
uniform float rag = 0.0;      // 1 = 오른쪽 끝도 갈라진 짧은 붓질
uniform float mirror = 0.0;   // 1 = 왼쪽 끝이 갈라진다(오른쪽에서 들어온 붓질)

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 at = vec2(mix(UV.x, 1.0 - UV.x, mirror), UV.y);
	vec2 p = at * px;
	// 위아래 가장자리: 붓털 자국
	float w = vnoise(vec2(p.x * 0.004 + seed, 3.0)) * 16.0 + vnoise(vec2(p.x * 0.03, 7.0 + seed)) * 6.0;
	float w2 = vnoise(vec2(p.x * 0.004 + seed, 13.0)) * 16.0 + vnoise(vec2(p.x * 0.03, 17.0 + seed)) * 6.0;
	float d = min(p.y - w - 4.0, px.y - p.y - w2 - 4.0);
	float a = smoothstep(0.0, 2.0, d);
	// 들어오고 나가는 끝: 마른 붓처럼 갈라진 결
	float hair = vnoise(vec2(p.y * 0.13, seed)) * 0.13 + vnoise(vec2(p.y * 0.5, seed + 5.0)) * 0.05;
	float x = 1.0 - at.x;
	a *= smoothstep(0.0, 0.02, head * 1.22 - x - hair);
	a *= smoothstep(0.0, 0.02, x + hair - tail * 1.22 + 0.001);
	a *= mix(1.0, smoothstep(0.0, 0.015, x - hair * 0.35), rag);
	// 먹선 두 겹: 가장자리의 굵은 먹, 안쪽의 가는 붉은 줄
	vec3 c = paper.rgb * (0.985 + 0.03 * vnoise(p * vec2(0.02, 0.3)));
	float dry = vnoise(vec2(p.x * 0.01, p.y * 0.9 + seed));
	float k = 1.0 - smoothstep(7.0, 9.5, d + dry * 3.0);
	c = mix(c, ink.rgb, k);
	float r = smoothstep(13.0, 14.0, d) * (1.0 - smoothstep(16.0, 17.0, d));
	c = mix(c, line.rgb, r * 0.9);
	COLOR = vec4(c, a);
}
