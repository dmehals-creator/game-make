// 군기: 바람에 접히는 천. 색은 인스턴스 색(COLOR), INSTANCE_CUSTOM = (흔들림의 때, 빠르기, 글자: 0 적 · 1 우리 · 2 없음)
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

#include "res://src/render/sheen.gdshaderinc"

uniform float wind = 1.0;
global uniform float near_k;          // 바짝 붙은 것을 비우는 정도: 싸울 때 1, 볼거리 장면이면 0에 가깝게(battle.gd)
uniform sampler2D ours : filter_linear_mipmap, hint_default_transparent;
uniform sampler2D theirs : filter_linear_mipmap, hint_default_transparent;

varying flat vec3 v_col;
varying flat float v_mark;
varying float v_fold;

void vertex() {
	float w = UV.x;
	float ph = INSTANCE_CUSTOM.x * 6.2831;
	float t = TIME * (3.2 + INSTANCE_CUSTOM.y);
	float a = t - w * 5.2 + ph;
	float b = t * 1.7 - w * 9.0 + ph + VERTEX.y * 1.4;
	float free = smoothstep(0.0, 0.45, w);
	VERTEX.z += (sin(a) * 0.17 + sin(b) * 0.055) * free * wind;
	VERTEX.y += (sin(t * 0.8 + ph) * 0.045 * w - w * w * 0.07) * wind;
	v_fold = (cos(a) + cos(b) * 0.5) * free * wind;
	NORMAL = normalize(vec3(v_fold * 0.55, 0.0, 1.0));
	v_col = pow(COLOR.rgb, vec3(2.2));
	v_mark = INSTANCE_CUSTOM.z;
}

void fragment() {
	// 카메라에 바짝 붙은 천은 걷는다(한신을 가리지 않게)
	float near = -VERTEX.z;
	if (!IN_SHADOW_PASS && near < 7.2 * near_k) {
		float n = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
		if (n >= smoothstep(5.8 * near_k, 7.2 * near_k, near)) { discard; }
	}
	// 끝은 세 갈래로 갈라진다
	float end = 1.0 - 0.15 * (1.0 - abs(sin(UV.y * 9.4248)));
	if (UV.x > end) { discard; }
	float lum = dot(v_col, vec3(0.30, 0.59, 0.11));
	bool pale = lum > 0.32;
	vec3 mark = pale ? vec3(0.030, 0.026, 0.024) : vec3(0.80, 0.70, 0.50);
	vec3 c = v_col * mix(0.62, 1.10, smoothstep(-1.1, 0.9, FRONT_FACING ? v_fold : -v_fold));
	// 가장자리: 짙은 띠와 가는 줄
	float rim = min(min(UV.y, 1.0 - UV.y) * 0.62, end - UV.x);
	c = mix(c * (pale ? 0.42 : 0.55), c, smoothstep(0.050, 0.056, rim));
	c = mix(c, mark * (pale ? 1.0 : 0.62), (smoothstep(0.046, 0.051, rim) - smoothstep(0.058, 0.063, rim)) * 0.85);
	// 깃대를 감싼 가죽
	c = mix(c, vec3(0.060, 0.036, 0.024), 1.0 - smoothstep(0.024, 0.034, UV.x));
	// 글자: 뒤에서도 바로 읽힌다
	vec2 g = vec2((UV.x - 0.47) * 1.60 / 0.74 + 0.5, (UV.y - 0.5) / 0.74 + 0.5);
	if (!FRONT_FACING) { g.x = 1.0 - g.x; }
	if (v_mark < 1.5 && g.x > 0.0 && g.x < 1.0 && g.y > 0.0 && g.y < 1.0) {
		float k = v_mark > 0.5 ? texture(ours, g).a : texture(theirs, g).a;
		c = mix(c, mark * mix(0.70, 1.05, smoothstep(-1.1, 0.9, FRONT_FACING ? v_fold : -v_fold)), k * 0.94);
	}
	// 밑단에 묻은 흙먼지
	c = mix(c, vec3(0.24, 0.17, 0.10), 0.22 * smoothstep(0.62, 1.0, UV.y));
	// 얇은 비단: 해를 등지면 빛이 비쳐 물든다
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	sh_mat = vec4(0.10, 0.25, 0.30, 0.55);
	sh_tan = vec3(0.0);
	ALBEDO = c;
	EMISSION = sh_rim(NORMAL, VIEW, up, c) * 0.5;
	ROUGHNESS = 0.6;
}
