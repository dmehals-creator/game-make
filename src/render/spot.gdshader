// 여기에 서라: 바닥에 붓으로 그은 붉은 원. k만큼 안에서부터 차오른다(siege.gd의 빗장 자리)
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 col : source_color = vec4(0.76, 0.16, 0.08, 1.0);
uniform float k = 0.0;
uniform float strength = 1.0;       // 0 = 끔

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float a = atan(q.y, q.x);
	float rough = (noise(vec2(a * 5.0, 2.0)) - 0.5) * 0.05 + (noise(q * 14.0) - 0.5) * 0.05;
	float beat = 0.5 + 0.5 * sin(TIME * 3.4);
	float line = smoothstep(0.10, 0.045, abs(r + rough - 0.88));
	float wave = smoothstep(0.06, 0.0, abs(r + rough - mix(0.30, 0.86, fract(TIME * 0.55)))) * (1.0 - fract(TIME * 0.55)) * step(k, 0.01);          // 안에서 번져 나가는 고리: 여기로 오라
	float fill = smoothstep(0.03, -0.03, r + rough - 0.86 * sqrt(k)) * step(0.01, k);
	ALBEDO = col.rgb;
	ALPHA = clamp(line * mix(0.72, 1.0, beat) + wave * 0.55 + fill * 0.42 + step(r, 0.86) * 0.10, 0.0, 1.0) * strength;
}
