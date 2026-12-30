// 영웅의 입체 얼굴: 초상에서 옮겨 온 그림. 둘레는 머리(body.gdshader)와 같은 셈(hero_head)으로 녹아들어 오려 붙인 티가 나지 않게 한다(12/30).
// UV2 = (테두리까지의 거리 cm, 둘레에서 머리뼈까지 이은 띠의 진행 0~1)
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, cull_disabled;

#include "res://src/render/sheen.gdshaderinc"
#include "res://src/render/hero_head.gdshaderinc"

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tone : source_color = vec3(0.88, 0.82, 0.74);
uniform vec3 skin_col : source_color = vec3(0.80, 0.62, 0.48);
uniform vec3 hair_col : source_color = vec3(0.10, 0.095, 0.09);
uniform float jaw = 0.0;          // 볼수염이 있는 사람: 턱 둘레의 띠가 수염이다
uniform float melt = 1.0;         // 0 = 둘레를 녹이지 않는다(이마가 드러난 우희)
uniform float flash = 0.0;
varying vec3 v_rest;

void vertex() {
	v_rest = VERTEX;
}

void fragment() {
	vec3 raw = texture(tex, UV).rgb;
	vec3 c = raw * tone;
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	float hairy = 0.0;
	float rim = 0.0;
	if (melt > 0.5) {
		float px = sh_px(VERTEX, PROJECTION_MATRIX[1][1], VIEWPORT_SIZE.y);
		float d = UV2.x;
		float s = UV2.y;
		float lum = dot(raw, vec3(0.3, 0.59, 0.11));
		float upper = smoothstep(1.668, 1.692, v_rest.y);
		float a = atan(v_rest.x, v_rest.y - 1.64);
		float strand = hh_noise(vec2(a * 170.0, 1.0)) * 0.6 + hh_noise(vec2(a * 60.0, 4.0)) * 0.4;
		vec3 hair = hh_hair(v_rest, hair_col, px);
		// 이마: 그려진 검은 띠를 머리의 결로 바꾸고, 가는 잔머리를 살 위로 풀어 낸다
		float band = upper * (1.0 - smoothstep(1.3, 2.2, d)) * (1.0 - smoothstep(0.05, 0.34, lum));
		float root = upper * (1.0 - smoothstep(0.35, 0.55 + 1.5 * strand, d));
		hairy = max(band, root * 0.92);
		// 머리 선 밑의 살은 머리 그늘로 살짝 어둡다
		c *= mix(vec3(1.0), vec3(0.80, 0.74, 0.70), upper * (1.0 - smoothstep(0.7, 2.4, d)) * 0.75);
		// 볼과 턱: 테두리로 갈수록 귀 · 목과 같은 살빛
		rim = (1.0 - smoothstep(0.0, 2.2, d)) * (1.0 - upper);
		vec3 own = hh_skin(v_rest, skin_col);
		c = mix(c, own, rim * mix(1.0, 0.0, jaw) * (1.0 - 0.75 * (1.0 - smoothstep(0.10, 0.45, lum))));
		// 볼수염: 귀 앞에서 턱 밑까지 올이 이어지다 목에서 풀린다
		float low = (1.0 - smoothstep(1.660, 1.685, v_rest.y)) * jaw;
		float bush = low * (1.0 - smoothstep(0.25, 0.55 + 1.3 * strand, d)) * (1.0 - smoothstep(0.20 + 0.55 * strand, 0.55 + 0.45 * strand, s));
		hairy = max(hairy, bush * 0.94);
		// 머리뼈까지 이은 띠: 끝에서는 머리와 똑같다
		float k = smoothstep(0.0, 0.55, s);
		c = mix(c, own, k);
		hairy = mix(hairy, max(hh_mask(v_rest), bush), k);
		c = mix(c, hair, hairy);
		rim = max(rim, k);
	}
	// 번쩍임은 몸(garb_pattern의 gp_flash)과 같은 만큼: 눈매와 수염이 남는다
	ALBEDO = mix(c, mix(vec3(1.0, 0.96, 0.88), c * 2.4, 0.5), flash * 0.55);
	sh_mat = mix(mix(vec4(0.05, 0.20, 0.14, 0.0), SH_SKIN, rim), SH_HAIR, hairy);
	sh_tan = vec3(0.0);
	AO = mix(1.0, sh_dome(NORMAL, up), max(0.6, max(rim, hairy)));
	AO_LIGHT_AFFECT = 0.0;
	EMISSION = mix(vec3(1.0, 0.95, 0.85) * 0.22, c * 1.5, 0.5) * flash * 0.6 + c * 0.10 * (1.0 - max(rim, hairy)) + sh_rim(NORMAL, VIEW, up, c) * mix(0.5, 1.0, max(rim, hairy)) + sh_env(NORMAL, VIEW, up, sh_mat, c) * max(rim, hairy);
	ROUGHNESS = 0.8;
}
