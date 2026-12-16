// 병사(MultiMesh): 팔다리 동작을 셰이더에서 만든다.
// 메시 CUSTOM0 = (관절 xyz, 부위 번호) — 0 몸통, 1 왼다리, 2 오른다리, 3 왼팔, 4 오른팔(무기 포함)
// 메시 COLOR = (기본색 rgb, a = 편 색으로 바꿀 정도)
// 인스턴스 INSTANCE_CUSTOM = (동작, 동작 시간 0~1, 무작위, 편 + 번쩍임 0~0.99)
// 동작: 0 서기, 1 걷기, 2 공격, 3 맞음, 4 쓰러짐, 5 패주, 6 날아감
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

uniform vec4 han_col : source_color = vec4(0.70, 0.16, 0.12, 1.0);
uniform vec4 zhao_col : source_color = vec4(0.93, 0.91, 0.86, 1.0);
uniform vec4 flash_col : source_color = vec4(1.0, 0.96, 0.88, 1.0);

varying vec3 v_col;
varying float v_flash;

mat3 rot_x(float a) {
	float c = cos(a);
	float s = sin(a);
	return mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, c, s), vec3(0.0, -s, c));
}

mat3 rot_z(float a) {
	float c = cos(a);
	float s = sin(a);
	return mat3(vec3(c, s, 0.0), vec3(-s, c, 0.0), vec3(0.0, 0.0, 1.0));
}

void vertex() {
	float part = CUSTOM0.w;
	vec3 piv = CUSTOM0.xyz;
	float anim = INSTANCE_CUSTOM.x;
	float t = INSTANCE_CUSTOM.y;
	float rnd = INSTANCE_CUSTOM.z;
	float team = floor(INSTANCE_CUSTOM.w + 0.001);
	v_flash = fract(INSTANCE_CUSTOM.w + 0.001);
	float limb = 0.0;
	float side = 0.0;
	float pitch = 0.0;
	float roll = 0.0;
	float bob = 0.0;
	float ph = t * 6.2831853;
	if (anim < 0.5) {
		bob = sin(TIME * 2.2 + rnd * 6.28) * 0.012;
		if (part > 3.5) { limb = -0.35; }
		if (part > 2.5 && part < 3.5) { limb = -0.2; }
	} else if (anim < 1.5) {
		float s = sin(ph);
		if (part > 0.5 && part < 1.5) { limb = -s * 0.65; }
		if (part > 1.5 && part < 2.5) { limb = s * 0.65; }
		if (part > 2.5 && part < 3.5) { limb = s * 0.45 - 0.15; }
		if (part > 3.5) { limb = -0.4 - s * 0.08; }
		bob = abs(cos(ph)) * 0.06;
		pitch = 0.08;
	} else if (anim < 2.5) {
		float wind = smoothstep(0.0, 0.55, t) * (1.0 - smoothstep(0.55, 0.66, t));
		float strike = smoothstep(0.55, 0.66, t) * (1.0 - smoothstep(0.78, 1.0, t));
		if (part > 3.5) { limb = -0.3 + wind * 0.75 - strike * 0.95; }
		if (part > 2.5 && part < 3.5) { limb = -0.25 - strike * 0.35; }
		if (part > 0.5 && part < 1.5) { limb = -strike * 0.4; }
		if (part > 1.5 && part < 2.5) { limb = strike * 0.15; }
		pitch = -wind * 0.12 + strike * 0.3;
	} else if (anim < 3.5) {
		float k = sin(clamp(t, 0.0, 1.0) * 3.14159);
		pitch = -k * 0.4;
		if (part > 2.5) { limb = k * 0.7; }
	} else if (anim < 4.5) {
		float k = smoothstep(0.0, 1.0, t);
		pitch = -k * 1.5;
		if (part > 2.5 && part < 3.5) { side = -k * 0.9; }
		if (part > 3.5) { side = k * 0.9; }
		if (part > 0.5 && part < 1.5) { limb = k * 0.3; }
		bob = -k * 0.08;
	} else if (anim < 5.5) {
		float s = sin(ph);
		if (part > 0.5 && part < 1.5) { limb = -s * 0.95; }
		if (part > 1.5 && part < 2.5) { limb = s * 0.95; }
		if (part > 2.5 && part < 3.5) { limb = -2.2 + s * 0.35; }
		if (part > 3.5) { limb = -2.0 - s * 0.35; }
		pitch = 0.22;
		bob = abs(cos(ph)) * 0.08;
	} else {
		pitch = -t * 7.0;
		roll = t * 2.0 * (rnd - 0.5);
		if (part > 0.5) { limb = sin(t * 20.0 + part) * 0.8; }
	}
	vec3 v = VERTEX;
	vec3 n = NORMAL;
	if (part > 0.5) {
		mat3 r = rot_x(limb) * rot_z(side);
		v = r * (v - piv) + piv;
		n = r * n;
	}
	// 몸 전체를 발목(엉덩이 높이) 기준으로 기울인다
	vec3 base = vec3(0.0, anim > 5.5 ? 0.9 : 0.0, 0.0);
	mat3 rb = rot_x(pitch) * rot_z(roll);
	v = rb * (v - base) + base;
	n = rb * n;
	v.y += bob;
	VERTEX = v;
	NORMAL = n;
	vec3 tc = team < 0.5 ? han_col.rgb : zhao_col.rgb;
	v_col = mix(COLOR.rgb, tc, COLOR.a);
}

void fragment() {
	ALBEDO = mix(v_col, flash_col.rgb, v_flash);
	ROUGHNESS = 1.0;
}
