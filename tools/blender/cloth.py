"""천 한 장을 떨어뜨려 주름을 셈한다(bpy). bake_body.py · bake_cape.py가 여러 장을 함께(따로 뜬 프로세스로) 돌린다.
한 장만: python cloth.py 일감.pkl 결과.npy"""
import hashlib
import os
import pickle
import subprocess
import sys
import time
import numpy as np


def sim(P, closed, rest, pin, floor_mesh, gravity, frames=70, seed=1, kick=0.002, stiff=3.0, bend=0.35, keep=0.004):
    """P: 처음 모양(h, w, 3), rest: 제 크기(넉넉한 본), pin: (h, w) 붙드는 세기, floor_mesh: 안쪽의 몸 [(점, 면)]"""
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    h, w = P.shape[:2]
    m = w - 1 if closed else w
    p = P[:, :m].reshape(-1, 3)
    r = rest[:, :m].reshape(-1, 3)
    f = []
    for y in range(h - 1):
        for x in range(m if closed else m - 1):
            a, b = y * m + x, y * m + (x + 1) % m
            f.append((a, b, b + m, a + m))
    me = bpy.data.meshes.new("c")
    nz = np.random.default_rng(seed).normal(0, kick, p.shape) * (1 - pin[:, :m].reshape(-1, 1))
    me.from_pydata((p + nz).tolist(), [], f)
    ob = bpy.data.objects.new("c", me)
    sc.collection.objects.link(ob)
    ob.shape_key_add(name="Basis")
    kb = ob.shape_key_add(name="rest")
    kb.data.foreach_set("co", r.astype(np.float32).ravel())
    kb.value = 0.0
    vg = ob.vertex_groups.new(name="pin")
    for i, t in enumerate(pin[:, :m].ravel()):
        if t > 0.001:
            vg.add([i], float(t), "REPLACE")
    for vs, fs in floor_mesh:
        bm = bpy.data.meshes.new("b")
        bm.from_pydata(np.asarray(vs).tolist(), [], fs)
        bo = bpy.data.objects.new("b", bm)
        sc.collection.objects.link(bo)
        bo.modifiers.new("hit", "COLLISION")
        bo.collision.thickness_outer = keep
        bo.collision.cloth_friction = 8.0
    md = ob.modifiers.new("cloth", "CLOTH")
    st = md.settings
    st.quality = 8
    st.mass = 0.25
    st.tension_stiffness = st.compression_stiffness = stiff * 5
    st.shear_stiffness = stiff
    st.bending_stiffness = bend
    st.air_damping = 2.0
    st.vertex_group_mass = "pin"
    st.rest_shape_key = kb
    md.collision_settings.distance_min = keep
    md.collision_settings.use_self_collision = True
    md.collision_settings.self_distance_min = 0.003
    sc.use_gravity = True
    sc.gravity = gravity
    sc.frame_end = frames
    md.point_cache.frame_end = frames
    for i in range(1, frames + 1):
        sc.frame_set(i)
    ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
    q = np.empty(len(ev.data.vertices) * 3, np.float32)
    ev.data.vertices.foreach_get("co", q)
    q = q.reshape(h, m, 3).astype(float)
    if closed:
        q = np.concatenate([q, q[:, :1]], 1)
    bad = ~np.isfinite(q).all(-1)
    q[bad] = P[bad]
    return q


def run(jobs, box):
    """jobs: 이름 → sim의 인자. 같은 일감은 box에 남은 결과를 다시 쓴다"""
    os.makedirs(box, exist_ok=True)
    out, wait = {}, []
    for k, a in jobs.items():
        raw = pickle.dumps(a)
        f = os.path.join(box, hashlib.md5(raw + open(__file__, "rb").read()).hexdigest()[:16])
        out[k] = f + ".npy"
        if not os.path.exists(f + ".npy"):
            open(f + ".pkl", "wb").write(raw)
            wait.append((k, f))
    live = []
    while wait or live:
        while wait and len(live) < (os.cpu_count() or 4):
            k, f = wait.pop(0)
            live.append((k, subprocess.Popen([sys.executable, __file__, f + ".pkl", f + ".npy"], stdout=subprocess.DEVNULL, env={**os.environ, "OMP_NUM_THREADS": "1"}), time.time()))
        time.sleep(0.2)
        for e in list(live):
            if e[1].poll() is not None:
                live.remove(e)
                print("  천 %s %.0f초" % (e[0], time.time() - e[2]), flush=True)
    return {k: np.load(f) for k, f in out.items()}


if __name__ == "__main__":
    np.save(sys.argv[2], sim(**pickle.load(open(sys.argv[1], "rb"))))
