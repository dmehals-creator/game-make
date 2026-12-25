// 책사가 든 명령 깃발: 바람에 나부끼는 비단에 성씨 한 글자. 화면 바로 앞에 오면 옅게 걷는다
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

uniform vec4 col : source_color = vec4(0.7, 0.13, 0.1, 1.0);
uniform sampler2D glyph : source_color, filter_linear_mipmap;
varying float fold;

void vertex() {
	float w = UV.x;
	float a = TIME * 5.2 - w * 5.5;
	float b = TIME * 3.1 - w * 9.0 + VERTEX.y * 2.0;
	VERTEX.z += (sin(a) * 0.075 + sin(b) * 0.03) * smoothstep(0.0, 0.5, w);
	VERTEX.y -= w * w * 0.05 + sin(a * 0.7) * 0.02 * w;
	fold = cos(a) * smoothstep(0.0, 0.4, w);
	NORMAL = normalize(vec3(-fold * 0.42, 0.0, 1.0));
}

void fragment() {
	float near = -VERTEX.z;
	if (!IN_SHADOW_PASS && near < 3.6) {
		float n = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
		if (n >= smoothstep(2.4, 3.6, near)) { discard; }
	}
	// 끝은 제비 꼬리로 갈라진다
	float tail = 1.0 - abs(UV.y - 0.5) * 2.0;
	if (UV.x > 1.0 - tail * 0.13) { discard; }
	vec3 c = col.rgb * mix(0.74, 1.08, smoothstep(-0.9, 0.8, fold));
	float rim = min(min(UV.y, 1.0 - UV.y) * 0.74, (1.0 - tail * 0.13 - UV.x) * 1.02);
	c = mix(vec3(0.74, 0.55, 0.22), c, smoothstep(0.022, 0.030, rim));
	c = mix(c, col.rgb * 0.5, (1.0 - smoothstep(0.0, 0.03, UV.x)));
	// 글자: 뒤에서도 바로 읽히게 앞뒤를 맞춘다
	vec2 g = vec2((UV.x - 0.46) * 1.02 / 0.62 + 0.5, (UV.y - 0.5) * 0.74 / 0.62 + 0.5);
	if (!FRONT_FACING) { g.x = 1.0 - g.x; }
	if (g.x > 0.0 && g.x < 1.0 && g.y > 0.0 && g.y < 1.0) {
		c = mix(c, vec3(0.93, 0.89, 0.78), texture(glyph, g).a);
	}
	ALBEDO = c;
	ROUGHNESS = 0.25;
}
