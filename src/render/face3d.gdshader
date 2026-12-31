// 영웅의 입체 얼굴: 초상에서 옮겨 온 그림. 둘레는 머리(body.gdshader)와 같은 셈(hero_head)으로 녹아들어 오려 붙인 티가 나지 않게 한다(12/30).
// UV2 = (테두리까지의 거리 cm, 둘레에서 머리뼈까지 이은 띠의 진행 0~1)
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, cull_disabled;
#define BRUSH_ON          // 붓으로 칠하는 길을 함께 넣는다(sheen.gdshaderinc)

#include "res://src/render/sheen.gdshaderinc"
#include "res://src/render/hero_head.gdshaderinc"

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tone : source_color = vec3(0.88, 0.82, 0.74);
uniform vec3 skin_col : source_color = vec3(0.80, 0.62, 0.48);
uniform vec3 hair_col : source_color = vec3(0.10, 0.095, 0.09);
uniform float jaw = 0.0;          // 볼수염이 있는 사람: 턱 둘레의 띠가 수염이다
uniform float swept = 0.0;        // 빗어 올린 머리: 머리선을 가운데가 살짝 내려오고 관자놀이가 올라간 모양으로 다시 긋는다
uniform float melt = 1.0;         // 0 = 둘레를 녹이지 않는다(이마가 드러난 우희)
uniform float flash = 0.0;
uniform vec3 paper_tone : source_color = vec3(0.985, 0.945, 0.905);          // 붓으로 칠할 때의 살빛: 초상의 종이빛에 가깝다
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
		hairy = max(band, root);
		if (swept > 0.5) {
			float hx = abs(v_rest.x);
			float line = 1.7530 + 0.0075 * smoothstep(0.004, 0.030, hx) - 0.036 * smoothstep(0.044, 0.080, hx);
			float over = smoothstep(line - 0.0020, line + 0.0020, v_rest.y + (hh_ring(atan(v_rest.x, v_rest.z + 0.030), 800.0, 1.0) * 0.6 + strand * 0.4 - 0.5) * 0.012);
			float inked = upper * max(1.0 - smoothstep(0.9, 1.6, d), (1.0 - smoothstep(1.9, 2.8, d)) * (1.0 - smoothstep(0.42, 0.74, lum)));
			c = mix(c, skin_col * mix(1.0, 0.90, strand), inked * (1.0 - over) * smoothstep(0.080, 0.066, hx));
			hairy = mix(over * upper, hairy, smoothstep(0.066, 0.080, hx));
		}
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
	if (brushed > 0.5) {
		// 수묵담채(brush.gdshaderinc): 초상의 붓선은 먹 그대로 두고 살만 묽은 물감으로. 그늘은 옅게 져 표정이 늘 읽힌다
		vec2 more;
		vec4 fp = hh_plate(v_rest, sh_px(VERTEX, PROJECTION_MATRIX[1][1], VIEWPORT_SIZE.y), hair_col, skin_col, more);
		vec4 pg = vec4(mix(mix(raw * paper_tone, c, max(rim, hairy)), fp.rgb * paper_tone, fp.a), mix(1.0, more.x, fp.a));
		float lit = dot(pg.rgb, vec3(0.3, 0.59, 0.11));
		vec4 ln = vec4(1.0, more.y > 0.0 || more.x != 1.0 ? 1.0 : (lit - 0.050) * 0.02, more.y * fp.a, 0.5);
		if (!FRONT_FACING) { pg = vec4(BW_COOL * 0.3, 1.0); }          // 귀 밑 틈으로 얼굴의 속이 비치지 않게 짙은 그늘로
		bw_pig = pg;
		bw_line = ln;
		bw_px = vec2(sh_px(VERTEX, PROJECTION_MATRIX[1][1], VIEWPORT_SIZE.y), 1.0);
		vec3 fc = bw_flat(pg, ln, 0.001);
		sh_mat = vec4(0.0);
		sh_tan = vec3(0.0);
		AO = 0.72;
		AO_LIGHT_AFFECT = 0.0;
		ALBEDO = mix(fc, mix(vec3(1.0, 0.96, 0.88), fc * 2.4, 0.5), flash * 0.55);
		EMISSION = mix(vec3(1.0, 0.95, 0.85) * 0.22, fc * 1.5, 0.5) * flash * 0.6 + fc * 0.05;
		ROUGHNESS = BW_MARK;
	} else {
	// 번쩍임은 몸(garb_pattern의 gp_flash)과 같은 만큼: 눈매와 수염이 남는다
	ALBEDO = mix(c, mix(vec3(1.0, 0.96, 0.88), c * 2.4, 0.5), flash * 0.55);
	sh_tan = vec3(0.0);
	vec4 shine = SH_HAIR;
	if (hairy > 0.4 && v_rest.y > 1.665) {
		// 이마에 그려진 머리카락도 머리채와 같은 빛을 받는다
		float w = sh_px(VERTEX, PROJECTION_MATRIX[1][1], VIEWPORT_SIZE.y);
		vec3 s = hh_strand(v_rest, w);
		vec3 n0 = normalize(NORMAL);
		shine = hh_shine(s);
		sh_tan = hh_way(v_rest, VERTEX, n0, s.z);
		NORMAL = sh_bump(n0, VERTEX, (s.x * 0.00035 + s.y * 0.0011 + s.z * 0.0016) * (1.0 - smoothstep(0.0070, 0.0160, w)) * smoothstep(0.12, 0.50, dot(n0, VIEW)));
	}
	sh_mat = mix(mix(vec4(0.05, 0.20, 0.14, 0.0), SH_SKIN, rim), shine, hairy);
	AO = mix(1.0, sh_dome(NORMAL, up), max(0.6, max(rim, hairy)));
	AO_LIGHT_AFFECT = 0.0;
	EMISSION = mix(vec3(1.0, 0.95, 0.85) * 0.22, c * 1.5, 0.5) * flash * 0.6 + c * 0.10 * (1.0 - max(rim, hairy)) + sh_rim(NORMAL, VIEW, up, c) * mix(0.5, 1.0, max(rim, hairy)) + sh_env(NORMAL, VIEW, up, sh_mat, c) * max(rim, hairy);
	ROUGHNESS = 0.8;
	}
}
