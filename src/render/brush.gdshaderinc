// 붓과 물감(12/31, M4-10 — 운영자: "플라스틱 인형 같은 느낌을 없애고 초상의 수묵담채처럼"). 유방 · 항우 · 한신부터.
// - 물감은 종이 위에 겹쳐 앉는다: 농담 0 = 빈 종이, 1 = 한 번 칠한 제 빛깔, 2 = 두 번 겹친 짙은 빛. 번쩍임이 없고, 밝은 곳은 종이가 비친다
// - 해를 받는 면 · 가운데 · 그늘의 세 단으로 나누되 그 경계가 붓자국처럼 일렁인다. 그늘에는 푸른 먹을 한 겹 더 얹는다
// - 붓선은 거리로 적혀 있어(tools/blender/brushwork.py) 가까이서도 또렷하고, 그늘 쪽이 굵다. 멀어지면 가는 선부터 거둔다
// 쓰는 셰이더: uniform brushed를 켜고 fragment()에서 bw_pig · bw_line · bw_px를 채운다(sheen.gdshaderinc의 light()가 칠한다)

uniform float brushed = 0.0;          // 1 = 붓으로 칠한다
uniform sampler2D front_face : source_color, filter_linear_mipmap_anisotropic, repeat_disable;      // 앞에서 본 머리의 붓그림(tools/ai/front_face.py)
uniform float front_k = 0.0;          // 그 그림이 있는가
uniform vec3 front_side = vec3(0.085, 0.085, 0.2);      // 그림의 얼굴과 귀가 나뉘는 귀밑머리의 자리: 높이 1.67에서 x -쪽 · y +쪽(미터) · z 기울기
uniform float front_burn = 1.54;                 // 귀밑머리가 끝나는 높이(수염으로 이어지는 사람은 턱 밑까지)

varying vec4 bw_pig;                // 물감의 빛깔 · 농담
varying vec4 bw_line;               // 굵은 붓선 · 가는 붓선까지의 거리(미터, 안쪽이 음수) · 남긴 종이(0~1) · 붓의 일렁임(0~1)
varying vec2 bw_px;                 // x 화면 점 하나의 크기(미터) · y 살빛인가(1 = 그늘이 따뜻하고 옅다)

const vec3 BW_PAPER = vec3(0.885, 0.838, 0.740);
const vec3 BW_INK = vec3(0.0105, 0.0095, 0.0105);
const vec3 BW_COOL = vec3(0.105, 0.118, 0.150);          // 그늘에 얹는 묽은 먹
const vec3 BW_WARM = vec3(0.330, 0.170, 0.125);          // 살의 그늘에 얹는 묽은 대자(붉은 흙빛)
const float BW_RM = 0.012;
const float BW_RF = 0.006;
const float BW_MARK = 0.765;          // 후처리(ink_post)에 "제 붓선이 있는 몸"이라고 알리는 거칠기

vec3 bw_wash(vec3 pig, float dens) {
	return BW_PAPER * pow(max(pig, vec3(0.0035)) / BW_PAPER, vec3(dens));
}

// 앞에서 비춘 얼굴 그림: 이마 · 머리선 · 귀밑머리 · 수염까지 그림 그대로. a = 그림을 믿는 만큼(옆으로 돌아갈수록 거둔다, sure = 1이면 그대로). p = 쉬는 자세의 자리
vec4 bw_front(vec3 p, float sure) {
	vec4 c = texture(front_face, vec2((p.x + 0.12) / 0.24, (1.86 - p.y) / 0.40));
	c.a *= front_k * max(sure, smoothstep(0.30, 0.56, (p.z + 0.030) / max(length(vec2(p.x, p.z + 0.030)), 0.001)));
	return c;
}

// 선이 화면 점을 덮은 만큼. 굵은 선은 멀어도 한 점은 되게 하고, 가는 선은 점보다 가늘어지면 옅어진다
float bw_main(float d, float px, float press) {
	float e = d - press - max(0.0, 0.50 * px - 0.0018) * 0.75;
	return clamp(0.5 - e / max(px, 0.0004), 0.0, 1.0) * clamp(0.0075 / px, 0.30, 1.0);
}

float bw_fine(float d, float px, float press) {
	return clamp(0.5 - (d - press) / max(px, 0.0004), 0.0, 1.0) * pow(clamp(0.0024 / px, 0.0, 1.0), 0.75);
}

// 해가 비스듬히 든 한 점의 빛깔. pig · line · px = 위의 세 값(셰이더 말은 다른 함수에서 varying을 쓰지 못하게 할 때가 있어 넘겨받는다)
vec3 bw_paint(vec4 pig, vec4 line, vec2 look, vec3 n, vec3 l, float att) {
	float px = look.x;
	float t = dot(n, l) + (line.w - 0.5) * 0.42;
	float sun = smoothstep(0.16, 0.40, t) * mix(0.25, 1.0, att);
	float dark = max(1.0 - smoothstep(-0.34, -0.04, t), (1.0 - att) * 0.70);
	vec3 c = bw_wash(pig.rgb, pig.a * mix(1.0, mix(0.66, 0.90, look.y), sun) * mix(1.0, mix(1.30, 1.04, look.y), dark));
	c *= bw_wash(mix(BW_COOL, BW_WARM, look.y), mix(0.42, 0.34, look.y) * dark) / BW_PAPER;
	c = mix(c, BW_PAPER, line.z * mix(mix(0.45, 0.16, dark), 1.0, sun));
	float press = 0.0009 * dark - 0.0007 * sun;
	c = mix(c, BW_INK, max(bw_main(line.x, px, press), bw_fine(line.y, px, press * 0.4) * 0.92));
	return c;
}

// 하늘빛만 받을 때의 빛깔(ALBEDO)
vec3 bw_flat(vec4 pig, vec4 line, float px) {
	vec3 c = mix(bw_wash(pig.rgb, pig.a), BW_PAPER, line.z * 0.4);
	return mix(c, BW_INK, max(bw_main(line.x, px, 0.0), bw_fine(line.y, px, 0.0) * 0.92));
}
