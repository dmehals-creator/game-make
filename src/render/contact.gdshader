// 발밑의 접지 그늘: 병사 · 말 · 영웅이 땅을 디딘 자리를 어둡게 눌러 준다. 병사는 부대의 인스턴스 자리(crowd.gd)를 그대로 받는다.
// 얕은 강에 들어서면 그늘 대신 발목의 물무늬가 된다(전역 값 ford · ford_line: flood.gd).
// 수묵 후처리(ink_post) 뒤에 곱하기로 얹는다 → 종이빛 단계에 묻히지 않는다. 한 사람에 삼각형 2개
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float deep = 0.62;          // 가운데의 짙기(0 = 없음)
uniform float reach = 95.0;         // 이 거리에서 사라진다
uniform float crowd = 1.0;          // 1 = 병사(INSTANCE_CUSTOM.x가 동작 번호) · 0 = 영웅

global uniform vec4 ford;            // x 물 높이(-9 = 없음) · y 강바닥의 반폭 · z 깊이
global uniform vec4 ford_line;       // 가운데 줄 z = x + y·sin(x·z + w)

varying float v_k;
varying flat float v_wet;
varying flat float v_go;             // 1 = 움직인다(고리가 크게 번진다)
varying flat float v_rnd;

void vertex() {
	float anim = crowd > 0.5 ? INSTANCE_CUSTOM.x : 0.0;
	v_k = anim > 5.5 ? 0.0 : (anim > 3.5 && anim < 4.5 ? 0.75 : 1.0);          // 날아가는 병사에게는 없다
	vec3 root = MODEL_MATRIX[3].xyz;
	float off = abs(root.z - ford_line.x - ford_line.y * sin(root.x * ford_line.z + ford_line.w));
	float bed = -ford.z * (1.0 - smoothstep(ford.y * 0.4, ford.y, off));
	v_wet = smoothstep(0.03, 0.16, ford.x - bed) * step(-5.0, ford.x) * (1.0 - step(0.6, root.y - bed));
	v_rnd = crowd > 0.5 ? INSTANCE_CUSTOM.z : 0.37;
	v_go = crowd > 0.5 ? (anim > 0.5 && anim < 5.5 ? 1.0 : 0.0) : 1.0;
	vec4 w = MODEL_MATRIX * vec4(VERTEX * mix(1.0, crowd > 0.5 ? 1.75 : 1.65, v_wet) + vec3(0.0, 0.035, 0.0), 1.0);
	w.y = mix(w.y, ford.x + 0.05, step(0.01, v_wet));
	vec4 p = VIEW_MATRIX * w;
	float far = length(p.xyz);
	v_k *= 1.0 - smoothstep(reach * 0.45, reach, far);
	// 땅의 굴곡에 묻히지 않게 눈 쪽으로 조금 당긴다(화면의 자리는 그대로)
	p.xyz *= 1.0 - (0.10 + far * 0.004) / max(far, 0.5);
	POSITION = PROJECTION_MATRIX * p;
}

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float wide = 1.0 - smoothstep(0.10, 1.0, length(q));                              // 몸이 가린 하늘
	float feet = 1.0 - smoothstep(0.05, 0.40, length(vec2(abs(q.x) - 0.20, q.y * 0.8)));      // 두 발이 닿은 자리
	float k = clamp(wide * wide * 0.62 + feet * 0.55, 0.0, 1.0) * deep * v_k;
	// 미리 곱한 섞기: ALPHA만큼 아래 그림을 누르고 그 위에 ALBEDO를 더한다(어둡게도 밝게도)
	float dark = k * 0.83 * (1.0 - v_wet);
	vec3 add = vec3(0.012, 0.007, 0.003) * dark;
	if (v_wet > 0.01) {
		float r = length(q * vec2(1.0, 0.94)) + 0.035 * sin(atan(q.y, q.x) * 3.0 + v_rnd * 40.0 + TIME * 1.3);
		float lit = (1.0 - smoothstep(0.012, 0.055, abs(r - 0.28))) * 0.70;                         // 발목을 감는 흰 테
		float ink = 0.0;
		for (int i = 0; i < 2; i++) {
			float t = fract(TIME * mix(0.32, 0.85, v_go) + v_rnd * 7.0 + float(i) * 0.5);
			float edge = (1.0 - t) * smoothstep(0.0, 0.15, t) * mix(0.55, 1.0, v_go);
			float d = r - mix(0.30, 0.94, t);
			lit = max(lit, (1.0 - smoothstep(0.006, 0.030, abs(d))) * edge * 0.85);
			ink = max(ink, (1.0 - smoothstep(0.018, 0.070, abs(d + 0.07))) * edge);
		}
		float on = v_wet * v_k;
		float under = (1.0 - smoothstep(0.05, 0.80, r)) * 0.50;                                    // 물에 어린 몸 그림자
		dark = max(dark, max(under, ink * 0.55) * on);
		dark = max(dark, lit * 0.72 * on);
		add += vec3(0.62, 0.60, 0.53) * lit * 0.72 * on;
	}
	ALBEDO = add;
	ALPHA = dark;
}
