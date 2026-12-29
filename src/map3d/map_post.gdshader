// 지도용 수묵 후처리: 모양이 튀는 곳(집·성벽·산등성이)에 먹선을 긋고, 색은 광물 안료처럼 가라앉히고, 종이 결을 입힌다.
// 면 방향(법선) 그림은 비어 있을 수 있어 선 긋기에 쓰지 않는다(거칠기 칸만, 비었으면 무시). 깊이 값은 평평한 면에서 화면을 따라 곧게 변하므로
// (1/거리에 비례) 이웃과의 '꺾임'만 재면 윤곽과 모서리가 나온다.
shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D nr_tex : hint_normal_roughness_texture, filter_nearest;
uniform float tree_k = 0.55;        // 나무에는 선을 이만큼 뺀다(거칠기 0.25로 표시해 둠)
uniform float folk_k = 0.72;        // 거리의 사람과 군사(거칠기 0.07로 표시해 둠)
uniform vec4 paper : source_color = vec4(0.937, 0.902, 0.824, 1.0);
uniform vec4 ink : source_color = vec4(0.118, 0.110, 0.102, 1.0);
uniform float near_z = 4.0;         // 카메라 near(깊이 → 거리)
uniform float far_z = 700.0;
uniform float view_h = 0.3527;      // 2·tan(시야각/2)
uniform float line_px = 1.5;
uniform float edge_world = 0.5;     // 이만큼 튀면 윤곽선(세계 단위)
uniform float inner = 1.0;          // 면이 꺾이는 안쪽 선의 세기
uniform float line_k = 0.85;
uniform float tone = 0.30;
uniform float grain = 0.05;
uniform float dusk = 0.0;           // 달이 넘어갈 때 저녁빛

void vertex() { POSITION = vec4(VERTEX.xy, 1.0, 1.0); }

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = 1.0 / VIEWPORT_SIZE;
	float wob = vnoise(uv * VIEWPORT_SIZE / 7.0);
	float w = max(1.0, line_px * (0.62 + 0.76 * wob) * (VIEWPORT_SIZE.y / 850.0 * 0.6 + 0.4));
	float d0 = texture(depth_tex, uv).r;
	float dl = texture(depth_tex, uv - vec2(px.x * w, 0.0)).r;
	float dr = texture(depth_tex, uv + vec2(px.x * w, 0.0)).r;
	float du = texture(depth_tex, uv - vec2(0.0, px.y * w)).r;
	float dd = texture(depth_tex, uv + vec2(0.0, px.y * w)).r;
	float kf = near_z * far_z / (far_z - near_z);
	float z = kf / (d0 + near_z / (far_z - near_z));
	float bend = max(abs(dl + dr - 2.0 * d0), abs(du + dd - 2.0 * d0)) * z * z / kf;
	float foot = z * view_h * px.y * w;
	float e1 = smoothstep(edge_world, edge_world * 2.4, bend);
	float e2 = smoothstep(0.9, 2.2, bend / foot) * inner;
	float line = max(e1, e2);
	// 화면 끝에서는 이웃 점이 없어 헛선이 생긴다
	vec2 bd = min(uv, 1.0 - uv) * VIEWPORT_SIZE;
	line *= step(w + 1.0, min(bd.x, bd.y));

	float rough = texture(nr_tex, uv).a;
	line *= 1.0 - tree_k * smoothstep(0.1, 0.2, rough) * (1.0 - smoothstep(0.35, 0.6, rough));
	line *= 1.0 - folk_k * smoothstep(0.03, 0.05, rough) * (1.0 - smoothstep(0.09, 0.10, rough));

	vec3 col = texture(screen_tex, uv).rgb;
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	float l = clamp(lum * 1.05, 0.0, 0.999);
	float band = mix(floor(l * 5.0) / 4.0, l, 0.5);
	vec3 toned = mix(ink.rgb, paper.rgb, band);
	col = mix(col, toned, tone);
	col = mix(col, col * vec3(1.02, 0.80, 0.60), dusk * 0.75);
	float g = vnoise(uv * VIEWPORT_SIZE / 2.2) * 0.5 + vnoise(uv * VIEWPORT_SIZE / 14.0) * 0.5;
	col *= 1.0 - grain * (g - 0.5) * 2.0;
	col = mix(col, ink.rgb, clamp(line, 0.0, 1.0) * line_k);
	vec2 c = uv - 0.5;
	col *= 1.0 - dot(c, c) * 0.22;
	ALBEDO = col;
}
