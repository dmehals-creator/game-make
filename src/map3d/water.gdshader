// 강물: 흐름을 따라 그은 옅은 먹줄과 푸른 담채
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
global uniform float map_snow;
uniform bool on_map = true;          // 지도 끝에서 사라진다. 싸움터의 물(vista.gd)은 끈다
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float a = UV.x; float r = UV.y;
	// 남쪽 끝을 따라 흐르는 장강은 끊기지 않게 남쪽만 여유를 둔다
	vec2 fe = vec2(80.0 - abs(wp.x), wp.z > 0.0 ? 64.5 - wp.z : 58.0 + wp.z);
	// 지도 끝에서는 마른 붓처럼 갈라지며 사라진다
	if (on_map && min(fe.x, fe.y) + (vnoise(wp.xz * 0.35) - 0.5) * 5.0 + (vnoise(vec2(a * 14.0, r * 0.7)) - 0.5) * 7.0 < 4.5) discard;
	float l1 = vnoise(vec2(a * 9.0, r * 0.35 - TIME * 0.32));
	float l2 = vnoise(vec2(a * 22.0 + 4.0, r * 0.8 - TIME * 0.5));
	vec3 deep = vec3(0.36, 0.56, 0.63);
	vec3 pale = vec3(0.60, 0.75, 0.76);
	vec3 col = mix(deep, pale, smoothstep(0.35, 0.75, l1) * 0.75);
	col = mix(col, vec3(0.90, 0.90, 0.85), smoothstep(0.80, 0.93, l2) * 0.55);
	float edge = smoothstep(0.30, 0.12, min(a, 1.0 - a));
	// 물가: 젖은 먹 한 줄과 흰 물결 한 줄
	float mn = min(a, 1.0 - a) + (vnoise(vec2(a * 3.0, r * 0.9)) - 0.5) * 0.06;
	col = mix(col, vec3(0.24, 0.38, 0.45), smoothstep(0.24, 0.17, mn) * 0.55);
	col = mix(col, vec3(0.93, 0.94, 0.90), smoothstep(0.018, 0.0, abs(mn - 0.27)) * 0.6);
	col = mix(col, vec3(0.80, 0.85, 0.88), map_snow * 0.45);
	ALBEDO = pow(col, vec3(2.2));
	ROUGHNESS = 1.0;
}
