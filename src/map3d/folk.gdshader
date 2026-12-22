// 사람·달구지: 길을 오가거나(걷기) 제자리에서 일하는 모습을 자리표만으로 움직인다(CPU를 쓰지 않음).
// INSTANCE_CUSTOM = (오가는 거리(m), 빠르기, 어긋남 0~1, 일하기 0 / 걷기 1 / 조련 2)
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

global uniform float map_snow;
varying vec3 tint;

void vertex() {
	float dist = INSTANCE_CUSTOM.x;
	float spd = INSTANCE_CUSTOM.y;
	float ph = INSTANCE_CUSTOM.z;
	float kind = INSTANCE_CUSTOM.w;
	float t = TIME * spd + ph * 40.0;
	if (kind > 1.5) {
		// 조련: 다 함께 창을 내지른다
		float k = pow(max(0.0, sin(TIME * 2.6 + ph * 0.6)), 4.0);
		VERTEX.z += k * 0.45 * step(0.5, VERTEX.y);
		VERTEX.y += abs(sin(TIME * 2.6)) * 0.04;
	} else if (kind > 0.5) {
		// 앞뒤로 오간다: 끝에서 돌아선다
		float u = fract(t / max(dist * 2.0, 0.1));
		float along = u < 0.5 ? u * 2.0 : 2.0 - u * 2.0;
		float face = u < 0.5 ? 1.0 : -1.0;
		VERTEX.xz *= face;
		VERTEX.z += (along - 0.5) * dist;
		VERTEX.y += abs(sin(t * 5.0)) * 0.07;
		VERTEX.x += sin(t * 5.0) * 0.03 * VERTEX.y;
	} else {
		// 일하기: 허리를 굽혔다 편다
		float b = 0.5 + 0.5 * sin(TIME * 1.7 + ph * 40.0);
		VERTEX.z += VERTEX.y * VERTEX.y * 0.22 * b;
		VERTEX.y *= 1.0 - 0.10 * b;
	}
	tint = mix(vec3(UV, UV2.x), COLOR.rgb, UV2.y);
}

void fragment() {
	ALBEDO = pow(tint, vec3(2.2));
	ROUGHNESS = 1.0;
}
