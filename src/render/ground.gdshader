// 땅: 마른 풀밭(바탕)에 풀 무더기, 밟혀 드러난 흙, 강둑의 젖은 진흙을 섞는다. 사진 질감은 Poly Haven(CC0).
// 같은 무늬가 되풀이돼 보이지 않게 두 가지 크기·방향으로 읽어 잡음으로 섞고, 먼 곳은 안개가 종이색으로 덮는다.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform sampler2D t_dry : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_dirt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_mud : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D n_dry : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D n_grass : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D n_dirt : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D n_mud : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile = 0.24;          // 1m에 몇 장(1/tile m마다 되풀이)
uniform float river_z = 22.0;
uniform vec2 zhao_camp = vec2(34.0, -68.0);
uniform vec2 han_camp = vec2(0.0, 15.0);
uniform vec4 grade : source_color = vec4(0.93, 0.88, 0.80, 1.0);  // 종이빛으로 살짝 바래게
uniform float grade_mix = 0.22;
uniform float snow = 0.0;          // 눈 덮인 땅(weather.gd)
uniform float wet = 0.0;           // 비에 젖은 땅
// 싸움이 남긴 자국(traces.gd): 붉은 채널 밟힘 · 초록 번진 먹 · 파랑 그을음 · 투명도 젖음
uniform sampler2D scar : hint_default_transparent, filter_linear, repeat_disable;
uniform vec4 scar_rect = vec4(-64.0, -112.0, 128.0, 128.0);
uniform vec3 blot_col = vec3(0.235, 0.040, 0.034);
// 전장을 가로지르는 강바닥(battlefield.gd의 bed_c): 가운데 줄 z = x + y·sin(x·z + w)
uniform vec4 bed_c = vec4(9999.0, 0.0, 0.0, 0.0);
uniform float bed_half = 8.5;
varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float s = 0.0; float a = 0.5;
	for (int i = 0; i < 4; i++) { s += vnoise(p) * a; p *= 2.03; a *= 0.5; }
	return s;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float bed_d = abs(p.y - bed_c.x - bed_c.y * sin(p.x * bed_c.z + bed_c.w));
	//@bed
	vec2 uv1 = p * tile;
	// 두 번째 읽기: 37도 돌리고 0.71배
	vec2 uv2 = mat2(vec2(0.799, 0.602), vec2(-0.602, 0.799)) * p * tile * 0.71 + vec2(0.37, 0.11);
	float mixk = smoothstep(0.35, 0.65, fbm(p * 0.045 + 3.0));
	float n = fbm(p * 0.03);
	float n2 = fbm(p * 0.11 + 9.0);

	// 섞는 비율
	float bank = 1.0 - smoothstep(0.0, 4.5, abs(p.y - river_z) - 7.5);
	bank = max(bank, 1.0 - smoothstep(-2.6, 1.6, bed_d - bed_half + (n2 - 0.5) * 2.6));
	// 밟힌 땅: 한군이 버티는 강가 앞, 두 진 안, 길처럼 난 줄
	float line_zone = smoothstep(-6.0, 4.0, p.y) * (1.0 - smoothstep(16.0, 20.0, p.y)) * (1.0 - smoothstep(30.0, 46.0, abs(p.x)));
	float camp_z = 1.0 - smoothstep(14.0, 22.0, length(p - zhao_camp));
	float camp_h = 1.0 - smoothstep(8.0, 16.0, length((p - han_camp) * vec2(0.5, 1.0)));
	float streak = smoothstep(0.58, 0.74, fbm(vec2(p.x * 0.05, p.y * 0.35)));
	float dirt = clamp(max(max(line_zone * (0.45 + 0.5 * n2), camp_z), max(camp_h * 0.8, streak * 0.55)), 0.0, 1.0);
	dirt = smoothstep(0.25, 0.75, dirt + (n2 - 0.5) * 0.5);
	// 짓밟힌 자리: 가장자리가 거칠게 흙이 드러난다
	vec2 suv = (p - scar_rect.xy) / scar_rect.zw;
	vec4 sc = texture(scar, suv) * step(0.0, suv.x) * step(suv.x, 1.0) * step(0.0, suv.y) * step(suv.y, 1.0);
	float rough = fbm(p * 1.7 + 4.0);
	float tread = smoothstep(0.18, 0.80, sc.r + (rough - 0.5) * 0.55 * step(0.004, sc.r));
	dirt = max(dirt, tread * 0.95);
	float grass = smoothstep(0.5, 0.68, n + (n2 - 0.5) * 0.3) * (1.0 - dirt);

	// 높은 데서 내려다보면(지휘 화면·작전 회의) 사진 질감의 자잘한 무늬가 얼룩이 된다:
	// 높이 오를수록 무늬를 풀어 번진 먹빛만 남긴다
	float slant = 1.0 - abs(dot(NORMAL, VIEW));
	float high = smoothstep(20.0, 58.0, length(VERTEX)) * (1.0 - smoothstep(0.34, 0.74, slant));
	float lb = high * 5.0;

	vec3 c_dry = mix(texture(t_dry, uv1, lb).rgb, texture(t_dry, uv2, lb).rgb, mixk);
	vec3 c_grass = mix(texture(t_grass, uv1, lb).rgb, texture(t_grass, uv2, lb).rgb, mixk);
	vec3 c_dirt = mix(texture(t_dirt, uv1, lb).rgb, texture(t_dirt, uv2, lb).rgb, mixk);
	vec3 c_mud = mix(texture(t_mud, uv1, lb).rgb, texture(t_mud, uv2, lb).rgb, mixk);
	vec3 m_dry = mix(texture(n_dry, uv1, lb).rgb, texture(n_dry, uv2, lb).rgb, mixk);
	vec3 m_grass = mix(texture(n_grass, uv1, lb).rgb, texture(n_grass, uv2, lb).rgb, mixk);
	vec3 m_dirt = mix(texture(n_dirt, uv1, lb).rgb, texture(n_dirt, uv2, lb).rgb, mixk);
	vec3 m_mud = mix(texture(n_mud, uv1, lb).rgb, texture(n_mud, uv2, lb).rgb, mixk);

	// 풀 무더기 자리: 풀 사진은 짙어서 그늘처럼 보이므로 밝히고 반쯤만 섞는다
	// (색 곱은 선형 공간이라 크게 잡음: 사진마다 밝기가 달라 맞춘다)
	vec3 c = mix(c_dry, c_grass * vec3(2.3, 2.3, 2.1), grass * 0.6);
	vec3 nm = mix(m_dry, m_grass, grass * 0.6);
	// 밟힌 흙은 누런 황토빛으로 밝게(그늘처럼 보이지 않게)
	c = mix(c, c_dirt * vec3(2.75, 2.55, 2.2), dirt);
	nm = mix(nm, m_dirt, dirt);
	c = mix(c, c_mud * 1.8, bank);
	nm = mix(nm, m_mud, bank);
	// 강바닥: 가운데로 갈수록 물 먹은 진흙, 드문드문 밝은 자갈
	float low_k = 1.0 - smoothstep(bed_half * 0.35, bed_half * 0.85, bed_d);
	c *= 1.0 - low_k * 0.30;
	c = mix(c, vec3(0.40, 0.37, 0.31), low_k * smoothstep(0.62, 0.78, vnoise(p * 3.3)) * 0.45);
	// 수묵의 땅(12/30): 모래빛 한 장이 아니라 먹이 번진 자리 · 마른 붓이 스친 결 · 풀빛이 겹겹이 앉는다
	float wash = fbm(p * vec2(0.021, 0.034) + 51.0);
	float damp = smoothstep(0.44, 0.66, wash + (n2 - 0.47) * 0.22) * (1.0 - dirt * 0.25);
	float moss = smoothstep(0.42, 0.62, n + (n2 - 0.47) * 0.35) * (1.0 - dirt * 0.55) * (1.0 - bank);
	c = mix(c, c * vec3(0.66, 0.92, 0.50) + vec3(0.004, 0.014, 0.0), moss * 0.72);
	c *= mix(vec3(1.30, 1.24, 1.14), vec3(0.56, 0.60, 0.66), damp * 0.72);
	// 번진 먹의 가장자리는 먹이 고여 한 번 더 짙다
	c *= 1.0 - 0.20 * smoothstep(0.02, 0.30, damp) * (1.0 - smoothstep(0.30, 0.75, damp));
	// 마른 붓: 바람이 쓸고 간 쪽으로 길게 스친다
	float sweep = fbm(vec2(dot(p, vec2(0.86, 0.5)) * 0.055, dot(p, vec2(-0.5, 0.86)) * 0.62));
	c *= mix(0.74 + 0.44 * smoothstep(0.30, 0.62, sweep), 0.98, smoothstep(0.0, 0.45, high));          // 내려다보면 빗금무늬가 되므로 걷는다
	// 가까이서 보이는 땅: 손바닥만 한 이끼와 젖은 흙이 얼룩져 모래판처럼 밋밋하지 않다
	float turf = smoothstep(0.47, 0.60, fbm(p * vec2(0.42, 0.66) + 17.0) * 0.7 + rough * 0.3) * (1.0 - bank) * (1.0 - tread);
	c = mix(c, c * vec3(0.52, 0.66, 0.40), turf * 0.75 * (1.0 - high * 0.8));
	// 두 진을 잇는 오솔길: 구불구불하고, 수레바퀴 자국 두 줄 사이에 풀이 남았다
	float along = clamp((han_camp.y - p.y) / max(han_camp.y - zhao_camp.y, 1.0), 0.0, 1.0);
	float way = abs(p.x - mix(han_camp.x, zhao_camp.x, along * along) - 6.0 * sin(p.y * 0.075) - 2.0 * sin(p.y * 0.21) - (n2 - 0.47) * 3.0);
	float path = (1.0 - smoothstep(1.3, 2.9, way + (rough - 0.47) * 1.6)) * smoothstep(-0.02, 0.05, along) * (1.0 - smoothstep(0.88, 1.0, along)) * (1.0 - bank);
	float rut = (1.0 - smoothstep(0.10, 0.42, abs(way - 0.95))) * path;
	c = mix(c, vec3(0.40, 0.335, 0.235) * (0.80 + 0.4 * rough), path * 0.62);
	c *= 1.0 - rut * 0.34;
	c *= 0.86 + 0.24 * n;
	c *= 1.0 + high * ((fbm(p * 0.055 + 40.0) - 0.47) * 0.42 + (n2 - 0.47) * 0.16);          // 넓게 번진 먹빛
	c = mix(c, grade.rgb * dot(c, vec3(0.333)) * 1.35, grade_mix);
	c *= 1.0 - tread * (0.16 + 0.16 * smoothstep(0.35, 0.7, rough));
	// 비: 젖어 어두워지고 낮은 자리에 물기가 고인다
	float pool = wet * smoothstep(0.52, 0.66, fbm(p * 0.19 + 21.0));
	c *= 1.0 - wet * 0.34;
	// 고인 물: 비스듬히 보면 흐린 하늘이 비치고, 하늘에서 내려다보면(지휘 화면) 젖은 흙빛이다
	c = mix(c, mix(c * 0.80, vec3(0.42, 0.42, 0.41), smoothstep(0.06, 0.42, slant)), pool * 0.55);
	// 마른 날에도 낮은 데에는 물이 조금 고여 있다: 테두리는 젖은 진흙, 안은 하늘빛
	float low_wet = fbm(p * vec2(0.13, 0.24) + 77.0) + (rough - 0.47) * 0.10;
	float dry_day = (1.0 - wet) * (1.0 - snow) * (1.0 - path * 0.8) * (1.0 - high) * (1.0 - smoothstep(0.15, 0.45, wpos.y));
	c *= 1.0 - 0.48 * smoothstep(0.52, 0.65, low_wet) * dry_day;
	float pond = smoothstep(0.655, 0.672, low_wet) * dry_day;
	c = mix(c, mix(c * 0.7, vec3(0.27, 0.27, 0.25), smoothstep(0.30, 0.95, slant)), pond * 0.72);
	pool = max(pool, pond);
	// 눈: 밟힌 데와 도드라진 데는 흙이 비친다
	float sn = snow * smoothstep(0.26, 0.50, fbm(p * 0.21 + 5.0) * 0.8 + fbm(p * 1.3) * 0.25 - dirt * 0.13);
	c = mix(c, vec3(0.80, 0.82, 0.85) * (0.93 + 0.1 * n2), sn * 0.92);
	nm = mix(nm, vec3(0.5, 0.5, 1.0), max(sn * 0.7, pool));
	// 불탄 자리, 그리고 번진 먹(가장자리가 스미는 붓 자국)
	float soot = smoothstep(0.12, 0.62, sc.b + (rough - 0.5) * 0.4 * step(0.004, sc.b));
	c = mix(c, vec3(0.045, 0.041, 0.038) + 0.03 * vnoise(p * 6.0), soot * 0.88);
	float edge = 0.40 + 0.24 * (fbm(p * 3.1 + 8.0) - 0.5) * 2.0;
	float blot = smoothstep(edge - 0.07, edge + 0.05, sc.g) * 0.80 + smoothstep(0.05, 0.6, sc.g) * 0.16;
	c = mix(c, blot_col * (0.85 + 0.4 * vnoise(p * 4.0)), blot * (1.0 - soot));
	ALBEDO = c;
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = 1.35;
	ROUGHNESS = 1.0;
}
