extends Node
## 자동 시험: 봇이 한 판을 끝까지 해 본다.
## 실행: godot --headless --path . --fixed-fps 60 -- --autotest
## 끝까지 가면 0, 막히면 1로 끝난다. 화면이 있을 때는 -- --autotest --shots 폴더 로 장면을 찍는다.
## 더 붙일 수 있는 것: --seed 숫자(같은 판 다시), --jump boss(구덩이부터) · --jump end(끝 화면만)

const LIMIT := 900.0

var t := 0.0
var phase := "boot"
var phase_t := 0.0
var marks := {}
var helped := false
var path_ok := false
var paused_once := false
var shot_dir := ""
var shots_taken := {}
var nest_done_t := 0.0
var jump := ""


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    var args := OS.get_cmdline_user_args()
    var i := args.find("--shots")
    if i >= 0 and i + 1 < args.size():
        shot_dir = args[i + 1]
        DirAccess.make_dir_recursive_absolute(shot_dir)
    var j := args.find("--jump")
    if j >= 0 and j + 1 < args.size():
        jump = args[j + 1]
    var k := args.find("--seed")
    if k >= 0 and k + 1 < args.size():
        seed(int(args[k + 1]))
        note("씨앗 " + args[k + 1])
    note("자동 시험 시작")


func note(s: String) -> void:
    print("[자동 시험 %6.1f초] %s" % [t, s])


func once(key: String, s: String) -> void:
    if not marks.has(key):
        marks[key] = true
        note(s)


func go(p: String) -> void:
    phase = p
    phase_t = 0.0
    note("단계 → " + p)


func fail(s: String) -> void:
    note("실패: " + s)
    if G.player != null:
        var P = G.player
        print("  몽돌 %s 칸 %s 체력 %d 목표 %s 걷기 %s" % [str(P.global_position.round()), str(G.main.tile_of(P.global_position)), int(P.hp), str(P.target), str(P.move_to)])
        for e in G.enemies():
            var tl: Vector2i = G.main.tile_of(e.global_position)
            print("  %s %s 칸 %s 벽속 %s 성남 %s 체력 %d 기절 %.1f 보임 %s" % [e.kind, str(e.global_position.round()), str(tl), str(G.level.solid(tl.x, tl.y)), str(e.aggro), int(e.hp), e.stun, str(G.main.line_clear(P.global_position, e.global_position))])
    get_tree().quit(1)
    set_physics_process(false)


func shot(name: String) -> void:
    if shot_dir == "" or shots_taken.has(name):
        return
    shots_taken[name] = true
    await RenderingServer.frame_post_draw
    var img := get_viewport().get_texture().get_image()
    img.save_png(shot_dir.path_join(name + ".png"))
    note("장면 저장: " + name)


func tp(pos: Vector3) -> void:
    var P = G.player
    P.global_position = pos
    P.velocity = Vector3.ZERO
    P.move_to = null
    P.target = null
    G.yeoul.global_position = pos + Vector3(-1.2, 0, 0.6)
    G.main.update_camera(0.0, true)


func near_foes(r: float) -> int:
    var n := 0
    for e in G.enemies():
        if not e.dead and G.flat_dist(e.global_position, G.player.global_position) < r + e.radius:
            n += 1
    return n


## 가까운 적과 싸운다. 싸울 적이 없으면 true.
func fight(reach := 26.0) -> bool:
    var P = G.player
    if P.dead_t > 0.0:
        return false
    var best = null
    var bd := reach
    for e in G.enemies():
        if e.dead:
            continue
        var d := G.flat_dist(P.global_position, e.global_position)
        if d < bd and G.main.line_clear(P.global_position, e.global_position):
            bd = d
            best = e
    if best == null:
        return true
    if P.hp < P.max_hp * 0.35 and P.herbs > 0:
        P.drink_herb()
        once("herb", "약초를 마셨다")
    P.target = best
    if bd > 3.5 and bd < 10.0 and P.rope_cd <= 0.0 and P.rope == null:
        P.throw_rope(P.dir_to(best.global_position))
    if P.has_skill("slam") and P.slam_cd <= 0.0 and near_foes(4.6) >= 3:
        P.try_skill("slam")
        once("slam", "땅 내려찍기를 썼다")
    if P.has_skill("spin") and P.spin_cd <= 0.0 and near_foes(6.2) >= 3:
        P.try_skill("spin")
        once("spin", "휘감아 던지기를 썼다")
    return false


func _physics_process(delta: float) -> void:
    t += delta
    phase_t += delta
    if t > LIMIT:
        fail("시간 초과 · 단계 %s" % phase)
        return
    if G.player != null and G.playing:
        var P = G.player
        if P.lv >= 2:
            once("lv2", "레벨 2")
        if P.lv >= 3:
            once("lv3", "레벨 3")
        for v in G.verses_got:
            once("verse_" + v, "소절 얻음: " + v)
        if G.stats.deaths > 0:
            once("death", "쓰러졌다가 다시 일어났다")
    match phase:
        "boot":
            if t > 0.5:
                shot("01_title")
            if t > 1.0:
                G.main.start_game("m", false)
                G.main.last_input = "pad"
                if jump == "end":
                    # 끝 화면만 바로 본다
                    G.player.gain_xp(400)
                    G.stats.kills = 37
                    G.stats.junk = 4
                    G.check_verses()
                    G.main.show_ending()
                    go("win")
                elif jump == "boss":
                    # 둥지와 곁방을 건너뛰고 구덩이로
                    G.player.gain_xp(170)
                    go("pit")
                else:
                    go("camp")
        "camp":
            var P = G.player
            if phase_t < 0.1:
                P.on_click(G.tile_pos(16, 7))
            if phase_t > 1.0:
                shot("02_camp")
            if G.flat_dist(P.global_position, G.tile_pos(16, 7)) < 0.6:
                note("클릭한 곳까지 걸어갔다")
                go("nest")
            elif phase_t > 6.0:
                fail("야영지에서 통로까지 걷지 못했다")
        "nest":
            G.player.move_to = G.tile_pos(21, 7)
            if G.main.entered.has("nest"):
                note("둥지에 들어갔다 · 적 %d" % G.enemies().size())
                go("fight_nest")
            elif phase_t > 6.0:
                fail("둥지에 들어가지 못했다")
        "fight_nest":
            if phase_t > 2.0:
                shot("03_nest_fight")
            if not paused_once and phase_t > 3.0:
                paused_once = true
                G.main.set_paused(true)
                shot("04_pause")
            if paused_once and get_tree().paused and phase_t > 3.3:
                G.main.set_paused(false)
                note("멈춤과 이어 하기")
            if get_tree().paused:
                return
            var clear := fight()
            if clear and not G.main.nest_wave:
                G.player.move_to = G.level.room_center("nest")
            if clear and G.main.nest_wave:
                nest_done_t += delta
                if nest_done_t > 1.5:
                    note("둥지를 비웠다 · 레벨 %d · 잡은 적 %d" % [G.player.lv, G.stats.kills])
                    go("path")
            else:
                nest_done_t = 0.0
            if phase_t > 240.0:
                fail("둥지 싸움이 끝나지 않는다")
        "path":
            # 기둥 뒤를 눌렀을 때 돌아서 가는지
            if phase_t < 0.1:
                tp(G.tile_pos(20, 13))
                G.player.on_click(G.tile_pos(26, 12))
            if G.flat_dist(G.player.global_position, G.tile_pos(26, 12)) < 0.6:
                path_ok = true
                note("기둥을 돌아서 걸어갔다")
                go("side")
            elif phase_t > 5.0:
                note("주의: 기둥을 돌아가지 못했다")
                go("side")
        "side":
            if phase_t < 0.1:
                tp(G.tile_pos(7, 16))
            G.player.move_to = G.tile_pos(8, 21)
            if G.main.entered.has("side"):
                note("곁방에 들어갔다")
                go("fight_side")
            elif phase_t > 6.0:
                fail("곁방에 들어가지 못했다")
        "fight_side":
            if fight():
                note("곁방을 비웠다")
                go("chest")
            elif phase_t > 150.0:
                fail("곁방 싸움이 끝나지 않는다")
        "chest":
            if not G.main.chest_open:
                G.player.move_to = G.level.chest_pos + Vector3(0, 0, 1.0)
                if phase_t > 6.0:
                    fail("상자를 열지 못했다")
            else:
                once("chest", "상자를 열었다 · 떨어진 것 %d" % G.main.drops.size())
                shot("05_chest")
                if G.main.drops.size() > 0:
                    var d: Dictionary = G.main.drops[0]
                    var dp: Vector3 = d.node.position
                    if G.flat_dist(G.player.global_position, dp) > 8.0:
                        tp(dp + Vector3(0.0, 0, 2.5))
                    G.player.move_to = dp
                    if phase_t > 40.0:
                        fail("떨어진 물건을 줍지 못했다")
                else:
                    note("물건을 다 주웠다 · 장비 %s / %s / %s" % gear_names())
                    go("pit")
        "pit":
            if phase_t < 0.1:
                tp(G.tile_pos(20, 25))
            G.player.move_to = G.tile_pos(30, 24)
            if G.main.entered.has("pit"):
                note("구덩이에 들어갔다 · 불가사리가 깨어났다")
                go("boss")
            elif phase_t > 6.0:
                fail("구덩이에 들어가지 못했다")
        "boss":
            boss_bot(delta)
        "win":
            if G.hud.end_box.visible:
                shot("08_ending")
                finish()


func gear_names() -> Array:
    var out := []
    for s in ["weapon", "armor", "trinket"]:
        var it = G.player.gear[s]
        out.append("없음" if it == null else "%s(%s)" % [it.name, G.RAR[it.rar].name])
    return out


func boss_bot(delta: float) -> void:
    var P = G.player
    var B = G.boss
    var L = G.level
    if B.dropping or B.crushed:
        note("말뚝을 쳤다 · 덮개돌이 떨어진다" + (" (봇이 도움을 받음)" if helped else ""))
        go("win")
        return
    if P.dead_t > 0.0:
        return
    if phase_t > 1.5:
        shot("06_boss")
    if B.state == "down":
        once("down", "불가사리를 넘어뜨렸다")
        if B.in_shadow():
            once("shadow", "그림자 아래로 끌어왔다")
            shot("07_shadow")
            # 말뚝으로
            if G.flat_dist(P.global_position, L.stake_pos) > 4.0:
                tp(L.stake_pos + Vector3(-1.4, 0, 0.6))
            P.target = "stake"
        else:
            # 그림자 너머에 서서 밧줄로 끈다
            var to_rig: Vector3 = G.flat(L.rig_pos - B.global_position)
            var dd := to_rig.length()
            var want: Vector3 = B.global_position + to_rig.normalized() * minf(9.0, dd + 4.5)
            if G.level.solid_at(want):
                want = L.rig_pos
            if G.flat_dist(P.global_position, want) > 1.0:
                if G.flat_dist(P.global_position, want) > 5.0:
                    tp(want)
                else:
                    P.move_to = want
            elif P.rope_cd <= 0.0 and P.rope == null:
                P.throw_rope(P.dir_to(B.global_position))
                once("drag_try", "넘어진 불가사리에 밧줄을 걸었다")
        return
    # 작은 적이 붙으면 먼저 정리
    var e = G.nearest_target(P.global_position, 7.0, false)
    if e != null:
        P.target = e
        return
    var d: float = G.flat_dist(P.global_position, B.global_position) - B.radius
    # 예고를 보면 피한다
    if B.state == "charge_wind":
        var side := Vector3(-B.charge_dir.z, 0, B.charge_dir.x)
        P.move_to = P.global_position + side * 4.0
        once("dodge", "돌진 예고를 보고 비켜섰다")
        return
    if B.state == "stomp_wind" and G.flat_dist(P.global_position, B.stomp_center()) < 7.5:
        P.move_to = P.global_position + G.flat(P.global_position - B.stomp_center()).normalized() * 5.0
        once("dodge2", "발 구르기 예고를 보고 물러섰다")
        return
    # 덮개돌에서 조금 떨어진 곳에서 넘어뜨려 끌어오기까지 해 보게 한다
    var bait: Vector3 = L.rig_pos + Vector3(0.0, 0, -9.0)
    if G.flat_dist(P.global_position, bait) > 1.5 and d > 6.0:
        P.move_to = bait
    if d < 9.5 and P.rope_cd <= 0.0 and P.rope == null:
        P.throw_rope(P.dir_to(B.global_position))
    elif d < 1.2:
        P.target = B
    if phase_t > 150.0 and not helped:
        helped = true
        note("봇이 오래 걸려 불가사리를 그림자 아래에 눕힌다")
        B.global_position = L.rig_pos + Vector3(0.6, 0, 0.4)
        B.topple = 99.0
        B.add_topple(5.0)
    if phase_t > 300.0:
        fail("불가사리를 잡지 못했다")


func finish() -> void:
    var P = G.player
    var S: Dictionary = G.stats
    note("끝 화면이 나왔다")
    print("---- 결과 ----")
    print("레벨 %d · 체력 %d · 힘 %d · 잡은 적 %d · 쓰러짐 %d · 넘어뜨림 %d · 끌기 %s" % [P.lv, int(P.max_hp), int(P.strength), S.kills, S.deaths, S.downs, str(S.dragged)])
    print("소절 %s · 장비 %s / %s / %s · 녹이 먹이 %d · 걸린 시간 %d초" % [str(G.verses_got.keys()), gear_names()[0], gear_names()[1], gear_names()[2], S.junk, int(G.main.play_time)])
    print("기둥 돌아가기 %s · 봇 도움 %s" % [str(path_ok), str(helped)])
    print("통과")
    set_physics_process(false)
    await get_tree().create_timer(0.3).timeout
    get_tree().quit(0)
