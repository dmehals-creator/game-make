// 바깥 붓선의 셈(outline.gdshader의 영웅 · soldier.gdshader의 말): 몸을 바깥으로 조금 부풀린 자리.
// 굵기는 눌러 쓴 붓처럼 자리마다 다르고, 아래와 그늘 쪽이 굵다. 멀어도 least 점만큼은 남는다.
#define INK_LINE vec3(0.0080, 0.0068, 0.0074)

float ol_wave(vec3 p) {
	return sin(p.x * 31.0 + 1.7 * sin(p.y * 13.0)) * 0.5 + sin(p.y * 23.0 + p.z * 17.0 + 1.3) * 0.35 + sin(p.z * 47.0 + p.x * 11.0) * 0.15;
}

// v · q = 모델에서 본 자리와 법선, rest = 움직여도 바뀌지 않는 자리(붓의 눌림이 몸을 따라 어른거리지 않게)
vec4 ink_hull(vec3 v, vec3 q, vec3 rest, mat4 mv, mat4 view, mat4 proj, float high, float wide, float least, float most) {
	vec3 p = (mv * vec4(v, 1.0)).xyz;
	vec3 n = normalize((mv * vec4(q, 0.0)).xyz);
	float px = -p.z * 2.0 / max(abs(proj[1][1]) * high, 1.0);
	float press = 0.72 + 0.62 * ol_wave(rest);
	float under = 1.0 - 0.38 * dot(n, normalize((view * vec4(0.35, 1.0, 0.2, 0.0)).xyz));
	float w = clamp(wide * press * under, 0.0010, most);
	w = max(w, px * least * clamp(0.45 + 0.55 * press, 0.35, 1.2));
	return proj * vec4(p + n * w, 1.0);
}
