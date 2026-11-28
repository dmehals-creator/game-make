extends CharacterBody3D
## 쇠벌레, 큰 쇠벌레, 침벌레

const Shapes = preload("res://scripts/shapes.gd")
const DEF := {
    "bug": {"name": "쇠벌레", "hp": 24.0, "r": 0.55, "sp": 4.2, "dmg": 7.0, "xp": 7, "drop": 0.16, "s": 1.0, "color": Color("#B98A4E")},
    "bigbug": {"name": "큰 쇠벌레", "hp": 90.0, "r": 0.95, "sp": 2.7, "dmg": 15.0, "xp": 24, "drop": 0.65, "s": 1.8, "color": Color("#A8783E")},
    "spitter": {"name": "침벌레", "hp": 34.0, "r": 0.55, "sp": 3.3, "dmg": 9.0, "xp": 12, "drop": 0.35, "s": 1.05, "color": Color("#7E9A62")},
}

var kind := "bug"
var title := "쇠벌레"
var radius := 0.55
var hp := 24.0
var max_hp := 24.0
var speed := 4.2
var dmg := 7.0
var xp := 7
var drop := 0.16
var atk_cd := 1.0
var stun := 0.0
var aggro := false
var dead := false
var burn := 0.0
var burn_tick := 0.0
var yank_to = null
var yank_t := 0.0
var knock := Vector3.ZERO
var flash := 0.0
var walk_t := 0.0
var base_color := Color("#B98A4E")
var body: Node3D
var shell_mat: StandardMaterial3D
var bar: Node3D
var bar_fill: MeshInstance3D
var stun_ring: MeshInstance3D


func setup(k: String, lv: int, angry := false) -> void:
    kind = k
    var d: Dictionary = DEF[k]
    title = d.name
    radius = d.r
    max_hp = round(d.hp * (1.0 + (lv - 1) * 0.12))
    hp = max_hp
    speed = d.sp * randf_range(0.9, 1.1)
    dmg = d.dmg
    xp = d.xp
    drop = d.drop
    aggro = angry
    base_color = d.color
    atk_cd = randf_range(0.3, 1.0)


func _ready() -> void:
    add_to_group("enemies")
    motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
    collision_layer = 4
    collision_mask = 1 | 4
    var cs := CollisionShape3D.new()
    var sh := SphereShape3D.new()
    sh.radius = radius * 0.9
    cs.shape = sh
    cs.position.y = 0.5
    add_child(cs)
    var s: float = DEF[kind].s
    body = Shapes.bug(base_color, s)
    add_child(body)
    var shell: MeshInstance3D = body.get_child(0)
    shell_mat = shell.material_override
    add_child(Shapes.shadow(radius * 1.1))
    body.rotation.y = randf() * TAU
    # 다친 적 위의 체력 막대. 카메라와 같은 각도로 눕혀서 화면을 향하게 한다.
    bar = Node3D.new()
    bar.position = Vector3(0, 0.9 * s + 0.6, 0)
    bar.rotation_degrees = Vector3(G.CAM_PITCH, G.CAM_YAW, 0)
    bar.visible = false
    add_child(bar)
    var back_mat := Shapes.glass(Color.BLACK, 0.6)
    back_mat.no_depth_test = true
    bar.add_child(Shapes.mesh(Shapes.box(1.0, 0.13, 0.01), back_mat))
    var fill_mat := Shapes.glass(G.COL_EMBER, 0.95)
    fill_mat.no_depth_test = true
    fill_mat.render_priority = 1
    bar_fill = Shapes.mesh(Shapes.box(1.0, 0.13, 0.01), fill_mat, Vector3(0, 0, 0.01))
    bar.add_child(bar_fill)
    var tm := TorusMesh.new()
    tm.inner_radius = 0.2
    tm.outer_radius = 0.27
    stun_ring = Shapes.mesh(tm, Shapes.mat(G.COL_INK, 0.5, 1.2), Vector3(0, 0.75 * s + 0.25, 0))
    stun_ring.visible = false
    add_child(stun_ring)


## 맞았다. 여울의 방울이나 불탐처럼 몽돌이 직접 친 것이 아니면 by_player를 끈다.
func hit(n: int, dir: Vector3, kb: float, color := Color(0.9, 0.92, 0.89), by_player := true) -> void:
    if dead:
        return
    hp -= n
    flash = 0.12
    aggro = true
    G.pop(global_position, str(n), color)
    if kb > 0.0:
        knock += dir * kb * 2.2
    if by_player:
        var P = G.player
        if P.bonus.life_hit > 0.0:
            P.hp = minf(P.max_hp, P.hp + P.bonus.life_hit)
        if P.gear.trinket != null and P.gear.trinket.burn:
            burn = 2.5
    if hp <= 0.0:
        die()


func yank(dest: Vector3, stun_time: float) -> void:
    if dead:
        return
    yank_to = Vector3(dest.x, 0, dest.z)
    if G.level.solid_at(yank_to):
        yank_to = G.flat(G.player.global_position)
    yank_t = 0.25
    stun = maxf(stun, stun_time)
    aggro = true


func die() -> void:
    if dead:
        return
    dead = true
    remove_from_group("enemies")
    collision_layer = 0
    collision_mask = 0
    bar.visible = false
    stun_ring.visible = false
    G.stats.kills += 1
    if kind != "bigbug":
        G.stats.bug_kills += 1
    G.main.puff(global_position, base_color, 16)
    G.player.gain_xp(xp)
    if randf() < drop:
        G.main.spawn_drop(global_position, 0, false)
    if randf() < 0.05:
        G.main.spawn_drop(global_position, 0, true)
    G.check_verses()
    var tw := create_tween()
    tw.tween_property(body, "scale", Vector3(body.scale.x * 1.3, 0.05, body.scale.z * 1.3), 0.25)
    tw.tween_callback(queue_free)


func _physics_process(delta: float) -> void:
    if dead or not G.playing:
        return
    flash = maxf(0.0, flash - delta)
    atk_cd = maxf(0.0, atk_cd - delta)
    if flash > 0.0:
        shell_mat.albedo_color = Color("#F1D7A8")
    elif burn > 0.0:
        shell_mat.albedo_color = base_color.lerp(G.COL_EMBER, 0.5 + 0.3 * sin(Time.get_ticks_msec() * 0.02))
    else:
        shell_mat.albedo_color = base_color
    var f := clampf(hp / max_hp, 0.0, 1.0)
    bar.visible = hp < max_hp
    bar_fill.scale.x = maxf(0.001, f)
    bar_fill.position.x = -(1.0 - f) * 0.5
    stun_ring.visible = stun > 0.0 and yank_to == null
    stun_ring.rotation.y += delta * 7.0
    if burn > 0.0:
        burn -= delta
        burn_tick -= delta
        if burn_tick <= 0.0:
            burn_tick = 0.5
            hit(3 + G.player.lv, Vector3.ZERO, 0.0, G.COL_EMBER, false)
            if dead:
                return
    if yank_to != null:
        yank_t -= delta
        global_position = global_position.lerp(yank_to, 1.0 - exp(-20.0 * delta))
        if yank_t <= 0.0:
            yank_to = null
        return
    if knock.length() > 0.05:
        velocity = knock
        move_and_slide()
        knock *= pow(0.002, delta)
    if stun > 0.0:
        stun -= delta
        global_position.y = 0.0
        return
    var P = G.player
    if not aggro and P.dead_t <= 0.0 and G.flat_dist(global_position, P.global_position) < 17.0 and G.main.line_clear(global_position, P.global_position):
        aggro = true
    if not aggro or P.dead_t > 0.0:
        body.position.y = 0.0
        return
    var tgt = P
    var Y = G.yeoul
    if Y.down_t <= 0.0 and G.flat_dist(global_position, Y.global_position) < G.flat_dist(global_position, P.global_position) * 0.6:
        tgt = Y
    var to: Vector3 = G.flat(tgt.global_position - global_position)
    var d := to.length()
    var dir := to / d if d > 0.01 else Vector3(0, 0, 1)
    body.rotation.y = lerp_angle(body.rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-10.0 * delta))
    var moving := false
    if kind == "spitter":
        var want := 0.0
        if d < 7.0:
            want = -1.0
        elif d > 11.0:
            want = 1.0
        if want != 0.0:
            velocity = dir * speed * want
            move_and_slide()
            moving = true
        if atk_cd <= 0.0 and d < 17.0 and G.main.line_clear(global_position, tgt.global_position):
            G.main.shoot(global_position + Vector3(0, 0.6, 0), tgt.global_position, "e", dmg)
            atk_cd = 1.8
    else:
        if d > radius + tgt.radius + 0.25:
            velocity = dir * speed
            move_and_slide()
            moving = true
        elif atk_cd <= 0.0:
            atk_cd = 0.9
            body.position += dir * 0.25
            if tgt == P:
                P.hurt(dmg, global_position)
            else:
                tgt.hurt(dmg)
    if moving:
        walk_t += delta * speed
        body.position = Vector3(0, absf(sin(walk_t * 2.5)) * 0.07, 0)
    else:
        body.position = body.position.lerp(Vector3.ZERO, 1.0 - exp(-12.0 * delta))
    global_position.y = 0.0
