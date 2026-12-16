// 땅: 종이 위에 번진 옅은 먹. 멀수록 종이색으로.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform vec4 base : source_color = vec4(0.83, 0.79, 0.71, 1.0);
uniform vec4 wash : source_color = vec4(0.55, 0.52, 0.47, 1.0);
uniform vec4 path_col : source_color = vec4(0.70, 0.66, 0.58, 1.0);
uniform float river_z = 22.0;
varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float s = 0.0; float a = 0.5;
	for (int i = 0; i < 4; i++) { s += vnoise(p) * a; p *= 2.03; a *= 0.5; }
	return s;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float n = fbm(wpos.xz * 0.035);
	float n2 = fbm(wpos.xz * 0.35 + 7.0);
	// 붓으로 쓸어 놓은 결(가로로 길게)
	float streak = fbm(vec2(wpos.x * 0.08, wpos.z * 0.6));
	vec3 c = mix(base.rgb, wash.rgb, smoothstep(0.42, 0.85, n) * 0.55);
	c = mix(c, path_col.rgb, smoothstep(0.55, 0.75, streak) * 0.25);
	c *= 0.94 + n2 * 0.12;
	// 강둑 가까이 축축하게 짙어짐
	float bank = 1.0 - smoothstep(0.0, 6.0, abs(wpos.z - river_z) - 7.0);
	c = mix(c, wash.rgb * 0.8, bank * 0.5);
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
