// 무늬마다의 도드라짐과 재질(번호는 garb_pattern.gdshaderinc와 같다). 높이는 미터. sheen.gdshaderinc의 빛이 이것을 읽는다
// mat = 재질(SH_…) · tilt = 조각마다 조금씩 다른 기울기(움직일 때 쇳조각이 하나씩 번쩍인다)
#include "res://src/render/garb_pattern.gdshaderinc"
#include "res://src/render/sheen.gdshaderinc"

vec2 rl_tilt(vec2 id, float k) {
	return (vec2(bp_hash(id + 3.7), bp_hash(id * 1.7 + 9.1)) - 0.5) * k;
}

float gp_height(int id, vec3 base, vec2 s, vec3 p, out vec4 mat, out vec2 tilt) {
	tilt = vec2(0.0);
	mat = SH_CLOTH;
	if (id == 23 || id == 31) {
		// 쇳조각: 가운데가 볼록하고 아래 끝이 들린다
		vec2 f = fract(s);
		float x = (f.x - 0.5) * 2.0;
		float gx = min(f.x, 1.0 - f.x);
		float body = smoothstep(0.02, 0.12, gx) * smoothstep(0.0, 0.09, f.y) * (1.0 - smoothstep(0.93, 1.0, f.y));
		tilt = rl_tilt(floor(s), 0.20);
		mat = SH_LACQUER * vec4(body * mix(0.7, 1.25, bp_hash(floor(s))), 1.0, 1.0, 0.0);
		return body * (0.0036 * (1.0 - x * x) + 0.0075 * f.y);
	}
	if (id == 24) {
		float row = floor(s.y);
		float fy = s.y - row;
		float dx = fract(s.x + 0.5 * mod(row, 2.0)) - 0.5;
		float d = 0.42 + 0.52 * sqrt(max(0.0, 1.0 - 4.0 * dx * dx)) - fy;
		vec2 cell = vec2(floor(s.x + 0.5 * mod(row, 2.0)), row);
		float t = fy;
		if (d < 0.0) {
			cell = vec2(floor(s.x + 0.5 * mod(row + 1.0, 2.0)), row + 1.0);
			t = fy - 1.0;
			dx = fract(s.x + 0.5 * mod(row + 1.0, 2.0)) - 0.5;
		}
		float rim = smoothstep(0.0, 0.07, abs(d));
		tilt = rl_tilt(cell, 0.18);
		mat = SH_LACQUER * vec4(rim * mix(0.7, 1.25, bp_hash(cell)), 1.0, 1.0, 0.0);
		return rim * (0.0075 * (t + 1.0) + 0.0030 * (1.0 - 4.0 * dx * dx));
	}
	if (id == 25) {
		float t = abs(fract(s.x + s.y * 0.6) - 0.5) * 2.0;
		mat = vec4(0.42, 0.42, 0.35, 0.0);
		return 0.0022 * t;
	}
	if (id == 27 || id == 35) {
		mat = SH_LEATHER;
		return 0.0010 * bp_noise(s * vec2(26.0, 40.0));
	}
	if (id == 28) {
		mat = vec4(0.30, 0.45, 0.10, 0.0);          // 옻칠한 자루
		return 0.0;
	}
	if (id == 32) {
		mat = SH_HAIR;
		return 0.0011 * bp_noise(vec2(s.x * 190.0, s.y * 16.0));
	}
	if (id == 34) {
		mat = SH_STEEL;
		return 0.0;
	}
	if (id == 38) {
		vec2 g = s * vec2(34.0, 22.0);
		vec2 d = abs(fract(g) - 0.5);
		mat = SH_SILK;
		return 0.0008 * (1.0 - smoothstep(0.03, 0.08, abs(d.x + d.y - 0.36)));
	}
	if (id == 39) {
		mat = SH_GILT;
		return 0.0;
	}
	if (id == 40 || id == 37) {
		mat = vec4(0.10, 0.22, 0.34, 0.0);
		return 0.0026 * bp_noise(vec2(s.x * 24.0, s.y * 1.5));
	}
	if (id == 20 || id == 21 || id == 22 || id == 33) {
		return 0.0055 * (bp_noise(vec2(s.x * 17.0, s.y * 3.1)) * 0.65 + bp_noise(vec2(s.x * 43.0 + 7.0, s.y * 6.5)) * 0.35);
	}
	if (id == 30) {
		float k = fract(s.y * 25.0 + s.x * 1.6);
		return 0.0020 * smoothstep(0.03, 0.40, k) * (1.0 - smoothstep(0.90, 1.0, k));
	}
	return 0.0;
}
