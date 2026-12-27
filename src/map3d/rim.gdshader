// 지도 둘레의 빈 종이: 두루마리의 여백. 판에서 한 뼘 떨어진 곳에 먹으로 그은 테두리 한 줄
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform vec4 back = vec4(0.925, 0.882, 0.785, 1.0);
uniform vec2 half_board = vec2(150.0, 108.0);
varying vec3 wp;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 q = abs(wp.xz) - half_board;
	float px = max(fwidth(wp.x), fwidth(wp.z));
	float d = max(q.x, q.y);
	float wob = (vnoise(wp.xz * 0.20) - 0.5) * 0.35;
	float thick = 0.42 * (0.7 + 0.6 * vnoise(wp.xz * 0.5));
	float l = 1.0 - smoothstep(thick, thick + px * 1.4, abs(d - 3.2 + wob));
	float thin = 1.0 - smoothstep(0.10, 0.10 + px * 1.4, abs(d - 4.8 + wob));
	vec3 col = mix(back.rgb, vec3(0.24, 0.20, 0.17), max(l * 0.62, thin * 0.5));
	col *= 1.0 - 0.10 * smoothstep(5.0, 60.0, d);
	ALBEDO = pow(col, vec3(2.2));
}
