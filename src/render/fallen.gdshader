// 싸운 자리에 남은 창 · 방패 · 화살(traces.gd). 정점 색의 알파 = 재질: 1 편의 빛깔로 물드는 옻칠과 술 · 0.75 쇠 · 0.5 나무 · 0.25 깃
// 편의 빛깔은 INSTANCE_CUSTOM(화살은 쓰지 않는다)
shader_type spatial;
render_mode cull_disabled, specular_disabled;

#include "res://src/render/sheen.gdshaderinc"

uniform float shield = 0.0;          // 방패면 1: 앞면에 테와 마름모를 그린다

varying vec3 v_col;
varying vec3 v_at;
varying flat vec4 v_mat;
varying flat float v_dye;

void vertex() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	v_dye = step(0.9, COLOR.a);
	v_col = mix(c, c * pow(INSTANCE_CUSTOM.rgb, vec3(2.2)), v_dye);
	v_mat = COLOR.a > 0.9 ? (shield > 0.5 ? SH_LACQUER * vec4(0.6, 1.0, 1.0, 1.0) : SH_CLOTH) : (COLOR.a > 0.62 ? SH_STEEL : (COLOR.a > 0.37 ? SH_LEATHER : SH_CLOTH));
	v_at = VERTEX;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	if (!FRONT_FACING) { n = -n; }
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 c = v_col;
	if (shield > 0.5 && v_dye > 0.5) {
		vec2 q = abs(v_at.xy) / vec2(0.226, 0.442);
		float e = max(q.x, q.y);
		float lz = abs(q.x * 0.95 + q.y * 0.80 - 0.60);
		float ln = max(smoothstep(0.76, 0.79, e) - smoothstep(0.83, 0.86, e), smoothstep(0.055, 0.032, lz) * step(e, 0.74));
		c = mix(c, vec3(0.46, 0.33, 0.15), ln * 0.75);
	}
	// 땅에 가까울수록 흙과 피가 묻었다
	c = mix(c, vec3(0.20, 0.14, 0.085), 0.55 * smoothstep(0.42, 0.04, v_at.y) * (1.0 - shield) + 0.18 * shield);
	NORMAL = n;
	ALBEDO = c;
	ROUGHNESS = 0.8;
	AO = sh_dome(n, up);
	sh_mat = v_mat;
	sh_tan = vec3(0.0);
	EMISSION = sh_rim(n, VIEW, up, c) * 0.5 + sh_env(n, VIEW, up, v_mat, c);
}
