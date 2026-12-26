// 늘어진 옷자락(긴 치마 · 넓은 소매): 뼈를 그대로 따르면 다리가 천을 뚫고 나오므로 점마다 자리를 다시 정한다. 값은 drape.gd가 장마다 넘긴다.
// 치마의 둘레 = 두 다리와 제 품을 함께 두른 볼록한 줄. 밑단은 몸이 옮겨 가고 도는 것을 늦게 따라온다.

const int DIRS = 24;

uniform bool draped = false;
uniform vec3 cut[9];            // 치마의 본: 높이 · 옆 반지름 · 앞뒤 반지름(위에서 아래로)
uniform mat4 hang;              // 늘어지는 틀: x 옆 · y 아래 · z 앞, 원점은 허리 가운데
uniform vec4 leg[8];            // 두 다리의 엉덩이 · 무릎 · 발목 · 발등: 틀 안의 자리와 굵기
uniform vec4 swing;             // 밑단이 밀린 만큼(옆 · 앞) · 비틀림 · 퍼짐
uniform vec4 arm[4];            // 팔마다 팔꿈치의 자리와 소매를 돌릴 각 · 아래팔의 방향

vec2 dr_cut(float y) {
	vec2 r = cut[8].yz;
	for (int i = 0; i < 8; i++) {
		if (y >= cut[i + 1].x) {
			r = mix(cut[i + 1].yz, cut[i].yz, clamp((y - cut[i + 1].x) / (cut[i].x - cut[i + 1].x), 0.0, 1.0));
			break;
		}
	}
	return r;
}

vec2 dr_turn(vec2 u, float a) {
	return vec2(u.x * cos(a) - u.y * sin(a), u.x * sin(a) + u.y * cos(a));
}

// 깊이 d에서 치마를 미는 다리의 둥근 단면(xy 자리, z 굵기). 위아래로 멀면 덜 민다.
// 관절 여덟과, 마디마다 그 깊이를 지나는 곳 넷 — 눕혀 든 정강이도 끝까지 감싼다
vec3 dr_joint(vec4 j, float d) {
	return vec3(j.x, j.z, j.w) * (1.0 - smoothstep(j.w * 0.8, j.w + 0.30, abs(d - j.y)));
}

vec3 dr_limb(vec4 a, vec4 b, float d) {
	float span = b.y - a.y;
	return dr_joint(mix(a, b, clamp((d - a.y) / (abs(span) < 0.02 ? 0.02 : span), 0.0, 1.0)), d);
}

// 기운 마디를 수평으로 자른 단면은 기운 쪽으로 길쭉하다: 그 기울기
vec2 dr_lean(vec4 a, vec4 b) {
	vec2 s = (b.xz - a.xz) / max(0.02, abs(b.y - a.y));
	return s * min(1.0, 2.2 / max(0.001, length(s)));
}

// 방향 u, 높이 y의 자리(뼈대 기준). extra = 주름과 겹의 두께
vec3 dr_skirt(vec2 u, float y, float extra) {
	float d = cut[0].x - y;
	float k = clamp(d / (cut[0].x - cut[8].x), 0.0, 1.1);
	vec2 r = dr_cut(y) * (1.0 + swing.w * k * k);
	vec2 v = dr_turn(u, swing.z * k * sqrt(k));
	vec3 c[12];
	for (int i = 0; i < 8; i++) {
		c[i] = dr_joint(leg[i], d);
	}
	vec2 tilt[4];
	for (int i = 0; i < 4; i++) {
		int a = i < 2 ? i : i + 2;
		c[8 + i] = dr_limb(leg[a], leg[a + 1], d);
		tilt[i] = dr_lean(leg[a], leg[a + 1]);
	}
	float sum = 0.0;
	for (int i = 0; i < DIRS; i++) {
		float t = 6.2831853 * float(i) / float(DIRS);
		vec2 w = vec2(sin(t), cos(t));
		float f = dot(v, w);
		if (f > 0.18) {
			float h = length(w * r);
			for (int k2 = 0; k2 < 8; k2++) {
				h = max(h, dot(c[k2].xy, w) + c[k2].z);
			}
			for (int k2 = 0; k2 < 4; k2++) {
				float s = dot(tilt[k2], w);
				h = max(h, dot(c[8 + k2].xy, w) + c[8 + k2].z * sqrt(1.0 + s * s));
			}
			sum += exp(-95.0 * h / f);
		}
	}
	float rho = 0.009 - log(max(sum, 1e-30)) / 95.0;
	// 다리에 당겨진 곳은 주름이 펴진다
	extra *= extra < 0.0 ? mix(1.0, 0.50, smoothstep(0.0, 0.05, rho - 1.0 / length(v / r))) : 1.0;
	vec2 q = v * (rho + extra) + swing.xy * k * k;
	vec3 p = (hang * vec4(q.x, d * (1.0 - 0.20 * swing.w * k), q.y, 1.0)).xyz;
	// 땅에 닿은 자락은 밖으로 눕는다(안쪽 겹일수록 낮게)
	float floor_y = clamp(0.030 + extra * 0.55, 0.006, 0.040);
	float low = max(0.0, floor_y - p.y);
	p.xz += (hang[0].xz * v.x + hang[2].xz * v.y) * low * 0.6;
	p.y = max(p.y, floor_y);
	return p;
}

void dr_place(vec3 rest, float mark, inout vec3 at, inout vec3 n) {
	if (mark > 0.20 && mark < 0.30) {
		float r0 = max(0.001, length(rest.xz));
		vec2 u = rest.xz / r0;
		vec2 c = dr_cut(rest.y);
		float extra = r0 - 1.0 / length(u / c);
		vec3 p = dr_skirt(u, rest.y, extra);
		vec3 pa = dr_skirt(dr_turn(u, 0.06), rest.y, extra) - p;
		vec3 pd = dr_skirt(u, rest.y - 0.025, extra) - p;
		vec3 nn = normalize(cross(pd, pa));
		vec3 outw = hang[0].xyz * u.x + hang[2].xyz * u.y;
		nn *= dot(nn, outw) < 0.0 ? -1.0 : 1.0;
		// 주름이 기운 만큼은 쉬는 자세의 법선에서 가져온다
		float side = dot(n, hang[2].xyz * u.x - hang[0].xyz * u.y);
		nn = normalize(nn * sqrt(max(0.05, 1.0 - side * side)) + normalize(pa) * side);
		float k = smoothstep(0.02, 0.16, cut[0].x - rest.y);
		at = mix(at, p, k);
		n = normalize(mix(n, nn, k));
	} else if (mark > 0.10 && mark < 0.15) {
		int i = rest.x > 0.0 ? 0 : 2;
		float a = arm[i].w * smoothstep(0.38, 0.54, abs(rest.x));
		vec3 x = arm[i + 1].xyz;
		vec3 q = at - arm[i].xyz;
		float cs = cos(a);
		float sn = sin(a);
		at = arm[i].xyz + q * cs + cross(x, q) * sn + x * dot(x, q) * (1.0 - cs);
		n = n * cs + cross(x, n) * sn + x * dot(x, n) * (1.0 - cs);
	}
}
