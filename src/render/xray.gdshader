// 가려진 영웅: 병사나 깃발이 앞을 막으면 그 너머로 금빛 그림자가 비친다(heroes의 몸에 덧씌우는 재질, doll.gd xray).
// 앞을 막은 것이 제 몸이면(가까우면) 그리지 않는다. 겹친 옷은 스텐실로 한 번만 칠한다
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_mix;
stencil_mode read, write, compare_not_equal, 1;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec4 line : source_color = vec4(1.0, 0.86, 0.46, 1.0);
uniform vec4 fill : source_color = vec4(0.80, 0.50, 0.14, 1.0);
uniform float strength = 1.0;       // 0 = 끔
uniform float own = 0.75;           // 이보다 가까이 앞선 것은 제 몸으로 본다(m)

void fragment() {
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float ahead = -VERTEX.z + v.z / v.w;          // 앞을 막은 것이 얼마나 앞에 있나
	if (ahead < own || strength < 0.01) { discard; }
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 1.6);
	ALBEDO = mix(fill.rgb, line.rgb, smoothstep(0.18, 0.62, rim));
	ALPHA = strength * mix(0.36, 0.72, smoothstep(0.18, 0.62, rim)) * smoothstep(own, own + 0.25, ahead);
}
