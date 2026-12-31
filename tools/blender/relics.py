"""보물 그림을 빚는다(12/31 운영자: "보물 그래픽을 업그레이드 하자").  → assets/relics/<이름>.webp (640×640, 바탕은 비침)

  python relics.py [이름,… | 없으면 모두] [--draft]          파이썬 3.13 · bpy 5.3.1 · numpy · opencv · pillow

물건 하나하나를 코드로 빚고(생성형 AI 그림 없음) 사이클스로 빛을 비춘 다음, 먹선과 물감이 번진 결을 얹는다.
모양은 원전과 출토 유물에서 떠올린 것: 옥으로 꾸민 칼(玉具劍) · 부차의 창 · 쇠뇌틀(弩機) · 죽간 · 산가지 …. 근거와 꾸밈은 docs/history.md 35절.
일기토에서 쥐는 무기(src/render/gear.gd)는 이 그림과 같은 짜임으로 지었다.
"""
import bpy, bmesh, math, os, random, sys
import numpy as np
from mathutils import Matrix, Vector, noise

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DST = os.path.join(ROOT, "assets", "relics")
TMP = os.environ.get("RELIC_TMP", "/tmp/relics"); os.makedirs(TMP, exist_ok=True)
SERIF = os.environ.get("RELIC_FONT", os.path.join(ROOT, "assets", "fonts", "NotoSerifKR-VF.ttf"))
DRAFT = "--draft" in sys.argv
PX = 640
R = random.Random(7)
V = Vector


# ------------------------------------------------------------------ 바탕
def fresh(seed=7):
    global R
    R = random.Random(seed); bpy.ops.wm.read_factory_settings(use_empty=True); _mats.clear()
    s = bpy.context.scene; s.render.engine = "CYCLES"; s.cycles.device = "CPU"; s.cycles.samples = 24 if DRAFT else 110; s.cycles.use_denoising = True; s.cycles.use_adaptive_sampling = True
    s.cycles.max_bounces = 7; s.cycles.caustics_reflective = False; s.cycles.caustics_refractive = False
    s.render.resolution_x = s.render.resolution_y = PX; s.render.film_transparent = True; s.view_settings.view_transform = "AgX"; s.view_settings.look = "AgX - Medium High Contrast"
    w = bpy.data.worlds.new("w"); s.world = w; w.use_nodes = True; t = w.node_tree; e = t.nodes.new("ShaderNodeTexEnvironment"); e.image = sky(); t.links.new(e.outputs[0], t.nodes["Background"].inputs[0]); t.nodes["Background"].inputs[1].default_value = 1.0


def sky():
    """금속과 옻칠에 비칠 둘레: 왼쪽 위의 큰 창, 오른쪽의 좁고 찬 창, 뒤 위의 띠, 어두운 바닥"""
    h, w = 256, 512; v, u = np.mgrid[0:h, 0:w]; la = ((v + .5) / h - .5) * math.pi; az = (.5 - (u + .5) / w) * math.tau; D = np.dstack([np.cos(la) * np.cos(az), np.cos(la) * np.sin(az), np.sin(la)])
    up = D[..., 2]; o = np.float32([.23, .215, .20])[None, None] * (0.16 + .95 * np.clip(up * .5 + .5, 0, 1)[..., None] ** 1.6)
    for d, sz, k, c in [((-.62, -.55, .62), .42, 5.2, (1, .94, .84)), ((.86, -.22, .30), .20, 4.2, (.80, .90, 1.0)), ((.25, .75, .62), .30, 3.4, (1, .96, .90)), ((-.95, .15, .05), .16, 2.4, (1, .86, .70)), ((.10, -.92, -.35), .22, .55, (1, .82, .62))]:
        d = np.float32(d) / np.linalg.norm(d); an = np.arccos(np.clip(D @ d, -1, 1)); o = o + (k / (1 + np.exp((an - sz) * 26)))[..., None] * np.float32(c)
    im = bpy.data.images.new("sky", w, h, float_buffer=True); im.pixels.foreach_set(np.dstack([o, np.ones((h, w))]).astype(np.float32).ravel()); im.pack(); return im


def stage(size=2.5, up=24, turn=0, at=(0, 0, 0), key=1.0, warm=1.0, rim=1.0):
    """카메라와 빛. size = 화면에 담을 너비, up = 내려다보는 각, turn = 옆으로 돈 각"""
    s = bpy.context.scene; a, b = math.radians(up), math.radians(turn); d = V((math.sin(b) * math.cos(a), -math.cos(b) * math.cos(a), math.sin(a)))
    c = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); s.collection.objects.link(c); s.camera = c; c.data.lens = 95; c.data.sensor_width = 36
    far = size / 2 / math.tan(math.atan(18 / 95)); c.location = V(at) + d * far; c.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    right = V((math.cos(b), math.sin(b), 0)); top = right.cross(-d) * -1; top = d.cross(right)
    for p, sz, e, col in [(right * -3.2 + top * 3.6 + d * 3.4, 2.6, 210 * key, (1, .93, .82)), (right * 3.6 + top * 1.4 - d * 2.6, 1.8, 260 * rim, (.72, .84, 1.0)), (right * 3.4 + top * .2 + d * 3.0, 3.2, 14, (1, .90, .80)), (top * 4.2 - d * 1.2, 2.2, 150 * rim, (1, .95, .88))]:
        l = bpy.data.lights.new("l", "AREA"); l.shape = "DISK"; l.size = sz; l.energy = e; l.color = [1 - (1 - v) * warm for v in col]; o = bpy.data.objects.new("l", l); s.collection.objects.link(o)
        o.location = V(at) + p; o.rotation_euler = (-p).to_track_quat("-Z", "Y").to_euler()


_mats = {}


def rgb(h):
    h = h.lstrip("#"); return [((int(h[i:i + 2], 16) / 255 + .055) / 1.055) ** 2.4 if int(h[i:i + 2], 16) > 10 else int(h[i:i + 2], 16) / 255 / 12.92 for i in (0, 2, 4)] + [1]


def mat(name, base, metal=0., rough=.5, spots=None, worn=None, dirt=None, bump=None, coat=0., sheen=0., sss=0., glow=None, img=None, aniso=0., streak=None, trans=0., rimg=None):
    """재질. spots=(크기, 색, 퍼짐 0~1) 얼룩 · worn=(색, 세기) 모서리의 닳은 빛 · dirt=(색, 세기) 오목한 데의 때 · bump=(크기, 세기) · streak=(크기 xyz, 색, 세기) 결 · img=그림(UV)"""
    if name in _mats: return _mats[name]
    m = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; N, L = t.nodes, t.links; P = N["Principled BSDF"]; tc = N.new("ShaderNodeTexCoord")
    co = tc.outputs["Object"]
    if img:
        i = N.new("ShaderNodeTexImage"); i.image = bpy.data.images.load(img); L.new(tc.outputs["UV"], i.inputs[0]); col = i.outputs[0]
    else:
        c = N.new("ShaderNodeRGB"); c.outputs[0].default_value = rgb(base); col = c.outputs[0]

    def blend(fac, to, how="MIX"):
        nonlocal col
        x = N.new("ShaderNodeMix"); x.data_type = "RGBA"; x.blend_type = how; L.new(fac, x.inputs[0]); L.new(col, x.inputs[6]); x.inputs[7].default_value = rgb(to); col = x.outputs[2]

    def ramp(src, a, b, top=1.0):
        r = N.new("ShaderNodeMapRange"); r.inputs[1].default_value = a; r.inputs[2].default_value = b; r.inputs[4].default_value = top; r.interpolation_type = "SMOOTHSTEP"; L.new(src, r.inputs[0]); return r.outputs[0]

    def nz(scale, detail=6, st=None):
        n = N.new("ShaderNodeTexNoise"); n.inputs["Scale"].default_value = scale; n.inputs["Detail"].default_value = detail; src = co
        if st:
            mp = N.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = st; L.new(co, mp.inputs[0]); src = mp.outputs[0]
        L.new(src, n.inputs["Vector"]); return n.outputs[0]
    if streak: blend(ramp(nz(1.0, 5, streak[0]), .38, .68, streak[2]), streak[1])
    if spots: blend(ramp(nz(spots[0]), .62 - spots[2] * .35, .72 - spots[2] * .25), spots[1])
    if worn or dirt:
        g = N.new("ShaderNodeNewGeometry").outputs["Pointiness"]
        if dirt: blend(ramp(g, .497, .44, dirt[1]), dirt[0])
        if worn: blend(ramp(g, .515, .58, worn[1]), worn[0])
    L.new(col, P.inputs["Base Color"])
    for k, v in (("Metallic", metal), ("Roughness", rough), ("Coat Weight", coat), ("Sheen Weight", sheen), ("Subsurface Weight", sss), ("Anisotropic", aniso), ("Transmission Weight", trans)): P.inputs[k].default_value = v
    P.inputs["Coat Roughness"].default_value = .12
    if rimg:          # 무늬가 빛깔이 아니라 윤기로만 드러난다(비단). (그림, 어두운 데의 거칠기, 밝은 데의 거칠기)
        i = N.new("ShaderNodeTexImage"); i.image = bpy.data.images.load(rimg[0]); i.image.colorspace_settings.name = "Non-Color"; L.new(tc.outputs["UV"], i.inputs[0]); r = N.new("ShaderNodeMapRange"); r.inputs[3].default_value = rimg[1]; r.inputs[4].default_value = rimg[2]; L.new(i.outputs[0], r.inputs[0]); L.new(r.outputs[0], P.inputs["Roughness"])
    if sss: P.inputs["Subsurface Radius"].default_value = (.5, .45, .35); P.inputs["Subsurface Scale"].default_value = .12
    if glow: P.inputs["Emission Color"].default_value = rgb(glow[0]); P.inputs["Emission Strength"].default_value = glow[1]
    if bump:
        b = N.new("ShaderNodeBump"); b.inputs["Strength"].default_value = bump[1]; b.inputs["Distance"].default_value = .02; L.new(nz(bump[0], 8, bump[2] if len(bump) > 2 else None), b.inputs["Height"]); L.new(b.outputs[0], P.inputs["Normal"])
    _mats[name] = m; return m


# 늘 쓰는 재질
def M(k):
    return {
        "bronze": lambda: mat("bronze", "#8a6230", .95, .34, spots=(7, "#3f6a58", .42), worn=("#e8c173", .8), dirt=("#1f2a22", .8), bump=(38, .16)),
        "gold": lambda: mat("gold", "#d9a441", 1., .24, worn=("#ffe2a0", .7), dirt=("#4a2c0c", .8), bump=(60, .05)),
        "steel": lambda: mat("steel", "#b9c1c9", 1., .20, streak=((90, 90, 3), "#7f8a96", .7), bump=(120, .03), aniso=.5),
        "iron": lambda: mat("iron", "#3c3d40", .9, .44, spots=(9, "#5a3a28", .30), worn=("#9aa0a6", .7), dirt=("#0d0c0c", .8), bump=(26, .35)),
        "jade": lambda: mat("jade", "#a9c9a0", 0, .16, spots=(3.2, "#d9e4c8", .5), dirt=("#4f7a55", .7), coat=.7, sss=.35),
        "whitejade": lambda: mat("whitejade", "#dfe2cf", 0, .15, spots=(2.6, "#b9cda8", .42), dirt=("#7f936f", .6), coat=.7, sss=.45),
        "black": lambda: mat("black", "#120d0c", 0, .20, spots=(5, "#241512", .3), coat=1., bump=(30, .02)),
        "red": lambda: mat("red", "#8e1712", 0, .24, spots=(6, "#6d0f0d", .35), coat=1., dirt=("#2a0504", .6), bump=(30, .02)),
        "wood": lambda: mat("wood", "#7a4f2c", 0, .55, streak=((14, 14, 1.6), "#3f2412", .85), dirt=("#1d100a", .6), bump=(9, .25, (14, 14, 1.6))),
        "bamboo": lambda: mat("bamboo", "#c49a58", 0, .48, streak=((60, 60, 2.5), "#8a622c", .7), dirt=("#4a3014", .7), worn=("#e6cb92", .5), bump=(9, .12, (60, 60, 2.5))),
        "leather": lambda: mat("leather", "#5a3420", 0, .50, spots=(8, "#3a2014", .4), worn=("#a87448", .5), dirt=("#160b07", .7), bump=(70, .30)),
        "silk": lambda: mat("silk", "#efe9dc", 0, .38, sheen=.6, bump=(150, .05)),
        "redsilk": lambda: mat("redsilk", "#a3201c", 0, .42, sheen=.6, dirt=("#3a0707", .6), bump=(150, .05)),
        "cord": lambda: mat("cord", "#7c1a18", 0, .7, dirt=("#280505", .8), bump=(120, .3)),
        "hemp": lambda: mat("hemp", "#8d7348", 0, .9, dirt=("#3a2a14", .9), bump=(140, .5)),
        "earth": lambda: mat("earth", "#a07a4c", 0, .95, spots=(5, "#7a5630", .5), dirt=("#3c2615", .9), bump=(16, .8)),
    }[k]()


# ------------------------------------------------------------------ 모양
def put(me, m, smooth=True, name="o"):
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    if m: me.materials.append(m)
    if smooth: me.shade_smooth()
    o.pass_index = len(bpy.data.objects); return o


def grid(f, nu, nv, m, closed_u=False, thick=0., name="g", uv=True):
    """f(u, v) → 자리(u · v 0~1)"""
    vs = [f(i / (nu - (0 if closed_u else 1)), j / (nv - 1)) for j in range(nv) for i in range(nu)]; k = nu if closed_u else nu - 1
    fs = [(j * nu + i, j * nu + (i + 1) % nu, (j + 1) * nu + (i + 1) % nu, (j + 1) * nu + i) for j in range(nv - 1) for i in range(k)]
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs)
    if uv:
        l = me.uv_layers.new(); n = 0
        for j in range(nv - 1):
            for i in range(k):
                for a, b in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)): l.data[n].uv = (a / k, b / (nv - 1)); n += 1
    o = put(me, m, name=name)
    if thick: s = o.modifiers.new("s", "SOLIDIFY"); s.thickness = thick; s.offset = 0
    return o


def lathe(prof, m, seg=72, name="lathe", squash=1.0):
    """(반지름, 높이) 목록을 세워 돌린다"""
    n = len(prof)
    return grid(lambda u, v: V((prof[round(v * (n - 1))][0] * math.cos(u * math.tau), prof[round(v * (n - 1))][0] * math.sin(u * math.tau) * squash, prof[round(v * (n - 1))][1])), seg, n, m, True, name=name)


def spline(pts, n):
    """점들을 부드럽게 잇는다(Catmull-Rom)"""
    P = [V(p) for p in pts]; out = []
    for i in range(n):
        x = i / (n - 1) * (len(P) - 1); k = min(int(x), len(P) - 2); t = x - k; a, b, c, d = P[max(0, k - 1)], P[k], P[k + 1], P[min(len(P) - 1, k + 2)]
        out.append(.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return out


def tube(pts, r, m, seg=12, flat=1.0, n=None, twist=0., name="tube", up=None):
    """길을 따라 굵기 r(수나 0~1의 함수)로. flat = 납작한 정도"""
    P = spline(pts, n) if n else [V(p) for p in pts]; k = len(P); rf = r if callable(r) else (lambda t: r); fr = []; u = V(up) if up else V((0, 0, 1))
    for i in range(k):
        d = (P[min(k - 1, i + 1)] - P[max(0, i - 1)]).normalized(); a = u - d * u.dot(d)
        if a.length < 1e-4: a = d.orthogonal()
        a.normalize(); u = a; fr.append((a, d.cross(a)))

    def f(q, v):
        i = round(v * (k - 1)); a, b = fr[i]; an = q * math.tau + twist * v; rr = rf(v); return P[i] + a * math.cos(an) * rr * flat + b * math.sin(an) * rr
    o = grid(f, seg, k, m, True, name=name); bm = bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary]); bm.to_mesh(o.data); bm.free(); o.data.shade_smooth(); return o


def rope(pts, r, m, n=160, strands=3, turns=26):
    """꼰 끈"""
    P = spline(pts, n)
    for s in range(strands):
        out = []; u = V((0, 0, 1))
        for i, p in enumerate(P):
            d = (P[min(n - 1, i + 1)] - P[max(0, i - 1)]).normalized(); a = u - d * u.dot(d); a = a.normalized() if a.length > 1e-4 else d.orthogonal().normalized(); u = a; an = math.tau * (s / strands + turns * i / n); out.append(p + (a * math.cos(an) + d.cross(a) * math.sin(an)) * r * .55)
        tube(out, r * .62, m, 7)


def slab(poly, thick, m, bevel=.01, name="slab", seg=3):
    """납작한 모양(가로 x · 세로 z)에 두께를 준다"""
    bm = bmesh.new(); vs = [bm.verts.new((x, -thick / 2, z)) for x, z in poly]; f = bm.faces.new(vs); r = bmesh.ops.extrude_face_region(bm, geom=[f]); bmesh.ops.translate(bm, vec=(0, thick, 0), verts=[e for e in r["geom"] if isinstance(e, bmesh.types.BMVert)])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); o = put(me, m, False, name)
    if bevel: b = o.modifiers.new("b", "BEVEL"); b.width = bevel; b.segments = seg; b.limit_method = "ANGLE"; b.angle_limit = .6; b.harden_normals = True; o.data.shade_smooth()
    return o


def box(sz, at, m, bevel=.01, rot=(0, 0, 0)):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); bmesh.ops.scale(bm, vec=sz, verts=bm.verts); me = bpy.data.meshes.new("box"); bm.to_mesh(me); bm.free(); o = put(me, m, True, "box"); b = o.modifiers.new("b", "BEVEL"); b.width = bevel; b.segments = 3; b.harden_normals = True
    o.location = at; o.rotation_euler = rot; return o


def ball(r, at, m, sz=(1, 1, 1), sub=4, rough=0., scale=3.):
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r)
    for v in bm.verts:
        n = v.co.normalized(); v.co = V((v.co.x * sz[0], v.co.y * sz[1], v.co.z * sz[2]))
        if rough: v.co += n * noise.fractal(n * scale + V(at), 1.0, 2.0, 5) * rough
    me = bpy.data.meshes.new("ball"); bm.to_mesh(me); bm.free(); o = put(me, m, True, "ball"); o.location = at; return o


def group(objs, loc=(0, 0, 0), rot=(0, 0, 0), k=1.0):
    e = bpy.data.objects.new("e", None); bpy.context.scene.collection.objects.link(e); e.location = loc; e.rotation_euler = [math.radians(a) for a in rot]; e.scale = (k, k, k)
    for o in objs: o.parent = e if o.parent is None else o.parent
    return e


class since:
    """with since() as g: … → g.objs = 그 사이에 만든 것들"""
    def __enter__(self): self.b = set(bpy.data.objects); return self
    def __exit__(self, *a): self.objs = [o for o in bpy.data.objects if o not in self.b]


def tassel(at, ln, r, m, n=46, sway=.05):
    a = V(at); ball(r * .72, a, m, (1, 1, 1.15), 3); lathe_at = [(r * .62, 0), (r * .70, -.02 * ln), (r * .62, -.05 * ln)]
    o = lathe(lathe_at, M("gold"), 24); o.location = a - V((0, 0, r * .55))
    for i in range(n):
        an, q = R.random() * math.tau, math.sqrt(R.random()); s = V((math.cos(an), math.sin(an), 0)); l = ln * R.uniform(.86, 1.0)
        tube([a - V((0, 0, r * .6)), a + s * r * .50 * q - V((0, 0, l * .35)), a + s * r * .95 * q + V((sway * .5, 0, -l * .7)), a + s * r * 1.15 * q + V((sway, 0, -l))], r * .10, m, 5, n=12)


def curl(at, r, turns=1.4, ax=(1, 0, 0), up=(0, 0, 1), flip=1):
    """구름무늬의 소용돌이 한 줄(점 목록)"""
    X, Z = V(ax), V(up); out = []
    for i in range(26):
        t = i / 25; a = t * turns * math.tau; q = r * (1 - t * .86); out.append(V(at) + X * math.cos(a) * q * flip + Z * math.sin(a) * q)
    return out


def fur(pts, dirs, cols, ln, r=.0022, k=5, droop=.35, m=None, wild=.25):
    """털: 뿌리 자리 · 눕는 쪽 · 빛깔 · 길이(모두 numpy)"""
    n = len(pts); h = bpy.data.hair_curves.new("fur"); h.add_curves([k] * n); q = np.random.RandomState(5); t = np.linspace(0, 1, k)[None, :, None]; d = dirs + q.normal(0, wild, dirs.shape); d /= np.linalg.norm(d, axis=1, keepdims=True) + 1e-6
    ln = np.broadcast_to(np.asarray(ln, np.float32).reshape(-1, 1, 1), (n, 1, 1)) * q.uniform(.7, 1.15, (n, 1, 1)); p = pts[:, None, :] + d[:, None, :] * t * ln; p[..., 2] -= (t[..., 0] ** 2) * ln[..., 0] * droop
    h.points.foreach_set("position", p.astype(np.float32).ravel()); a = h.attributes.new("radius", "FLOAT", "POINT"); a.data.foreach_set("value", (np.broadcast_to(r * (1 - .85 * t[..., 0]), (n, k))).astype(np.float32).ravel())
    c = h.attributes.new("col", "FLOAT_COLOR", "CURVE"); c.data.foreach_set("color", np.hstack([cols, np.ones((n, 1))]).astype(np.float32).ravel())
    if m is None:
        m = bpy.data.materials.new("fur"); m.use_nodes = True; N, L = m.node_tree.nodes, m.node_tree.links; x = N.new("ShaderNodeAttribute"); x.attribute_name = "col"; L.new(x.outputs["Color"], N["Principled BSDF"].inputs["Base Color"]); N["Principled BSDF"].inputs["Roughness"].default_value = .55; N["Principled BSDF"].inputs["Sheen Weight"].default_value = .3
    o = bpy.data.objects.new("fur", h); h.materials.append(m); bpy.context.scene.collection.objects.link(o); return o


class Field:
    """거리장으로 빚는 몸(말 머리처럼 부드럽게 이어지는 것): 더하고 깎은 뒤 겉면을 뜬다"""
    def __init__(self, lo, hi, st):
        self.lo, self.st = V(lo), st; self.x, self.y, self.z = np.meshgrid(*[np.arange(a, b, st, np.float32) for a, b in zip(lo, hi)], indexing="ij"); self.f = np.full(self.x.shape, 9., np.float32)

    def ell(self, c, r, rot=0.):
        dx, dy, dz = self.x - c[0], self.y - c[1], self.z - c[2]; a = math.radians(rot); u, w = dx * math.cos(a) + dz * math.sin(a), -dx * math.sin(a) + dz * math.cos(a)
        k0 = np.sqrt((u / r[0]) ** 2 + (dy / r[1]) ** 2 + (w / r[2]) ** 2); k1 = np.sqrt((u / r[0] ** 2) ** 2 + (dy / r[1] ** 2) ** 2 + (w / r[2] ** 2) ** 2); return k0 * (k0 - 1) / np.maximum(k1, 1e-4)

    def cap(self, a, b, ra, rb, flat=1.0):
        """a에서 b까지 굵기가 달라지는 막대. flat = 옆(y)으로 눌린 정도"""
        a, b = V(a), V(b); d = b - a; q = [(self.x - a.x), (self.y - a.y) / flat, (self.z - a.z)]; t = np.clip((q[0] * d.x + q[2] * d.z + q[1] * d.y) / d.length_squared, 0, 1); return np.sqrt((q[0] - d.x * t) ** 2 + (q[1] - d.y * t) ** 2 + (q[2] - d.z * t) ** 2) - (ra + (rb - ra) * t)

    def add(self, g, k=.05): h = np.clip(.5 + .5 * (g - self.f) / k, 0, 1); self.f = g * (1 - h) + self.f * h - k * h * (1 - h)
    def cut(self, g, k=.03): h = np.clip(.5 - .5 * (self.f + g) / k, 0, 1); self.f = self.f * (1 - h) - g * h + k * h * (1 - h)

    def at(self, p):
        i = [min(max(int(round((p[k] - self.lo[k]) / self.st)), 0), self.f.shape[k] - 1) for k in range(3)]; return float(self.f[i[0], i[1], i[2]])

    def hit(self, a, b, off=.006):
        """a(밖)에서 b(속)로 가다가 겉면을 만나는 자리"""
        a, b = V(a), V(b)
        for i in range(200):
            p = a.lerp(b, i / 200)
            if self.at(p) < off: return p
        return b

    def mesh(self, m, name="field"):
        from skimage import measure
        v, f, _, _ = measure.marching_cubes(self.f, 0.0); v = v * self.st + np.float32(self.lo); me = bpy.data.meshes.new(name); me.from_pydata(v.tolist(), [], f[:, ::-1].tolist()); o = put(me, m, True, name); s = o.modifiers.new("s", "SMOOTH"); s.factor = .5; s.iterations = 3; return o


def ink(w, h, draw, name, bg="#cfa866"):
    """그림 한 장(글자 · 도면)을 만들어 길을 돌려준다"""
    from PIL import Image, ImageDraw
    im = Image.new("RGB", (w, h), bg); draw(im, ImageDraw.Draw(im)); f = os.path.join(TMP, name + ".png"); im.save(f); return f


def font(sz):
    from PIL import ImageFont
    return ImageFont.truetype(SERIF, sz)


# ------------------------------------------------------------------ 그림으로 마무리
def shoot(name, size, wash=True, line=1.0, grade=(1.0, 1.0), sparkle=(), fade=None, steam=(), inner=1.0, soft=1.0):
    import cv2
    s = bpy.context.scene; f = os.path.join(TMP, name + "_c.png"); s.render.filepath = f; s.render.image_settings.color_mode = "RGBA"; s.render.image_settings.color_depth = "16"; bpy.ops.render.render(write_still=True)
    # 먹선을 그을 자리: 겉면의 쪽(법선)과 물건마다의 번호를 색으로 찍는다
    m = bpy.data.materials.new("id"); m.use_nodes = True; N, L = m.node_tree.nodes, m.node_tree.links; N.clear(); g = N.new("ShaderNodeNewGeometry"); oi = N.new("ShaderNodeObjectInfo"); e = N.new("ShaderNodeEmission"); o = N.new("ShaderNodeOutputMaterial"); sp = N.new("ShaderNodeSeparateXYZ"); cb = N.new("ShaderNodeCombineColor")
    L.new(g.outputs["Normal"], sp.inputs[0])
    for i, k in ((0, 0), (1, 2)):
        r = N.new("ShaderNodeMapRange"); r.inputs[1].default_value = -1; L.new(sp.outputs[k], r.inputs[0]); L.new(r.outputs[0], cb.inputs[i])
    L.new(oi.outputs["Random"], cb.inputs[2]); L.new(cb.outputs[0], e.inputs[0]); L.new(e.outputs[0], o.inputs[0])
    vl = s.view_layers[0]; vl.material_override = m; keep = (s.cycles.samples, s.cycles.use_denoising, s.view_settings.view_transform, s.view_settings.look); s.cycles.samples = 12; s.cycles.use_denoising = False; s.view_settings.look = "None"; s.view_settings.view_transform = "Raw"
    s.render.filepath = os.path.join(TMP, name + "_l.png"); bpy.ops.render.render(write_still=True); vl.material_override = None
    c = cv2.imread(f, cv2.IMREAD_UNCHANGED).astype(np.float32) / 65535; l = cv2.imread(s.render.filepath, cv2.IMREAD_UNCHANGED).astype(np.float32) / 65535
    a = c[..., 3:]; col = c[..., :3]; col = np.where(a > 0, col, 0)
    finish(name, col, a[..., 0], l, wash, line, grade, sparkle, fade, steam, inner, soft)


def fract(h, w, seed, cell):
    """부드러운 무늬 0~1"""
    import cv2
    r = np.random.RandomState(seed); o = np.zeros((h, w), np.float32); k = 1.0; t = 0
    for i in range(4):
        n = max(2, int(h / cell * 2 ** i)); o += k * cv2.resize(r.rand(n, n).astype(np.float32), (w, h), interpolation=cv2.INTER_CUBIC); t += k; k *= .55
    return np.clip(o / t, 0, 1)


def finish(name, col, a, l, wash, line, grade, sparkle, fade, steam, inner, soft):
    import cv2
    from PIL import Image
    h, w = a.shape; n1, n2, n3 = fract(h, w, 3, 150), fract(h, w, 5, 34), fract(h, w, 9, 6)
    # 물감: 결을 살리며 살짝 뭉갠 빛, 그늘에는 먹이 스민다
    b = cv2.bilateralFilter(col, 7, .10, 4); q = cv2.bilateralFilter(b, 9, .14, 6); col = (b * .72 + q * .28) * soft + col * (1 - soft) + (col - cv2.GaussianBlur(col, (0, 0), 1.3)) * .7
    lum = col.mean(2, keepdims=True); col = lum + (col - lum) * (1.12 * grade[0]); col = np.clip(col, 0, None); col = np.where(col < .5, 2 * col ** 2 * .42 + col * .58, 1 - (2 * (1 - np.minimum(col, 1)) ** 2 * .42 + (1 - col) * .58)); col *= (0.95 + .09 * n1 + .05 * n3)[..., None] * grade[1]
    # 먹선: 물건의 둘레는 굵게, 접힌 데는 가늘게. 빛을 등진 쪽(오른쪽 아래)이 굵고, 붓이 눌린 만큼 달라진다
    X = lambda x: (cv2.Sobel(x, cv2.CV_32F, 1, 0, ksize=3), cv2.Sobel(x, cv2.CV_32F, 0, 1, ksize=3)); g = lambda x: np.hypot(*X(x)); idm = cv2.medianBlur((l[..., 0] * 255).astype(np.uint8), 3).astype(np.float32) / 255
    e = np.clip(g(cv2.GaussianBlur(l[..., 1], (0, 0), .7)) + g(cv2.GaussianBlur(l[..., 2], (0, 0), .7)) - .75, 0, 1) * .42 + np.clip(g(idm) * 3.0 - .2, 0, 1) * .34
    gx, gy = X(cv2.GaussianBlur(a, (0, 0), 2.2)); n = np.maximum(np.hypot(gx, gy), 1e-4); side = np.clip((-gx * .62 - gy * .78) / n * .5 + .5, 0, 1); side = cv2.GaussianBlur(side.astype(np.float32), (0, 0), 2.0)
    thin = np.clip(g(cv2.GaussianBlur(a, (0, 0), .7)) * .5, 0, 1); fat = np.clip(g(cv2.GaussianBlur(a, (0, 0), 1.9)) * .95, 0, 1); press = np.clip(.30 + 1.15 * n2, .3, 1.25); rim = thin * (.50 + .4 * side) + (fat - thin).clip(0) * side ** 1.6 * 1.25
    k = np.clip((cv2.GaussianBlur(e, (0, 0), .5) * .8 * inner + rim) * press * line, 0, .94)[..., None]
    col = np.clip(col, 0, 1.1) * (1 - k) + np.float32([.062, .070, .086]) * k; out = np.clip(a + rim * press * line * .9, 0, 1)
    if fade:          # 아래로 갈수록 붓이 마른 듯 흩어진다
        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32); t = np.clip((yy / h + (xx / w - .5) * fade[2] - fade[0]) / (fade[1] - fade[0]), 0, 1); br = np.clip(fract(h, w, 21, 40) * .6 + cv2.GaussianBlur(np.random.RandomState(4).rand(h, w).astype(np.float32), (0, 0), sigmaX=9, sigmaY=1.1) * 1.5 - .55, 0, 1); q = np.clip((br + .62 - t * 1.62) * 3.2, 0, 1); out = out * np.where(t > 0, q, 1); col = col * (1 - .55 * t[..., None]) + np.float32([.07, .075, .09]) * .55 * t[..., None]
    # 밑에 번진 먹물
    if wash:
        ys, xs = np.where(a > .5); y1 = np.percentile(ys, 99.5); x0, x1 = np.percentile(xs, 2), np.percentile(xs, 98); yy, xx = np.mgrid[0:h, 0:w].astype(np.float32); cx, rx = (x0 + x1) / 2, (x1 - x0) / 2 * 1.02 + 14
        d = np.hypot((xx - cx) / rx, (yy - y1 + 6) / (24 + rx * .12)) + (n2 - .5) * .55; sh = np.clip(1.05 - d, 0, 1) ** .9 * .46 * (.7 + .5 * n3); oa = out + sh * (1 - out); col = (col * out[..., None] + np.float32([.10, .105, .12]) * (sh * (1 - out))[..., None]) / np.maximum(oa, 1e-4)[..., None]; out = oa
    for x, y, r, k in sparkle:          # 번쩍임: 네 갈래 빛
        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32); X, Y = (xx - x * w) / (r * w), (yy - y * h) / (r * h); s = np.exp(-(np.abs(X) * 1.6 + np.abs(Y) * 26)) + np.exp(-(np.abs(Y) * 1.6 + np.abs(X) * 26)) + 1.4 * np.exp(-(X ** 2 + Y ** 2) * 60); s = np.clip(s * k, 0, 1) * (.06 + .94 * cv2.GaussianBlur(out, (0, 0), 2.5)); col = col * (1 - s[..., None]) + np.float32([1, 1, 1]) * s[..., None]; out = np.maximum(out, s * .95)
    if steam:          # 김: 옅은 먹으로 그은 물결 몇 줄
        q = np.zeros((h, w), np.float32)
        for x, y, ln, sw in steam:
            p = [(x + sw * math.sin(i / 40 * math.tau * 1.1 + x * 9) * (i / 40) ** .7, y - ln * i / 40, math.sin(math.pi * (i / 40) ** .8)) for i in range(41)]
            for (x0, y0, k0), (x1, y1, k1) in zip(p, p[1:]): cv2.line(q, (int(x0 * w * 8), int(y0 * h * 8)), (int(x1 * w * 8), int(y1 * h * 8)), float(k0), max(1, int(2 + 7 * k0)), cv2.LINE_AA, 3)
        q = np.clip(cv2.GaussianBlur(q, (0, 0), 3.2) * .55 + cv2.GaussianBlur(q, (0, 0), 1.0) * .25, 0, 1) * .62; oa = q + out * (1 - q); col = (np.float32([.52, .55, .58]) * q[..., None] + col * (out * (1 - q))[..., None]) / np.maximum(oa, 1e-4)[..., None]; out = oa
    im = np.dstack([np.clip(col, 0, 1)[..., ::-1], out]); im = Image.fromarray((im * 255 + .5).astype(np.uint8), "RGBA"); os.makedirs(DST, exist_ok=True); im.save(os.path.join(DST, name + ".webp"), quality=90, method=6); print("그림", name, os.path.getsize(os.path.join(DST, name + ".webp")) // 1024, "KB")


from relic_shapes import *          # noqa: 물건마다의 모양

if __name__ == "__main__":
    a = [x for x in sys.argv[1:] if not x.startswith("--")]; todo = a[0].split(",") if a else list(SHAPES)
    for k in todo: fresh(); SHAPES[k]()
