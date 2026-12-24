// 마른 풀 무더기: 뿌리는 짙고 끝은 밝은 짚빛, 일부는 풀빛. 바람은 땅 위 방향으로 같은 쪽에 분다(돌풍이 지나감).
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

uniform vec4 root_col : source_color = vec4(0.38, 0.33, 0.22, 1.0);
uniform vec4 tip_col : source_color = vec4(0.86, 0.78, 0.58, 1.0);
uniform vec4 green_col : source_color = vec4(0.55, 0.55, 0.34, 1.0);
uniform vec2 wind_dir = vec2(0.86, 0.5);
uniform float gale = 1.0;           // 바람의 세기(모래바람이면 크게)
uniform float snow = 0.0;           // 눈 얹힌 풀

varying float v_h;
varying float v_tint;

void vertex() {
	v_h = UV.y;
	v_tint = INSTANCE_CUSTOM.x;
	float h2 = UV.y * UV.y;
	vec3 wp = MODEL_MATRIX[3].xyz;
	float gust = sin(TIME * 1.1 - dot(wp.xz, wind_dir) * 0.09) * 0.5 + 0.5;
	float flutter = sin(TIME * 2.3 + INSTANCE_CUSTOM.y * 6.2831 + UV.x * 5.0) * 0.025;
	vec3 wind = vec3(wind_dir.x, 0.0, wind_dir.y) * (0.03 + gust * 0.09 + flutter) * gale * h2;
	// 땅 위 바람을 물체 공간으로(회전과 크기만 있는 변환)
	mat3 m = mat3(MODEL_MATRIX);
	float s2 = dot(m[0], m[0]);
	VERTEX += transpose(m) * wind / s2;
	VERTEX.y -= gust * 0.03 * min(gale, 2.4) * h2;
}

void fragment() {
	vec3 tip = mix(tip_col.rgb, green_col.rgb, v_tint);
	tip = mix(tip, vec3(0.86, 0.88, 0.90), snow * 0.85);
	ALBEDO = mix(mix(root_col.rgb, vec3(0.62, 0.62, 0.60), snow * 0.6), tip, smoothstep(0.0, 1.0, v_h));
	ROUGHNESS = 0.25;   // 먹선을 긋지 말라는 표시(ink_post) — 반사는 없으므로 밝기는 그대로
}
