extends Node3D
## 채석장 갱도 한 층. 브라우저 시험판과 같은 방 배치를 한 칸 2m로 만든다.

const Shapes = preload("res://scripts/shapes.gd")
const MW := 52
const MH := 40
const WALL_H := 1.4
# Rect2i(왼쪽 칸, 위쪽 칸, 너비, 높이)
const ROOMS := {
    "camp": Rect2i(2, 3, 11, 9),
    "nest": Rect2i(19, 2, 16, 14),
    "side": Rect2i(3, 19, 12, 10),
    "pit": Rect2i(24, 21, 26, 17),
}
const CORRIDORS := [Rect2i(12, 6, 8, 3), Rect2i(30, 15, 3, 7), Rect2i(6, 11, 3, 9), Rect2i(14, 24, 11, 3)]
const PILLARS := [Vector2i(24, 6), Vector2i(29, 11), Vector2i(23, 12), Vector2i(9, 22), Vector2i(29, 33), Vector2i(45, 25), Vector2i(46, 34)]
const SHADOW_R := 4.2

var grid := PackedByteArray()
var rig_pos := Vector3.ZERO
var stake_pos := Vector3.ZERO
var chest_pos := Vector3.ZERO
var stone: MeshInstance3D
var stone_rest_y := 6.0
var rig_ropes: Array = []
var shadow_mat: StandardMaterial3D
var stake_glow: MeshInstance3D
var chest: Node3D


func _ready() -> void:
    grid.resize(MW * MH)
    grid.fill(0)
    for r in ROOMS.values():
        carve(r)
    for c in CORRIDORS:
        carve(c)
    for p in PILLARS:
        grid[p.y * MW + p.x] = 0
    build_floor()
    build_walls()
    build_rig()
    build_chest()


func carve(r: Rect2i) -> void:
    for y in range(r.position.y, r.position.y + r.size.y):
        for x in range(r.position.x, r.position.x + r.size.x):
            grid[y * MW + x] = 1


func solid(tx: int, ty: int) -> bool:
    if tx < 0 or ty < 0 or tx >= MW or ty >= MH:
        return true
    return grid[ty * MW + tx] == 0


func solid_at(p: Vector3) -> bool:
    return solid(int(floor(p.x / G.TILE)), int(floor(p.z / G.TILE)))


func in_room(p: Vector3, room: String) -> bool:
    var r: Rect2i = ROOMS[room]
    return r.has_point(Vector2i(int(floor(p.x / G.TILE)), int(floor(p.z / G.TILE))))


func room_center(room: String) -> Vector3:
    var r: Rect2i = ROOMS[room]
    return Vector3((r.position.x + r.size.x * 0.5) * G.TILE, 0, (r.position.y + r.size.y * 0.5) * G.TILE)


func build_floor() -> void:
    var rects: Array = ROOMS.values() + CORRIDORS
    var i := 0
    for r in rects:
        var pm := PlaneMesh.new()
        pm.size = Vector2(r.size.x * G.TILE, r.size.y * G.TILE)
        var shade := 0.15 + 0.018 * (i % 3)
        var mi := Shapes.mesh(pm, Shapes.mat(Color(shade, shade * 1.12, shade * 1.03)))
        add_child(mi)
        mi.position = Vector3((r.position.x + r.size.x * 0.5) * G.TILE, 0.003 * i, (r.position.y + r.size.y * 0.5) * G.TILE)
        i += 1
    # 흩어진 돌멩이
    var spots := []
    for n in 360:
        var tx := randi() % MW
        var ty := randi() % MH
        if not solid(tx, ty):
            spots.append(Vector3(tx * G.TILE + randf() * G.TILE, 0.04, ty * G.TILE + randf() * G.TILE))
    var mm := MultiMesh.new()
    mm.transform_format = MultiMesh.TRANSFORM_3D
    mm.mesh = Shapes.sphere(0.16)
    mm.instance_count = spots.size()
    for k in spots.size():
        var s := randf_range(0.6, 1.9)
        mm.set_instance_transform(k, Transform3D(Basis().scaled(Vector3(s, 0.45, s * randf_range(0.7, 1.3))), spots[k]))
    var mmi := MultiMeshInstance3D.new()
    mmi.multimesh = mm
    mmi.material_override = Shapes.mat(Color(0.1, 0.12, 0.11))
    add_child(mmi)


func near_floor(tx: int, ty: int) -> bool:
    for dy in range(-1, 2):
        for dx in range(-1, 2):
            if not solid(tx + dx, ty + dy):
                return true
    return false


## 벽은 한 줄씩 이어 붙여 상자 몇 개로 만든다.
func build_walls() -> void:
    var body := StaticBody3D.new()
    body.collision_layer = 1
    body.collision_mask = 0
    add_child(body)
    var wall_mat := Shapes.mat(Color("#4A4339"))
    for ty in MH:
        var tx := 0
        while tx < MW:
            if solid(tx, ty) and near_floor(tx, ty):
                var start := tx
                while tx < MW and solid(tx, ty) and near_floor(tx, ty):
                    tx += 1
                var length := tx - start
                var center := Vector3((start + length * 0.5) * G.TILE, WALL_H * 0.5, (ty + 0.5) * G.TILE)
                body.add_child(Shapes.mesh(Shapes.box(length * G.TILE, WALL_H, G.TILE), wall_mat, center))
                var cs := CollisionShape3D.new()
                var sh := BoxShape3D.new()
                sh.size = Vector3(length * G.TILE, 3.0, G.TILE)
                cs.shape = sh
                cs.position = Vector3(center.x, 1.5, center.z)
                body.add_child(cs)
            else:
                tx += 1


## 두 점을 잇는 원기둥(밧줄, 기둥)
func segment(a: Vector3, b: Vector3, r: float, m: Material) -> MeshInstance3D:
    var mi := Shapes.mesh(Shapes.cyl(r, 1.0), m)
    set_segment(mi, a, b)
    return mi


static func set_segment(mi: MeshInstance3D, a: Vector3, b: Vector3) -> void:
    var l := maxf(0.05, a.distance_to(b))
    var up := (b - a) / l
    var x := up.cross(Vector3.FORWARD)
    if x.length() < 0.01:
        x = up.cross(Vector3.RIGHT)
    x = x.normalized()
    var z := x.cross(up).normalized()
    mi.transform = Transform3D(Basis(x, up * l, z), (a + b) * 0.5)


## 덮개돌을 매단 들보, 그림자, 말뚝
func build_rig() -> void:
    rig_pos = G.tile_pos(36, 27)
    stake_pos = rig_pos + Vector3(7.9, 0, 1.9)
    var wood := Shapes.mat(Color("#7A5A38"))
    var bronze := Shapes.mat(Color("#D09A58"), 0.6)
    var top := 8.0
    for sx in [-1.0, 1.0]:
        for sz in [-1.0, 1.0]:
            add_child(segment(rig_pos + Vector3(sx * 4.7, 0, sz * 1.3), rig_pos + Vector3(sx * 4.1, top, 0), 0.18, wood))
    add_child(segment(rig_pos + Vector3(-4.4, top, 0), rig_pos + Vector3(4.4, top, 0), 0.22, wood))
    stone = Shapes.mesh(Shapes.box(5.0, 1.0, 2.6), Shapes.mat(Color("#5D665F")), rig_pos + Vector3(0, stone_rest_y, 0))
    add_child(stone)
    for sx in [-1.6, 1.6]:
        var r := segment(rig_pos + Vector3(sx, top, 0), rig_pos + Vector3(sx, stone_rest_y + 0.5, 0), 0.05, bronze)
        add_child(r)
        rig_ropes.append(r)
    var r2 := segment(rig_pos + Vector3(4.3, top, 0), stake_pos + Vector3(0, 0.9, 0), 0.05, bronze)
    add_child(r2)
    rig_ropes.append(r2)
    shadow_mat = Shapes.glass(Color.BLACK, 0.45)
    var disc := Shapes.mesh(Shapes.cyl(SHADOW_R, 0.02), shadow_mat, rig_pos + Vector3(0, 0.03, 0))
    disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(disc)
    var stake_mesh := CylinderMesh.new()
    stake_mesh.top_radius = 0.18
    stake_mesh.bottom_radius = 0.24
    stake_mesh.height = 1.1
    add_child(Shapes.mesh(stake_mesh, wood, stake_pos + Vector3(0, 0.55, 0)))
    var tm := TorusMesh.new()
    tm.inner_radius = 0.6
    tm.outer_radius = 0.78
    stake_glow = Shapes.mesh(tm, Shapes.mat(G.COL_PATINA, 0.5, 2.5), stake_pos + Vector3(0, 0.06, 0))
    stake_glow.visible = false
    add_child(stake_glow)


func set_shadow_ready(ready: bool) -> void:
    if ready:
        shadow_mat.albedo_color = Color(G.COL_PATINA.r, G.COL_PATINA.g, G.COL_PATINA.b, 0.35)
    else:
        shadow_mat.albedo_color = Color(0, 0, 0, 0.45)
    stake_glow.visible = ready


func release_stone() -> void:
    for r in rig_ropes:
        r.visible = false


func build_chest() -> void:
    chest_pos = G.tile_pos(8, 25)
    chest = Node3D.new()
    add_child(chest)
    chest.position = chest_pos
    chest.add_child(Shapes.mesh(Shapes.box(1.2, 0.7, 0.8), Shapes.mat(Color("#7A5A38")), Vector3(0, 0.35, 0)))
    chest.add_child(Shapes.mesh(Shapes.box(0.2, 0.25, 0.1), Shapes.mat(G.COL_BRONZE, 0.5, 0.8), Vector3(0, 0.45, 0.42)))
