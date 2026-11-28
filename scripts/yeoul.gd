extends CharacterBody3D
## 여울: 몽돌을 따라다니며 방울 소리로 싸우고, 노래로 회복과 강화를 한다.

const Shapes = preload("res://scripts/shapes.gd")

var radius := 0.45
var hp := 80.0
var max_hp := 80.0
var down_t := 0.0
var atk_cd := 1.0
var song_cd := 7.0
var sing_t := 0.0
var face := Vector3(0, 0, 1)
var body: Node3D
var pivot: Node3D


func _ready() -> void:
    motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
    collision_layer = 8
    collision_mask = 1
    var cs := CollisionShape3D.new()
    var sh := CapsuleShape3D.new()
    sh.radius = 0.38
    sh.height = 1.7
    cs.shape = sh
    cs.position.y = 0.85
    add_child(cs)
    var p: Dictionary = Shapes.person(Color("#4E9483"), "braid", "bells")
    body = p.root
    pivot = p.pivot
    body.scale = Vector3.ONE * 0.92
    add_child(body)
    add_child(Shapes.shadow(0.5))


func hurt(n: float) -> void:
    if down_t > 0.0:
        return
    var d := n * (0.6 if G.easy else 1.0)
    hp -= d
    G.pop(global_position, "-%d" % int(round(d)), G.COL_EMBER)
    if hp <= 0.0:
        hp = 0.0
        down_t = 8.0
        G.say("여울이 쓰러졌다. 곧 숨을 고르고 일어난다.", 3.0)


func _physics_process(delta: float) -> void:
    if not G.playing or G.player == null:
        return
    var P = G.player
    if down_t > 0.0:
        down_t -= delta
        body.rotation.z = 1.4
        if down_t <= 0.0:
            hp = max_hp * 0.5
            body.rotation.z = 0.0
            G.pop(global_position, "다시 일어났다", G.COL_PATINA)
        return
    sing_t = maxf(0.0, sing_t - delta)
    atk_cd = maxf(0.0, atk_cd - delta)
    # 따라가기: 몽돌이 바라보는 반대쪽 조금 뒤
    var back: Vector3 = -P.aim_dir
    var want: Vector3 = P.global_position + back * 2.6
    if G.level.solid_at(want):
        want = P.global_position
    var d := G.flat_dist(global_position, want)
    var dp := G.flat_dist(global_position, P.global_position)
    if dp > 24.0 or (dp > 13.0 and not G.main.line_clear(global_position, P.global_position)):
        global_position = P.global_position + Vector3(-1.0, 0, 0.6)
    elif d > 1.0:
        var sp := minf(7.5, d * 2.2 + 2.0)
        velocity = G.flat(want - global_position).normalized() * sp
        move_and_slide()
        global_position.y = 0.0
        face = velocity.normalized()
    # 방울 소리로 치기
    var e = G.nearest_target(global_position, 11.0, false)
    if e and atk_cd <= 0.0 and G.main.line_clear(global_position, e.global_position):
        G.main.shoot(global_position + Vector3(0, 1.3, 0), e.global_position, "y", 4.0 + P.lv * 2.0)
        atk_cd = 1.1
        face = G.flat(e.global_position - global_position).normalized()
    # 노래
    song_cd -= delta
    if song_cd <= 0.0:
        if P.dead_t <= 0.0 and (P.hp < P.max_hp * 0.6 or hp < max_hp * 0.5):
            var n := int(round(P.max_hp * 0.22))
            P.hp = minf(P.max_hp, P.hp + n)
            hp = minf(max_hp, hp + 20.0)
            G.pop(P.global_position, "+%d" % n, G.COL_PATINA, true)
            G.say("여울 · 「돌꾼의 노래」 · 숨이 돌아온다", 2.5)
            sing()
        elif G.nearest_target(P.global_position, 15.0) != null:
            P.buff_atk = 6.0
            G.pop(P.global_position, "공격 빠르기↑", G.COL_BRONZE)
            G.say("여울 · 「영차 노래」 · 몸이 저절로 움직인다", 2.5)
            sing()
        else:
            song_cd = 1.0
    # 모양
    if face.length() > 0.01:
        body.rotation.y = lerp_angle(body.rotation.y, atan2(face.x, face.z), 1.0 - exp(-12.0 * delta))
    pivot.rotation.z = sin(Time.get_ticks_msec() * 0.02) * 0.4 if sing_t > 0.0 else 0.0


func sing() -> void:
    sing_t = 1.0
    song_cd = 11.0
    G.main.puff(global_position + Vector3(0, 1.6, 0), G.COL_PATINA, 10)
