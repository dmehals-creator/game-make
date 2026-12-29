// 나무: 소나무는 늘 짙은 먹초록, 넓은잎나무는 철 따라 연두·초록·단풍·빈 가지
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform float deciduous = 0.0;
uniform float calm = 0.0;          // 싸움터의 명물에 딸린 나무: 지도의 밝은 연두가 형광처럼 보이지 않게 가라앉힌다(battle/vista.gd)
global uniform float map_month;
global uniform float map_snow;
global uniform vec2 map_south;
varying float rnd;
varying float leaf;
varying vec3 wp;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	rnd = fract(sin(dot(MODEL_MATRIX[3].xz, vec2(12.9898, 78.233))) * 43758.5453);
	leaf = COLOR.a;
	if (deciduous > 0.5 && leaf > 0.5) {
		// 겨울에는 잎이 성글다
		float bare = 1.0 - smoothstep(2.0, 3.6, map_month) * (1.0 - smoothstep(9.8, 10.8, map_month));
		VERTEX.xz *= 1.0 - 0.45 * bare;
		VERTEX.y = mix(VERTEX.y, 0.5 + (VERTEX.y - 0.5) * 0.7, bare);
	}
	VERTEX.x += sin(TIME * 1.3 + rnd * 6.28) * 0.02 * VERTEX.y;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 col = COLOR.rgb * (0.82 + 0.36 * rnd);
	if (deciduous > 0.5 && leaf > 0.5) {
		float m = map_month + (rnd - 0.5) * 0.8;
		vec3 bud = vec3(0.62, 0.66, 0.36);
		vec3 sum = vec3(0.34, 0.44, 0.24);
		vec3 aut = mix(vec3(0.78, 0.50, 0.18), vec3(0.66, 0.26, 0.14), rnd);
		vec3 bare = vec3(0.46, 0.40, 0.34);
		col = mix(bare, bud, smoothstep(2.0, 3.2, m));
		col = mix(col, sum, smoothstep(4.0, 5.4, m));
		col = mix(col, aut, smoothstep(7.8, 9.0, m));
		col = mix(col, bare, smoothstep(9.8, 10.8, m));
		col *= 0.85 + 0.3 * rnd;
	}
	// 잎은 붓끝으로 콕콕 찍은 점으로
	float dab = vnoise(vec2(wp.x + wp.y * 0.6, wp.z - wp.y * 0.8) * 11.0) * 0.65 + vnoise(vec2(wp.x - wp.y, wp.z + wp.y * 0.5) * 23.0) * 0.35;
	// 멀리서는 점이 자글거리므로 고른 색으로
	float fp = max(fwidth(wp.x), fwidth(wp.z));
	float near = 1.0 - smoothstep(0.03, 0.10, fp);
	col *= mix(1.0, mix(0.70, 1.42, smoothstep(0.30, 0.66, dab)), leaf * near);
	col = mix(col, col * vec3(1.22, 1.26, 1.24) + vec3(0.02, 0.03, 0.03), (1.0 - near) * leaf * (1.0 - calm));
	col = mix(col, mix(col, vec3(dot(col, vec3(0.34))), 0.30) * 0.66, calm * leaf);
	vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	col = mix(col, vec3(0.94, 0.95, 0.97), map_snow * (1.0 - 0.92 * smoothstep(map_south.x, map_south.y, wp.z)) * smoothstep(0.2, 0.7, wn.y) * 0.75 * leaf);
	ALBEDO = pow(col, vec3(2.2));
	ROUGHNESS = 0.25;   // 먹선을 옅게 그으라는 표시(map_post)
}
