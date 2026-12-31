// 망토: 몸을 따라 끌려온 점(cape.gd의 pts, 줄 rows × 가닥 cols) 사이를 부드러운 곡면으로 잇고, 위에서 모은 천의 깊은 주름을 더한다.
// UV = (가닥 0~1: 오른쪽 → 왼쪽, 길이 0~1: 위 → 아래). 자리는 마디(node)의 원점에서 잰 값
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
#define BRUSH_ON          // 붓으로 칠하는 길을 함께 넣는다(sheen.gdshaderinc)

#include "res://src/render/garb_pattern.gdshaderinc"
#include "res://src/render/sheen.gdshaderinc"

uniform sampler2D crest : filter_linear_mipmap, hint_default_transparent;
uniform float crest_k = 0.0;
uniform vec3 pts[63];
uniform int cols = 7;
uniform int rows = 9;
uniform float len = 1.17;                 // 목두리에서 끝단까지(미터)
uniform float size = 1.0;                 // 몸의 크기
uniform float seed = 0.0;
uniform vec4 col : source_color = vec4(0.7, 0.15, 0.12, 1.0);
uniform vec4 line : source_color = vec4(0.66, 0.49, 0.22, 1.0);
uniform vec4 lining : source_color = vec4(0.16, 0.10, 0.09, 1.0);
uniform float flash = 0.0;
uniform float torn = 0.0;                 // 끝단이 해진 정도(0 = 말끔)

uniform sampler2D folds : filter_linear_mipmap_anisotropic, hint_default_black;      // 블렌더로 셈한 주름(tools/blender/bake_cape.py): RG 기울기 · B 높이 · A 그늘
uniform bool baked = false;
uniform sampler2D cape_ink : filter_linear_mipmap_anisotropic, hint_default_white;      // 붓선과 농담(tools/blender/brushwork.py)

varying vec3 v_nn;
varying vec3 v_tu;
varying vec3 v_tv;
varying float v_fold;
varying float v_half;

vec3 at(int c, int r) {
	return pts[clamp(r, 0, rows - 1) * cols + clamp(c, 0, cols - 1)];
}

vec4 cr(float t) {
	float t2 = t * t;
	float t3 = t2 * t;
	return vec4(-0.5 * t3 + t2 - 0.5 * t, 1.5 * t3 - 2.5 * t2 + 1.0, -1.5 * t3 + 2.0 * t2 + 0.5 * t, 0.5 * t3 - 0.5 * t2);
}

vec4 cd(float t) {
	float t2 = t * t;
	return vec4(-1.5 * t2 + 2.0 * t - 0.5, 4.5 * t2 - 5.0 * t, -4.5 * t2 + 4.0 * t + 0.5, 1.5 * t2 - t);
}

// 주름: 둥근 등과 좁은 골. 너비와 자리가 고르지 않다
float crease(float u, float v) {
	float w = u + 0.028 * sin(u * 11.0 + 1.3 + seed) + 0.012 * sin(u * 27.0 + seed * 2.0) + 0.010 * sin(v * 5.0 + u * 6.0 + TIME * 1.1);
	float big = 2.0 * pow(abs(sin(w * 3.14159265 * 7.0)), 0.80) - 1.0;
	float small = sin(w * 6.2831853 * 17.0 + v * 2.0);
	return big * mix(0.72, 1.0, sin(u * 17.0 + seed) * 0.5 + 0.5) + small * 0.12;
}

void vertex() {
	float fu = UV.x * float(cols - 1);
	float fv = UV.y * float(rows - 1);
	int c0 = min(int(fu), cols - 2);
	int r0 = min(int(fv), rows - 2);
	vec4 wu = cr(fu - float(c0));
	vec4 wv = cr(fv - float(r0));
	vec4 du = cd(fu - float(c0));
	vec4 dv = cd(fv - float(r0));
	vec3 p = vec3(0.0);
	vec3 tu = vec3(0.0);
	vec3 tv = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		for (int j = 0; j < 4; j++) {
			vec3 q = at(c0 + i - 1, r0 + j - 1);
			p += q * wu[i] * wv[j];
			tu += q * du[i] * wv[j];
			tv += q * wu[i] * dv[j];
		}
	}
	tu *= float(cols - 1);
	vec3 n = normalize(cross(tu, tv));
	float deep = mix(0.010, 0.036, smoothstep(0.0, 0.75, UV.y)) * size;
	float f = crease(UV.x, UV.y);
	float e = 0.004;
	float slope = (crease(UV.x + e, UV.y) - crease(UV.x - e, UV.y)) / (2.0 * e);
	v_fold = f;
	v_half = length(tu) * 0.5 / size;
	if (baked) {
		float hh = (textureLod(folds, UV, 1.0).b - 0.5) * 0.120;
		// 바람에 주름의 등이 천천히 오르내린다
		hh *= 1.0 + 0.14 * sin(TIME * 1.3 + UV.x * 9.0 - UV.y * 5.0 + seed);
		deep = 1.0;
		f = hh * size;
		slope = 0.0;
		v_fold = clamp(hh / 0.022, -1.0, 1.0);
		v_nn = (MODELVIEW_MATRIX * vec4(n, 0.0)).xyz;
		v_tu = (MODELVIEW_MATRIX * vec4(normalize(tu), 0.0)).xyz;
		v_tv = (MODELVIEW_MATRIX * vec4(normalize(tv), 0.0)).xyz;
	}
	VERTEX = p + n * deep * f;
	NORMAL = normalize(cross(tu + n * deep * slope, tv));
}

void fragment() {
	float frayed = 1.0;          // 해진 끝에서 잰 거리(미터) — 붓선이 이 가장자리를 따라간다
	if (torn > 0.0) {
		// 해진 끝단: 올이 풀려 들쭉날쭉하고, 몇 군데는 길게 찢어져 올라간다
		float up_by = len * (1.0 - UV.y);
		float wx = UV.x * 2.0 * 0.62;
		float rag = 0.052 * bp_noise(vec2(wx * 11.0 + seed * 7.0, 1.0)) + 0.030 * bp_noise(vec2(wx * 43.0 + seed, 5.0)) + 0.010 * bp_noise(vec2(wx * 170.0, 9.0)) - 0.022;
		float lane = UV.x * 5.0 + seed + 0.10 * bp_noise(vec2(up_by * 16.0, seed));
		float cell = floor(lane);
		float high = 0.10 + 0.20 * bp_noise(vec2(cell * 7.3, seed * 3.0));
		float gap = 0.17 * (1.0 - up_by / high) * (0.75 + 0.5 * bp_noise(vec2(up_by * 60.0, cell)));
		bool rip = up_by < high * torn && abs(lane - cell - 0.35 - 0.3 * bp_noise(vec2(cell, 2.0))) < gap;
		if (up_by < rag * torn || rip) { discard; }
		frayed = up_by - rag * torn;
		if (up_by < high * torn) { frayed = min(frayed, (abs(lane - cell - 0.35 - 0.3 * bp_noise(vec2(cell, 2.0))) - gap) / 5.0 * 2.0 * v_half); }
	}
	vec2 m = vec2((UV.x - 0.5) * 2.0 * v_half, UV.y * len);      // 미터
	float gold = 0.0;          // 금실인가
	vec4 fd = vec4(0.5, 0.5, 0.5, 1.0);
	vec3 c;
	if (baked) {
		fd = texture(folds, UV);
		vec2 g0 = (fd.rg - 0.5) * 3.0;
		vec3 nn = normalize(normalize(v_nn) - normalize(v_tu) * g0.x - normalize(v_tv) * g0.y);
		NORMAL = FRONT_FACING ? nn : -nn;
		c = col.rgb * mix(0.95, 1.05, bp_noise(vec2(UV.x * 9.0 + seed, m.y * 6.0)));
	} else {
		c = gp_cloth(col.rgb, vec2(UV.x * 1.4 + seed, m.y * 0.8));
	}
	c *= mix(0.52, 1.10, smoothstep(-0.95, 0.25, v_fold));
	c *= mix(0.62, 1.0, smoothstep(0.0, 0.16, UV.y));             // 목두리 밑의 그늘
	// 끝단: 짙은 띠에 구름무늬와 금실 두 줄. 옆 가장자리에도 가는 선
	float low = len - m.y;
	float side = min(UV.x, 1.0 - UV.x) * 2.0 * v_half;
	float hem = min(low, side + 0.062);
	vec3 band = col.rgb * 0.30;
	float cell = 0.118;
	vec2 g = vec2(mod(m.x + 0.5 * cell, cell) - 0.5 * cell, low - 0.056);
	float curl = gp_curl(g, 0.036, mod(floor((m.x + 0.5 * cell) / cell), 2.0) > 0.5 ? 1.0 : -1.0) * (1.0 - gp_fade(m * 40.0, 0.5, 1.1));
	band = mix(band, line.rgb * 0.62, curl * step(low, 0.100));
	c = mix(c, band * mix(0.75, 1.1, smoothstep(-0.9, 0.3, v_fold)), step(hem, 0.108));
	vec3 dye = mix(col.rgb, mix(col.rgb * 0.42, line.rgb, curl * step(low, 0.100)), step(hem, 0.108));          // 붓으로 칠할 때의 물감
	// 등에 수놓은 성(姓) 한 글자와 두 겹 고리
	if (crest_k > 0.0) {
		vec2 g2 = vec2(-m.x, m.y - 0.430);
		vec2 q = g2 / 0.270 + 0.5;
		float gl = 0.0;
		if (q.x > 0.0 && q.x < 1.0 && q.y > 0.0 && q.y < 1.0) { gl = texture(crest, q).a; }
		float rr = length(g2);
		float loop = max(1.0 - smoothstep(0.0040, 0.0062, abs(rr - 0.160)), 1.0 - smoothstep(0.0020, 0.0036, abs(rr - 0.173)));
		// 고리 사이를 잇는 구름 네 송이
		vec2 a4 = abs(vec2(g2.x + g2.y, g2.x - g2.y)) * 0.70711;
		loop = max(loop, max(gp_curl(vec2(a4.x - 0.201, a4.y), 0.025, 1.0), gp_curl(vec2(a4.y - 0.201, a4.x), 0.025, -1.0)) * 0.8);
		float stitch = 0.80 + 0.20 * step(0.5, fract((m.x + m.y) * 210.0));
		float k2 = max(gl, loop) * crest_k * smoothstep(1.02, 0.80, abs(UV.x - 0.5) * 2.0);
		c = mix(c, line.rgb * stitch * mix(0.50, 1.12, smoothstep(-0.95, 0.25, v_fold)), k2 * 0.92);
		gold = max(gold, k2);
		dye = mix(dye, line.rgb, k2);
	}
	float thread = max(1.0 - smoothstep(0.0030, 0.0050, abs(hem - 0.108)), 1.0 - smoothstep(0.0024, 0.0040, abs(hem - 0.012)));
	c = mix(c, line.rgb, thread * 0.9);
	dye = mix(dye, line.rgb, thread);
	gold = max(gold, thread);
	if (!FRONT_FACING) {
		gold = 0.0;
		c = lining.rgb * mix(0.55, 1.05, smoothstep(-0.9, 0.6, -v_fold));
	}
	if (baked) {
		float dust = smoothstep(0.34, 0.0, low) * smoothstep(0.30, 0.75, bp_noise(m * vec2(14.0, 8.0) + seed) * 0.7 + 0.3 * smoothstep(0.2, 0.0, low));
		c = mix(c, vec3(0.22, 0.140, 0.080), dust * (FRONT_FACING ? 0.45 : 0.15));
		gold *= 1.0 - dust * 0.6;
		c *= mix(0.45, 1.0, fd.a);
	}
	if (brushed > 0.5) {
		// 수묵담채(brush.gdshaderinc): 주름의 골은 굵은 먹, 등은 마른 붓. 자락 끝은 붓이 말라 종이가 비친다
		vec4 k = texture(cape_ink, UV);
		float px = sh_px(VERTEX, PROJECTION_MATRIX[1][1], VIEWPORT_SIZE.y);
		float push = 0.55 + 0.95 * bp_noise(vec2(m.x * 9.0 + seed, m.y * 9.0));
		float rim = min(min(side, low), frayed) - 0.0034 * push;
		float over = (abs(dot(normalize(NORMAL), VIEW)) - 0.13) * 0.035;          // 천이 돌아 넘어가는 자리
		float dry = smoothstep(0.42, 0.02, low) * smoothstep(0.52, 0.80, bp_noise(vec2(m.x * 150.0 + seed, m.y * 5.0)) * 0.62 + bp_noise(vec2(m.x * 46.0, m.y * 3.0 + seed)) * 0.38);
		vec4 pg = vec4(FRONT_FACING ? dye : lining.rgb, k.b * 2.0 * mix(1.18, 0.94, fd.a) * mix(1.35, 1.0, smoothstep(0.0, 0.16, UV.y)));
		vec4 ln = vec4(min((k.r - 0.5) * 2.0 * BW_RM, min(rim, over)), (k.g - 0.5) * 2.0 * BW_RF, max(k.a, dry * 0.72) * (FRONT_FACING ? 1.0 : 0.3), bp_noise(m * vec2(30.0, 9.0) + seed));
		bw_pig = pg;
		bw_line = ln;
		bw_px = vec2(px, 0.0);
		sh_mat = vec4(0.0);
		sh_tan = vec3(0.0);
		vec3 fc = bw_flat(pg, ln, px);
		AO = 0.62;
		AO_LIGHT_AFFECT = 0.0;
		ALBEDO = gp_flash(fc, flash * 0.8);
		EMISSION = gp_glow(fc, flash * 0.7);
		ROUGHNESS = BW_MARK;
	} else {
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	sh_mat = mix(vec4(0.16, 0.30, 0.52, 0.30), vec4(1.10, 0.58, 0.20, 0.0), gold);          // 도톰한 비단: 비껴 보면 윤기, 해를 등지면 빛이 스민다
	sh_tan = vec3(0.0);
	AO = sh_dome(NORMAL, up) * fd.a;
	AO_LIGHT_AFFECT = 0.0;
	ALBEDO = gp_flash(c, flash * 0.8);
	EMISSION = gp_glow(c, flash * 0.7) + sh_rim(NORMAL, VIEW, up, c);
	ROUGHNESS = 0.8;
	}
}
