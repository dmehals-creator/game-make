// 수묵 후처리: 깊이·법선으로 먹선을 긋고, 밝기를 먹의 농담으로 바꾸고, 종이 결을 입힌다.
// 화면 전체를 덮는 사각형에 쓴다(카메라 자식). 채도가 높은 색(붉은 깃발·피)은 살린다.
shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D nr_tex : hint_normal_roughness_texture, filter_nearest;
uniform vec4 paper : source_color = vec4(0.937, 0.902, 0.824, 1.0);
uniform vec4 ink : source_color = vec4(0.118, 0.110, 0.102, 1.0);
uniform float line_px = 2.2;
uniform float depth_sens = 0.04;
uniform float normal_sens = 0.5;
uniform float grain = 0.045;
uniform float tone_mix = 0.8;
uniform float line_far = 120.0;
uniform float inner_near = 14.0;
uniform float inner_far = 30.0;
uniform float flash = 0.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float lin_depth(vec2 uv, mat4 ip) {
	float d = texture(depth_tex, uv).r;
	vec4 v = ip * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
}

// x = 윤곽(깊이 차), y = 안쪽 선(면이 꺾이는 곳)
vec2 edge_at(vec2 uv, vec2 o, float d0, vec3 n0, mat4 ip) {
	float d1 = lin_depth(uv + o, ip);
	vec3 n1 = texture(nr_tex, uv + o).xyz * 2.0 - 1.0;
	float ed = smoothstep(depth_sens, depth_sens * 2.5, abs(d1 - d0) / max(d0, 0.1));
	float en = smoothstep(normal_sens, normal_sens + 0.35, 1.0 - dot(n0, n1));
	return vec2(ed, en);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = 1.0 / VIEWPORT_SIZE;
	// 붓 떨림: 선 굵기가 자리마다 조금씩 다르다
	float wob = vnoise(uv * VIEWPORT_SIZE / 7.0);
	float w = line_px * (0.55 + 0.9 * wob) * (VIEWPORT_SIZE.y / 1080.0 * 0.6 + 0.4);
	float d0 = lin_depth(uv, INV_PROJECTION_MATRIX);
	vec3 n0 = texture(nr_tex, uv).xyz * 2.0 - 1.0;
	vec2 ee = vec2(0.0);
	ee = max(ee, edge_at(uv, vec2(px.x * w, 0.0), d0, n0, INV_PROJECTION_MATRIX));
	ee = max(ee, edge_at(uv, vec2(-px.x * w, 0.0), d0, n0, INV_PROJECTION_MATRIX));
	ee = max(ee, edge_at(uv, vec2(0.0, px.y * w), d0, n0, INV_PROJECTION_MATRIX));
	ee = max(ee, edge_at(uv, vec2(0.0, -px.y * w), d0, n0, INV_PROJECTION_MATRIX));
	// 멀리 있는 작은 사람은 붓을 적게 댄다: 안쪽 선은 일찍 흐려지고 윤곽만 남는다
	float e = max(ee.x, ee.y * (1.0 - smoothstep(inner_near, inner_far, d0)));
	e *= 1.0 - smoothstep(line_far * 0.5, line_far, d0);

	vec3 col = texture(screen_tex, uv).rgb;
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	float mx = max(col.r, max(col.g, col.b));
	float mn = min(col.r, min(col.g, col.b));
	float sat = (mx - mn) / max(mx, 0.001);
	// 먹의 농담 네 단계 + 부드러운 섞임
	float l = clamp(lum * 1.12, 0.0, 0.999);
	float band = floor(l * 4.0) / 3.0;
	float soft = mix(band, l, 0.4);
	vec3 tone = mix(ink.rgb, paper.rgb, soft);
	// 채도가 높은 곳(붉은 깃발, 한의 망토, 피)은 색을 남긴다
	vec3 accent = mix(tone, col * 1.05, smoothstep(0.28, 0.62, sat));
	vec3 outc = mix(col, accent, tone_mix);
	// 종이 결
	float g = vnoise(uv * VIEWPORT_SIZE / 2.2) * 0.55 + vnoise(uv * VIEWPORT_SIZE / 16.0) * 0.45;
	outc *= 1.0 - grain * (g - 0.5) * 2.0;
	// 먹선
	outc = mix(outc, ink.rgb, clamp(e, 0.0, 1.0) * 0.88);
	// 가장자리를 살짝 어둡게
	vec2 c = uv - 0.5;
	outc *= 1.0 - dot(c, c) * 0.32;
	// 번쩍임(큰 기술, 붉은 깃발)
	outc = mix(outc, paper.rgb, flash);
	ALBEDO = outc;
}
