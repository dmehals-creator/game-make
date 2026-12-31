// 비단 띠 · 묶어 내린 머리(ribbon.gd): 점 열둘을 부드럽게 이은 줄을 따라 천이나 머리채를 두른다. UV = (너비 또는 둘레, 길이)
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
#define BRUSH_ON          // 붓으로 칠하는 길을 함께 넣는다(sheen.gdshaderinc)

#include "res://src/render/garb_pattern.gdshaderinc"
#include "res://src/render/sheen.gdshaderinc"

uniform vec4 col : source_color = vec4(0.8, 0.75, 0.6, 1.0);
uniform vec3 pt[12];
uniform vec3 side[12];
uniform int count = 12;
uniform float width = 0.12;
uniform float taper = 0.55;
uniform float len_m = 1.2;
uniform bool hair = false;
uniform vec4 tie : source_color = vec4(0.0, 0.0, 0.0, 1.0);      // 머리채를 한 번 더 묶은 끈
uniform float flash = 0.0;

varying vec2 v_s;

void vertex() {
	float k = clamp(UV.y, 0.0, 1.0) * float(count - 1);
	int i = min(int(k), count - 2);
	float f = k - float(i);
	vec3 a = pt[max(0, i - 1)];
	vec3 b = pt[i];
	vec3 c = pt[i + 1];
	vec3 d = pt[min(count - 1, i + 2)];
	vec3 p = 0.5 * (2.0 * b + (c - a) * f + (2.0 * a - 5.0 * b + 4.0 * c - d) * f * f + (3.0 * b - a - 3.0 * c + d) * f * f * f);
	vec3 t = normalize(0.5 * ((c - a) + 2.0 * (2.0 * a - 5.0 * b + 4.0 * c - d) * f + 3.0 * (3.0 * b - a - 3.0 * c + d) * f * f) + vec3(0.0, -1e-5, 0.0));
	vec3 s = mix(side[i], side[i + 1], f);
	s = normalize(s - t * dot(s, t));
	vec3 n = normalize(cross(t, s));
	if (hair) {
		// 묶은 자리에서 불룩해졌다가 끝에서 모인다
		float knot = smoothstep(0.075, 0.025, abs(UV.y - 0.64));
		float r = width * (0.58 + 0.56 * sin(3.14159 * min(1.0, 0.10 + UV.y * 0.95))) * (1.0 - smoothstep(0.82, 1.0, UV.y) * 0.92) * (1.0 - 0.42 * knot);
		float an = UV.x * 6.2831853;
		vec3 o = s * cos(an) + n * sin(an) * 0.80;
		VERTEX = p + o * r;
		NORMAL = normalize(s * cos(an) * 0.80 + n * sin(an));
	} else {
		float w = width * mix(1.0, taper, UV.y) * 0.5;
		float x = UV.x * 2.0 - 1.0;
		// 비단은 가운데가 살짝 접힌다
		float dent = 0.20 * w * cos(x * 4.4 + UV.y * 7.0);
		VERTEX = p + s * x * w + n * dent;
		NORMAL = normalize(n + s * sin(x * 4.4 + UV.y * 7.0) * 0.55);
	}
	v_s = vec2(UV.x * (hair ? 0.18 : width), UV.y * len_m);
}

void fragment() {
	vec3 c = col.rgb;
	if (hair) {
		c = gp_fill(32, c, v_s, vec3(0.0), NORMAL, c, c, c);
		c = mix(c, tie.rgb * mix(0.6, 1.1, bp_noise(v_s * 300.0)), step(abs(UV.y - 0.64), 0.028));
	} else {
		float e = min(UV.x, 1.0 - UV.x) * width;
		c = mix(c * mix(0.78, 1.06, bp_noise(vec2(v_s.x * 40.0, v_s.y * 3.0))), gp_silk(c, v_s), 0.35) * mix(0.72, 1.0, smoothstep(0.004, 0.007, e));
		NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	}
	if (brushed > 0.5) {
		float px = sh_px(VERTEX, PROJECTION_MATRIX[1][1], VIEWPORT_SIZE.y);
		float hair_k = hair && abs(UV.y - 0.64) > 0.028 ? 1.0 : 0.0;
		float s1 = bp_noise(vec2(v_s.x * mix(120.0, 620.0, hair_k), v_s.y * 6.0));
		float s2 = bp_noise(vec2(v_s.x * mix(40.0, 130.0, hair_k), v_s.y * 3.0 + 5.0));
		float e = hair ? 1.0 : min(UV.x, 1.0 - UV.x) * width * mix(1.0, taper, UV.y);
		vec4 pg = vec4(hair_k > 0.5 ? col.rgb * 0.55 : (hair ? tie.rgb : col.rgb), 0.72 + 0.55 * s2);
		vec4 ln = vec4(min(e - 0.0016 * (0.5 + s2), (abs(dot(normalize(NORMAL), VIEW)) - 0.16) * 0.012), 1.0, smoothstep(0.62, 0.92, s1) * mix(0.55, 0.26, hair_k), s2);
		bw_pig = pg;
		bw_line = ln;
		bw_px = vec2(px, 0.0);
		sh_mat = vec4(0.0);
		sh_tan = vec3(0.0);
		vec3 fc = bw_flat(pg, ln, px);
		AO = 0.62;
		AO_LIGHT_AFFECT = 0.0;
		ALBEDO = gp_flash(fc, flash);
		EMISSION = gp_glow(fc, flash);
		ROUGHNESS = BW_MARK;
	} else {
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	sh_mat = vec4(0.22, 0.34, 0.45, 0.22);
	sh_tan = vec3(0.0);
	ALBEDO = gp_flash(c, flash);
	EMISSION = gp_glow(c, flash) + sh_rim(NORMAL, VIEW, up, c);
	ROUGHNESS = 0.8;
	}
}
