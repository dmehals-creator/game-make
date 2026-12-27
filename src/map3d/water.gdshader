// 강물: 흐름을 따라 그은 옅은 먹줄과 푸른 담채
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
global uniform float map_snow;
global uniform vec2 map_south;
uniform vec2 half_board = vec2(80.0, 58.0);
uniform float south_room = 6.5;      // 옛 지도: 남쪽 끝을 따라 흐르는 장강이 끊기지 않게
uniform bool on_map = true;          // 지도 끝에서 사라진다. 싸움터의 물(vista.gd)은 끈다
uniform float sea_k = 0.0;           // 1 = 바다와 호수가 있는 지도: 물가에서 바다 빛으로 녹아든다
#include "sea.gdshaderinc"
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
const vec3 INLAND = vec3(0.37, 0.39, 0.42);      // 강은 바다보다 짙은 먹빛
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float a = UV.x; float r = UV.y;
	vec2 fe = vec2(half_board.x - abs(wp.x), wp.z > 0.0 ? half_board.y + south_room - wp.z : half_board.y + wp.z);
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
	mn += smoothstep(0.15, 0.75, a < 0.5 ? UV2.x : UV2.y) * 0.2;      // 다른 물길이 드나드는 물가에는 선을 긋지 않는다
	col = mix(col, vec3(0.24, 0.38, 0.45), smoothstep(0.24, 0.17, mn) * 0.55);
	col = mix(col, vec3(0.93, 0.94, 0.90), smoothstep(0.018, 0.0, abs(mn - 0.27)) * 0.6);
	col = mix(col, vec3(0.80, 0.85, 0.88), map_snow * 0.45 * (1.0 - 0.92 * smoothstep(map_south.x, map_south.y, wp.z)));
	float k = 0.0;
	if (sea_k > 0.5) {
		float d = sea_in(wp.xz);
		float dn = d + (vnoise(wp.xz * 0.6) - 0.5) * 1.4;
		if (dn > 0.9) discard;          // 물이 다 섞인 곳부터는 바다가 이어받는다
		k = smoothstep(-2.6, 0.9, dn);
		if (k > 0.0) col = mix(col, sea_color(wp.xz, d, max(fwidth(wp.x), fwidth(wp.z)), TIME, map_snow), k);
	}
	ALBEDO = pow(col, vec3(2.2));
	if (on_map) {
		// 띠에는 법선이 없다: 위를 보게 하고, 바다로 들면서 바다의 밝기가 된다
		NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
		ALBEDO *= mix(INLAND, vec3(1.0), k);
	}
	ROUGHNESS = 1.0;
}
