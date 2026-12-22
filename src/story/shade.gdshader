// 그림자극의 인형과 소품: 먹 그림자. haze가 클수록 멀리 있어 종이빛에 묻힌다.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform vec4 ink : source_color = vec4(0.082, 0.074, 0.068, 1.0);
uniform vec4 air : source_color = vec4(0.80, 0.69, 0.52, 1.0);
uniform float haze = 0.0;
uniform float rim = 0.3;       // 가장자리로 새는 빛(몸이 겹쳐도 팔다리가 보이게)

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float f = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 2.6);
	vec2 q = SCREEN_UV * vec2(1920.0, 1080.0);
	float grain = vnoise(q * vec2(0.05, 0.4)) * 0.05 + vnoise(q * 0.9) * 0.03;
	ALBEDO = mix(ink.rgb, air.rgb, clamp(haze + f * rim * (1.0 - haze) + grain, 0.0, 1.0));
}
