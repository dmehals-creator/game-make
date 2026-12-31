// 수묵 후처리: 깊이·법선으로 먹선을 긋고, 밝기를 먹의 농담으로 바꾸고, 종이 결을 입힌다.
// 화면 전체를 덮는 사각형에 쓴다(카메라 자식). 채도가 높은 색(붉은 깃발·피)은 살린다.
shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D nr_tex : hint_normal_roughness_texture, filter_nearest;
uniform vec4 paper : source_color = vec4(0.937, 0.902, 0.824, 1.0);
uniform vec4 ink : source_color = vec4(0.118, 0.110, 0.102, 1.0);
uniform float line_px = 1.7;
uniform float edge_near = 0.10;     // 코앞에서 윤곽으로 치는 튐(미터)
uniform float edge_grow = 0.022;    // 멀어질수록 더 크게 튀어야 윤곽
uniform float inner = 0.55;         // 면이 꺾이는 안쪽 선
uniform float inner_far = 22.0;
uniform float line_mid = 26.0;      // 여기부터 선이 옅어지고
uniform float line_far = 95.0;      // 여기서 사라진다
uniform float line_k = 0.86;
uniform float grain = 0.045;
uniform float tone_mix = 0.8;
uniform float flash = 0.0;
// 사람의 몸(거칠기 0.7~0.9로 표시된 것): 가까울수록 제 빛깔과 부드러운 명암을 남기고, 먹선도 그 자리의 짙은 빛깔로 긋는다
uniform float body_near = 14.0;
uniform float body_far = 46.0;
uniform float grade = 1.0;          // 빛의 온도: 그늘은 푸른 먹, 밝은 곳은 따뜻한 종이
// 전장의 공기(weather.gd의 _air가 준다): x 땅에 깔린 안개 · y 흘러가는 구름의 그늘 · z 해 곁의 빛무리
uniform vec3 air = vec3(0.0);
uniform vec3 air_col : source_color = vec3(0.937, 0.902, 0.824);
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);         // 해가 있는 쪽
uniform vec3 sun_col : source_color = vec3(1.0, 0.94, 0.85);
uniform vec4 zenith : source_color = vec4(0.760, 0.795, 0.785, 0.80);      // 하늘 꼭대기의 빛깔(a = 세기). 지평선의 빛깔은 배경색 그대로
// 해: 후처리가 하늘에 직접 그린다(구름 뒤에 앉고 둘레로 번진다). weather.gd가 준다
uniform vec3 sun_at = vec3(0.0);                    // 해가 있는 자리(전장의 좌표)
uniform float sun_r = 0.0;                          // 반지름(0 = 그리지 않는다)
uniform vec4 sun_ink : source_color = vec4(0.72, 0.16, 0.12, 1.0);
uniform float halo_k = 1.0;                          // 해무리의 세기
uniform vec4 dust : source_color = vec4(0.70, 0.56, 0.37, 0.0);      // 대치선에 깔린 흙먼지(a = 세기)
uniform float sepia = 0.16;                         // 황토빛으로 물들이는 정도(붉은색은 남긴다)
uniform float vignette = 0.42;                      // 가장자리의 그늘
// 일기토(duel.gd)
uniform float sil = 0.0;                            // 마지막 한 합: 가까운 두 사람은 먹 그림자, 나머지는 빈 종이
uniform float sil_far = 12.0;                       // 이보다 가까운 몸만 그림자로
uniform vec3 sil_sun = vec3(0.5, 0.42, 0.24);       // 그 뒤의 붉은 해(가운데 x · y, 반지름 — 화면 높이 = 1)
uniform float rush = 0.0;                           // 마주 달릴 때 가운데로 빨려드는 먹빛 속도선
uniform float hot = 0.0;                            // 가장자리에 도는 붉은 기운(+ 우리가 몰렸을 때)

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = 1.0 / VIEWPORT_SIZE;
	// 깊이 값은 평평한 면에서 화면을 따라 곧게 변한다 → 이웃과의 꺾임이 곧 윤곽·모서리
	float ka = INV_PROJECTION_MATRIX[2][3];
	float kb = INV_PROJECTION_MATRIX[3][3];
	float d0 = texture(depth_tex, uv).r;
	float z = 1.0 / max(ka * d0 + kb, 0.00001);
	// 붓 떨림: 선 굵기가 자리마다 조금씩 다르고, 멀수록 가늘다
	float wob = vnoise(uv * VIEWPORT_SIZE / 7.0);
	float w = line_px * (0.6 + 0.8 * wob) * (VIEWPORT_SIZE.y / 1080.0 * 0.6 + 0.4) * mix(1.0, 0.6, smoothstep(8.0, 40.0, z));
	w = max(w, 1.0);
	float dl = texture(depth_tex, uv - vec2(px.x * w, 0.0)).r;
	float dr = texture(depth_tex, uv + vec2(px.x * w, 0.0)).r;
	float du = texture(depth_tex, uv - vec2(0.0, px.y * w)).r;
	float dd = texture(depth_tex, uv + vec2(0.0, px.y * w)).r;
	float bend = max(abs(dl + dr - 2.0 * d0), abs(du + dd - 2.0 * d0)) * abs(ka) * z * z;
	float foot = z * 2.0 * px.y * w / max(PROJECTION_MATRIX[1][1], 0.001);
	float th = edge_near + z * edge_grow;
	float e1 = smoothstep(th, th * 2.4, bend);
	float e2 = smoothstep(1.0, 2.6, bend / max(foot, 0.0001)) * inner * (1.0 - smoothstep(inner_far * 0.5, inner_far, z));
	float e = max(e1, e2);
	// 풀·갈대는 선을 긋지 않는다(grass.gdshader가 거칠기 0.25로 표시해 둠)
	float rough = texture(nr_tex, uv).a;
	float rough2 = min(texture(nr_tex, uv + vec2(0.0, px.y * w)).a, texture(nr_tex, uv - vec2(px.x * w, 0.0)).a);
	float rm = min(rough, rough2);
	e *= 1.0 - smoothstep(0.1, 0.2, rm) * (1.0 - smoothstep(0.35, 0.6, rm));   // 0(그림이 비었을 때)은 무시
	e *= mix(1.0, 0.45, smoothstep(line_mid * 0.4, line_mid, z)) * (1.0 - smoothstep(line_mid, line_far, z));
	vec2 bd = min(uv, 1.0 - uv) * VIEWPORT_SIZE;
	e *= step(w + 1.0, min(bd.x, bd.y));

	// 제 붓선을 두른 몸(outline.gdshader · brush.gdshaderinc의 BW_MARK = 0.765): 여기서는 선을 긋지 않고 칠한 빛깔도 그대로 둔다
	// (가장 앞에 있는 이웃의 것을 본다 — 두 쪽만 보면 나머지 두 쪽 둘레에 잿빛 겹선이 남는다)
	float front = max(max(dl, dr), max(du, dd));
	vec2 nb = front == dl ? vec2(-w, 0.0) : front == dr ? vec2(w, 0.0) : front == du ? vec2(0.0, -w) : vec2(0.0, w);
	float own = max(step(abs(rough - 0.765), 0.011), step(abs((front > d0 ? texture(nr_tex, uv + nb * px).a : rough2) - 0.765), 0.011));
	float drawn = step(abs(rough - 0.765), 0.011);
	e *= 1.0 - own;

	// 몸인가: 선을 그은 자리에서는 이웃의 것도 본다
	float rb = max(rough, rough2);
	float body = smoothstep(0.68, 0.74, rb) * (1.0 - smoothstep(0.86, 0.92, rb)) * (1.0 - smoothstep(body_near, body_far, z));

	vec3 col = texture(screen_tex, uv).rgb;
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	float mx = max(col.r, max(col.g, col.b));
	float mn = min(col.r, min(col.g, col.b));
	float sat = (mx - mn) / max(mx, 0.001);
	// 먹의 농담 네 단계 + 부드러운 섞임
	float l = clamp(lum * 1.12, 0.0, 0.999);
	float band = floor(l * 4.0) / 3.0;
	// 먼 산과 하늘은 단계를 짓지 않고 번지게 둔다(선염) — 단계를 지으면 산 아랫자락이 찢어진 종이처럼 끊겨 보인다
	float soft = mix(band, l, mix(mix(0.4, 0.74, body), 0.92, smoothstep(110.0, 190.0, z)));
	vec3 tone = mix(ink.rgb, paper.rgb, soft);
	// 채도가 높은 곳(붉은 깃발, 한의 망토, 피)은 색을 남긴다
	// 밝은 붉은색이 형광처럼 튀지 않게 주홍 안료의 밝기로 눌러 준다
	vec3 pig = col * (0.60 + max(mx - 0.60, 0.0) * 0.42) / max(mx, 0.60);
	pig = mix(vec3(dot(pig, vec3(0.299, 0.587, 0.114))), pig, 0.92);
	vec3 accent = mix(tone, pig, smoothstep(mix(0.28, 0.06, body), mix(0.62, 0.38, body), sat));
	vec3 outc = mix(col, accent, tone_mix * (1.0 - 0.75 * smoothstep(165.0, 215.0, z)) * (1.0 - 0.80 * drawn));      // 먼 산은 제 빛깔(멀수록 푸른 먹)을 남긴다
	// 빛의 온도: 그늘에는 푸른 먹빛, 밝은 곳에는 볕의 따뜻함
	float gl = dot(outc, vec3(0.299, 0.587, 0.114));
	outc *= mix(vec3(1.0), mix(vec3(0.93, 0.985, 1.09), vec3(1.030, 1.0, 0.955), smoothstep(0.06, 0.62, gl)), grade);
	// 명암을 조금 더 또렷하게(가운데 밝기는 그대로)
	outc = mix(outc, outc * outc * (3.0 - 2.0 * outc), 0.22 * grade * step(gl, 1.0));
	// 전장의 공기: 구름의 그늘이 들판을 천천히 지나가고, 먼 대열의 발밑은 옅은 안개에 잠긴다(그림의 안개 띠)
	if (air.x + air.y + air.z > 0.001) {
		vec4 vq = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, d0, 1.0);
		vec3 ray = mat3(INV_VIEW_MATRIX) * (vq.xyz / vq.w);
		vec3 eye = INV_VIEW_MATRIX[3].xyz;
		vec2 p = eye.xz + ray.xz;
		float cl = vnoise(p * 0.016 + vec2(TIME * 0.020, TIME * 0.007)) * 0.68 + vnoise(p * 0.043 + vec2(TIME * 0.034, 9.0)) * 0.32;
		float cloud = smoothstep(0.46, 0.68, cl) * air.y * (1.0 - smoothstep(150.0, 260.0, z));
		outc *= mix(vec3(1.0 + 0.10 * air.y), vec3(0.66, 0.71, 0.82), cloud);
		float far = length(ray);
		float y0 = max(eye.y, 0.0);
		float y1 = max(eye.y + ray.y, 0.0);
		float dy = y1 - y0;
		dy = abs(dy) < 0.02 ? 0.02 : dy;
		float thick = far * 1.25 / dy * (exp(-y0 / 1.25) - exp(-y1 / 1.25));
		// 안개는 고르게 깔리지 않고 옆으로 긴 띠로 뭉쳐 흐른다: 띠 사이로 대열이 드러난다
		float roll = 0.30 + 0.7 * vnoise(p * 0.052 + vec2(TIME * 0.055, TIME * 0.018)) + 1.9 * smoothstep(0.50, 0.78, vnoise(p * vec2(0.018, 0.060) + vec2(TIME * 0.022, 5.0)));
		float mist = (1.0 - exp(-thick * 0.030 * air.x * roll)) * smoothstep(14.0, 58.0, far);
		outc = mix(outc, air_col, clamp(mist, 0.0, 0.78));
		// 흙먼지: 앞의 땅은 맑고, 두 군대가 맞선 가운데에 낮게 깔리고, 먼 성과 산은 옅은 안개가 맡는다
		if (dust.a > 0.001) {
			float low = far * 2.1 / dy * (exp(-y0 / 2.1) - exp(-y1 / 2.1));
			float drift = 0.45 + 1.1 * smoothstep(0.34, 0.74, vnoise(p * vec2(0.034, 0.070) + vec2(TIME * -0.050, 21.0)));
			float haze = (1.0 - exp(-low * 0.017 * drift)) * smoothstep(15.0, 46.0, far) * (1.0 - 0.6 * smoothstep(110.0, 220.0, far));
			outc = mix(outc, dust.rgb * mix(0.92, 1.12, gl), clamp(haze * dust.a, 0.0, 0.62));
		}
		vec3 to_sun = sun_at - eye;
		float sun_d = max(length(to_sun), 1.0);
		to_sun /= sun_d;
		float ang = sun_r > 0.0 ? length(ray / far - to_sun) * sun_d / sun_r : 99.0;          // 해의 가운데에서 잰 거리(반지름 = 1)
		if (z > 600.0) {
			// 하늘: 위로 갈수록 깊어지고, 넓은 붓으로 스친 구름이 천천히 흐른다
			vec3 rd = ray / far;
			outc = mix(outc, zenith.rgb, smoothstep(0.03, 0.66, rd.y) * zenith.a);
			// 붉은 해: 가운데가 밝고 둘레로 짙어지다 물에 번지듯 풀린다. 아래쪽은 옆으로 긴 구름 띠에 잠긴다
			if (ang < 1.2) {
				float wob = ang + (vnoise(rd.xy * 90.0) - 0.5) * 0.035;
				vec3 sc = mix(sun_ink.rgb * vec3(1.28, 1.75, 1.45), sun_ink.rgb * 0.90, smoothstep(0.0, 0.92, wob));
				sc *= mix(0.92, 1.08, vnoise(rd.xy * 150.0));
				float v = (rd.y - to_sun.y) * sun_d / sun_r;
				float u = dot(rd.xz, normalize(vec2(-to_sun.z, to_sun.x))) * sun_d / sun_r;
				float bank = vnoise(vec2(u * 0.75 + TIME * 0.010, v * 3.6)) * 0.64 + vnoise(vec2(u * 1.9 + 7.0, v * 8.0)) * 0.36;
				float sunk = smoothstep(0.45, -1.0, v);
				float veil = smoothstep(0.72 - 0.50 * sunk, 1.06 - 0.32 * sunk, bank);
				outc = mix(outc, sc, (1.0 - smoothstep(0.93, 1.05, wob)) * (1.0 - veil * 0.90));
			}
			vec2 q = rd.xz / (max(rd.y, 0.0) + 0.17);
			float puff = vnoise(q * vec2(0.9, 1.9) + vec2(TIME * 0.006, 3.0)) * 0.58 + vnoise(q * vec2(2.3, 4.6) + vec2(TIME * 0.010, 7.0)) * 0.28 + vnoise(q * vec2(6.1, 11.0) + vec2(TIME * 0.014, 1.0)) * 0.14;
			float cover = smoothstep(0.47, 0.72, puff) * smoothstep(0.03, 0.20, rd.y);
			outc = mix(outc, min(air_col * 1.07 + 0.015, vec3(1.0)), cover * 0.70 * (ang < 1.1 ? 0.72 : 1.0));
			outc *= 1.0 - 0.055 * smoothstep(0.40, 0.50, puff) * (1.0 - smoothstep(0.50, 0.60, puff)) * smoothstep(0.03, 0.20, rd.y);      // 구름 가의 옅은 먹
		}
		// 해무리: 하늘에서는 넓게, 먼 산에는 옅게 번진다
		if (sun_r > 0.0 && ang < 14.0) {
			float out_by = max(ang - 0.92, 0.0);
			float ring = (exp(-out_by * 2.6) * 0.34 + exp(-out_by * 0.62) * 0.22) * smoothstep(0.86, 1.06, ang) + (1.0 - smoothstep(0.86, 1.06, ang)) * 0.05;
			ring *= halo_k * smoothstep(90.0, 320.0, z);
			outc = mix(outc, mix(sun_ink.rgb, vec3(1.0, 0.80, 0.56), smoothstep(0.0, 1.6, out_by) * 0.55 + 0.38), clamp(ring, 0.0, 0.6));
		}
		float sd = max(dot(normalize(ray), sun_dir), 0.0);
		float halo = (pow(sd, 4.0) * 0.30 + pow(sd, 36.0) * 0.34) * air.z * smoothstep(10.0, 150.0, z);
		outc = 1.0 - (1.0 - outc) * (1.0 - sun_col * halo);
	}
	// 황토빛: 낡은 비단 그림처럼 누렇게 물들이되, 붉은 것은 제 빛을 지킨다
	float gl2 = dot(outc, vec3(0.299, 0.587, 0.114));
	outc = mix(outc, gl2 * vec3(1.13, 0.985, 0.76), sepia * (1.0 - 0.75 * smoothstep(0.35, 0.75, sat)) * (1.0 - 0.6 * drawn));
	// 종이 결
	float g = vnoise(uv * VIEWPORT_SIZE / 2.2) * 0.55 + vnoise(uv * VIEWPORT_SIZE / 16.0) * 0.45;
	outc *= 1.0 - grain * (g - 0.5) * 2.0;
	// 해를 받은 쇠와 금: 눌러 담지 않고 1을 넘겨 번지게 둔다
	outc += col * body * clamp((mx - 0.95) * 1.5, 0.0, 1.0) * 0.55;
	// 먹선
	outc = mix(outc, mix(ink.rgb, pig * 0.20 + ink.rgb * 0.18, body * 0.62), clamp(e, 0.0, 1.0) * line_k);
	// 가장자리를 살짝 어둡게
	vec2 c = uv - 0.5;
	float rimk = clamp(dot(c, c) * 2.0, 0.0, 1.0);
	outc *= mix(vec3(1.0), vec3(1.0) - vec3(0.86, 0.96, 1.10) * vignette, rimk * rimk * 0.55 + rimk * 0.45);
	float wide = VIEWPORT_SIZE.x / VIEWPORT_SIZE.y;
	if (rush > 0.001) {
		vec2 q = (uv - vec2(0.5, 0.46)) * vec2(wide, 1.0);
		float an = atan(q.y, q.x);
		float tick = floor(TIME * 20.0);
		float ln = vnoise(vec2(an * 34.0 + tick * 5.3, tick * 1.7)) * 0.7 + vnoise(vec2(an * 90.0 - tick * 3.1, 4.0)) * 0.3;
		float far_out = smoothstep(0.40, 1.0, length(q) + vnoise(vec2(an * 12.0, tick)) * 0.18);
		outc = mix(outc, ink.rgb, smoothstep(0.60, 0.82, ln) * far_out * rush * 0.72);
	}
	if (hot > 0.001) {
		outc = mix(outc, outc * vec3(1.05, 0.42, 0.34), smoothstep(0.24, 1.0, rimk) * hot);
	}
	if (sil > 0.001) {
		// 몸(사람 · 말 · 무기)은 먹, 나머지는 물 먹은 종이와 번진 해
		float fig = max(step(0.66, rough) * step(rough, 0.955), step(0.66, rb) * step(rb, 0.955)) * (1.0 - step(sil_far, z));
		vec2 q = (uv - sil_sun.xy) * vec2(wide, 1.0);
		float wob2 = (vnoise(uv * 42.0) - 0.5) * 0.018 + (vnoise(uv * 160.0) - 0.5) * 0.007;
		float sd = length(q) / sil_sun.z + wob2;
		vec3 bg = paper.rgb * (0.985 - 0.05 * vnoise(uv * vec2(5.0, 9.0)) - 0.03 * vnoise(uv * 70.0));
		bg = mix(bg, vec3(0.72, 0.13, 0.09) * mix(1.16, 0.94, smoothstep(0.0, 1.0, sd)) * (0.94 + 0.12 * vnoise(uv * vec2(24.0, 90.0))), 1.0 - smoothstep(0.985, 1.02, sd));
		bg = mix(bg, vec3(0.80, 0.42, 0.33), exp(-max(sd - 1.0, 0.0) * 5.5) * 0.30 * step(1.0, sd));
		// 땅은 마른 붓으로 쓸고 간 한 줄
		vec3 nrm = normalize(texture(nr_tex, uv).xyz * 2.0 - 1.0);
		float gnd = step(0.001, d0) * (1.0 - fig) * smoothstep(0.55, 0.85, (mat3(INV_VIEW_MATRIX) * nrm).y);
		float dry = vnoise(vec2(uv.x * 9.0, uv.y * 150.0)) * 0.6 + vnoise(vec2(uv.x * 30.0, uv.y * 420.0)) * 0.4;
		bg = mix(bg, ink.rgb, gnd * smoothstep(0.50, 0.72, dry) * 0.34 * (1.0 - smoothstep(sil_far, sil_far * 2.6, z)));
		outc = mix(outc, mix(bg, vec3(0.055, 0.048, 0.045), fig), sil);
	}
	// 번쩍임(큰 기술, 붉은 깃발)
	outc = mix(outc, paper.rgb, flash);
	ALBEDO = outc;
}
