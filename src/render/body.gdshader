// 영웅·장수 몸(Godot 스킨으로 움직임). 메시: COLOR = (바탕색 sRGB, a = 편 색 비율), CUSTOM0 = (쉬는 자세 위치, 무늬 번호)
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, cull_disabled;

#include "res://src/render/body_pattern.gdshaderinc"

uniform vec4 team_col : source_color = vec4(0.70, 0.15, 0.12, 1.0);
uniform float flash = 0.0;
uniform vec3 hair_col : source_color = vec3(0.10, 0.095, 0.09);

uniform vec3 skin_col : source_color = vec3(0.80, 0.62, 0.48);
uniform vec3 collar_col : source_color = vec3(0.45, 0.10, 0.12);
uniform vec3 armor_col = vec3(-1.0);          // 가슴 갑옷 빛(0보다 작으면 갑옷 없음)
uniform vec3 cord_col : source_color = vec3(0.45, 0.10, 0.12);

varying vec3 v_rest;
varying float v_pat;

void vertex() {
	v_rest = CUSTOM0.xyz;
	v_pat = CUSTOM0.w;
}

// 목의 살빛: 턱 밑은 그늘진다
vec3 neck_skin(vec3 p) {
	return skin_col * mix(0.66, 1.0, smoothstep(1.525, 1.605, p.y + 0.10 * max(0.0, -p.z)));
}

// 엇갈린 옷깃(오른섶): 깃 안쪽은 흰 속깃, 그 위는 목의 살빛
vec3 lapel(vec3 cloth, vec3 p) {
	float front = smoothstep(-0.050, -0.030, p.z);
	vec3 white = vec3(0.70, 0.66, 0.57);
	vec3 c = cloth_folds(cloth, p);
	float fold = mix(0.72, 1.08, bp_noise(vec2(atan(p.x, p.z + 0.04) * 7.0, p.y * 30.0)));
	vec3 col = collar_col * fold;
	float top = mix(1.590, 1.566, front);
	float inner = 0.062 + (p.y - 1.566) * 0.92;
	float da = (p.x - inner) * 0.74;
	float db = (-p.x - inner) * 0.74;
	float px = 0.0008;
	if (p.z > -0.045) {
		vec3 b = mix(c, col, step(db, 0.024));
		b = mix(b, white, step(db, 0.0));
		b = mix(b, neck_skin(p), step(db, -0.008));
		b *= mix(0.45, 1.0, smoothstep(px, px * 3.0, abs(db)) * smoothstep(px, px * 3.0, abs(db - 0.024)));
		vec3 a = mix(c, col, step(da, 0.024));
		a = mix(a, white, step(da, 0.0));
		a *= mix(0.45, 1.0, smoothstep(px, px * 3.0, abs(da)) * smoothstep(px, px * 3.0, abs(da - 0.024)) * smoothstep(px, px * 3.0, abs(da + 0.008)));
		c = mix(b, a, step(-0.008, da));
	} else {
		c = mix(c, col, step(top - 0.040, p.y));
		c *= mix(0.5, 1.0, smoothstep(px, px * 3.0, abs(p.y - top + 0.040)));
	}
	c = mix(c, neck_skin(p), step(top, p.y));
	float out_x = abs(p.x);
	if (out_x > 0.36) {
		// 아래팔: 소매 끝을 팔 갑옷(갑옷이 없으면 좁은 소맷부리)이 감싼다
		float cuff = out_x - 0.600;
		vec3 sleeve = cloth_folds(cloth, vec3(p.y - 1.441, out_x, p.z + 0.067));
		vec3 band = armor_col.r >= 0.0 ? body_pattern(armor_col, vec3(sin(atan(p.z + 0.067, p.y - 1.441) * 0.4), -out_x * 1.3, cos(atan(p.z + 0.067, p.y - 1.441) * 0.4) - 0.02), 1.0, 0.8) : collar_col * 0.8;
		band = mix(band, cord_col * (armor_col.r >= 0.0 ? 0.9 : 0.6), step(cuff, 0.008));
		return mix(sleeve, band, step(0.0, cuff));
	}
	float hole = 0.126 + 0.060 * smoothstep(1.505, 1.440, p.y);          // 어깨 갑옷이 시작하는 자리
	if (armor_col.r >= 0.0 && out_x > hole) {
		// 어깨 갑옷: 팔을 감싼 찰갑. 줄은 팔을 따라 아래로 겹친다
		float an = atan(p.z + 0.067, p.y - 1.441) * 0.62;
		vec3 plate = body_pattern(armor_col, vec3(sin(an), -out_x * 1.15, cos(an) - 0.02), 1.0, 1.0);
		float rim = min(0.330 - out_x, out_x - hole);
		plate = mix(plate, cord_col * mix(0.55, 1.1, step(0.5, fract(an * 14.0))), step(rim, 0.009));
		plate = mix(plate, vec3(0.012), step(abs(rim - 0.010), 0.0012));
		c = mix(cloth_folds(cloth, p), plate, step(0.0, rim));
	} else if (armor_col.r >= 0.0) {
		// 가슴 갑옷의 윗선: 목 앞은 낮고 어깨로 갈수록 높다. 가장자리는 끈을 엮은 띠
		float edge = p.y - (1.462 + 0.030 * smoothstep(0.02, 0.13, abs(p.x)));
		vec3 plate = body_pattern(armor_col, p, 1.0, 1.0);
		plate = mix(plate, cord_col * mix(0.55, 1.1, step(0.5, fract(atan(p.x, p.z + 0.03) * 22.0))), step(-0.009, edge));
		plate = mix(plate, vec3(0.012), step(abs(edge + 0.010), 0.0012));
		c = mix(c, plate, step(edge, 0.0));
	}
	return c;
}

void fragment() {
	vec3 base = mix(bp_srgb(COLOR.rgb), team_col.rgb, COLOR.a);
	vec3 col = body_pattern(base, v_rest, v_pat, 1.0);
	if (v_pat > 7.9 && v_pat < 8.1 && skin_col.b < 0.99) {
		col = gown_front(cloth_folds(base, v_rest), v_rest, neck_skin(v_rest));
	}
	if (v_pat > 8.2 && v_pat < 8.4) {
		col = lapel(base, v_rest);
	}
	if (v_pat > 3.7 && v_pat < 3.9) {
		// 입체 얼굴을 붙인 머리: 이마 위 · 뒤통수 · 귀 위가 머리카락
		vec3 q = v_rest;
		float x2 = q.x * q.x;
		float line = 1.743 - 0.68 * x2 - 1400.0 * x2 * x2;          // 얼굴 그림의 위 테두리 밑까지 내려야 살빛 줄이 비치지 않는다
		float top = smoothstep(line - 0.002, line + 0.002, q.y);
		float back = (1.0 - smoothstep(-0.020, -0.012, q.z)) * smoothstep(1.592, 1.604, q.y);
		float side = smoothstep(1.692, 1.698, q.y) * (1.0 - smoothstep(0.050, 0.060, q.z));
		// 귀 앞으로 내려온 살쩍: 아래로 갈수록 가늘다
		float burn = smoothstep(0.012, 0.016, q.z - (1.700 - q.y) * 0.22) * smoothstep(1.650, 1.658, q.y) * (1.0 - smoothstep(0.050, 0.060, q.z));
		float comb = bp_noise(vec2(atan(q.x, q.y - 1.70) * 26.0, q.z * 9.0)) * 0.6 + bp_noise(vec2(atan(q.x, q.y - 1.70) * 70.0, q.z * 14.0)) * 0.4;
		col = mix(neck_skin(q), hair_col * mix(0.55, 1.6, smoothstep(0.35, 0.80, comb)), max(max(top, burn), max(back, side)));
	}
	ALBEDO = mix(col, vec3(1.0, 0.96, 0.88), flash * 0.5);
	EMISSION = vec3(1.0, 0.95, 0.85) * flash * 0.8;
	ROUGHNESS = 0.8;
}
