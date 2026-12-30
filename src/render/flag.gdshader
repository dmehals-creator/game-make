// 군기: 바람에 접히는 천. 색은 인스턴스 색(COLOR), INSTANCE_CUSTOM = (흔들림의 때, 빠르기, 글자: 0 적 · 1 우리 · 2 없음)
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

#include "res://src/render/sheen.gdshaderinc"

uniform float wind = 1.0;
uniform float aspect = 1.40;          // 천의 가로 / 세로(글자가 눌리지 않게)
global uniform float near_k;          // 바짝 붙은 것을 비우는 정도: 싸울 때 1, 볼거리 장면이면 0에 가깝게(battle.gd)
uniform sampler2D ours : filter_linear_mipmap, hint_default_transparent;
uniform sampler2D theirs : filter_linear_mipmap, hint_default_transparent;

varying flat vec3 v_col;
varying flat float v_mark;
varying float v_fold;
varying flat float v_seed;

const float TAILS = 5.0;          // 끝이 갈라진 가닥 수

float fh(float n) { return fract(sin(n * 91.345) * 47453.545); }
float fnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = i.x + i.y * 57.0;
	return mix(mix(fh(a), fh(a + 1.0), f.x), mix(fh(a + 57.0), fh(a + 58.0), f.x), f.y);
}

void vertex() {
	float w = UV.x;
	float ph = INSTANCE_CUSTOM.x * 6.2831;
	float t = TIME * (3.2 + INSTANCE_CUSTOM.y);
	float a = t - w * 5.2 + ph;
	float b = t * 1.7 - w * 9.0 + ph + VERTEX.y * 1.4;
	float free = smoothstep(0.0, 0.45, w);
	VERTEX.z += (sin(a) * 0.17 + sin(b) * 0.055) * free * wind;
	VERTEX.y += (sin(t * 0.8 + ph) * 0.045 * w - w * w * 0.07) * wind;
	// 갈라진 가닥은 저마다 따로 나부낀다
	float lane = floor(min(UV.y, 0.999) * TAILS);
	float loose = smoothstep(0.62, 1.0, w);
	VERTEX.z += sin(t * 1.9 + lane * 2.3 + ph) * 0.16 * loose * wind;
	VERTEX.y += sin(t * 1.4 + lane * 1.7 + ph) * 0.06 * loose * wind;
	v_seed = INSTANCE_CUSTOM.x * 37.0;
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
	// 싸움터를 돌아다닌 군기: 끝이 길이가 다른 가닥으로 찢어져 나부낀다
	float band = UV.y * TAILS + (fnoise(vec2(UV.x * 9.0, v_seed)) - 0.5) * 0.34;
	float lane = clamp(floor(band), 0.0, TAILS - 1.0);
	float mid = abs(band - lane - 0.5) * 2.0;                                  // 0 가닥의 가운데 · 1 갈라진 틈
	float root = 0.66 + 0.08 * fh(lane + v_seed);                              // 여기서부터 갈라진다
	float tip = 0.84 + 0.16 * fh(lane * 3.1 + v_seed + 5.0);
	float open = clamp((UV.x - root) / max(tip - root, 0.01), 0.0, 1.0);
	float fray = (fnoise(vec2(UV.x * 46.0, UV.y * 38.0 + v_seed)) - 0.5) * 0.22;
	float keep = 1.0 - open * open * 0.92 - step(0.001, open) * 0.10 + fray * step(0.001, open);
	if (UV.x > tip || (UV.x > root && mid > keep)) { discard; }
	float nick = fnoise(vec2(UV.x * 17.0, v_seed + step(0.5, UV.y) * 9.0));     // 위아래 가장자리의 해진 자리
	if (min(UV.y, 1.0 - UV.y) < 0.045 * smoothstep(0.62, 0.95, nick) * smoothstep(0.10, 0.30, UV.x)) { discard; }
	float end = UV.x > root ? UV.x + (keep - mid) * 0.10 : 1.0;
	float lum = dot(v_col, vec3(0.30, 0.59, 0.11));
	bool pale = lum > 0.32;
	// 밝은 천과 붉은 천에는 먹으로, 어두운 천에는 바랜 금빛으로 쓴다
	bool inked = pale || (v_col.r > 0.20 && v_col.r > v_col.g * 3.0);
	vec3 mark = inked ? vec3(0.016, 0.013, 0.012) : vec3(0.80, 0.70, 0.50);
	vec3 c = v_col * mix(0.62, 1.10, smoothstep(-1.1, 0.9, FRONT_FACING ? v_fold : -v_fold));
	// 가장자리: 짙은 띠와 가는 줄
	float rim = min(min(UV.y, 1.0 - UV.y) * 0.62, end - UV.x);
	c = mix(c * (pale ? 0.42 : 0.55), c, smoothstep(0.050, 0.056, rim));
	// 비와 볕에 바랜 얼룩, 끝으로 갈수록 먹이 밴 듯 짙다
	float stain = fnoise(vec2(UV.x * 5.0, UV.y * 4.0) + v_seed) * 0.6 + fnoise(vec2(UV.x * 13.0, UV.y * 11.0) + v_seed) * 0.4;
	c *= mix(0.74, 1.14, stain) * mix(1.0, 0.66, smoothstep(0.55, 1.0, UV.x));
	// 깃대를 감싼 가죽
	c = mix(c, vec3(0.060, 0.036, 0.024), 1.0 - smoothstep(0.024, 0.034, UV.x));
	// 글자: 뒤에서도 바로 읽힌다
	vec2 g = vec2((UV.x - 0.37) * aspect / 0.76 + 0.5, (UV.y - 0.5) / 0.76 + 0.5);
	if (!FRONT_FACING) { g.x = 1.0 - g.x; }
	if (v_mark < 1.5 && g.x > 0.0 && g.x < 1.0 && g.y > 0.0 && g.y < 1.0) {
		float k = v_mark > 0.5 ? texture(ours, g).a : texture(theirs, g).a;
		c = mix(c, mark * mix(0.70, 1.05, smoothstep(-1.1, 0.9, FRONT_FACING ? v_fold : -v_fold)), k * mix(0.80, 1.0, stain));
	}
	// 밑단에 묻은 흙먼지
	c = mix(c, vec3(0.24, 0.17, 0.10), 0.22 * smoothstep(0.62, 1.0, UV.y));
	// 얇은 비단: 해를 등지면 빛이 비쳐 물든다
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	sh_mat = vec4(0.10, 0.25, 0.30, 0.55);
	sh_tan = vec3(0.0);
	ALBEDO = c;
	EMISSION = sh_rim(NORMAL, VIEW, up, c) * 0.95;
	ROUGHNESS = 0.6;
}
