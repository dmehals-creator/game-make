extends RefCounted
## 단순한 모양으로 만든 재질과 캐릭터. 나중에 3D 모델로 바꿔 끼울 자리.


static func mat(c: Color, rough := 0.9, emit := 0.0) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = c
    m.roughness = rough
    if emit > 0.0:
        m.emission_enabled = true
        m.emission = c
        m.emission_energy_multiplier = emit
    return m


static func glass(c: Color, alpha: float) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    m.albedo_color = Color(c.r, c.g, c.b, alpha)
    return m


static func mesh(m: Mesh, material: Material, pos := Vector3.ZERO) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    mi.mesh = m
    mi.material_override = material
    mi.position = pos
    return mi


static func capsule(r: float, h: float) -> CapsuleMesh:
    var c := CapsuleMesh.new()
    c.radius = r
    c.height = h
    return c


static func sphere(r: float) -> SphereMesh:
    var s := SphereMesh.new()
    s.radius = r
    s.height = r * 2.0
    return s


static func box(x: float, y: float, z: float) -> BoxMesh:
    var b := BoxMesh.new()
    b.size = Vector3(x, y, z)
    return b


static func cyl(r: float, h: float) -> CylinderMesh:
    var c := CylinderMesh.new()
    c.top_radius = r
    c.bottom_radius = r
    c.height = h
    return c


static func shadow(r: float) -> MeshInstance3D:
    var mi := mesh(cyl(r, 0.02), glass(Color.BLACK, 0.38), Vector3(0, 0.02, 0))
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    return mi


## 사람 모양. 앞쪽이 +Z. pivot은 무기를 든 손.
static func person(cloth: Color, hair: String, weapon: String) -> Dictionary:
    var root := Node3D.new()
    var skin := mat(Color("#E3CDB0"), 0.8)
    var dark := mat(Color("#1C2320"))
    var bronze := mat(Color("#D09A58"), 0.5)
    var wood := mat(Color("#7A5A38"))
    root.add_child(mesh(capsule(0.32, 1.25), mat(cloth, 0.95), Vector3(0, 0.75, 0)))
    root.add_child(mesh(sphere(0.24), skin, Vector3(0, 1.6, 0)))
    if hair == "knot":
        root.add_child(mesh(sphere(0.12), dark, Vector3(0, 1.7, -0.22)))
    elif hair == "short":
        root.add_child(mesh(box(0.42, 0.1, 0.42), dark, Vector3(0, 1.8, -0.02)))
    elif hair == "braid":
        root.add_child(mesh(capsule(0.07, 0.6), dark, Vector3(0, 1.35, -0.24)))
        root.add_child(mesh(sphere(0.05), bronze, Vector3(0.05, 1.22, -0.3)))
    var pivot := Node3D.new()
    pivot.position = Vector3(0.38, 1.15, 0.05)
    root.add_child(pivot)
    if weapon == "maul":
        var handle := mesh(cyl(0.04, 1.0), wood, Vector3(0, 0, 0.5))
        handle.rotation_degrees = Vector3(90, 0, 0)
        pivot.add_child(handle)
        pivot.add_child(mesh(box(0.3, 0.3, 0.38), mat(Color("#808A81"), 0.7), Vector3(0, 0, 1.05)))
        var coil := MeshInstance3D.new()
        var t := TorusMesh.new()
        t.inner_radius = 0.16
        t.outer_radius = 0.24
        coil.mesh = t
        coil.material_override = bronze
        coil.position = Vector3(-0.1, 1.05, 0.05)
        coil.rotation_degrees = Vector3(70, 0, 20)
        root.add_child(coil)
    elif weapon == "bells":
        pivot.add_child(mesh(cyl(0.03, 1.5), wood, Vector3(0, 0.15, 0.1)))
        for i in 3:
            pivot.add_child(mesh(sphere(0.07), bronze, Vector3(-0.08 + i * 0.08, 0.95, 0.1)))
    return {"root": root, "pivot": pivot}


## 부채꼴 판(망치 휘두른 자국). 앞쪽이 +Z.
static func sector(r_in: float, r_out: float, deg: float, segs := 12) -> ArrayMesh:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var half := deg_to_rad(deg) * 0.5
    for i in segs:
        var a0 := -half + 2.0 * half * i / segs
        var a1 := -half + 2.0 * half * (i + 1) / segs
        var p0 := Vector3(sin(a0) * r_in, 0, cos(a0) * r_in)
        var p1 := Vector3(sin(a0) * r_out, 0, cos(a0) * r_out)
        var p2 := Vector3(sin(a1) * r_out, 0, cos(a1) * r_out)
        var p3 := Vector3(sin(a1) * r_in, 0, cos(a1) * r_in)
        for v in [p0, p1, p2, p0, p2, p3]:
            st.add_vertex(v)
    return st.commit()


## 쇠벌레. 앞쪽이 +Z. 0번 자식이 몸통.
static func bug(color: Color, s: float) -> Node3D:
    var root := Node3D.new()
    var shell := mesh(sphere(0.5), mat(color, 0.55), Vector3(0, 0.32, 0))
    shell.scale = Vector3(1.0, 0.55, 1.4)
    root.add_child(shell)
    root.add_child(mesh(sphere(0.15), mat(Color("#2A2118")), Vector3(0, 0.36, 0.68)))
    var leg_mat := mat(Color("#6E5530"))
    for i in 3:
        for sd in [-1.0, 1.0]:
            var leg := mesh(cyl(0.03, 0.5), leg_mat, Vector3(sd * 0.45, 0.15, -0.32 + i * 0.32))
            leg.rotation_degrees = Vector3(0, 0, sd * 60.0)
            root.add_child(leg)
    root.scale = Vector3.ONE * s
    return root


## 불가사리. 곰의 몸, 코끼리 코, 코뿔소 눈, 소꼬리, 범 다리. 앞쪽이 +Z. 0번 자식이 몸통.
static func beast() -> Node3D:
    var root := Node3D.new()
    var hide := mat(Color("#3D4A43"), 0.85)
    var body := mesh(sphere(1.0), hide, Vector3(0, 1.9, 0))
    body.scale = Vector3(1.6, 1.0, 2.4)
    root.add_child(body)
    root.add_child(mesh(sphere(0.75), hide, Vector3(0, 2.2, 2.4)))
    var trunk := mesh(cyl(0.18, 1.6), hide, Vector3(0, 1.4, 3.1))
    trunk.rotation_degrees = Vector3(28, 0, 0)
    root.add_child(trunk)
    var eye := mat(Color("#E3785A"), 0.4, 3.0)
    root.add_child(mesh(sphere(0.12), eye, Vector3(0.45, 2.45, 2.95)))
    root.add_child(mesh(sphere(0.12), eye, Vector3(-0.45, 2.45, 2.95)))
    var leg_mat := mat(Color("#4A5850"))
    var stripe := mat(Color("#D09A58"), 0.6)
    for lx in [-0.9, 0.9]:
        for lz in [-1.4, 1.3]:
            root.add_child(mesh(cyl(0.32, 1.4), leg_mat, Vector3(lx, 0.7, lz)))
            root.add_child(mesh(cyl(0.335, 0.12), stripe, Vector3(lx, 0.55, lz)))
            root.add_child(mesh(cyl(0.335, 0.12), stripe, Vector3(lx, 0.95, lz)))
    var tail := mesh(cyl(0.08, 1.5), hide, Vector3(0, 2.0, -2.6))
    tail.rotation_degrees = Vector3(-50, 0, 0)
    root.add_child(tail)
    for k in 2:
        var sp := mesh(cyl(0.04, 2.0), stripe, Vector3(-0.4 + k * 0.8, 3.1, -0.4 + k * 0.6))
        sp.rotation_degrees = Vector3(-25 + k * 50, 0, 20 - k * 40)
        root.add_child(sp)
    return root
