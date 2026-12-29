// 소달구지: 자리표 하나로 길을 오간다(CPU를 쓰지 않음). 바퀴가 구르고 소가 다리를 젓는다.
// INSTANCE_CUSTOM = (오가는 거리(m), 빠르기(m/초), 어긋남 0~1, 비켜 가는 폭(m): 갈 때와 올 때 저마다 오른쪽으로)
// UV, UV2.x = 빛깔 · UV2.y = 0 그대로 · 1 바퀴 · 2와 3 소의 다리(엇갈린 두 짝) · 4 소의 목과 머리
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;

const float WHEEL_R = 0.66;
const float AXLE_Z = -1.65;
varying vec3 tint;

void vertex() {
	float dist = INSTANCE_CUSTOM.x;
	float gone = TIME * INSTANCE_CUSTOM.y + INSTANCE_CUSTOM.z * 40.0;
	float lap = fract(gone / max(dist * 2.0, 0.1));
	float face = lap < 0.5 ? 1.0 : -1.0;
	float along = (lap < 0.5 ? lap * 2.0 : 2.0 - lap * 2.0) - 0.5;
	vec3 v = VERTEX;
	vec3 n = NORMAL;
	float part = UV2.y;
	float step_a = gone * 2.9;
	if (part > 0.5 && part < 1.5) {
		float a = gone / WHEEL_R;
		float c = cos(a);
		float s = sin(a);
		vec2 q = v.yz - vec2(WHEEL_R, AXLE_Z);
		v.yz = vec2(q.x * c - q.y * s, q.x * s + q.y * c) + vec2(WHEEL_R, AXLE_Z);
		n.yz = vec2(n.y * c - n.z * s, n.y * s + n.z * c);
	} else if (part > 1.5 && part < 3.5) {
		float sw = sin(step_a + (part > 2.5 ? 3.14159 : 0.0)) * 0.40;
		float h = max(0.0, 0.90 - v.y);
		v.z += sw * h;
		v.y += max(0.0, cos(step_a + (part > 2.5 ? 3.14159 : 0.0))) * 0.10 * smoothstep(0.1, 0.9, h);
	} else if (part > 3.5) {
		v.y += sin(step_a * 2.0) * 0.035 * max(0.0, v.z - 1.9);
	}
	v.x -= INSTANCE_CUSTOM.w;
	v.xz *= face;
	n.xz *= face;
	v.z += along * dist;
	VERTEX = v;
	NORMAL = n;
	tint = vec3(UV, UV2.x);
}

void fragment() {
	ALBEDO = pow(tint, vec3(2.2)) * (FRONT_FACING ? 1.0 : 0.6);
	ROUGHNESS = 1.0;
}
