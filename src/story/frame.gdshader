// 그림자극 무대의 틀: 가장자리를 짙은 먹으로 감싸고, 장면이 바뀔 때 먹이 번져 덮는다(wipe 0 → 1).
shader_type canvas_item;
uniform float wipe = 0.0;
uniform vec4 ink : source_color = vec4(0.071, 0.063, 0.058, 1.0);
uniform vec2 px = vec2(1920.0, 1080.0);
uniform float bottom = 196.0;     // 아래 자막 자리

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
	vec2 q = UV * px;
	float e = min(min(q.x, px.x - q.x) + 6.0, min(q.y + 6.0, px.y - bottom - q.y));
	e -= fbm(q * 0.006) * 34.0 + vnoise(q * vec2(0.05, 0.05)) * 9.0;
	float a = 1.0 - smoothstep(0.0, 9.0, e);
	a = max(a, (1.0 - smoothstep(0.0, 130.0, e)) * 0.42);
	// 먹이 번지는 덮개
	float n = fbm(UV * vec2(3.6, 2.2) + 4.0) * 0.75 + fbm(q * 0.02) * 0.25;
	float w = smoothstep(0.0, 0.07, wipe * 1.12 - n * 0.98);
	COLOR = vec4(ink.rgb, max(a, w));
}
