// 바깥 붓선(12/31, M4-10): 몸을 바깥으로 조금 부풀려 뒷면만 먹으로 칠한다. 굵기는 눌러 쓴 붓처럼 자리마다 다르고, 아래와 그늘 쪽이 굵다.
// 겉면(옷자락 · 소매 · 갑옷)마다 따로 부풀므로 몸 안에서 겹친 자리에도 선이 선다.
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;

uniform float wide_m = 0.0052;          // 코앞에서의 굵기(미터)
uniform float least_px = 1.15;          // 멀어도 이만큼은(점)
uniform vec4 ink : source_color = vec4(0.085, 0.078, 0.082, 1.0);
uniform bool resting = true;            // CUSTOM0에 쉬는 자세의 자리가 있는가

#include "res://src/render/ink_hull.gdshaderinc"

void vertex() {
	vec3 q = NORMAL;
	if (resting) {
		// CUSTOM1: 모난 모서리를 둥글린 법선(접선 틀의 값 — tools/blender/pack_body.gd)
		vec3 t = normalize(TANGENT - NORMAL * dot(NORMAL, TANGENT));
		q = t * CUSTOM1.x + cross(NORMAL, t) * CUSTOM1.y + NORMAL * CUSTOM1.z;
	}
	POSITION = ink_hull(VERTEX, q, resting ? CUSTOM0.xyz : VERTEX, MODELVIEW_MATRIX, VIEW_MATRIX, PROJECTION_MATRIX, VIEWPORT_SIZE.y, wide_m, least_px, 0.0105);
	if (IN_SHADOW_PASS || PROJECTION_MATRIX[3][3] > 0.5) { POSITION = vec4(2.0, 2.0, 2.0, 1.0); }          // 그림자를 그릴 때는 접는다(해에서 멀어 굵기가 수십 미터로 부풀면 들판이 통째로 그늘진다)
	if (resting && CUSTOM0.w > 3.84 && CUSTOM0.w < 3.90) { POSITION = vec4(2.0, 2.0, 2.0, 1.0); }          // 귀는 그림에 제 선이 있다(wardrobe.gd의 _ear_leaf)
}

void fragment() {
	ALBEDO = ink.rgb;
	ROUGHNESS = 0.765;
}
