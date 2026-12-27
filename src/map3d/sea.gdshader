// 바다와 호수: 옛 지도처럼 뭍을 따라 도는 물결 줄과, 먼바다의 비늘 물결. 지도 끝에서는 종이로 사라진다
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

global uniform float map_snow;
#include "sea.gdshaderinc"
uniform vec4 back = vec4(0.925, 0.882, 0.785, 1.0);

varying vec3 wp;

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = wp.xz;
	float px = max(fwidth(p.x), fwidth(p.y));
	vec3 col = sea_color(p, sea_in(p), px, TIME, map_snow);
	vec2 e = min(UV, 1.0 - UV) * board / 116.0;
	float edge = smoothstep(0.012, 0.085, min(e.x, e.y) + (s_noise(p * 0.05 + 3.0) - 0.5) * 0.07 + (s_noise(p * 0.21) - 0.5) * 0.03);
	ALBEDO = pow(clamp(col, 0.0, 1.0), vec3(2.2)) * edge;
	EMISSION = pow(back.rgb, vec3(2.2)) * (1.0 - edge);
	ROUGHNESS = 1.0;
}
