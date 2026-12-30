// 마른 풀 무더기: 뿌리는 짙고 끝은 밝은 짚빛, 일부는 풀빛. 바람은 땅 위 방향으로 같은 쪽에 분다(돌풍이 지나감).
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

uniform vec4 root_col : source_color = vec4(0.27, 0.26, 0.18, 1.0);
uniform vec4 tip_col : source_color = vec4(0.86, 0.78, 0.58, 1.0);
uniform vec4 green_col : source_color = vec4(0.47, 0.53, 0.32, 1.0);
uniform vec2 wind_dir = vec2(0.86, 0.5);
uniform float gale = 1.0;           // 바람의 세기(모래바람이면 크게)
uniform float snow = 0.0;           // 눈 얹힌 풀
uniform sampler2D scar : hint_default_transparent, filter_linear, repeat_disable;   // 싸움이 남긴 자국(ground.gdshader와 같은 그림)
uniform vec4 scar_rect = vec4(-64.0, -112.0, 128.0, 128.0);
uniform vec3 blot_col = vec3(0.235, 0.040, 0.034);

varying float v_h;
varying float v_tint;
varying vec2 v_scar;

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
	// 밟힌 풀은 납작해지고, 불탄 자리에는 그루터기만 남는다
	vec2 suv = (wp.xz - scar_rect.xy) / scar_rect.zw;
	vec4 sc = textureLod(scar, suv, 0.0) * step(0.0, suv.x) * step(suv.x, 1.0) * step(0.0, suv.y) * step(suv.y, 1.0);
	float low = clamp(smoothstep(0.10, 0.75, sc.r) * 0.84 + sc.b * 0.9, 0.0, 0.93);
	VERTEX.y *= 1.0 - low;
	VERTEX.xz *= 1.0 + smoothstep(0.10, 0.75, sc.r) * 0.35;
	v_scar = vec2(sc.g, sc.b);
}

void fragment() {
	vec3 tip = mix(tip_col.rgb, green_col.rgb, 0.25 + 0.75 * v_tint);
	tip = mix(tip, vec3(0.86, 0.88, 0.90), snow * 0.85);
	vec3 c = mix(mix(root_col.rgb, vec3(0.62, 0.62, 0.60), snow * 0.6), tip, smoothstep(0.0, 1.0, v_h));
	c = mix(c, blot_col * 1.3, smoothstep(0.25, 0.7, v_scar.x) * 0.75);
	ALBEDO = mix(c, vec3(0.05), smoothstep(0.1, 0.6, v_scar.y) * 0.9);
	ROUGHNESS = 0.25;   // 먹선을 긋지 말라는 표시(ink_post) — 반사는 없으므로 밝기는 그대로
}
