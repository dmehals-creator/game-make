// 발밑의 접지 그늘: 병사 · 말 · 영웅이 땅을 디딘 자리를 어둡게 눌러 준다. 병사는 부대의 인스턴스 자리(crowd.gd)를 그대로 받는다.
// 수묵 후처리(ink_post) 뒤에 곱하기로 얹는다 → 종이빛 단계에 묻히지 않는다. 한 사람에 삼각형 2개
shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float deep = 0.62;          // 가운데의 짙기(0 = 없음)
uniform float reach = 95.0;         // 이 거리에서 사라진다
uniform float crowd = 1.0;          // 1 = 병사(INSTANCE_CUSTOM.x가 동작 번호) · 0 = 영웅

varying float v_k;

void vertex() {
	float anim = crowd > 0.5 ? INSTANCE_CUSTOM.x : 0.0;
	v_k = anim > 5.5 ? 0.0 : (anim > 3.5 && anim < 4.5 ? 0.75 : 1.0);          // 날아가는 병사에게는 없다
	vec4 p = MODELVIEW_MATRIX * vec4(VERTEX + vec3(0.0, 0.035, 0.0), 1.0);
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
	ALBEDO = mix(vec3(1.0), vec3(0.20, 0.165, 0.14), k);
}
