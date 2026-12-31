"""보물마다의 모양(relics.py가 부른다). 자리의 단위는 화면 너비 2.5쯤"""
import sys, math
from __main__ import *          # noqa: 짓는 손(grid · lathe · tube · slab …)


def blade(L, w, t, m, tip=.16, rib=0., taper=.80):
    """양날 칼: 마름모 단면. 원점에서 +Z로"""
    def f(u, v):
        z = v * L; k = 1 - (1 - taper) * v; e = min(1.0, (L - z) / tip) if tip else 1; e = max(0.0, e) ** .72; W = w * k * e; T = t * k * (.25 + .75 * e); a = u * 8; i = int(a) % 8; s = a - int(a)
        c = [(1, 0), (.45, .82), (0, 1.0 + rib), (-.45, .82), (-1, 0), (-.45, -.82), (0, -1.0 - rib), (.45, -.82)]; p, q = c[i], c[(i + 1) % 8]; return V(((p[0] * (1 - s) + q[0] * s) * W, (p[1] * (1 - s) + q[1] * s) * T, z))
    o = grid(f, 40, 90, m, True); mod = o.modifiers.new("e", "EDGE_SPLIT"); mod.split_angle = .28; return o


def night_sword():
    """옥으로 꾸민 칼(玉具劍): 칼집에서 반쯤 뽑힌 채 밤빛을 머금는다"""
    st = mat("moonsteel", "#c6d2dd", 1., .16, streak=((70, 70, 5), "#7d8c9c", .75), bump=(110, .03), aniso=.4, glow=("#8fc0ff", .10))
    with since() as g:
        blade(1.36, .060, .0135, st, .20)
        # 옥 칼막이(劍格): 가운데가 솟은 마름모
        slab([(-.112, -.012), (-.050, -.052), (.050, -.052), (.112, -.012), (.106, .022), (.040, .040), (0, .066), (-.040, .040), (-.106, .022)], .076, M("whitejade"), .012)
        for s in (-1, 1):
            tube(curl((s * .050, -.039, -.006), .026, 1.3, flip=s), .0045, M("jade"), 6)
        # 손잡이: 감은 끈과 마디
        lathe([(.0, -.050), (.029, -.052), (.031, -.12), (.033, -.24), (.031, -.36), (.029, -.42), (0, -.422)], M("black"), 40, squash=.78)
        for i in range(26): 
            z = -.066 - i * .0134; tube([V((math.cos(a) * .034, math.sin(a) * .0275, z + math.sin(a * 1) * .004)) for a in [k / 24 * math.tau for k in range(25)]], .0074, M("cord"), 6)
        for z in (-.150, -.300): lathe([(.030, z - .017), (.0405, z - .015), (.043, z), (.0405, z + .015), (.030, z + .017)], M("gold"), 40, squash=.82)
        # 옥 칼머리(劍首): 알알이 돋은 곡식무늬
        o = lathe([(0, -.424), (.052, -.426), (.066, -.434), (.068, -.452), (.062, -.466), (.040, -.462), (.034, -.470), (.018, -.474), (0, -.474)], M("whitejade"), 56)
        rope([(0, 0, -.470), (.02, -.02, -.52), (.055, -.03, -.56), (.050, -.03, -.62)], .0085, M("cord"), 60, 3, 9); tassel((.050, -.03, -.65), .30, .040, M("redsilk"))
    sw = group(g.objs)
    with since() as g:
        # 검은 옻칠 칼집: 붉은 구름무늬, 옥 고리(璏)와 옥 끝마개(珌)
        def f(u, v):
            a = u * math.tau; c, s = math.cos(a), math.sin(a); W, T = .083 - .010 * v, .033; e = 2 / 3.2; return V((abs(c) ** e * math.copysign(1, c) * W, abs(s) ** e * math.copysign(1, s) * T, v * 1.02))
        grid(f, 56, 40, M("black"), True)
        for z in (.012, .985): lathe([(.080 - .006 * z, z - .020), (.092 - .008 * z, z - .018), (.094 - .008 * z, z), (.092 - .008 * z, z + .018), (.080 - .006 * z, z + .020)], M("gold"), 56, squash=.42)
        for i in range(9):
            z = .10 + i * .098; s = 1 if i % 2 else -1; w = .080 - .010 * z
            tube([V((p.x, -.0345 - .0005, p.z)) for p in curl((s * .022, 0, z), .030, 1.25, flip=s)], .0038, M("red"), 6)
            tube([(-s * w * .92, -.026, z - .046), (-s * .030, -.0345, z - .030), (s * .010, -.0350, z - .034), (s * .050, -.0325, z - .012)], .0034, M("red"), 6, n=16)
            ball(.0052, (-s * .046, -.0335, z + .018), M("gold"), sub=2)
        slab([(-.046, -.11), (.046, -.11), (.046, .11), (-.046, .11)], .026, M("whitejade"), .008).location = (0, -.052, .33)
        for i in range(5):
            for j in range(3): ball(.0085, (-.026 + j * .026, -.066, .26 + i * .036), M("whitejade"), (1, .6, 1), 2)
        slab([(-.078, 1.00), (.078, 1.00), (.066, 1.085), (0, 1.100), (-.066, 1.085)], .074, M("whitejade"), .012)
        rope([(.046, -.05, .42), (.16, -.06, .44), (.22, -.05, .36), (.20, -.05, .24)], .0085, M("cord"), 80, 3, 14); tassel((.198, -.05, .21), .26, .036, M("redsilk"), sway=-.03)
    sc = group(g.objs, (0, 0, .62)); sc.parent = sw
    sw.scale = (1.42, 1.42, 1.0); sw.rotation_euler = (0, math.radians(180 + 43), 0); sw.location = (.30, 0, .34); stage(2.60, 6, 0, key=1.0, rim=1.4); shoot("night_sword", 2.4, wash=False, sparkle=((.556, .392, .06, .9),))


def strategy_book():
    """끈이 세 번 끊어지도록 읽은 병서: 반은 펴고 반은 만 죽간"""
    lines = "兵者國之大事死生之地存亡之道不可不察也故經之以五校之以計而索其情一曰道二曰天三曰地四曰將五曰法"; n = 24; W, H = .112, 1.20

    def slipimg(k):
        def d(im, dr):
            dr.rectangle([0, 0, 139, 1500], fill="#a87432")
            for i in range(190): x = R.randrange(140); c = R.choice(["#976627", "#b58340", "#875a24"]); dr.line([(x, 0), (x + R.randrange(-3, 4), 1500)], fill=c, width=1)
            for i in range(8):
                ch = lines[(k * 8 + i) % len(lines)]; dr.text((70 + R.randrange(-4, 5), 160 + i * 168), ch, font=font(128), fill="#0b0604", anchor="mm", stroke_width=5, stroke_fill="#0b0604")
        return ink(140, 1500, d, "slip%d" % k)

    def slip(k, at, ax, up, text=True):
        """ax = 너비 쪽, up = 겉면 쪽"""
        o = box((W * .95, .014, H), (0, 0, 0), mat("slip%d" % k, "#c79c57", 0, .62, img=slipimg(k)) if text else M("bamboo"), .005); me = o.data
        u = me.uv_layers.new() if not me.uv_layers else me.uv_layers[0]
        for p in me.polygons:
            for li in p.loop_indices: c = me.vertices[me.loops[li].vertex_index].co; u.data[li].uv = (c.x / (W * .95) + .5, c.z / H + .5)
        ax, up = V(ax).normalized(), V(up).normalized(); z = ax.cross(-up); o.matrix_world = Matrix.Translation(V(at) + up * R.uniform(-.004, .004) + z * R.uniform(-.012, .012)) @ Matrix((ax, -up, z)).transposed().to_4x4() @ Matrix.Rotation(R.uniform(-.012, .012), 4, "Y"); return o
    path = []          # 바닥(x)을 따라 물결치다가 오른쪽에서 말린다: (자리, 겉면 쪽)
    for i in range(10): x = -1.04 + i * W * 1.04; path.append((V((x, 0, .045 + .030 * math.sin(i * .62))), V((-.10 * math.cos(i * .62), 0, 1))))
    c = V((path[-1][0].x + .06, 0, .275)); a = -math.pi / 2 + .20; r = .245
    while r > .055:
        d = V((math.cos(a), 0, math.sin(a))); path.append((c + d * r, d * -1)); a += W * 1.06 / r; r -= W * 1.06 / r * .0128 * 1.6
    z0 = V((0, 1, 0))
    for k, (p, up) in enumerate(path):
        t = path[min(len(path) - 1, k + 1)][0] - path[max(0, k - 1)][0]; slip(k % 12, p, t, up, k < 22)
    for y in (-.42, 0.0, .42):          # 엮은 끈: 위아래로 번갈아
        for s in (-1, 1):
            q = [p + up * (.013 * s * (1 if k % 2 else -1)) + V((0, y, 0)) for k, (p, up) in enumerate(path)]
            if y == .42: q = q[3:]          # 끊어진 끈
            tube(q, .0085, M("hemp"), 6, n=len(q) * 5)
    p = path[3][0]; tube([p + V((0, .42, .01)), p + V((-.06, .47, .05)), p + V((-.15, .45, .03)), p + V((-.20, .52, .012))], .0075, M("hemp"), 6, n=20); p = path[2][0]; tube([p + V((.02, .40, .02)), p + V((-.02, .36, .045)), p + V((.02, .30, .02))], .0070, M("hemp"), 6, n=14)
    e = path[-1][0]; rope([(c.x - .02, -.60, .50), (c.x + .10, -.61, .30), (c.x + .30, -.60, .06), (c.x + .34, -.72, .015), (c.x + .16, -.86, .015)], .012, M("cord"), 90, 3, 16)
    stage(2.62, 44, -16, (.10, 0, .10), key=1.0); shoot("strategy_book", 2.5, soft=.35)


def black_horse():
    """먹빛 말: 바람에 갈기를 날리며 고개를 든 머리"""
    F = Field((-1.02, -.44, -1.22), (1.10, .44, .72), .0118); th = math.radians(47); d, n = V((-math.cos(th), 0, -math.sin(th))), V((-math.sin(th), 0, math.cos(th))); P0 = V((.10, 0, .30)); deg = -(180 - 47) + 180
    H = lambda u, y, w: P0 + d * u + n * w + V((0, y, 0)); rot = 47          # 머리의 자리: u 콧등을 따라 · y 옆 · w 이마 쪽
    neck = spline([(.10, 0, .20), (.34, 0, .10), (.56, 0, -.22), (.68, 0, -.66), (.72, 0, -1.22)], 15)
    for i, p in enumerate(neck): t = i / 14; F.add(F.ell(p, (.165 + .20 * t, .112 + .12 * t, .165 + .20 * t)), .06)
    F.add(F.ell(H(.09, 0, -.01), (.185, .128, .155), rot), .05); F.add(F.cap(H(.10, 0, .035), H(.80, 0, -.005), .108, .068, .86), .05)
    for s in (-1, 1):
        F.add(F.ell(H(.235, s * .058, -.135), (.195, .056, .150), rot), .035); F.add(F.ell(H(.255, s * .092, .052), (.085, .032, .030), rot), .03); F.add(F.cap(H(.36, s * .088, -.035), H(.62, s * .066, -.030), .020, .014), .03)
    F.add(F.cap(H(.30, 0, -.175), H(.82, 0, -.090), .064, .044, .8), .05); F.add(F.ell(H(.865, 0, -.018), (.125, .086, .090), rot), .04); F.add(F.ell(H(.955, 0, -.055), (.050, .062, .052), rot), .03); F.add(F.ell(H(.870, 0, -.125), (.062, .050, .040), rot), .03)
    for s in (-1, 1):
        F.cut(F.ell(H(.925, s * .088, .006), (.036, .026, .025), rot + 24), .014); F.cut(F.ell(H(.262, s * .136, .008), (.046, .032, .030), rot), .02)
        e = H(-.035, s * .082, .20); F.add(F.ell(e, (.040, .026, .135), rot - 62), .03); F.cut(F.ell(e + V((-.026, s * -.012, .01)), (.022, .020, .100), rot - 62), .012)
    F.cut(F.ell(H(.905, 0, -.083), (.115, .12, .0065), rot + 5), .010)
    coat = mat("coat", "#121318", 0, .36, spots=(3, "#1d2029", .4), coat=.10, sheen=.15, bump=(150, .05, (1, 1, .25))); F.mesh(coat, "horse")
    for s in (-1, 1): ball(.037, H(.262, s * .100, .008), mat("eye", "#1c0d06", 0, .05, coat=1.), sub=4); ball(.0065, H(.250, s * .1375, .020), mat("glint", "#ffffff", 0, .3, glow=("#ffffff", 2.0)), sub=2)
    # 갈기: 한 다발씩 붓끝처럼 모여, 목덜미를 넘어 바람에 날린다
    hair = [mat("mane%d" % i, c, 0, .30, sheen=.3) for i, c in enumerate(["#0b0c10", "#181b23", "#262b37"])]

    def lock(q, n, wide, z0=.0062, hue=None):
        """머리채 한 다발: 뿌리에서 벌어졌다가 끝에서 모인다"""
        for j in range(n):
            a, b = R.uniform(-1, 1), R.uniform(-1, 1); cut = R.uniform(.86, 1.06); m = len(q) - 1
            s = [p + V((.55 * a, b * .8, .75 * a)) * wide * (.75 + .9 * math.sin(k / m * 2.2)) * (1 - .82 * (k / m) ** 1.6) for k, p in enumerate(q)]; s[-1] = s[-2].lerp(s[-1], cut)
            tube(s, lambda v, z=z0 * R.uniform(.75, 1.25): z * (1 - v ** 1.7) ** .8 + .0009, hue or R.choice(hair), 5, .55, 20)
    J = 46
    for i in range(J):
        t = (i + .5) / J * .94; k = t * 14; a = neck[int(k)].lerp(neck[min(14, int(k) + 1)], k - int(k)); g = (neck[min(14, int(k) + 1)] - neck[max(0, int(k) - 1)]).normalized(); o = V((-g.z, 0, g.x)); o = o if o.x > 0 else -o; b = a + o * (.158 + .20 * t) * .93
        L = R.uniform(.80, 1.0) * (.80 - .42 * t); u = i * .34; sw = lambda x: math.sin(u + x)
        lock([b - o * .06, b + o * .075 + V((.03, -.03, .035)), b + o * .12 + V((L * .30, -.09, .045 + .03 * sw(0))), b + o * .10 + V((L * .62, -.12, .005 + .055 * sw(.9))), b + o * .06 + V((L * .90, -.12, -.075 + .075 * sw(1.8))), b + o * .02 + V((L * 1.14, -.10, -.10 + .095 * sw(2.7)))], 17, .040)
        if i % 2 == 0:          # 이쪽 목으로 넘어온 다발
            D = .34 + .16 * t + R.uniform(-.03, .05)
            lock([b - o * .06, b + o * .045 + V((.0, -.05, .025)), b - o * .05 + V((.02, -.125 - .05 * t, -.06)), b - o * .15 + V((.055, -.160 - .085 * t, -.18)), b - o * .17 + V((.12, -.170 - .10 * t, -.18 - D * .45)), b - o * .10 + V((.21 + .03 * sw(1), -.165 - .10 * t, -.18 - D))], 14, .034, .0058)
    for i in range(90):          # 이마갈기
        b = H(-.02 + R.uniform(-.03, .05), R.uniform(-.06, .06), .145); w = R.uniform(-1, 1); tube([b, b + n * .06 + d * .05, H(.13, -.03 + .05 * w, .165), H(.26 + .06 * w, -.045 + .06 * w, .135 + .02 * w), H(.38 + .06 * w, -.06 + .06 * w, .130)], lambda v: .0062 * (1 - v) ** .6 + .001, R.choice(hair), 5, .5, 14)
    # 굴레: 붉은 가죽에 금 단추
    lea = mat("bridle", "#5e1410", 0, .5, worn=("#a04430", .4), dirt=("#1f0503", .6)); au = M("gold")

    def ring(u, w0, w1, r=.012, a0=0, a1=360):
        c = H(u, 0, w0); pts = []
        for k in range(49): an = math.radians(a0 + (a1 - a0) * k / 48); q = n * math.cos(an) + V((0, math.sin(an), 0)); pts.append(F.hit(c + q * .42, c, .010))
        tube(pts, r, lea, 8, 1.9); return pts
    ring(.62, -.055, 0); ring(.115, 0, 0, .0115, -84, 84); a = []
    for s in (-1, 1):
        ck = [F.hit(H(u, s * .40, w), H(u, 0, w), .010) for u, w in [(.62, -.045), (.52, -.050), (.42, -.045), (.32, -.030), (.22, -.012), (.14, .012), (.07, .040), (.02, .07)]]; tube(ck, .0115, lea, 8, 1.7, 40)
        for u, w, r in ((.62, -.045, .040), (.115, .020, .034)): p = F.hit(H(u, s * .40, w), H(u, 0, w), .014); o = ball(r, p, au, (1, .42, 1), 3); ball(r * .42, p + V((0, s * r * .40, 0)), M("jade"), (1, .6, 1), 3)
    p = F.hit(H(.33, 0, .4), H(.33, 0, 0), .012); q = [F.hit(H(u, 0, .4), H(u, 0, 0), .010) for u in (.13, .2, .28, .36, .44, .52, .60)]; tube(q, .0105, lea, 8, 1.7, 30); o = ball(.048, p, au, (1, 1, 1), 3); o.scale = (.55, 1, 1); o.rotation_euler = (0, math.radians(43), 0)
    c = H(.60, 0, -.13); rope([F.hit(H(.62, -.4, -.06), H(.62, 0, -.06)), c + V((.10, -.16, -.10)), c + V((.42, -.26, -.18)), c + V((.80, -.34, -.10)), c + V((1.10, -.40, -.30))], .0105, M("cord"), 90, 3, 20)
    stage(2.36, 4, 24, (.42, 0, -.20), key=1.15, warm=.75, rim=2.1); shoot("black_horse", 2.0, wash=False, line=.8, grade=(1.15, 1.12), fade=(.70, 1.0, .16))


def mohist_plan():
    """묵가의 쇠뇌 그림: 비단에 그린 짜임새와 청동 쇠뇌틀(弩機)"""
    def d(im, dr):
        q = random.Random(3); I = "#241a14"; w = lambda *p, k=5, c=I: dr.line(p, fill=c, width=k, joint="curve")
        for i in range(2600): x, y = q.randrange(1400), q.randrange(920); dr.line([x, y, x + q.randrange(2, 14), y], fill=q.choice(["#d8c79d", "#cdb98a", "#e2d4b0"]), width=1)
        for x in range(60, 1400, 110): dr.line([x, 40, x, 880], fill="#b7a274", width=2)
        dr.rectangle([34, 34, 1366, 886], outline="#8c1c16", width=7); dr.rectangle([48, 48, 1352, 872], outline="#8c1c16", width=2)
        # 위에서 본 틀: 활 셋을 겹치고 살 열을 문다
        for k, (x0, b) in enumerate(((210, 250), (290, 210), (370, 170))):
            pts = [(x0 + 95 * (1 - abs(t) ** 1.7) - 40 * abs(t) ** 5, 300 + t * b) for t in [i / 20 - 1 for i in range(41)]]; w(*pts, k=13); w(*[(x + 11, y) for x, y in pts], k=3); w(pts[0], (560 + k * 22, 300), pts[-1], k=3, c="#5b1512")
        dr.rectangle([240, 268, 980, 332], outline=I, width=6)
        for i in range(10): y = 274 + i * 5.8; w((180 - i % 3 * 22, y), (640, y), k=2); dr.polygon([(150 - i % 3 * 22, y), (184 - i % 3 * 22, y - 5), (184 - i % 3 * 22, y + 5)], fill="#7d1a15")
        for x in (690, 900): dr.ellipse([x - 36, 264, x + 36, 336], outline=I, width=6); w((x, 236), (x, 364), k=5); w((x - 64, 300), (x + 64, 300), k=5)
        # 옆에서 본 방아쇠
        dr.rounded_rectangle([520, 610, 1130, 700], 12, outline=I, width=7); dr.polygon([(742, 610), (760, 520), (806, 520), (826, 610)], outline=I, width=7); dr.polygon([(858, 610), (876, 452), (902, 452), (930, 610)], outline=I, width=7); dr.polygon([(812, 700), (836, 850), (872, 850), (880, 700)], outline=I, width=7)
        for x, y in ((775, 655), (900, 655), (846, 690)): dr.ellipse([x - 15, y - 15, x + 15, y + 15], fill="#7d1a15", outline=I, width=5)
        for i in range(12): w((540 + i * 48, 716), (540 + i * 48, 730 + (12 if i % 3 == 0 else 0)), k=3)
        for t, x, y, s in (("弩", 1130, 150, 118), ("機", 1130, 280, 118), ("牙", 716, 500, 58), ("望", 950, 470, 54), ("山", 950, 526, 54), ("懸", 920, 780, 54), ("刀", 920, 836, 54), ("郭", 1180, 655, 58), ("弦", 610, 180, 54), ("臂", 1030, 300, 54)): dr.text((x, y), t, font=font(s), fill=I, anchor="mm")
        w((742, 520), (716, 526), k=2); dr.rectangle([1225, 700, 1315, 790], fill="#a3211a"); dr.text((1270, 745), "墨", font=font(74), fill="#f0dfb8", anchor="mm")
    im = ink(1400, 920, d, "plan", "#dccca4"); sheet = mat("sheet", "#dccca4", 0, .6, img=im, sheen=.3, dirt=("#5a4424", .5))

    def f(u, v):
        x, y = -1.04 + 2.02 * u, (v - .5) * 1.34; z = .018 * math.sin(u * 9 + v * 3) + .016 * math.sin(v * 8 - u * 4) + .05 * max(0, v - .86) * 7 * max(0, .5 - abs(u - .72)) * 2 + .10 * max(0, .10 - u) * 6
        return V((x, y, z + .03))
    grid(f, 90, 60, sheet, thick=.006)
    for x, s in ((-1.07, 1), (1.01, -1)):          # 두 끝의 두루마리 막대
        o = lathe([(0, -.72), (.060, -.72), (.064, -.70), (.064, .70), (.060, .72), (0, .72)], mat("sheet2", "#d3c192", 0, .6, sheen=.3), 40); o.rotation_euler = (math.pi / 2, 0, 0); o.location = (x, 0, .066)
        for y in (-1, 1): q = lathe([(0, .0), (.030, .0), (.046, .012), (.050, .035), (.046, .058), (.030, .070), (.034, .085), (0, .095)], M("red"), 32); q.rotation_euler = (-math.pi / 2 * y, 0, 0); q.location = (x, y * .72, .066)
    # 청동 쇠뇌틀: 옆으로 눕혀 짜임새가 다 보이게
    with since() as g:
        bz = M("bronze"); slab([(-.33, -.06), (.33, -.06), (.33, .06), (-.33, .06)], .15, bz, .012); slab([(-.305, -.040), (.305, -.040), (.305, .040), (-.305, .040)], .165, mat("bronze2", "#5a4222", .9, .5, spots=(9, "#3f6a58", .5)), .004)
        slab([(-.150, .03), (-.135, .165), (-.085, .185), (-.060, .150), (-.050, .03)], .060, bz, .010); slab([(.055, .03), (.050, .30), (.066, .350), (.100, .345), (.118, .28), (.135, .03)], .060, bz, .010); slab([(-.055, -.02), (-.040, -.24), (-.010, -.33), (.036, -.33), (.052, -.24), (.050, -.02)], .060, bz, .012)
        for x, z in ((-.10, .0), (.095, .0), (0, -.035)): q = lathe([(0, -.115), (.024, -.115), (.030, -.105), (.030, .105), (.024, .115), (0, .115)], M("gold"), 28); q.rotation_euler = (math.pi / 2, 0, 0); q.location = (x, 0, z)
        for i in range(5): slab([(.058, .13 + i * .036), (.112, .13 + i * .036), (.112, .138 + i * .036), (.058, .138 + i * .036)], .066, M("gold"), 0)
    group(g.objs, (.60, -.40, .16), (-90, 0, 0), 1.0).rotation_euler = (math.radians(-90), 0, math.radians(-14))
    stage(2.72, 48, 12, (0, 0, .05), key=.95); shoot("mohist_plan", 2.7, soft=.5)


def salve():
    """떠돌이 의원의 고약: 호리병과 고약 단지"""
    gd = mat("gourd", "#b0601f", 0, .24, spots=(2.4, "#d99a4a", .55), streak=((5, 5, 1.2), "#7c3c12", .5), coat=.8, dirt=("#3a1a08", .5)); pr = [(0, 0), (.10, .002), (.24, .03), (.345, .12), (.385, .26), (.360, .40), (.270, .53), (.165, .625), (.135, .675), (.160, .735), (.215, .82), (.232, .91), (.205, 1.00), (.140, 1.075), (.088, 1.12), (.072, 1.17), (.074, 1.215), (.066, 1.225), (0, 1.225)]
    p = spline([(r, 0, z) for r, z in pr], 110); g1 = lathe([(max(0, q.x), q.z) for q in p], gd, 96); lathe([(0, 1.215), (.056, 1.215), (.060, 1.24), (.052, 1.30), (.060, 1.335), (.040, 1.365), (0, 1.37)], M("red"), 36)
    rope([V((.152 * math.cos(a), .152 * math.sin(a), .665 + .012 * math.sin(a))) for a in [k / 20 * math.tau for k in range(21)]], .017, M("cord"), 120, 3, 18); rope([V((.158 * math.cos(a), .158 * math.sin(a), .690 + .010 * math.cos(a))) for a in [k / 20 * math.tau for k in range(21)]], .015, M("cord"), 120, 3, 18)
    rope([(.10, -.14, .67), (.20, -.27, .60), (.27, -.36, .46), (.27, -.40, .36)], .014, M("cord"), 70, 3, 9); tassel((.27, -.40, .32), .26, .046, M("redsilk")); rope([(-.08, -.12, .68), (-.20, -.10, .86), (-.24, .0, 1.12), (-.06, .02, 1.40), (.10, 0, 1.30), (.066, 0, 1.20)], .012, M("cord"), 90, 3, 14)
    # 종이쪽지: 약(藥)
    im = ink(300, 420, lambda im, dr: (dr.rectangle([14, 14, 285, 405], outline="#8c1c16", width=8), dr.text((150, 210), "藥", font=font(230), fill="#1b120d", anchor="mm")), "tag", "#ead9b2"); t = mat("tag", "#ead9b2", 0, .8, img=im); grid(lambda u, v: V((math.sin((u - .5) * 1.02) * .392, -math.cos((u - .5) * 1.02) * (.392 - .10 * (v - .45) ** 2), .11 + v * .36)), 20, 20, t, thick=.004)
    pot = lathe([(0, 0), (.13, 0), (.175, .03), (.20, .09), (.195, .14), (.185, .155), (.172, .150), (.168, .120), (0, .118)], M("black"), 64); pot.location = (-.52, -.34, 0); lathe([(.197, .100), (.204, .104), (.204, .116), (.197, .120)], M("gold"), 64).location = (-.52, -.34, 0); im2 = grid(lambda u, v: V((v * .166 * math.cos(u * math.tau), v * .166 * math.sin(u * math.tau), .128 + .016 * math.sin(v * 7 + u * 12.566) * v + .035 * (1 - v) ** 2)), 60, 24, mat("paste", "#33481f", 0, .22, spots=(7, "#5a6d2c", .5), coat=.9), True); im2.location = (-.52, -.34, 0)
    s = group([slab([(-.018, 0), (.018, 0), (.022, .34), (.046, .42), (.040, .50), (0, .53), (-.040, .50), (-.046, .42), (-.022, .34)], .016, M("wood"), .006)], (-.50, -.32, .13), (0, 0, 0)); s.rotation_euler = (math.radians(180 + 14), math.radians(-34), 0); s.location = (-.26, -.22, .46)
    lf = mat("leafh", "#4d6b2f", 0, .5, streak=((30, 30, 4), "#2f4a1e", .6), sheen=.2)
    for k, (x, y, a) in enumerate(((.34, -.50, 18), (.42, -.42, -10), (.36, -.56, 48), (.46, -.54, -34), (-.66, .02, 158), (-.62, -.02, 122))):
        c, q = math.cos(math.radians(a)), math.sin(math.radians(a)); grid(lambda u, v: V((x + c * v * .34 - q * (u - .5) * .14 * math.sin(math.pi * v ** .8), y + q * v * .34 + c * (u - .5) * .14 * math.sin(math.pi * v ** .8), .014 + .05 * math.sin(math.pi * v) + .10 * abs(u - .5) * math.sin(math.pi * v))), 9, 18, lf, thick=.004); tube([(x - c * .10, y - q * .10, .012), (x, y, .016), (x + c * .17, y + q * .17, .066), (x + c * .34, y + q * .34, .014)], .0055, mat("stem", "#7a6a34", 0, .6), 6, n=14)
    stage(1.90, 17, 0, (-.02, 0, .60), key=1.0); shoot("salve", 1.86)


def wall_books():
    """벽 속의 책: 허문 흙벽 안쪽에 숨은 죽간 두루마리"""
    er = [mat("brick%d" % i, c, 0, .95, spots=(5, "#6e4f30", .5), dirt=("#2c1b0f", .95), worn=("#c9a878", .3), bump=(14, .9)) for i, c in enumerate(["#98734a", "#8a6640", "#a58157"])]
    for r in range(7):
        for c in range(-1, 6):
            x = -1.16 + c * .46 + (.23 if r % 2 else 0); z = .09 + r * .185; hole = ((x + .02) / .60) ** 2 + ((z - .60) / .43) ** 2 < 1.0
            if hole or x < -1.02 or x > 1.02 or (r == 6 and R.random() < .4) or (abs(x) > .88 and R.random() < .35): continue
            bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); bmesh.ops.subdivide_edges(bm, edges=bm.edges, cuts=7, use_grid_fill=True)
            for v in bm.verts: q = V((v.co.x * .44, v.co.y * .30, v.co.z * .172)); k = max(abs(v.co.x), abs(v.co.y), abs(v.co.z)); q -= v.co.normalized() * max(0, v.co.length - .62) * .10; q += v.co.normalized() * noise.fractal(q * 7 + V((c, r, 0)), 1, 2, 4) * .022; v.co = q
            me = bpy.data.meshes.new("b"); bm.to_mesh(me); bm.free(); o = put(me, R.choice(er)); o.location = (x, R.uniform(-.02, .02), z); o.rotation_euler = (0, 0, R.uniform(-.03, .03))
    back = box((1.5, .04, 1.1), (0, .34, .55), mat("dark", "#1c130c", 0, 1.), .01)
    for i in range(26): ball(R.uniform(.025, .075), (R.uniform(-.75, .75), R.uniform(-.46, -.20), .025), R.choice(er), (1, 1, .75), 3, .02, 5)
    box((1.0, .40, .06), (0, .08, .22), M("wood"), .012)

    def roll(at, r, ln, tone, turn=0, tie=True):
        with since() as g:
            m = mat("slipr" + tone, tone, 0, .6, streak=((70, 2, 70), "#6f4a1e", .7), dirt=("#2a1808", .9), worn=("#e0c085", .5)); a, q = 0., r
            while q > .030: o = box((.034, ln * R.uniform(.985, 1.0), .010), (math.cos(a) * q, R.uniform(-.008, .008), math.sin(a) * q), m, .003, (0, -a + math.pi / 2, 0)); a += .037 / q; q -= .037 / q * .0145 / math.tau * 1.05
            if tie:
                for y in (-ln * .30, ln * .28): tube([V((math.cos(b) * (r + .010), y + .004 * math.sin(b * 3), math.sin(b) * (r + .010))) for b in [k / 28 * math.tau for k in range(29)]], .010, M("cord"), 7)
        return group(g.objs, at, (0, 0, turn))
    roll((-.27, -.02, .385), .130, .62, "#b98c4c", 4); roll((.02, -.05, .380), .125, .60, "#a97a3c", -3); roll((.30, .0, .385), .130, .62, "#c29a5c", 6); roll((-.12, -.06, .610), .125, .60, "#c09552", -5); roll((.17, .0, .615), .128, .60, "#a87838", 3); roll((.03, .0, .835), .115, .58, "#b88a48", 0)
    roll((.62, -.52, .135), .130, .62, "#c49a58", 68)
    stage(2.50, 13, -10, (.0, 0, .54), key=1.05); shoot("wall_books", 2.5)


def tiger_skin():
    """흰 호랑이 가죽: 털을 한 올씩 심는다"""
    st = .010; X, Y = np.meshgrid(np.arange(-1.16, 1.42, st), np.arange(-.86, .86, st), indexing="ij")
    ell = lambda c, r: (np.hypot((X - c[0]) / r[0], (Y - c[1]) / r[1]) - 1) * min(r)

    def cap(a, b, ra, rb):
        a, b = np.float32(a), np.float32(b); q = b - a; t = np.clip(((X - a[0]) * q[0] + (Y - a[1]) * q[1]) / (q @ q), 0, 1); return np.hypot(X - a[0] - q[0] * t, Y - a[1] - q[1] * t) - (ra + (rb - ra) * t)
    f = np.full(X.shape, 9.)

    def add(g, k=.10):
        nonlocal f
        h = np.clip(.5 + .5 * (g - f) / k, 0, 1); f = g * (1 - h) + f * h - k * h * (1 - h)
    for g in (ell((.08, 0), (.60, .32)), ell((-.26, 0), (.26, .36)), ell((.48, 0), (.26, .34))): add(g)
    for s in (-1, 1): add(cap((-.34, s * .26), (-.60, s * .66), .115, .085)); add(ell((-.62, s * .70), (.105, .10)), .05); add(cap((.52, s * .24), (.84, s * .60), .125, .085)); add(ell((.88, s * .64), (.10, .105)), .05)
    tl = spline([(.66, 0, 0), (.88, .03, 0), (1.05, -.06, 0), (1.20, .04, 0), (1.34, -.02, 0)], 26)
    for a, b in zip(tl, tl[1:]): add(cap(a[:2], b[:2], .050, .048), .04)
    body = f.copy(); add(ell((-.77, 0), (.215, .262)), .07); add(ell((-.96, 0), (.135, .128)), .05); dist = np.clip(-f, 0, .09) / .09
    hx, hy = X + .78, Y; head = np.exp(-((hx / .21) ** 2 + (hy / .20) ** 2) ** 1.5); z = .055 * dist ** .6 + .030 * np.sin(X * 7 + 1) * np.sin(Y * 6 + 2) * dist + .150 * head + .085 * np.exp(-(((X + .965) / .115) ** 2 + (Y / .088) ** 2) ** 1.6) - .035 * np.exp(-(((X + .86) / .05) ** 2 + ((np.abs(Y) - .10) / .04) ** 2)) + .02 * np.exp(-(((X + .84) / .05) ** 2 + ((np.abs(Y) - .105) / .05) ** 2))
    z = np.where(f < 0, z, 0); ii = -np.ones(X.shape, int); ins = f < 0; ii[ins] = np.arange(ins.sum()); vs = np.stack([X[ins], Y[ins], z[ins]], 1); q = np.stack([ii[:-1, :-1], ii[1:, :-1], ii[1:, 1:], ii[:-1, 1:]], -1).reshape(-1, 4); q = q[(q >= 0).all(1)]
    me = bpy.data.meshes.new("hide"); me.from_pydata(vs.tolist(), [], q.tolist()); put(me, mat("skin", "#cfc8bb", 0, .8)).modifiers.new("s", "SOLIDIFY").thickness = .012
    rs = np.random.RandomState(2); N = 46000 if DRAFT else 120000; pick = rs.randint(0, len(vs), N); P = vs[pick] + np.c_[rs.uniform(-st, st, (N, 2)), np.zeros(N)] * .6; gx, gy = np.gradient(f, st); zx, zy = np.gradient(z, st); I = np.argwhere(ins)[pick]; ex, ey = gx[I[:, 0], I[:, 1]], gy[I[:, 0], I[:, 1]]; edge = np.clip(1 + f[I[:, 0], I[:, 1]] / .10, 0, 1); isH = P[:, 0] < -.56
    flow = np.c_[np.where(isH, .35, 1.0) + ex * edge * .8, ey * (.35 + .9 * edge), .42 - .22 * edge]; flow[isH] = np.c_[(P[isH, 0] + 1.02) * 2.2, P[isH, 1] * 2.6, np.full(isH.sum(), .35)]; slope = np.c_[-zx[I[:, 0], I[:, 1]], -zy[I[:, 0], I[:, 1]], np.ones(N)]; slope /= np.linalg.norm(slope, axis=1, keepdims=True); flow = flow / np.linalg.norm(flow, axis=1, keepdims=True) + slope * .30
    # 무늬: 등뼈에서 옆구리로 흐르는 먹 줄, 이마의 임금 왕(王)
    x, y = P[:, 0], P[:, 1]; ay = np.abs(y); nz = np.array([noise.noise(V((a * 2.6, b * 2.6, 3.3))) for a, b in zip(x[:: 1], y)]) if N < 200000 else 0; nz2 = np.array([noise.noise(V((a * 7, b * 7, 9.1))) for a, b in zip(x, y)])
    w = np.sin((x + .16 * ay + nz * .11) * 34 + np.sign(y) * 1.1 * (nz > 0)); on = w > (.42 - .50 * np.clip(ay / .34, 0, 1) + .55 * (ay < .035) + .35 * nz2); legs = body[I[:, 0], I[:, 1]] < 0; far = ay > .40; on = np.where(far, np.sin((ay * 1.0 + nz * .06) * 46) > .25, on); on = np.where(x > .72, np.where(ay < .20, np.sin(x * 44) > -.05, on), on)
    r = np.hypot((x + .80), y); u, v = -(x + .80), ay          # 얼굴: u 앞쪽(코) · v 옆
    king = ((np.abs(x + .632) < .020) & (ay < .096)) | ((np.abs(x + .692) < .017) & (ay < .066)) | ((np.abs(x + .752) < .018) & (ay < .086)) | ((ay < .018) & (x > -.752) & (x < -.630)); cheek = (ay > .112) & (np.sin((x * .9 + ay * .55) * 50) > .12) & (x > -.96); brow = (np.abs(np.hypot((x + .866) * 1.0, ay - .096) - .058) < .020) & (x > -.895); eyeb = np.hypot((x + .868) / .8, ay - .092) < .046; line = (np.abs(ay - .040 - .10 * np.clip(-.86 - x, 0, 1)) < .008) & (x < -.80) & (x > -.93); spots = (np.sin(x * 210) * np.sin(ay * 210) > .72) & (x < -.955) & (ay > .035); mask = king | cheek | brow | eyeb | line | spots; on = np.where(isH, mask, on)
    white = np.float32([.86, .85, .82]) * rs.uniform(.86, 1.06, (N, 1)); cream = np.float32([.70, .60, .46]); k = np.clip(.42 - ay * 1.5, 0, .30)[:, None] * (~isH)[:, None]; col = white * (1 - k) + cream * k; col = np.where(on[:, None], np.float32([.020, .021, .026]) * rs.uniform(.6, 1.8, (N, 1)), col); muz = (((x + .965) / .09) ** 2 + (y / .10) ** 2 < 1)
    fur(P, flow, col, np.where(isH, np.where(muz, .009, np.where(np.abs(P[:, 1]) > .17, .034, .015)), .062) * (1 - .25 * edge), .0026, 5, .45, wild=.20)
    au = mat("tigereye", "#d89a1c", 0, .08, coat=1., glow=("#d89a1c", .15))
    for s in (-1, 1):
        zz = lambda a, b: float(z[int(round((a + 1.16) / st)), int(round((b + .86) / st))])
        ball(.041, (-.866, s * .092, zz(-.868, s * .092) + .002), mat("eyerim", "#08080a", 0, .5), (1, 1.05, .8), 3); ball(.032, (-.874, s * .092, zz(-.868, s * .092) + .014), au, (1, 1, .8), 3); ball(.0140, (-.892, s * .092, zz(-.868, s * .092) + .036), mat("pupil", "#050404", 0, .1, coat=1.), (.7, .7, .6), 3)
        with since() as g:
            grid(lambda u, v: V(((u - .5) * .15 * (1 - v ** 1.8) ** .6, .030 * math.sin(u * math.pi) * (1 - v), v * .115)), 14, 12, mat("ear", "#1a1a1d", 0, .8, sheen=.8), thick=.014); grid(lambda u, v: V(((u - .5) * .10 * (1 - v ** 1.8) ** .6, -.012 + .026 * math.sin(u * math.pi) * (1 - v), .008 + v * .082)), 12, 10, mat("earin", "#d9c9b8", 0, .9, sheen=.8), thick=.004)
        group(g.objs, (-.655, s * .150, zz(-.66, s * .13) - .005), (18, 0, 90 - s * -34 if s > 0 else 90 - 34), 1.12)
        for i in range(7): b = V((-1.005, s * (.055 + .005 * i), zz(-1.0, s * .05) - .015 + .010 * (i % 3))); tube([b, b + V((-.03, s * .10, .025 + .01 * (i % 3))), b + V((.02 + .01 * i, s * .22, .03 - .012 * i))], lambda t: .0026 * (1 - t) + .0004, mat("whisker", "#f4f0e6", 0, .4), 5, n=12)
    ball(.036, (-1.035, 0, float(z[int((-1.030 + 1.16) / st), 86])+.006), mat("nose", "#59282a", 0, .35, coat=.5), (.72, 1.12, .66), 3)
    for q in range(2): tube([(-1.060, 0, .10), (-1.066, (1 - 2 * q) * .030, .078), (-1.045, (1 - 2 * q) * .070, .074)], .0085, mat("lip", "#120b0d", 0, .5), 6, n=10); tube([(-1.056, (1 - 2 * q) * .040, .082), (-1.066, (1 - 2 * q) * .041, .052), (-1.070, (1 - 2 * q) * .040, .022)], lambda v: .0125 * (1 - v) ** .7 + .001, mat("fang", "#efe6cf", 0, .3, coat=.5), 8, n=10)
    for sx, sy in ((-.62, -.70), (-.62, .70), (.88, -.64), (.88, .64)):          # 발톱
        for i in range(4): a = math.atan2(sy, sx * (1.2 if sx < 0 else .5)) + (i - 1.5) * .36; b = V((sx + math.cos(a) * .098, sy + math.sin(a) * .098, .030)); tube([b, b + V((math.cos(a) * .030, math.sin(a) * .030, .010)), b + V((math.cos(a) * .052, math.sin(a) * .052, -.014))], lambda t: .010 * (1 - t) + .001, mat("claw", "#2c2622", 0, .25, coat=.6), 6, n=8)
    stage(2.26, 60, -62, (.0, 0, .02), key=1.05, warm=.8); shoot("tiger_skin", 2.4, line=.7, inner=.5)


def rice_ball():
    """식지 않는 주먹밥: 연잎 위의 세 덩이"""
    g = mat("rice", "#fdf8ec", 0, .26, sss=.5, coat=.35); bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1); gv = np.array([v.co[:] for v in bm.verts]) * (.0195, .0195, .033); gf = np.array([[v.index for v in f.verts] for f in bm.faces]); bm.free(); rs = np.random.RandomState(1)

    def lump(c, r, sq, n):
        ball(r * .955, c, mat("ricein", "#efe6d2", 0, .7), sq, 4, .015, 4); vs, fs = [], []
        for i in range(n):
            z = 1 - 2 * (i + .5) / n; a = i * 2.39996; q = math.sqrt(1 - z * z); p = V((q * math.cos(a), q * math.sin(a), z)); t = V(rs.normal(0, 1, 3)); t = (t - p * t.dot(p)).normalized(); t = (t + p * rs.uniform(-.25, .45)).normalized(); M3 = np.array(t.to_track_quat("Z", "Y").to_matrix()); k = r * (1 + .5 * .03 * noise.noise(p * 3)) * rs.uniform(.965, 1.02); b = np.array([p.x * sq[0], p.y * sq[1], p.z * sq[2]]) * k + np.array(c); fs.append(gf + len(vs) * len(gv)); vs.append(gv @ M3.T * rs.uniform(.85, 1.15) + b)
        me = bpy.data.meshes.new("rice"); me.from_pydata(np.concatenate(vs).tolist(), [], np.concatenate(fs).tolist()); put(me, g)
    n = 620; lump((-.33, .02, .30), .33, (1, .95, .88), n); lump((.36, .06, .28), .32, (1, .95, .86), n); lump((.04, -.36, .28), .325, (1.02, .95, .86), n)
    for i in range(22): a = rs.uniform(0, 6.28); q = rs.uniform(.62, .84); o = ball(.0125, (math.cos(a) * q, math.sin(a) * q * .9 - .05, .055), g, (1, 1, 2.4), 2); o.rotation_euler = (1.4, a, 0)

    def vein(im, dr):
        c = (600, 600)
        for i in range(900): a = R.random() * 6.28; q = R.randrange(20, 600); dr.line([c[0] + math.cos(a) * q, c[1] + math.sin(a) * q, c[0] + math.cos(a) * (q + 40), c[1] + math.sin(a) * (q + 40)], fill=R.choice(["#3f6a35", "#4d7a3e", "#345b2e"]), width=3)
        for k in range(19):
            a = k / 19 * math.tau; dr.line([c[0], c[1], c[0] + math.cos(a) * 600, c[1] + math.sin(a) * 600], fill="#a5bd74", width=7)
            for s in (-1, 1): b = a + s * .16; dr.line([c[0] + math.cos(a) * 300, c[1] + math.sin(a) * 300, c[0] + math.cos(b) * 600, c[1] + math.sin(b) * 600], fill="#8fae66", width=4)
    im = ink(1200, 1200, vein, "lotus", "#446f39"); lf = mat("lotus", "#446f39", 0, .42, img=im, sheen=.3, coat=.15)
    o = grid(lambda u, v: V((v * 1.05 * math.cos(u * math.tau) * (1 + .05 * math.sin(u * 19 * 3.1416)), v * .98 * math.sin(u * math.tau) * (1 + .05 * math.sin(u * 19 * 3.1416 + 1)), .02 + v ** 3 * (.13 + .085 * math.sin(u * math.tau * 4 + .6) + .045 * math.sin(u * math.tau * 9)))), 160, 40, lf, True, .008); l = o.data.uv_layers[0]
    for p in o.data.polygons:
        for li in p.loop_indices: q = o.data.vertices[o.data.loops[li].vertex_index].co; l.data[li].uv = (q.x / 2.2 + .5, q.y / 2.1 + .5)
    stage(2.34, 33, 0, (0, 0, .20), key=1.0, warm=.8); shoot("rice_ball", 2.4, inner=.22, steam=((.38, .30, .20, .022), (.52, .27, .24, .026), (.64, .31, .18, .020)))


def handan_shoes():
    """한단의 신: 코가 둘로 들린 비단신(雙尖翹頭履)"""
    sk = mat("shoe", "#1c4a63", 0, .36, sheen=.6, streak=((40, 40, 40), "#143849", .5), dirt=("#0a1a24", .5), bump=(120, .06)); lin = mat("lining", "#9c241c", 0, .6, sheen=.5); sole = mat("sole", "#e4dcc8", 0, .8, streak=((3, 3, 90), "#b8a987", .8)); tr = mat("trim", "#141416", 0, .4, sheen=.4); au = M("gold")

    def shoe(at, turn, tilt=0):
        L = 1.42; wd = lambda t: (.165 + .060 * math.sin(min(1, t * 1.25) * math.pi * .92) + .035 * t * (1 - t) * 2 - .05 * max(0, t - .86) * 3) * (math.sqrt(max(0, 1 - (1 - t / .10) ** 2)) if t < .10 else 1) * (math.sqrt(max(0, 1 - ((t - .88) / .12) ** 2 * .90)) if t > .88 else 1); ht = lambda t: (.40 - .12 * t if t < .42 else .3496 - .215 * ((t - .42) / .58) ** .85) * (1 - .45 * max(0, (t - .9) / .1) ** 2); lift = lambda t: .30 * max(0, t - .74) ** 2 * 6.5; op = lambda t: math.radians(76) * (1 - max(0, (t - .30) / .26)) ** .5 if t < .56 else 0.0

        def pt(u, v):
            t = v; o = op(t); a = math.pi / 2 + o + u * (math.tau - 2 * o); c, s = math.cos(a), math.sin(a); e = .66; w, h = wd(t), ht(t); k = 0 if t >= 1 else 1
            return V((abs(c) ** e * math.copysign(1, c) * w * k, (t - .5) * L, h * .5 + abs(s) ** e * math.copysign(1, s) * h * .5 * (k or .5) + lift(t) + .045))

        def out(u, v, d=.007):          # 겉면에서 살짝 뜬 자리
            p = pt(u, v); a, b = pt(u + .004, v) - pt(u - .004, v), pt(u, min(.99, v + .004)) - pt(u, v - .004); n = a.cross(b); n.normalize(); n = n if n.dot(p - V((0, p.y, ht(v) * .5 + lift(v) + .045))) > 0 else -n; return p + n * d
        with since() as g:
            o = grid(pt, 48, 110, sk, name="shoe"); o.data.flip_normals(); s = o.modifiers.new("t", "SOLIDIFY"); s.thickness = .022; s.offset = -1; o.data.materials.append(lin); s.material_offset = 1; s.material_offset_rim = 1
            sx = lambda t: wd(min(max(t, .012), .97)) * 1.07; lay = [V((sg * sx(t), (t - .5) * L * 1.015, 0)) for sg, ts in ((1, [i / 40 for i in range(41)]), (-1, [i / 40 for i in range(40, -1, -1)])) for t in ts]          # 바닥: 겹겹이 누빈 흰 천
            for q in range(4):
                me = bpy.data.meshes.new("sole"); bm = bmesh.new(); vs = [bm.verts.new((p.x * (1.0 - .012 * (q % 2)), p.y, q * .013 + lift(p.y / L / 1.015 + .5))) for p in lay]; n = len(vs) // 2
                fs = [bm.faces.new((vs[i], vs[i + 1], vs[2 * n - 2 - i], vs[2 * n - 1 - i])) for i in range(n - 1)]; r = bmesh.ops.extrude_face_region(bm, geom=fs); bmesh.ops.translate(bm, vec=(0, 0, .0115), verts=[e for e in r["geom"] if isinstance(e, bmesh.types.BMVert)]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free(); put(me, sole, False)
            rimp = [pt(0, .004 + i / 60 * .555) for i in range(61)] + [pt(1, .004 + i / 60 * .555) for i in range(59, -1, -1)]; tube(rimp + [rimp[0]], .016, tr, 8)
            for s in (-1, 1): tip = V((s * .068, .5 * L - .05, ht(.97) * .80 + lift(.97) + .035)); tube([tip + V((0, -.17, -.045)), tip + V((s * .008, -.05, .012)), tip + V((s * .014, .045, .075)), tip + V((s * .008, .058, .165))], lambda v: .066 * (1 - v) ** .55 + .006, sk, 14, 1.0, 22); ball(.017, tip + V((s * .008, .058, .170)), au, sub=3)
            for s in (-1, 1):          # 금실 구름무늬
                for t0, r, u0 in ((.66, .105, .155), (.80, .080, .150), (.40, .070, .255), (.24, .060, .27)):
                    c = []
                    for i in range(34): q = i / 33; a = q * 1.5 * math.tau; rr = r * (1 - .84 * q); u = u0 + math.cos(a) * rr * .62; c.append(out(u if s < 0 else 1 - u, min(.97, t0 + math.sin(a) * rr * .62)))
                    tube(c, .0062, au, 6)
                tube([out((.335 if s < 0 else .665) + .012 * math.sin(i * .9), .05 + i * .0145) for i in range(60)], .0050, au, 6)
            tube([out(.0, .575 + i * .018) for i in range(17)], .0085, au, 6)
        e = group(g.objs, at, (0, tilt, turn)); return e
    shoe((-.30, .10, 0), 168 - 16); shoe((.34, .02, 0), 168 + 8)
    stage(2.02, 40, 0, (.02, -.02, .14), key=.95); shoot("handan_shoes", 2.0)


def counting_rods():
    """도주공의 산가지: 옻칠한 통과 붉고 검은 셈대"""
    bone, rd, bk = mat("bone", "#e6d7b4", 0, .34, streak=((60, 60, 3), "#b99a62", .5), coat=.3, dirt=("#6a4a20", .6)), mat("rodr", "#a61f17", 0, .26, coat=.9, worn=("#e06a4a", .5)), mat("rodb", "#17120f", 0, .24, coat=.9, worn=("#6a5038", .5))

    def rod(a, b, m, r=.021): a, b = V(a), V(b); o = box((r, r, (b - a).length), (a + b) / 2, m, .004); o.rotation_mode = "QUATERNION"; o.rotation_quaternion = (b - a).to_track_quat("Z", "Y"); return o
    lathe([(0, 0), (.225, 0), (.238, .012), (.238, .64), (.232, .655), (.212, .655), (.208, .64), (.208, .04), (0, .04)], M("black"), 90).location = (.42, .20, 0)
    for z, h in ((.02, .030), (.32, .018), (.62, .030)): lathe([(.236, z - h), (.246, z - h * .8), (.248, z), (.246, z + h * .8), (.236, z + h)], M("gold"), 90).location = (.42, .20, 0)
    for k in range(9):
        for z0, fl in ((.17, 1), (.47, -1)): a0 = k / 9 * math.tau; tube([V((.42 + math.cos(a0 + (p.x) / .24) * .2415, .20 + math.sin(a0 + (p.x) / .24) * .2415, p.z)) for p in curl((0, 0, z0), .062, 1.4, flip=fl)], .0055, M("red") if k % 2 else M("gold"), 6)
    for i in range(34): a, q = R.random() * 6.28, math.sqrt(R.random()) * .165; b = V((.42 + math.cos(a) * q, .20 + math.sin(a) * q, .05)); rod(b, b + V((math.cos(a) * q * .55, math.sin(a) * q * .55, R.uniform(.86, 1.00))), R.choice([bone, bone, rd, bk]))
    cl = grid(lambda u, v: V((-1.08 + 2.10 * u + .03 * math.sin(v * 7), -.80 + 1.20 * v + .02 * math.sin(u * 9), .010 + .014 * math.sin(u * 17 + v * 5) * math.sin(v * 9) + .02 * max(0, .06 - u) * 12)), 100, 60, mat("cloth", "#4a5a45", 0, .8, sheen=.6, bump=(150, .1), streak=((1, 60, 60), "#3c4a38", .4)), thick=.006)
    z = .040          # 놓인 셈: 6 · 7 · 2 · 8 (세로 · 가로로 번갈아)
    def digit(x, y, k, up, m):
        w, g = .30, .058; f5 = k > 5; n = k - 5 if f5 else k
        for i in range(n): o = (i - (n - 1) / 2) * g; (rod((x + o, y - w / 2, z), (x + o, y + w / 2, z), m) if up else rod((x - w / 2, y + o, z), (x + w / 2, y + o, z), m))
        if f5: (rod((x - w / 2, y + w / 2 + .035, z), (x + w / 2, y + w / 2 + .035, z), m) if up else rod((x, y + (n - 1) / 2 * g + .035, z), (x, y + (n - 1) / 2 * g + .035 + w * .8, z), m))
    digit(-.76, -.42, 6, True, rd); digit(-.38, -.46, 7, False, rd); digit(.0, -.42, 3, True, rd); digit(.40, -.46, 8, False, bk)
    rod((-.90, .02, z), (-.62, .22, z), bone); rod((-.56, -.02, z), (-.34, .24, z), bone); rod((-.80, .16, z + .022), (-.42, .10, z + .022), bk); rod((-.20, .10, z), (.06, .24, z), rd)
    rope([(.42, -.06, .30), (.30, -.12, .22), (.20, -.16, .08), (.12, -.10, .04), (.02, -.14, .035)], .012, M("cord"), 70, 3, 10); tassel((.655, -.02, .52), .22, .034, M("redsilk"))
    stage(2.40, 34, -6, (.0, -.04, .28), key=1.0); shoot("counting_rods", 2.4)


def horn_bow():
    """누번의 뿔활: 뿔과 힘줄을 겹친 활과 털 두른 살통"""
    horn = mat("horn", "#2a1a10", 0, .16, streak=((9, 9, 2), "#8a5a26", .7), coat=1.); sinew = mat("sinew", "#a8763c", 0, .5, streak=((60, 60, 3), "#6d4318", .7), dirt=("#2a1608", .6)); bone = mat("bonetip", "#e8dcc0", 0, .3, coat=.4, dirt=("#7a5a30", .6)); half = [(-.27, 0), (-.315, .17), (-.262, .40), (-.105, .64), (.052, .80), (.070, .92), (-.030, 1.08)]
    P = spline([(x, 0, -z) for x, z in reversed(half[1:])] + [(x, 0, z) for x, z in half], 121); L = len(P)
    with since() as g:
        nr = [(P[min(L - 1, i + 1)] - P[max(0, i - 1)]).normalized() for i in range(L)]; off = lambda k: [p + V((d.z, 0, -d.x)) * k for p, d in zip(P, nr)]; wd = lambda v: .064 - .034 * abs(v * 2 - 1) ** 2.2
        tube(off(.013), wd, horn, 16, .42, up=(1, 0, 0)); tube(off(-.013), lambda v: wd(v) * .98, sinew, 16, .40, up=(1, 0, 0))
        def wrap(a, b, m, r=.0062, step=1):
            q = []; n = int((b - a) * 14)
            for i in range(n * 12 + 1): t = a + (b - a) * i / (n * 12); k = min(L - 2, int(t)); p = P[k].lerp(P[k + 1], t - k); d = nr[k]; s = V((d.z, 0, -d.x)); an = i / 12 * math.tau; w = wd(t / (L - 1)); q.append(p + s * math.cos(an) * (w * .42 + .014) + V((0, 1, 0)) * math.sin(an) * (w + .003))
            tube(q, r, m, 5)
        for a, b in ((14, 16.5), (30, 32.5), (88, 90.5), (104, 106.5)): wrap(a, b, M("redsilk"))
        wrap(54, 66, M("leather"), .0075); 
        for s in (0, 1): q = P[:15] if s == 0 else P[-15:]; tube([p for p in q], lambda v, s=s: .034 - .010 * (v if s else 1 - v), bone, 12, .62, up=(1, 0, 0))
        a, b = P[4], P[-5]; tube([a + V((.03, 0, 0)), P[13] + V((.044, 0, 0)), P[60] + V((.365, 0, 0)), P[-14] + V((.044, 0, 0)), b + V((.03, 0, 0))], .0058, mat("string", "#e9dfc8", 0, .6), 6); wrap2 = [P[60] + V((.365, 0, z)) for z in (-.05, .05)]; tube(wrap2, .0095, M("redsilk"), 8)
    bow = group(g.objs, (-.24, -.12, .02), (0, 38, 0), .96)
    with since() as g:
        lea = mat("quiver", "#6a3b1e", 0, .46, spots=(6, "#4a2612", .5), worn=("#b57a44", .5), dirt=("#1c0d05", .7), bump=(60, .3)); lathe([(0, -.62), (.085, -.62), (.098, -.60), (.115, 0), (.128, .30), (.120, .30), (.105, .28), (0, .28)], lea, 56, squash=.72)
        for z in (-.52, -.08, .20): lathe([(.105 + .028 * (z + .52) / .8, z - .022), (.113 + .028 * (z + .52) / .8, z - .018), (.113 + .028 * (z + .52) / .8, z + .018), (.105 + .028 * (z + .52) / .8, z + .022)], M("bronze"), 56, squash=.74)
        rs = np.random.RandomState(3); n = 9000; an = rs.uniform(0, 6.283, n); z = rs.uniform(.21, .32, n); pts = np.c_[np.cos(an) * .127, np.sin(an) * .092, z]; dr = np.c_[np.cos(an) * .7, np.sin(an) * .7, np.where(z > .27, .8, -.9)]; fur(pts, dr, np.float32([.40, .30, .20]) * rs.uniform(.5, 1.5, (n, 1)), .055, .0022, 5, .3)
        for i in range(8):
            a, q = i / 8 * 6.28, .062 if i else 0; b = V((math.cos(a) * q, math.sin(a) * q * .7, .10)); t = b + V((math.cos(a) * .045, math.sin(a) * .04, .60 + .03 * (i % 3))); tube([b, t], .0082, M("bamboo"), 8); fc = [mat("fe0", "#ece6d8", 0, .8), mat("fe1", "#7a1813", 0, .8), mat("fe2", "#26262a", 0, .8)][i % 3]
            for k in range(3): d = V((math.cos(k * 2.094 + i), math.sin(k * 2.094 + i), 0)); up = (t - b).normalized(); me = bpy.data.meshes.new("fe"); me.from_pydata([t - up * .015, t - up * .19, t - up * .165 + d * .036, t - up * .03 + d * .044], [], [(0, 1, 2, 3)]); put(me, fc, False).modifiers.new("s", "SOLIDIFY").thickness = .003
    group(g.objs, (.38, .16, -.08), (0, 30, 0), 1.08)
    stage(2.12, 6, 0, (.02, 0, .10), key=1.05, rim=1.3); shoot("horn_bow", 2.1, wash=False)


def white_silk():
    """직실의 흰 비단: 마름모무늬를 넣은 비단 한 필과 북"""
    def d(im, dr):
        for y in range(-40, 1240, 80):
            for x in range(-60, 1260, 120):
                q = x + (60 if (y // 80) % 2 else 0); dr.polygon([(q, y - 37), (q + 55, y), (q, y + 37), (q - 55, y)], outline="#ffffff", width=9); dr.polygon([(q, y - 19), (q + 28, y), (q, y + 19), (q - 28, y)], fill="#ffffff"); dr.ellipse([q - 7, y - 6, q + 7, y + 6], fill="#000000")
    im = ink(1200, 1200, d, "damask", "#000000"); sk = mat("damask", "#e4dccb", 0, .3, rimg=(im, .20, .62), sheen=.5, coat=.18, dirt=("#a89a80", .4)); r0 = .20; c = V((0, .52, .215)); W = 1.60; sm = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(min(1, max(0, (x - a) / (b - a))))
    # 두루마리에서 풀려 나와 앞으로 흐르는 비단: 주름은 흐르는 쪽을 따라 눕는다
    sp = spline([c + V((0, math.cos(a), math.sin(a))) * (r0 + .012) for a in [math.radians(70 + i * 9) for i in range(11)]] + [V((0, .275, .150)), V((0, .215, .060)), V((0, .13, .022)), V((0, -.05, .016)), V((0, -.25, .016)), V((0, -.45, .016)), V((0, -.65, .016)), V((0, -.86, .014))], 150)
    def f(u, v):
        p = sp[round(v * 149)]; k = sm(.38, 1.0, v); g = 1 - .30 * k + .10 * k * k; ph = u * 4.6 + .55 * math.sin(v * 5.0) * k + .12 * math.sin(u * 7); h = (.5 + .5 * math.sin(ph * math.tau)) ** 1.35; big = .5 + .5 * math.sin(u * 5.2 + 1.1 + v * 3); side = .5 + .5 * math.cos(ph * math.tau)
        return V(((u - .5) * W * g + .030 * k * side + .34 * k ** 2 * math.sin(v * 2.4 - .5), p.y + .05 * k * math.sin(u * 4 + 2), p.z + k * (.150 * h * (.45 + .75 * big) * (1 - .35 * sm(.86, 1, v)) + .03 * big)))
    grid(f, 260, 150, sk, thick=.005)
    grid(lambda u, v: c + V(((u - .5) * W, math.cos(v * math.tau) * r0, math.sin(v * math.tau) * r0)), 12, 90, sk)
    for s in (-1, 1):
        cap = mat("capsilk", "#d8cfbb", 0, .5, sheen=.4); lathe([(0, 0), (r0, 0)], cap, 60).matrix_world = Matrix.Translation(c + V((s * W * .5, 0, 0))) @ Matrix.Rotation(math.pi / 2 * s, 4, "Y"); tube([c + V((s * (W * .5 + .002), math.cos(a) * (r0 - .0135 * a / math.tau * 1.0), math.sin(a) * (r0 - .0135 * a / math.tau))) for a in [i / 30 * math.tau for i in range(int(30 * 9.5))]], .0028, mat("spir", "#8f8266", 0, .8), 5)
        q = lathe([(0, 0), (.052, 0), (.066, .012), (.070, .05), (.062, .085), (.040, .100), (.046, .125), (.030, .150), (0, .155)], M("red"), 40); q.rotation_euler = (0, math.pi / 2 * s, 0); q.location = (s * W * .5, c.y, c.z); lathe([(.068, .042), (.076, .046), (.076, .058), (.068, .062)], M("gold"), 40).matrix_world = Matrix.Translation((s * W * .5, c.y, c.z)) @ Matrix.Rotation(math.pi / 2 * s, 4, "Y")
    for x in (-.42, .42): tube([c + V((x + .004 * math.sin(a * 2), math.cos(a) * (r0 + .020), math.sin(a) * (r0 + .020))) for a in [i / 40 * math.tau for i in range(41)]], .022, M("redsilk"), 8, .4)
    # 북(梭): 배 모양의 나무와 붉은 실
    with since() as g:
        grid(lambda u, v: V(((v - .5) * .50, math.cos(u * math.tau) * .058 * math.sin(math.pi * v) ** .62, math.sin(u * math.tau) * .042 * math.sin(math.pi * v) ** .62)), 30, 50, mat("shuttle", "#6a3a1c", 0, .3, streak=((2, 30, 30), "#3c1c0c", .8), coat=.7), True); box((.24, .062, .040), (0, 0, .026), mat("hollow", "#1e0f08", 0, .8), .010); q = lathe([(0, -.105), (.016, -.105), (.026, -.06), (.026, .06), (.016, .105), (0, .105)], M("redsilk"), 24); q.rotation_euler = (0, math.pi / 2, 0); q.location = (0, 0, .034)
        for s in (-1, 1): ball(.012, (s * .245, 0, 0), M("gold"), sub=3)
        tube([(.10, 0, .05), (.20, -.06, .02), (.30, -.02, -.02), (.42, -.08, -.03), (.55, .0, -.035), (.66, -.06, -.035)], .0045, M("redsilk"), 6, n=40)
    group(g.objs, (-.60, -.74, .07), (0, 0, 28), 1.25)
    stage(2.42, 31, -14, (.10, -.10, .14), key=.62, warm=.9, rim=1.3); shoot("white_silk", 2.4, inner=.6)


def yellow_stone():
    """누런 돌: 곡성산 아래, 이끼를 두르고 기다리던 돌"""
    rs = np.random.RandomState(11); pl = rs.normal(0, 1, (26, 3)); pl /= np.linalg.norm(pl, axis=1, keepdims=True); ds = rs.uniform(.66, 1.04, 26); bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=6, radius=1); vc = []
    for v in bm.verts: n = v.co.normalized(); k = pl @ np.array(n); q = np.where(k > .05, ds / np.maximum(k, .05), 9.); r = -np.log(np.exp(-np.minimum(q, 3) * 26).sum()) / 26; p = n * r; p += n * (noise.fractal(n * 2.2, 1, 2, 5) * .055 + noise.fractal(n * 9, 1, 2, 4) * .016 - max(0, .05 - abs(noise.noise(n * 2.6 + V((3, 1, 7))))) * .7); v.co = V((p.x * .74, p.y * .62, p.z * .72))
    zlo = -.44
    for v in bm.verts: v.co.z = max(v.co.z, zlo) - zlo
    me = bpy.data.meshes.new("rock"); bm.to_mesh(me); bm.free(); rk = mat("rock", "#8a6d34", 0, .70, spots=(2.3, "#b39650", .5), streak=((4, 4, 12), "#54390f", .8), worn=("#e6c677", .8), dirt=("#241703", .95), bump=(18, .85), coat=.05); o = put(me, rk)
    nv = len(me.vertices); co = np.empty(nv * 3, np.float32); no = np.empty(nv * 3, np.float32); me.vertices.foreach_get("co", co); me.vertex_normals.foreach_get("vector", no); co, no = co.reshape(-1, 3), no.reshape(-1, 3)          # 이끼: 위를 보는 데와 갈라진 틈에
    pick = rs.randint(0, nv, 160000); c, n = co[pick], no[pick]; q = np.array([noise.noise(V(p) * 3.1 + V((0, 0, 4))) for p in c]); keep = (n[:, 2] * .9 + q * 1.3 + (c[:, 0] < -.1) * .10 + (c[:, 2] < .10) * .45 > .98); c, n = c[keep], n[keep]; k = len(c); g = np.float32([[.075, .135, .030], [.13, .21, .045], [.21, .27, .07]])[rs.randint(0, 3, k)] * rs.uniform(.6, 1.3, (k, 1)); fur(c + rs.normal(0, .006, c.shape), n + np.float32([0, 0, .3]), g, .030, .0022, 4, .1, wild=.5)
    for i in range(7): a = [2.5, 3.0, 3.5, 5.6, 5.1, .3, 4.3][i]; q = [.86, .98, .82, .92, .84, .95, .80][i]; ball([.10, .055, .07, .085, .05, .06, .045][i], (math.cos(a) * q, math.sin(a) * q * .72, .03), rk if i % 2 else mat("peb", "#8d8778", 0, .7, spots=(6, "#6d6a60", .5), dirt=("#2a261e", .7), bump=(20, .4)), (1.2, 1, .72), 4, .03, 4)
    gr = [mat("gr%d" % i, c, 0, .5) for i, c in enumerate(["#4f6b2a", "#6f8a3a", "#a58f3c"])]
    for cx, cy, n in ((-.74, -.20, 22), (.70, -.16, 18), (.78, .10, 12), (-.60, .22, 12)):
        for i in range(n): a = R.random() * 6.28; l = R.uniform(.20, .46); b = V((cx + R.gauss(0, .06), cy + R.gauss(0, .04), 0)); s = V((math.cos(a), math.sin(a) * .7, 0)); tube([b, b + s * l * .18 + V((0, 0, l * .55)), b + s * l * .55 + V((0, 0, l * .92)), b + s * l * .95 + V((0, 0, l * .86))], lambda v: .0085 * (1 - v) ** .7 + .0008, R.choice(gr), 5, .35, 12)
    o = grid(lambda u, v: V((.30 + v * .24, -.62 + (u - .5) * .15 * math.sin(math.pi * v ** .85), .020 + .05 * math.sin(v * 3) + .12 * abs(u - .5))), 9, 16, mat("fall", "#a8481f", 0, .5, streak=((20, 20, 4), "#6d2a10", .6)), thick=.004)
    stage(2.36, 14, 0, (0, 0, .46), key=.80, warm=1.2, rim=1.3); shoot("yellow_stone", 2.1)


def bolang_hammer():
    """박랑사의 철퇴: 모래에서 나온 백스무 근의 쇠"""
    ir = M("iron")
    with since() as g:
        def f(u, v):          # 여덟 골이 진 쇳덩이
            z = -.30 + .62 * v; b = .175 + .125 * math.sin(math.pi * v) ** .62; b = b * (1 - max(0, (abs(v - .5) - .46) / .04) ** 2 * .98); a = u * math.tau; k = (u * 8) % 1; rib = 1 + .10 * abs(math.cos(a * 4)) ** .55 - .035; return V((math.cos(a) * b * rib, math.sin(a) * b * rib, z))
        grid(f, 160, 70, mat("ironh", "#3a3b3f", .92, .40, spots=(5, "#6a3c22", .38), worn=("#b4b9c0", .85), dirt=("#0c0b0b", .8), bump=(20, .55)), True)
        for z, r in ((-.235, .20), (.0, .315), (.245, .20)): lathe([(r - .04, z - .040), (r + .004, z - .034), (r + .016, z), (r + .004, z + .034), (r - .04, z + .040)], ir, 80)
        for i in range(16): a = i / 16 * math.tau; ball(.030, (math.cos(a) * .326, math.sin(a) * .326, 0), M("bronze"), sub=3)
        lathe([(0, .30), (.09, .31), (.100, .34), (.085, .37), (.050, .385), (.040, .43), (0, .46)], ir, 40)
        lathe([(.0, -1.52), (.036, -1.52), (.040, -1.50), (.043, -.80), (.046, -.30), (0, -.30)], M("wood"), 36)
        for z0, z1 in ((-.46, -.30), (-1.50, -1.42)): lathe([(.044, z0), (.062, z0 + .01), (.062, z1 - .01), (.044, z1)], ir, 40)
        n = 30
        for i in range(n): z = -.84 - i * .0175; tube([V((math.cos(a) * .049, math.sin(a) * .049, z + a / math.tau * .0175)) for a in [k / 18 * math.tau for k in range(19)]], .0105, M("leather"), 6, 1.3)
        lathe([(0, -1.62), (.050, -1.61), (.064, -1.57), (.050, -1.53), (0, -1.52)], M("bronze"), 40)
        for i in range(6): t = tube([V((math.cos(a) * .040, 0, math.sin(a) * .052)) for a in [k / 20 * math.tau for k in range(21)]], .0115, ir, 7); t.location = (.03 * i * .4, 0, -1.66 - i * .070); t.rotation_euler = (0, 0, math.pi / 2 * (i % 2) + .3)
    h = group(g.objs, (-.42, 0, .37), (0, 52, 0), 1.0); h.rotation_euler = (math.radians(-6), math.radians(180 + 54), 0); h.location = (-.44, 0, .35)
    sd = mat("sand", "#c3a26a", 0, 1., spots=(9, "#a5834e", .5), bump=(90, .8)); grid(lambda u, v: (lambda w: V((-.44 + math.cos(u * math.tau) * v * .72 * w, math.sin(u * math.tau) * v * .40 * w, .125 * math.exp(-(v * 1.4) ** 2 * 1.4) + .030 * noise.noise(V((math.cos(u * math.tau) * v * 4, math.sin(u * math.tau) * v * 4, 1))) * (1 - v) - .012)))(1 + .20 * noise.noise(V((math.cos(u * math.tau) * 1.7, math.sin(u * math.tau) * 1.7, 5))) + .07 * math.sin(u * math.tau * 7)), 90, 30, sd, True)
    for i in range(60): a, q = R.random() * 6.28, R.uniform(.35, 1.10); ball(R.uniform(.005, .016), (-.44 + math.cos(a) * q * .85, math.sin(a) * q * .5, .012 + .06 * (1 - q)), sd, sub=2)
    stage(2.56, 12, 0, (.10, 0, .64), key=1.1, rim=1.6); shoot("bolang_hammer", 2.3)


def fuchai_spear():
    """오왕 부차의 창: 마름모 그물무늬를 넣은 청동 창날"""
    def d(im, dr):
        for y in range(-40, 1300, 64):
            for x in range(-32, 1100, 64): q = x + (32 if (y // 64) % 2 else 0); dr.polygon([(q, y - 34), (q + 26, y), (q, y + 34), (q - 26, y)], outline="#3a2c16", width=7); dr.polygon([(q, y - 14), (q + 10, y), (q, y + 14), (q - 10, y)], fill="#4a391c")
        for k in range(2):
            for i, ch in enumerate(("吳王夫差", "自作用矛")[k]):          # 둘레(u)로 셋째 · 넷째 면이 앞을 본다
                x = 512 * 1.375 + (1 - k * 2) * 52; y = 1230 - 330 - (3 - i) * 118; dr.rectangle([x - 50, y - 58, x + 50, y + 58], fill="#7d5e2b"); t = __import__("PIL.Image", fromlist=["x"]).new("L", (120, 120), 0); __import__("PIL.ImageDraw", fromlist=["x"]).Draw(t).text((60, 60), ch, font=font(104), fill=255, anchor="mm"); im.paste("#ffd984", (int(x - 60), int(y - 60)), t)
    im = ink(1024, 1230, d, "fuchai", "#8f6d34"); bz = mat("fuchai", "#8f6d34", .92, .26, img=im, worn=("#f0cf8c", .75), dirt=("#1c2a22", .8), spots=(4.5, "#4c7a64", .24))

    def f(u, v):          # 넓은 잎 모양의 날: 앞면이 둘, 뒷면이 둘
        L = 1.12; z = v * L; w = (.150 - .055 * max(0, 1 - v / .10) ** 1.5) * (1 - .12 * math.sin(math.pi * min(1, v / .62))) if v < .62 else .150 * (1 - ((v - .62) / .38) ** 1.7) + .0008; a = (u * 4 + .5) % 4; i = int(a); s = a - i; c = [(1, 0), (0, 1), (-1, 0), (0, -1)]; p, q = c[i], c[(i + 1) % 4]; x, y = p[0] * (1 - s) + q[0] * s, p[1] * (1 - s) + q[1] * s; t = .040 * (1 - .55 * v) * min(1, (1 - v) * 9 + .05); gr = 1 - .30 * math.exp(-((abs(x) - .55) / .16) ** 2) * (v < .80); return V((x * w, y * t * gr, z))
    with since() as g:
        o = grid(f, 81, 110, bz, True); o.modifiers.new("e", "EDGE_SPLIT").split_angle = .5; l = o.data.uv_layers[0]
        for p in o.data.polygons:
            for li in p.loop_indices: q = o.data.vertices[o.data.loops[li].vertex_index].co; l.data[li].uv = (.6875 + q.x * .92 * (1 if q.y < 0 else 1), q.z / 1.12 * .98 + .01)
        lathe([(0, -.34), (.074, -.34), (.080, -.33), (.080, -.30), (.072, -.29), (.066, -.05), (.060, .02), (.030, .05), (0, .06)], M("bronze"), 48, squash=.86); slab([(-.150, 0), (-.118, -.055), (.118, -.055), (.150, 0), (.10, .035), (-.10, .035)], .060, M("bronze"), .012)
        for s in (-1, 1): tube(curl((s * .040, -.062, -.17), .034, 1.5, flip=s), .0062, M("gold"), 6); ball(.012, (s * .040, -.066, -.17), M("jade"), sub=3); tube([V((s * .070, 0, -.10)), V((s * .135, 0, -.13)), V((s * .135, 0, -.21)), V((s * .070, 0, -.24))], .013, M("bronze"), 8, n=20)
        lathe([(0, -1.80), (.050, -1.80), (.050, -.33), (0, -.33)], M("red"), 40)
        for z in (-.42, -.95, -1.02): lathe([(.049, z - .022), (.058, z - .018), (.060, z), (.058, z + .018), (.049, z + .022)], M("gold"), 40)
        for i in range(17): z = -.47 - i * .0125; tube([V((math.cos(a) * .054, math.sin(a) * .054, z)) for a in [k / 18 * math.tau for k in range(19)]], .0072, M("black") if i % 6 > 3 else M("cord"), 6)
        for i in range(190): a = R.random() * 6.28; q = R.uniform(.75, 1.0); s = V((math.cos(a), math.sin(a), 0)); b = V((0, 0, -.36)); tube([b + s * .055, b + s * .12 * q + V((0, 0, -.05)), b + s * .165 * q + V((.05, 0, -.20)), b + s * .150 * q + V((.13, 0, -.40 * q))], lambda v: .0065 * (1 - v * .7), M("redsilk"), 5, n=11)
    h = group(g.objs, (-.02, 0, .05), (0, 43, 0), 1.0); h.scale = (1.22, 1.22, 1.0); stage(2.18, 5, 0, (.10, 0, .10), key=1.05, rim=1.4); shoot("fuchai_spear", 2.1, wash=False, sparkle=((.742, .262, .06, .9),), fade=(1.24, 1.44, -1.0))


def ba_shield():
    """파 사람의 널방패(板楯): 호랑이 얼굴을 그린 옻칠 널"""
    from PIL import Image, ImageDraw
    def d(im, dr):
        w, h = im.size; cx = w / 2; Rd, W_, O = "#b3281c", "#ead9b0", "#d08a2a"; q = random.Random(4)
        for i in range(900): x = q.randrange(w); y = q.randrange(h); dr.line([x, y, x + q.randrange(-2, 3), y + q.randrange(20, 120)], fill=q.choice(["#1d1412", "#150e0d", "#241917"]), width=2)
        dr.rounded_rectangle([210 - 176, 34, w - 34, h - 34], 60, outline=Rd, width=18); dr.rounded_rectangle([92, 232, w - 92, h - 232], 40, fill="#7a1711"); [dr.line([x, y, x + q.randrange(-2, 3), y + q.randrange(20, 90)], fill=q.choice(["#841b14", "#6c130e", "#8d2018"]), width=2) for x, y in [(q.randrange(96, w - 96), q.randrange(236, h - 330)) for i in range(700)]]; dr.rounded_rectangle([66, 66, w - 66, h - 66], 46, outline=O, width=5)
        def sw(x, y, r, s, c, k=11, t=1.4): dr.line([(x + s * math.cos(a) * r * (1 - a / (t * 6.283) * .86), y + math.sin(a) * r * (1 - a / (t * 6.283) * .86)) for a in [i / 40 * t * 6.283 for i in range(41)]], fill=c, width=k, joint="curve")
        for y in (150, h - 150):
            for i in range(5): sw(160 + i * (w - 320) / 4, y, 46, 1 if i % 2 else -1, Rd if i % 2 else O)
        y0 = h * .485; K = "#130c0b"; P2 = lambda pts, n=90: [(p.x, p.y) for p in spline([(x, y, 0) for x, y in pts], n)]
        def fill(half, c, mir=True): z = P2(half) if mir else half; dr.polygon([(cx + x, y0 + y) for x, y in z] + ([(cx - x, y0 + y) for x, y in reversed(z)] if mir else []), fill=c)
        def two(pts, c):
            z = P2(pts + [pts[0]])
            for s in (-1, 1): dr.polygon([(cx + s * x, y0 + y) for x, y in z], fill=c)
        def br(pts, r, c=K, tail=.15):          # 붓 획: 가운데가 굵고 끝이 빠진다
            z = P2(pts, 70)
            for s in (-1, 1):
                for i, (x, y) in enumerate(z): t = i / 69; k = r * (math.sin(math.pi * (tail + (1 - tail) * t)) ** .7 + .06); dr.ellipse([cx + s * x - k, y0 + y - k, cx + s * x + k, y0 + y + k], fill=c)
        two([(186, -262), (214, -352), (292, -386), (350, -330), (350, -230), (306, -168)], W_); two([(226, -276), (244, -332), (292, -348), (322, -310), (320, -244), (290, -208)], K)
        fill([(0, -312), (112, -304), (212, -268), (288, -204), (324, -110), (318, -14), (338, 62), (306, 128), (316, 204), (252, 266), (182, 334), (92, 378), (0, 392)], W_)
        for y, x0, ln in ((-196, 284, 78), (-132, 312, 92), (-66, 322, 86), (0, 320, 74), (66, 332, 104), (128, 306, 96), (192, 312, 104), (250, 262, 84)): br([(x0, y), (x0 - ln * .5, y + 6), (x0 - ln, y + 26)], 13, tail=.42)
        for y, x0 in ((-292, 118), (-262, 190)): br([(x0, y), (x0 - 26, y + 40), (x0 - 66, y + 62)], 11, tail=.4)
        for y, r in ((-262, 52), (-216, 40), (-170, 58)): br([(0, y), (r * .6, y - 3), (r, y - 9)], 11, tail=.5)
        br([(0, -268), (0, -216), (0, -166)], 11, tail=.4)
        two([(52, -44), (102, -104), (182, -128), (240, -112), (216, -56), (140, -22), (82, -22)], K); two([(76, -48), (116, -90), (182, -108), (216, -98), (196, -62), (136, -38)], O)
        for s in (-1, 1): dr.ellipse([cx + s * 150 - 25, y0 - 98, cx + s * 150 + 25, y0 - 46], fill=K); dr.ellipse([cx + s * 150 - 14, y0 - 88, cx + s * 150 - 2, y0 - 76], fill="#fff6dc")
        br([(34, -96), (92, -158), (176, -182), (262, -164)], 21, tail=.2); br([(26, -40), (44, 10), (40, 58)], 9, tail=.3)
        fill([(0, 40), (52, 44), (74, 72), (40, 114), (0, 126)], "#8d1d15"); br([(0, 122), (4, 142), (40, 172), (104, 170), (166, 122)], 10, tail=.35)
        fill([(0, 198), (60, 206), (128, 196), (192, 166), (206, 214), (164, 288), (84, 340), (0, 350)], K); fill([(0, 262), (46, 262), (74, 292), (50, 326), (0, 338)], "#b3281c"); two([(112, 200), (128, 202), (154, 190), (146, 236), (132, 282), (120, 240)], "#fff3d6"); two([(66, 330), (80, 296), (90, 268), (100, 296), (106, 318)], "#fff3d6")
        for x in (24, 56, 88): two([(x - 13, 203), (x + 13, 203), (x + 4, 226), (x, 232), (x - 4, 226)], "#fff3d6")
        for x, y in ((84, 128), (112, 108), (108, 144)): two([(x - 6, y), (x, y - 6), (x + 6, y), (x, y + 6)], K)
        for i in range(70): x, y, a = q.randrange(60, w - 60), q.randrange(60, h - 60), q.uniform(-.9, .9); l = q.randrange(18, 90); dr.line([x, y, x + math.cos(a) * l, y + math.sin(a) * l], fill=q.choice(["#6b4a2c", "#3a2417", "#8a6a44"]), width=q.randrange(1, 4))
    im = ink(900, 1500, d, "tigerboard", "#1a1210"); Image.open(im).resize((384, 640), 3).save(os.path.join(OUT, "ba_board.webp"), quality=88, method=6)          # 일기토에서 드는 방패의 겉(src/render/arms.gd)
    pm = mat("board", "#1a1210", 0, .34, img=im, coat=.45, bump=(9, .25, (30, 30, 2)), dirt=("#0a0605", .5)); W, H = .54, .92

    def edge(t):          # 위가 두 번 솟은 널의 테두리(0~1)
        return None
    top = lambda x: H - .10 + .10 * abs(math.sin((x / W) * math.pi)) ** .8 + (.055 if abs(x) < .04 else 0) * 0; bot = lambda x: -H + .10 * abs(x / W) ** 3
    with since() as g:
        def f(u, v): x = (u - .5) * 2 * W * (1 - .05 * abs(v - .5) * 2); z = bot(x) + (top(x) - bot(x)) * v; return V((x, .20 * (x / W) ** 2 + .05 * ((v - .5) * 2) ** 2, z))
        o = grid(f, 70, 90, pm, thick=.0); s = o.modifiers.new("t", "SOLIDIFY"); s.thickness = .045; s.offset = 1; o.data.materials.append(M("wood")); s.material_offset = 1; s.material_offset_rim = 1; l = o.data.uv_layers[0]
        q = [f(i / 60, 1) for i in range(61)] + [f(1, 1 - i / 60) for i in range(1, 61)] + [f(1 - i / 60, 0) for i in range(1, 61)] + [f(0, i / 60) for i in range(1, 61)]; tube([p + V((0, .015, 0)) for p in q], .030, M("bronze"), 10)
        for i in range(0, 240, 10): ball(.017, q[i] + V((0, -.020, 0)), M("gold"), sub=3)
        for (x, z, a, b) in ((.30, .62, 20, -20), (-.24, -.62, -16, -26)):          # 박힌 살
            with since() as ar:
                tube([(0, .04, 0), (0, -.62, 0)], .0100, M("bamboo"), 8)
                for k in range(3): an = k * 2.094 + .5; me = bpy.data.meshes.new("fe"); e = V((math.cos(an), 0, math.sin(an))); me.from_pydata([V((0, -.60, 0)), V((0, -.43, 0)), V((0, -.46, 0)) + e * .045, V((0, -.585, 0)) + e * .055], [], [(0, 1, 2, 3)]); put(me, mat("fe%d" % (k % 2), ["#e8e0cc", "#7a1813"][k % 2], 0, .8), False).modifiers.new("s", "SOLIDIFY").thickness = .004
            group(ar.objs, f(.5 + x / 2 / W, .5 + z / 2 / H), (b, 0, a))
    e = group([o for o in g.objs if o.parent is None], (0, 0, .95), (0, 7, 0)); stage(2.34, 8, 24, (.03, 0, .93), key=1.0, rim=1.5); shoot("ba_shield", 2.3)


def jade_jue():
    """홍문의 옥결(玉玦): 한 군데가 끊긴 옥고리"""
    jd = mat("jueJade", "#cfd9c0", 0, .13, spots=(2.2, "#8fb08a", .50), dirt=("#5d7a58", .8), coat=.9, sss=.45); a0, a1 = math.radians(-90 + 9), math.radians(270 - 9); R0, wd, th = .45, .150, .050
    cl = grid(lambda u, v: V(((u - .5) * 1.84 + .04 * math.sin(v * 9), (v - .5) * 1.60 + .04 * math.sin(u * 8), .030 + .050 * math.sin(u * 11 + 2.2 * math.sin(v * 5)) * math.sin(v * 7 + 1) * min(1, (4 * (abs(u - .5) ** 2 + abs(v - .5) ** 2)) * 1.1) - .02)), 130, 110, mat("cushion", "#6d1512", 0, .42, sheen=.8, streak=((60, 2, 60), "#54100e", .5), dirt=("#1c0303", .7)), thick=.010)
    with since() as g:
        def f(u, v): a = a0 + (a1 - a0) * v; c, s = math.cos(u * math.tau), math.sin(u * math.tau); e = .50; q = min(1, min(v, 1 - v) * 60 + .55); r = R0 + abs(c) ** e * math.copysign(1, c) * wd * q; return V((math.cos(a) * r, abs(s) ** e * math.copysign(1, s) * th * q, math.sin(a) * r))
        o = grid(f, 48, 170, jd, True); bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary]); bm.to_mesh(o.data); bm.free(); o.data.shade_smooth()
        for k in range(14):          # 구름무늬 돋을새김
            a = a0 + (a1 - a0) * (k + .5) / 14; c = V((math.cos(a) * R0, -th - .001, math.sin(a) * R0)); ax, up = V((-math.sin(a), 0, math.cos(a))), V((math.cos(a), 0, math.sin(a))); tube(curl(c + up * (.030 if k % 2 else -.030), .056, 1.5, ax, up, 1 if k % 2 else -1), .0085, jd, 6)
        for r in (R0 - wd * .86, R0 + wd * .86): tube([V((math.cos(a) * r, -th * .88, math.sin(a) * r)) for a in [a0 + .03 + (a1 - a0 - .06) * i / 80 for i in range(81)]], .0085, jd, 6)
    h = group(g.objs, (-.06, .02, .125), (0, 0, 0), 1.06); h.rotation_euler = (math.radians(-90 + 5), 0, math.radians(22))
    rope([(-.16, .50, .19), (-.04, .66, .13), (.22, .68, .08), (.50, .58, .08), (.68, .36, .07), (.72, .06, .07), (.68, -.16, .07)], .016, M("cord"), 130, 3, 22); rope([(-.16, .50, .19), (-.20, .34, .05), (-.15, .56, .02), (.04, .66, .06)], .016, M("cord"), 60, 3, 9)
    for i, (x, y) in enumerate(((.675, -.20), (.64, -.31))): ball(.052 - .008 * i, (x, y, .075), [M("whitejade"), M("gold")][i], sub=4)
    b = V((.63, -.36, .065))
    for i in range(64): s = R.uniform(-1, 1); l = R.uniform(.30, .38); tube([b, b + V((s * .035 - .02, -.10, .015)), b + V((s * .075 - .05, -l, -.020 + .012 * R.random()))], .0062, M("redsilk"), 5, n=9)
    stage(2.06, 54, 0, (.0, .0, .05), key=.95); shoot("jade_jue", 2.1)


def six_seals():
    """소진의 여섯 도장: 옻칠한 상자 속, 여섯 나라 정승의 도장"""
    B = M("black"); X, Y, H, t = .74, .50, .26, .030; box((2 * X, 2 * Y, .04), (0, .10, .02), B, .012); lin = mat("tray", "#8c1a15", 0, .7, sheen=.7); box((2 * X - .06, 2 * Y - .06, .02), (0, .10, .05), lin, .004)
    for s in (-1, 1): box((t, 2 * Y, H), (s * X, .10, H / 2), B, .010); box((2 * X, t, H), (0, .10 + s * Y, H / 2), B, .010); box((.018, 2 * Y - .06, H * .72), (s * X * .335, .10, H * .40), M("red"), .004); box((t + .012, 2 * Y + .012, .022), (s * X, .10, H), M("gold"), .006); box((2 * X + .012, t + .012, .022), (0, .10 + s * Y, H), M("gold"), .006)
    box((2 * X - .06, .018, H * .72), (0, .10, H * .40), M("red"), .004)
    for i in range(9): x = -.62 + i * .155; tube([V((p.x, .10 - Y - .0165, p.z)) for p in curl((x, 0, .125), .055, 1.4, flip=1 if i % 2 else -1)], .0052, M("red") if i % 2 else M("gold"), 6)
    ms = [M("gold"), M("whitejade"), M("bronze"), M("jade"), M("gold"), M("bronze")]; rb = [mat("rb%d" % i, c, 0, .45, sheen=.6) for i, c in enumerate(["#8e2a6a", "#1d5a7a", "#c98a1c", "#2f6b3a", "#a3201c", "#3b3f8c"])]

    def seal(k, at, rot=(0, 0, 0), face=False, s=.125):
        with since() as g:
            m = ms[k]; box((2 * s, 2 * s, .17), (0, 0, .085), m, .012); slab([(-s * .92, .165), (s * .92, .165), (s * .55, .215), (-s * .55, .215)], 2 * s * .80, m, .014); kn = k % 3
            if kn == 0:          # 거북
                ball(.085, (0, 0, .235), m, (1.05, .85, .58), 4); ball(.034, (-.105, 0, .240), m, (1.2, .9, .9), 3)
                for a in (-1, 1):
                    for b in (-1, 1): ball(.026, (a * .058, b * .068, .215), m, (1, 1, .8), 3)
            else: tube([V((math.cos(a) * .070, 0, .205 + math.sin(a) * (.085 if kn == 1 else .11))) for a in [i / 24 * math.pi for i in range(25)]], .026, m, 12, 1.4)
            if face: im = ink(400, 400, lambda im, dr: (dr.rectangle([16, 16, 383, 383], outline="#f3e3c0", width=12), dr.text((200, 108), "相", font=font(172), fill="#f3e3c0", anchor="mm"), dr.text((200, 290), "印", font=font(172), fill="#f3e3c0", anchor="mm"), im.paste(im.transpose(1).transpose(0))), "sealface", "#b0241b"); o = grid(lambda u, v: V(((.5 - u) * 2 * s * .94, (v - .5) * 2 * s * .94, -.002)), 2, 2, mat("sealface", "#b0241b", 0, .35, img=im, coat=.4))
        return group(g.objs, at, rot)
    n = 0
    for j in range(2):
        for i in range(3):
            if (i, j) == (0, 0): n += 1; continue
            x, y = (i - 1) * .49, .10 + (j - .5) * .48; seal(n, (x, y, .06), (0, 0, R.uniform(-10, 10)), s=.13); p = V((x, y, .345)); q = rb[n]; sd = 1 if i > 0 else -1; tube([p + V((-.03, .03, -.05)), p + V((.02, -.01, .035)), p + V((sd * .12, -.10, .02)), p + V((sd * .19, -.20, -.05)), p + V((sd * .20, -.27, -.17))], .024, q, 8, .22, 26, up=(0, 0, 1)); n += 1
    seal(0, (-.42, -.78, .150), (-104, 0, 24), True, .150)
    tube([(-.40, -.60, .19), (-.22, -.56, .17), (.02, -.62, .06), (.24, -.74, .030), (.48, -.70, .040), (.70, -.82, .025)], .040, rb[0], 8, .14, 60, up=(0, 0, 1)); tube([(-.40, -.60, .17), (-.18, -.66, .10), (.04, -.80, .030), (.26, -.90, .040), (.46, -.88, .022)], .038, rb[0], 8, .14, 50, up=(0, 0, 1))
    with since() as g:          # 뒤에 기대 세운 뚜껑
        box((2 * X + .04, .05, 2 * Y + .04), (0, 0, 0), B, .016)
        for r in (.92, .80): tube([V((sx * X * r, -.028, sz * Y * r)) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1), (-1, -1))], .007, M("gold"), 6)
        for i, ch in enumerate("齊楚燕韓趙魏"):
            im = ink(200, 200, lambda im, dr, ch=ch: dr.text((100, 100), ch, font=font(170), fill="#dba548", anchor="mm"), "lid%d" % i, "#130e0d"); x, z = (i % 3 - 1) * .42, .20 - (i // 3) * .40; grid(lambda u, v: V((x + (u - .5) * .33, -.0275, z + (v - .5) * .33)), 2, 2, mat("lid%d" % i, "#130e0d", 0, .3, img=im, coat=.6))
    group(g.objs, (0, .80, .52), (-17, 0, 0))
    stage(2.40, 34, -14, (.0, .04, .28), key=1.0); shoot("six_seals", 2.4)


SHAPES = {k: globals()[k] for k in ("night_sword", "strategy_book", "black_horse", "mohist_plan", "salve", "wall_books", "tiger_skin", "rice_ball", "handan_shoes", "counting_rods", "horn_bow", "white_silk", "yellow_stone", "bolang_hammer", "fuchai_spear", "ba_shield", "jade_jue", "six_seals")}
