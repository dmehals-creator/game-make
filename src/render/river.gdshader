// 강: 흐르는 먹 물결 줄무늬
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

uniform vec4 water : source_color = vec4(0.62, 0.66, 0.66, 1.0);
uniform vec4 deep : source_color = vec4(0.32, 0.36, 0.37, 1.0);
uniform float flow = 1.2;
varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(wpos.x * 0.6 + TIME * 1.3) * 0.04;
}

void fragment() {
	vec2 p = vec2(wpos.x * 0.12 - TIME * flow * 0.12, wpos.z * 1.1);
	float lines = smoothstep(0.62, 0.78, vnoise(p * vec2(1.0, 1.6)));
	float lines2 = smoothstep(0.7, 0.85, vnoise(p * vec2(2.3, 3.1) + 5.0));
	float edge = abs(UV.y - 0.5) * 2.0;
	vec3 c = mix(deep.rgb, water.rgb, smoothstep(0.0, 0.9, edge));
	// 먼 강은 물결 줄이 점보다 가늘어져 자글거리므로 멀수록 풀고, 낮은 해의 되비침도 하얗게 튀지 않게 흐린다
	float near = 1.0 - smoothstep(30.0, 110.0, -VERTEX.z);
	c = mix(c, deep.rgb * 0.6, (lines * 0.55 + lines2 * 0.35) * mix(0.3, 1.0, near));
	ALBEDO = c;
	ROUGHNESS = mix(0.78, 0.38, near);
	SPECULAR = mix(0.12, 0.42, near);
	METALLIC = 0.0;
}
