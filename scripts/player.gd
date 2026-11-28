extends CharacterBody3D
## 몽돌: 움직임, 망치, 밧줄, 기술, 체력, 레벨, 장비

const Shapes = preload("res://scripts/shapes.gd")
const Loot = preload("res://scripts/loot.gd")
const SWING_T := 0.30

var radius := 0.55
var hp := 100.0
var max_hp := 100.0
var lv := 1
var xp := 0
var strength := 10.0
var herbs := 3
var dead_t := 0.0
var inv_t := 0.0
var atk_cd := 0.0
var rope_cd := 0.0
var slam_cd := 0.0
var spin_cd := 0.0
var swing_t := 0.0
var swing_hit := false
var swing_dir := Vector3(0, 0, 1)
var aim_dir := Vector3(0, 0, 1)
var buff_atk := 0.0
var atk_buf := 0.0
var rope_buf := 0.0
var spin_fx := 0.0
var move_to = null
var stuck_t := 0.0
var target = null
var rope = null
var gear := {"weapon": null, "armor": null, "trinket": null}
var bonus := {"atk_spd": 0.0, "armor": 0.0, "hp": 0.0, "dmg": 0.0, "life_hit": 0.0, "move": 0.0, "rope_cd": 0.0}
var body: Node3D
var pivot: Node3D
var rope_mesh: MeshInstance3D
var slash: MeshInstance3D
var slash_mat: StandardMaterial3D


func _ready() -> void:
    motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
    collision_layer = 2
    collision_mask = 1 | 16
    var cs := CollisionShape3D.new()
    var sh := CapsuleShape3D.new()
    sh.radius = 0.45
    sh.height = 1.8
    cs.shape = sh
    cs.position.y = 0.9
    add_child(cs)
    var p: Dictionary = Shapes.person(Color("#A8703E"), "knot" if G.gender == "f" else "short", "maul")
    body = p.root
    pivot = p.pivot
    add_child(body)
    add_child(Shapes.shadow(0.6))
    var torch := OmniLight3D.new()
    torch.light_color = Color("#F0C890")
    torch.light_energy = 1.7
    torch.omni_range = 10.0
    torch.position = Vector3(0, 2.8, 0)
    add_child(torch)
    rope_mesh = Shapes.mesh(Shapes.cyl(0.035, 1.0), Shapes.mat(G.COL_BRONZE, 0.5))
    rope_mesh.top_level = true
    rope_mesh.visible = false
    add_child(rope_mesh)
    slash_mat = Shapes.glass(G.COL_INK, 0.0)
    slash_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    slash = Shapes.mesh(Shapes.sector(0.7, 2.6, 124.0), slash_mat)
    slash.top_level = true
    slash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(slash)
    gear.weapon = Loot.finish({"slot": "weapon", "rar": 0, "name": "돌망치", "note": "", "aff": [], "burn": false}, 1)
    recalc_gear()
    hp = max_hp


# ---------- 능력치 ----------
func base_hp() -> float:
    return 100.0 + (lv - 1) * 14.0


func armor_value() -> float:
    var a: float = bonus.armor
    if gear.armor != null:
        a += gear.armor["armor"]
    return a


func weapon_dmg() -> Vector2:
    var lo := 4.0
    var hi := 7.0
    if gear.weapon != null:
        lo = gear.weapon["min"]
        hi = gear.weapon["max"]
    var m: float = (1.0 + strength / 40.0) * (1.0 + (bonus.dmg + G.vers_bonus.dmg) / 100.0)
    return Vector2(lo * m, hi * m)


func roll_dmg(mult := 1.0) -> int:
    var d := weapon_dmg()
    return maxi(1, int(round(randf_range(d.x, d.y) * mult)))


func atk_interval() -> float:
    var buff := 0.35 if buff_atk > 0.0 else 0.0
    return 0.5 / (1.0 + bonus.atk_spd / 100.0 + buff)


func move_speed() -> float:
    return 6.2 * (1.0 + (bonus.move + G.vers_bonus.move) / 100.0)


func rope_cooldown() -> float:
    return 1.15 * (1.0 - minf(0.6, (bonus.rope_cd + G.vers_bonus.rope_cd) / 100.0))


func has_skill(s: String) -> bool:
    return lv >= (2 if s == "slam" else 3)


# ---------- 겨냥 ----------
func move_input() -> Vector2:
    return Input.get_vector("move_left", "move_right", "move_up", "move_down")


func aim_point() -> Vector3:
    if G.main.last_input == "mouse":
        return G.main.mouse_ground()
    var e = G.nearest_target(global_position, 13.0)
    if e:
        return e.global_position
    return global_position + aim_dir * 3.0


func dir_to(p: Vector3) -> Vector3:
    var d := G.flat(p - global_position)
    if d.length() > 0.01:
        return d.normalized()
    return aim_dir


## 왼쪽 클릭: 적이면 다가가 치고, 땅이면 걸어간다.
func on_click(ground: Vector3) -> void:
    if dead_t > 0.0:
        return
    var foe = G.main.enemy_at(ground, 1.1)
    if foe:
        target = foe
        move_to = null
    elif G.boss and G.boss.active and G.flat_dist(ground, G.level.stake_pos) < 1.4:
        target = "stake"
        move_to = null
    elif move_input().length() < 0.15:
        move_to = ground
        target = null
    else:
        atk_buf = 0.2


# ---------- 매 프레임 ----------
func _physics_process(delta: float) -> void:
    if not G.playing:
        return
    if dead_t > 0.0:
        dead_t -= delta
        body.rotation.z = 1.4
        rope_mesh.visible = false
        if dead_t <= 0.0:
            body.rotation.z = 0.0
            G.main.respawn()
        return
    for k in ["inv_t", "atk_cd", "rope_cd", "slam_cd", "spin_cd", "buff_atk", "atk_buf", "rope_buf", "spin_fx"]:
        set(k, maxf(0.0, get(k) - delta))
    var mi := move_input()
    var vel := Vector3.ZERO
    var sp := move_speed() * (0.35 if swing_t > 0.0 else 1.0)
    var mouse_held: bool = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and G.main.last_input == "mouse"
    if mi.length() > 0.15:
        var dir: Vector3 = G.main.cam_yaw_basis() * Vector3(mi.x, 0, mi.y)
        dir.y = 0.0
        vel = dir.normalized() * sp * minf(1.0, mi.length())
        move_to = null
        target = null
        if G.main.last_input != "mouse":
            aim_dir = dir.normalized()
        if mouse_held:
            atk_buf = maxf(atk_buf, 0.02)
    elif target != null:
        var tpos := Vector3.ZERO
        var reach := 2.2
        if typeof(target) == TYPE_STRING:
            tpos = G.level.stake_pos
        elif not is_instance_valid(target) or target.dead or (target == G.boss and target.crushed):
            target = null
        else:
            tpos = target.global_position
            reach = target.radius + 2.0
        if target != null:
            if G.flat_dist(global_position, tpos) > reach:
                vel = dir_to(G.main.next_waypoint(global_position, tpos)) * sp
            elif atk_cd <= 0.0 and swing_t <= 0.0:
                start_swing(dir_to(tpos))
                if not mouse_held:
                    target = null
    elif move_to != null:
        if G.flat_dist(global_position, move_to) < 0.3:
            move_to = null
        else:
            vel = dir_to(G.main.next_waypoint(global_position, move_to)) * sp
    if mouse_held and target == null and mi.length() < 0.15 and swing_t <= 0.0:
        move_to = G.main.mouse_ground()
    velocity = vel
    var before := global_position
    move_and_slide()
    global_position.y = 0.0
    # 벽에 막혀 제자리걸음이면 걷기를 멈춘다
    if move_to != null and not mouse_held and G.flat_dist(before, global_position) < vel.length() * delta * 0.2:
        stuck_t += delta
        if stuck_t > 0.4:
            move_to = null
    else:
        stuck_t = 0.0
    if G.main.last_input == "mouse":
        aim_dir = dir_to(G.main.mouse_ground())
    if Input.is_action_just_pressed("attack"):
        atk_buf = 0.18
    if Input.is_action_just_pressed("rope"):
        rope_buf = 0.18
    if atk_buf > 0.0 and atk_cd <= 0.0 and swing_t <= 0.0:
        atk_buf = 0.0
        start_swing(dir_to(aim_point()))
    if rope_buf > 0.0 and rope_cd <= 0.0 and rope == null:
        rope_buf = 0.0
        throw_rope(dir_to(aim_point()))
    if Input.is_action_just_pressed("slam"):
        try_skill("slam")
    if Input.is_action_just_pressed("spin"):
        try_skill("spin")
    if Input.is_action_just_pressed("potion"):
        drink_herb()
    if swing_t > 0.0:
        swing_t -= delta
        if not swing_hit and swing_t <= SWING_T * 0.5:
            swing_hit = true
            swing_check()
    update_rope(delta)
    update_visual(delta, vel)


func try_skill(s: String) -> void:
    if not has_skill(s):
        G.pop(global_position, "레벨 %d에 배운다" % (2 if s == "slam" else 3), G.COL_MUTED)
    elif s == "slam" and slam_cd <= 0.0:
        do_slam()
    elif s == "spin" and spin_cd <= 0.0:
        do_spin()


# ---------- 망치 ----------
func start_swing(dir: Vector3) -> void:
    swing_t = SWING_T
    swing_hit = false
    swing_dir = dir
    aim_dir = dir
    atk_cd = atk_interval()


func in_arc(pos: Vector3, r: float, reach: float, arc_deg: float) -> bool:
    var to := G.flat(pos - global_position)
    var d := to.length() - r
    if d > reach:
        return false
    if d < 0.4:
        return true
    return rad_to_deg(swing_dir.angle_to(to.normalized())) <= arc_deg


func swing_check() -> void:
    var any := false
    slash.global_transform = Transform3D(Basis(Vector3.UP, atan2(swing_dir.x, swing_dir.z)), global_position + Vector3(0, 0.9, 0))
    slash_mat.albedo_color.a = 0.38
    create_tween().tween_property(slash_mat, "albedo_color:a", 0.0, 0.18)
    for e in G.enemies():
        if not e.dead and in_arc(e.global_position, e.radius, 2.3, 62.0):
            e.hit(roll_dmg(1.0), swing_dir, 3.0)
            any = true
    var B = G.boss
    if B and B.active and not B.crushed and not B.dropping:
        if in_arc(B.global_position, B.radius, 2.3, 62.0):
            B.hit(roll_dmg(1.0), 5.0)
            any = true
        if G.flat_dist(global_position, G.level.stake_pos) < 2.6:
            B.strike_stake()
            any = true
    if any:
        G.add_hitstop(0.05)
        G.add_shake(3.0)


# ---------- 밧줄 ----------
func throw_rope(dir: Vector3) -> void:
    rope = {"dir": dir, "len": 0.0, "out": true}
    rope_cd = rope_cooldown()
    aim_dir = dir


func update_rope(delta: float) -> void:
    if rope == null:
        rope_mesh.visible = false
        return
    if rope.out:
        rope.len += 42.0 * delta
        var g: Vector3 = global_position + rope.dir * rope.len
        if G.level.solid_at(g) or rope.len >= 12.0:
            rope.out = false
        else:
            for e in G.enemies():
                if not e.dead and G.flat_dist(e.global_position, g) < e.radius + 0.45:
                    rope_foe(e)
                    rope.out = false
                    break
            var B = G.boss
            if rope.out and B and B.active and not B.crushed and not B.dropping and G.flat_dist(B.global_position, g) < B.radius + 0.45:
                B.on_rope()
                rope.out = false
    else:
        rope.len -= 55.0 * delta
        if rope.len <= 0.0:
            rope = null
            rope_mesh.visible = false
            return
    var a := global_position + Vector3(0, 1.15, 0)
    var b: Vector3 = global_position + rope.dir * rope.len + Vector3(0, 1.0, 0)
    G.level.set_segment(rope_mesh, a, b)
    rope_mesh.visible = true


func rope_foe(e) -> void:
    var dir := dir_to(e.global_position)
    var dest: Vector3 = global_position + dir * (radius + e.radius + 0.4)
    if e.kind == "bigbug":
        dest = (dest + e.global_position) * 0.5
        e.yank(dest, 0.7)
    else:
        e.yank(dest, 1.2)
    G.stats.rope_hits += 1
    G.pop(e.global_position, "휙!", G.COL_PATINA)
    e.hit(roll_dmg(0.4), dir, 0.0)
    G.check_verses()


# ---------- 기술 ----------
func do_slam() -> void:
    slam_cd = 6.0
    swing_t = SWING_T
    swing_hit = true
    swing_dir = aim_dir
    G.add_shake(9.0)
    G.add_hitstop(0.06)
    G.main.ring(global_position, 4.6, G.COL_BRONZE)
    G.main.puff(global_position, Color("#8C8F84"), 24)
    for e in G.enemies():
        if not e.dead and G.flat_dist(global_position, e.global_position) < 4.6 + e.radius:
            e.hit(roll_dmg(1.6), dir_to(e.global_position), 5.0)
            if not e.dead:
                e.stun = maxf(e.stun, 0.7)
    var B = G.boss
    if B and B.active and not B.crushed and not B.dropping:
        if G.flat_dist(global_position, B.global_position) < 4.6 + B.radius:
            B.hit(roll_dmg(1.6), 15.0)
        if G.flat_dist(global_position, G.level.stake_pos) < 4.6:
            B.strike_stake()


func do_spin() -> void:
    spin_cd = 9.0
    spin_fx = 0.4
    G.add_shake(7.0)
    G.main.ring(global_position, 6.2, G.COL_PATINA)
    for e in G.enemies():
        if e.dead:
            continue
        if G.flat_dist(global_position, e.global_position) < 6.2 + e.radius:
            var dir := dir_to(e.global_position)
            e.yank(global_position + dir * (radius + e.radius + 0.4), 0.85)
            e.hit(roll_dmg(1.0), dir, 0.0)
            G.stats.rope_hits += 1
    var B = G.boss
    if B and B.active and not B.crushed and not B.dropping and G.flat_dist(global_position, B.global_position) < 6.2 + B.radius:
        if B.state == "down":
            B.drag(3.6)
        else:
            B.add_topple(20.0)
    G.check_verses()


func drink_herb() -> void:
    if herbs <= 0:
        G.pop(global_position, "약초가 없다", G.COL_MUTED)
        return
    if hp >= max_hp:
        G.pop(global_position, "아직 멀쩡하다", G.COL_MUTED)
        return
    herbs -= 1
    var n := int(round(max_hp * 0.45))
    hp = minf(max_hp, hp + n)
    G.pop(global_position, "+%d" % n, G.COL_PATINA, true)
    G.main.puff(global_position, G.COL_PATINA, 14)


# ---------- 맞기, 레벨, 장비 ----------
func hurt(n: float, src_pos = null) -> void:
    if dead_t > 0.0 or inv_t > 0.0 or not G.playing:
        return
    var mult := 0.6 if G.easy else 1.0
    var dmg := maxi(1, int(round(n * mult * 100.0 / (100.0 + armor_value() * 4.0))))
    hp -= dmg
    inv_t = 0.4
    G.stats.hurt += dmg
    G.pop(global_position, "-%d" % dmg, G.COL_EMBER)
    G.add_shake(4.0)
    if src_pos != null:
        move_and_collide(G.flat(global_position - src_pos).normalized() * 0.25)
        global_position.y = 0.0
    if hp <= 0.0:
        hp = 0.0
        dead_t = 2.0
        G.stats.deaths += 1
        rope = null
        target = null
        move_to = null
        G.say("쓰러졌다… 잃는 것은 없다. 곧 다시 일어난다.", 3.0)


func gain_xp(n: int) -> void:
    xp += n
    while lv < G.EXP_LV.size() - 1 and xp >= G.EXP_LV[lv + 1]:
        lv += 1
        strength += 2.0
        max_hp = base_hp() + bonus.hp
        hp = max_hp
        G.main.ring(global_position, 3.2, G.COL_BRONZE)
        G.main.puff(global_position, G.COL_BRONZE, 26)
        var sub := "체력 +14 · 힘 +2"
        if lv == 2:
            sub = "새 기술 · 땅 내려찍기 (1)"
        elif lv == 3:
            sub = "새 기술 · 휘감아 던지기 (2)"
        G.banner("레벨 %d!" % lv, sub, G.COL_BRONZE)


func recalc_gear() -> void:
    var b := {"atk_spd": 0.0, "armor": 0.0, "hp": 0.0, "dmg": 0.0, "life_hit": 0.0, "move": 0.0, "rope_cd": 0.0}
    for s in gear:
        var it = gear[s]
        if it == null:
            continue
        for a in it.aff:
            b[a.k] += a.v
    var old := max_hp
    bonus = b
    max_hp = base_hp() + b.hp
    hp = clampf(hp + maxf(0.0, max_hp - old), 1.0, max_hp)
    # 망치 머리 색이 등급을 따라간다
    var head: MeshInstance3D = pivot.get_child(1)
    var w = gear.weapon
    if w != null and w.rar >= 1:
        head.material_override = Shapes.mat(G.RAR[w.rar].color, 0.6, 0.6 + 0.4 * w.rar)
    else:
        head.material_override = Shapes.mat(Color("#808A81"), 0.7)


func take_item(it: Dictionary) -> void:
    var best = G.stats.best_item
    if it.rar > G.stats.best_rar or (best != null and it.rar == G.stats.best_rar and it.score > best.score):
        G.stats.best_rar = it.rar
        G.stats.best_item = it
    var cur = gear[it.slot]
    var better: bool = cur == null or it.score > cur.score
    if better:
        gear[it.slot] = it
        recalc_gear()
        if it.rar >= 2:
            G.banner(it.name, "%s 등급 · 장착했다" % G.RAR[it.rar].name, G.RAR[it.rar].color)
    else:
        G.stats.junk += 1
    G.hud.loot_card(it, better)
    G.check_verses()


# ---------- 모양 ----------
func update_visual(delta: float, vel: Vector3) -> void:
    var face := aim_dir
    if swing_t <= 0.0 and G.main.last_input != "mouse" and vel.length() > 0.1:
        face = vel.normalized()
    var goal := atan2(face.x, face.z)
    if spin_fx > 0.0:
        body.rotation.y += 28.0 * delta
    else:
        body.rotation.y = lerp_angle(body.rotation.y, goal, 1.0 - exp(-18.0 * delta))
    var rx := 0.9
    if swing_t > 0.0:
        var k := 1.0 - swing_t / SWING_T
        if k < 0.15:
            rx = lerpf(0.9, -1.8, k / 0.15)
        else:
            rx = lerpf(-1.8, 0.7, clampf((k - 0.15) / 0.5, 0.0, 1.0))
    pivot.rotation.x = lerpf(pivot.rotation.x, rx, 1.0 - exp(-30.0 * delta))
    if vel.length() > 0.5:
        body.position.y = absf(sin(Time.get_ticks_msec() * 0.012)) * 0.06
    else:
        body.position.y = 0.0
    body.visible = not (inv_t > 0.0 and int(inv_t * 20.0) % 2 == 0)
