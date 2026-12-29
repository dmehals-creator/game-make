// 영웅의 입체 얼굴: 초상에서 옮겨 온 그림. 빛은 몸(body.gdshader)과 같은 법으로 받되, 그림에 이미 그늘이 있으므로 조금 덜 어두워지게 한다
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, cull_disabled;

#include "res://src/render/sheen.gdshaderinc"

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tone : source_color = vec3(0.88, 0.82, 0.74);
uniform float flash = 0.0;

void fragment() {
	vec3 c = texture(tex, UV).rgb * tone;
	// 번쩍임은 몸(garb_pattern의 gp_flash)과 같은 만큼: 눈매와 수염이 남는다
	ALBEDO = mix(c, mix(vec3(1.0, 0.96, 0.88), c * 2.4, 0.5), flash * 0.55);
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	sh_mat = vec4(0.05, 0.20, 0.14, 0.0);
	sh_tan = vec3(0.0);
	EMISSION = mix(vec3(1.0, 0.95, 0.85) * 0.22, c * 1.5, 0.5) * flash * 0.6 + c * 0.10 + sh_rim(NORMAL, VIEW, up, c) * 0.5;
	ROUGHNESS = 0.8;
}
