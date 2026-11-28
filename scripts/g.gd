extends Node
## 전역 상태와 도우미. project.godot에 G라는 이름으로 등록되어 어디서나 G.xxx로 부른다.

const TILE := 2.0
# 고정 카메라: 내려다보는 각도, 돌린 각도, 거리(m)
const CAM_PITCH := -56.0
const CAM_YAW := 0.0
const CAM_DIST := 22.0
const EXP_LV := [0, 0, 60, 170, 340, 560, 840, 1180, 1600]
const COL_INK := Color("#E6EAE2")
const COL_MUTED := Color("#9AA59E")
const COL_PATINA := Color("#63B6A2")
const COL_BRONZE := Color("#D09A58")
const COL_EMBER := Color("#E3785A")
const RAR := [
    {"name": "소문", "color": Color("#C9CFC8"), "mult": 1.0, "affix": 0},
    {"name": "이야기", "color": Color("#63B6A2"), "mult": 1.3, "affix": 1},
    {"name": "노래", "color": Color("#D09A58"), "mult": 1.6, "affix": 2},
    {"name": "전설", "color": Color("#E3785A"), "mult": 2.0, "affix": 2},
]
const VERSES := [
    {"id": "swarm", "name": "쇠벌레 떼를 쓸어 버린 이", "how": "쇠벌레 40마리 잡기", "bonus": {"dmg": 10.0}, "txt": "피해 +10%"},
    {"id": "rope", "name": "밧줄로 열을 낚은 이", "how": "밧줄로 10번 낚기", "bonus": {"rope_cd": 25.0}, "txt": "밧줄 대기 -25%"},
    {"id": "song", "name": "노래가 된 물건을 찾은 이", "how": "노래 등급 이상 물건 줍기", "bonus": {"move": 6.0}, "txt": "이동 +6%"},
    {"id": "drag", "name": "불가사리를 끌어 옮긴 이", "how": "넘어진 불가사리를 밧줄로 끌기", "bonus": {}, "txt": ""},
]

# 다른 장면 조각들(실행 중에 채워진다)
var main
var level
var player
var yeoul
var boss
var hud

var playing := false
var easy := false
var gender := "f"
var stats := {}
var verses_got := {}
var vers_bonus := {"dmg": 0.0, "move": 0.0, "rope_cd": 0.0}
var shake := 0.0
var hitstop := 0.0


func reset_run() -> void:
    stats = {
        "kills": 0, "bug_kills": 0, "rope_hits": 0, "dragged": false, "deaths": 0, "hurt": 0,
        "downs": 0, "best_item": null, "best_rar": -1, "junk": 0,
        "t0": Time.get_ticks_msec(), "boss_t0": 0, "boss_time": 0.0,
    }
    verses_got.clear()
    vers_bonus = {"dmg": 0.0, "move": 0.0, "rope_cd": 0.0}
    shake = 0.0
    hitstop = 0.0


func verse_ok(id: String) -> bool:
    match id:
        "swarm":
            return stats.bug_kills >= 40
        "rope":
            return stats.rope_hits >= 10
        "song":
            return stats.best_rar >= 2
        "drag":
            return stats.dragged
    return false


func check_verses() -> void:
    for v in VERSES:
        if verses_got.has(v.id) or not verse_ok(v.id):
            continue
        verses_got[v.id] = true
        for k in v.bonus:
            vers_bonus[k] += v.bonus[k]
        var sub: String = v.txt if v.txt != "" else "한 일이 노래가 되었다"
        banner("소절을 얻었다 · 「%s」" % v.name, sub, COL_PATINA)


func say(t: String, sec := 4.0) -> void:
    if hud:
        hud.say(t, sec)


func banner(t: String, sub := "", color := COL_BRONZE) -> void:
    if hud:
        hud.banner(t, sub, color)


func pop(pos: Vector3, txt: String, color := COL_INK, big := false) -> void:
    if main:
        main.pop_text(pos, txt, color, big)


func add_shake(v: float) -> void:
    shake = maxf(shake, v)


func add_hitstop(sec: float) -> void:
    hitstop = maxf(hitstop, sec)


func tile_pos(tx: int, ty: int) -> Vector3:
    return Vector3(tx * TILE + TILE * 0.5, 0.0, ty * TILE + TILE * 0.5)


func flat(v: Vector3) -> Vector3:
    return Vector3(v.x, 0.0, v.z)


func flat_dist(a: Vector3, b: Vector3) -> float:
    return Vector2(a.x - b.x, a.z - b.z).length()


func enemies() -> Array:
    return get_tree().get_nodes_in_group("enemies")


## 가까운 적. 불가사리까지 넣을지 고를 수 있다.
func nearest_target(from: Vector3, max_d: float, include_boss := true):
    var best = null
    var bd := max_d
    for e in enemies():
        if e.dead:
            continue
        var d := flat_dist(from, e.global_position)
        if d < bd:
            bd = d
            best = e
    if include_boss and boss and boss.active and not boss.crushed:
        var db: float = flat_dist(from, boss.global_position) - boss.radius
        if db < bd:
            best = boss
    return best
