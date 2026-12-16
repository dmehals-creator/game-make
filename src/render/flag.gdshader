// 깃발: 바람에 펄럭이는 천. 색은 MultiMesh 인스턴스 색(COLOR), 흔들림 위상은 INSTANCE_CUSTOM.x
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

uniform float wind = 1.0;
uniform vec4 fallback : source_color = vec4(0.95, 0.94, 0.9, 1.0);
uniform bool use_instance_color = true;

void vertex() {
	float w = UV.x;
	float ph = INSTANCE_CUSTOM.x * 6.2831;
	float t = TIME * (3.2 + INSTANCE_CUSTOM.y);
	VERTEX.z += (sin(t + VERTEX.x * 3.2 + ph) * 0.22 + sin(t * 1.7 + VERTEX.x * 5.0 + ph) * 0.08) * w * wind;
	VERTEX.y += sin(t * 0.8 + VERTEX.x * 2.0 + ph) * 0.05 * w * wind;
}

void fragment() {
	vec3 c = use_instance_color ? COLOR.rgb : fallback.rgb;
	// 천의 가장자리를 조금 짙게
	float edge = 1.0 - smoothstep(0.0, 0.08, min(UV.y, 1.0 - UV.y));
	ALBEDO = mix(c, c * 0.7, edge * 0.5);
	ROUGHNESS = 1.0;
}
