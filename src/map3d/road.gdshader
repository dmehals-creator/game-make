// 길: 가장자리가 고르지 않은 누런 흙길. dash > 0이면 띄엄띄엄(옛길)
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
uniform float dash = 0.0;
global uniform float map_snow;
global uniform vec2 map_south;
varying float wz;
void vertex() { wz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).z; }
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	float e = min(UV.x, 1.0 - UV.x) * 2.0 + (vnoise(vec2(UV.x * 3.0, UV.y * 2.2)) - 0.5) * 0.7;
	if (e < 0.18) discard;
	if (dash > 0.5 && fract(UV.y * 0.55) > 0.58) discard;
	float n = vnoise(vec2(UV.x * 5.0, UV.y * 3.0));
	vec3 col = mix(vec3(0.86, 0.77, 0.60), vec3(0.72, 0.60, 0.43), (1.0 - smoothstep(0.20, 0.60, e)) * 0.8 + n * 0.22);
	col = mix(col, vec3(0.88, 0.88, 0.88), map_snow * 0.45 * (1.0 - 0.92 * smoothstep(map_south.x, map_south.y, wz)));
	ALBEDO = pow(col, vec3(2.2));
	ROUGHNESS = 1.0;
}
