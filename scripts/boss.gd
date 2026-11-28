extends CharacterBody3D
## 불가사리. 때려서는 죽지 않는다. 넘어뜨려 덮개돌 그림자 아래로 끌어오고, 말뚝을 쳐야 잡힌다.

const Shapes = preload("res://scripts/shapes.gd")
const Level = preload("res://scripts/level.gd")

var radius := 2.4
var active := false
var crushed := false
var dead := false
var dropping := false
var state := "sleep"
var timer := 0.0
var topple := 0.0
var down_t := 0.0
var down_max := 5.3
var cd := 2.0
var smoke := 8.0
var flash := 0.0
var charge_dir := Vector3(0, 0, 1)
var heal_hint := false
var stone_v := 0.0
var body: Node3D
var hide_mat: StandardMaterial3D
var tele_disc: MeshInstance3D
var tele_line: MeshInstance3D


func _ready() -> void:
    motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
    collision_layer = 16
    collision_mask = 1 | 2
    var cs := CollisionShape3D.new()
    var sh := CylinderShape3D.new()
    sh.radius = 2.0
    sh.height = 3.0
    cs.shape = sh
    cs.position.y = 1.5
    add_child(cs)
    body = Shapes.beast()
    body.scale = Vector3.ONE * 0.95
    add_child(body)
    var hide_mesh: MeshInstance3D = body.get_child(0)
    hide_mat = hide_mesh.material_override
    add_child(Shapes.shadow(3.0))
    tele_disc = Shapes.mesh(Shapes.cyl(6.6, 0.02), Shapes.glass(G.COL_EMBER, 0.22))
    tele_disc.top_level = true
    tele_disc.visible = false
    add_child(tele_disc)
    tele_line = Shapes.mesh(Shapes.box(4.0, 0.02, 1.0), Shapes.glass(G.COL_EMBER, 0.2))
    tele_line.top_level = true
    tele_line.visible = false
    add_child(tele_line)
    visible = false


func home() -> Vector3:
    return G.level.rig_pos + Vector3(13.0, 0, 6.0)


func start() -> void:
    active = true
    crushed = false
    dropping = false
    visible = true
    global_position = home()
    state = "roar"
    timer = 1.5
    topple = 0.0
    down_t = 0.0
    down_max = 7.0 if G.easy else 5.3
    cd = 2.0
    smoke = 8.0
    G.add_shake(14.0)
    G.stats.boss_t0 = Time.get_ticks_msec()
    G.say("불가사리다! 죽지 않는 짐승. 밧줄로 넘어뜨려 덮개돌 그림자 아래로 끌어오고, 말뚝을 망치로 쳐라.", 7.0)


func reset_position() -> void:
    global_position = home()
    state = "roar"
    timer = 1.0
    topple = 0.0
    down_t = 0.0
    cd = 2.0


func forward() -> Vector3:
    return Vector3(sin(body.rotation.y), 0, cos(body.rotation.y))


func stomp_center() -> Vector3:
    return global_position + forward() * 1.7


func in_shadow() -> bool:
    return G.flat_dist(global_position, G.level.rig_pos) < Level.SHADOW_R


func face(dir: Vector3, delta: float) -> void:
    body.rotation.y = lerp_angle(body.rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-6.0 * delta))


func _physics_process(delta: float) -> void:
    if not active or not G.playing:
        return
    if dropping:
        update_drop(delta)
        return
    if crushed:
        return
    flash = maxf(0.0, flash - delta)
    hide_mat.albedo_color = Color("#8AA197") if flash > 0.0 else Color("#3D4A43")
    var P = G.player
    var to: Vector3 = G.flat(P.global_position - global_position)
    var d := to.length()
    var dir := to / d if d > 0.01 else Vector3(0, 0, 1)
    tele_disc.visible = false
    tele_line.visible = false
    match state:
        "roar":
            timer -= delta
            if timer <= 0.0:
                state = "chase"
        "chase":
            face(dir, delta)
            if P.dead_t <= 0.0:
                velocity = dir * 2.4
                move_and_slide()
            cd -= delta
            if cd <= 0.0 and P.dead_t <= 0.0:
                if d < 7.0:
                    state = "stomp_wind"
                    timer = 0.8
                elif d < 23.0:
                    state = "charge_wind"
                    timer = 0.77
                    charge_dir = dir
                cd = randf_range(1.8, 2.8)
            smoke -= delta
            if state == "chase" and smoke <= 0.0:
                smoke = randf_range(8.0, 11.5)
                state = "stagger"
                timer = 0.85
                G.pop(global_position + Vector3(0, 1.0, 0), "비틀…", G.COL_MUTED)
                G.main.puff(global_position + forward() * 3.0 + Vector3(0, 2.0, 0), Color("#6B6F68"), 14)
            if P.dead_t <= 0.0 and d < radius + 0.75:
                P.hurt(12.0, global_position)
        "stagger":
            timer -= delta
            if timer <= 0.0:
                state = "chase"
        "stomp_wind":
            tele_disc.visible = true
            tele_disc.global_position = stomp_center() + Vector3(0, 0.05, 0)
            timer -= delta
            if timer <= 0.0:
                state = "recover"
                timer = 0.65
                var sc := stomp_center()
                G.add_shake(12.0)
                G.main.ring(sc, 6.6, G.COL_EMBER)
                G.main.puff(sc, Color("#8C8F84"), 26)
                if P.dead_t <= 0.0 and G.flat_dist(P.global_position, sc) < 6.6:
                    P.hurt(22.0, sc)
                if G.yeoul.down_t <= 0.0 and G.flat_dist(G.yeoul.global_position, sc) < 6.6:
                    G.yeoul.hurt(18.0)
        "charge_wind":
            face(charge_dir, delta * 3.0)
            tele_line.visible = true
            var ln := 12.0
            var rot := Basis(Vector3.UP, atan2(charge_dir.x, charge_dir.z)) * Basis.from_scale(Vector3(1, 1, ln))
            tele_line.global_transform = Transform3D(rot, global_position + charge_dir * ln * 0.5 + Vector3(0, 0.05, 0))
            timer -= delta
            if timer <= 0.0:
                state = "charge"
                timer = 0.8
        "charge":
            face(charge_dir, delta * 3.0)
            velocity = charge_dir * 15.0
            var hit_wall := move_and_slide()
            if P.dead_t <= 0.0 and G.flat_dist(P.global_position, global_position) < radius + 0.7:
                P.hurt(26.0, global_position)
            if G.yeoul.down_t <= 0.0 and G.flat_dist(G.yeoul.global_position, global_position) < radius + 0.6:
                G.yeoul.hurt(20.0)
            timer -= delta
            if hit_wall or timer <= 0.0:
                state = "recover"
                timer = 0.8
                if hit_wall:
                    G.add_shake(8.0)
        "recover":
            timer -= delta
            if timer <= 0.0:
                state = "chase"
        "down":
            down_t -= delta
            if down_t <= 0.0:
                state = "chase"
                topple = 0.0
                G.pop(global_position + Vector3(0, 1.0, 0), "일어났다!", G.COL_EMBER)
                G.say("불가사리가 일어났다. 다시 넘어뜨려라!", 3.0)
    if state != "down" and topple > 0.0:
        topple = maxf(0.0, topple - 3.0 * delta)
    global_position.y = 0.0
    var sy := 0.52 if state == "down" else 0.95
    body.scale.y = lerpf(body.scale.y, sy, 1.0 - exp(-10.0 * delta))
    G.level.set_shadow_ready(state == "down" and in_shadow())


func add_topple(v: float) -> void:
    if state == "down" or crushed or dropping:
        return
    topple = minf(100.0, topple + v)
    G.pop(global_position + Vector3(0, 1.6, 0), "넘어뜨리기 +%d" % int(v), G.COL_BRONZE)
    if topple >= 100.0:
        state = "down"
        down_t = down_max
        G.stats.downs += 1
        G.add_shake(14.0)
        G.add_hitstop(0.12)
        G.main.puff(global_position, Color("#8C8F84"), 30)
        G.pop(global_position + Vector3(0, 0.8, 0), "넘어졌다!", G.COL_BRONZE, true)
        G.say("그림자 아래다! 말뚝을 망치로 쳐라!" if in_shadow() else "넘어졌다! 밧줄로 끌어 그림자 아래로!", 3.5)


func hit(n: int, t: float) -> void:
    flash = 0.1
    G.pop(global_position + Vector3(randf_range(-1.0, 1.0), 0.6, 0), str(n), G.COL_INK)
    G.add_shake(5.0)
    if not heal_hint:
        heal_hint = true
        G.pop(global_position + Vector3(0, 2.0, 0), "상처가 금세 아문다", G.COL_MUTED, true)
    add_topple(t)


func on_rope() -> void:
    G.stats.rope_hits += 1
    if state == "down":
        drag(3.5)
    else:
        add_topple(25.0)
    G.check_verses()


func drag(dist_m: float) -> void:
    var P = G.player
    var to: Vector3 = G.flat(P.global_position - global_position)
    if to.length() < radius + 1.2:
        return
    var step := to.normalized() * dist_m / 4.0
    for i in 4:
        move_and_collide(step)
    global_position.y = 0.0
    G.stats.dragged = true
    G.add_shake(6.0)
    G.pop(global_position + Vector3(0, 1.2, 0), "끌었다!", G.COL_PATINA, true)
    if in_shadow():
        G.say("그림자 아래다! 말뚝을 망치로 쳐라!", 3.5)
    G.check_verses()


func strike_stake() -> void:
    if dropping or crushed:
        return
    if state == "down" and in_shadow():
        dropping = true
        stone_v = 0.0
        G.level.set_shadow_ready(false)
        G.level.release_stone()
        G.pop(G.level.stake_pos + Vector3(0, 0.5, 0), "탁!", G.COL_INK, true)
        G.say("말뚝이 빠졌다!", 2.0)
    else:
        G.pop(G.level.stake_pos + Vector3(0, 0.5, 0), "그림자 밖이다!" if state == "down" else "아직이다!", G.COL_EMBER)


func update_drop(delta: float) -> void:
    stone_v += 22.0 * delta
    var y: float = G.level.stone.position.y - stone_v * delta
    if y <= 1.4:
        y = 1.4
        dropping = false
        crushed = true
        body.scale.y = 0.4
        G.add_shake(28.0)
        G.add_hitstop(0.2)
        G.main.puff(G.level.rig_pos, Color("#8C8F84"), 60)
        G.stats.boss_time = (Time.get_ticks_msec() - G.stats.boss_t0) / 1000.0
        G.main.on_boss_crushed()
    G.level.stone.position.y = y
