// 도시 바닥: 성 안은 다진 흙, 가운데 큰길과 가로길은 밝게, 가장자리는 들판으로 스며들어 사라진다.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
global uniform float map_snow;
varying vec3 lp;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { lp = VERTEX; }
void fragment() {
	vec2 p = lp.xz;
	float n = vnoise(p * 0.35) * 0.6 + vnoise(p * 1.4) * 0.4;
	// 성 안은 꽉, 밖은 군데군데
	vec2 q = abs(p) - vec2(26.5, 21.5);
	float inside = 1.0 - smoothstep(0.0, 1.5, max(q.x, q.y));
	float road = 1.0 - smoothstep(2.0, 3.0, abs(p.x) + (n - 0.5) * 1.6);
	road *= step(-8.0, p.y) * (1.0 - smoothstep(40.0, 49.0, p.y));
	float cross_ = (1.0 - smoothstep(1.2, 2.0, abs(p.y - 3.0) + (n - 0.5) * 1.0)) * inside;
	float outer = 1.0 - smoothstep(0.55, 1.0, length((p - vec2(0.0, 6.0)) / vec2(50.0, 44.0)));
	float patches = smoothstep(0.50, 0.72, n) * outer * 0.8;
	float a = max(max(inside, road), patches);
	if (a < 0.42 + 0.2 * vnoise(p * 2.7)) discard;
	vec3 ground = mix(vec3(0.74, 0.62, 0.45), vec3(0.66, 0.54, 0.38), n);
	vec3 lane = vec3(0.84, 0.75, 0.58);
	vec3 col = mix(ground, lane, max(road, cross_) * 0.75);
	col *= 0.92 + 0.16 * vnoise(p * 3.1);
	col = mix(col, vec3(0.93, 0.94, 0.96), map_snow * (0.80 - 0.55 * max(road, cross_)) * smoothstep(0.2, 0.6, n + 0.3 * map_snow));
	ALBEDO = pow(col, vec3(2.2));
	ROUGHNESS = 1.0;
}
