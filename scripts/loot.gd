extends RefCounted
## 물건 만들기. 등급은 소문 → 이야기 → 노래 → 전설.

const BASES := {
    "weapon": ["돌망치", "청동 망치", "쐐기 망치"],
    "armor": ["삼베옷", "가죽 덧옷", "청동 비늘옷"],
    "trinket": ["곡옥", "청동 방울", "솟대 깃"],
}
const AFFIX := [
    {"k": "atk_spd", "name": "날랜", "lo": 8, "hi": 16, "fmt": "공격 빠르기 +%d%%"},
    {"k": "armor", "name": "단단한", "lo": 4, "hi": 10, "fmt": "방어 +%d"},
    {"k": "hp", "name": "질긴", "lo": 12, "hi": 28, "fmt": "체력 +%d"},
    {"k": "dmg", "name": "매운", "lo": 6, "hi": 14, "fmt": "피해 +%d%%"},
    {"k": "life_hit", "name": "피 먹는", "lo": 1, "hi": 3, "fmt": "때릴 때 체력 +%d"},
    {"k": "move", "name": "가벼운", "lo": 5, "hi": 10, "fmt": "이동 +%d%%"},
    {"k": "rope_cd", "name": "밧줄 익은", "lo": 10, "hi": 20, "fmt": "밧줄 대기 -%d%%"},
]
const SONGS := ["늪 장어를 맨손으로 잡은", "곰을 업어 넘긴", "해 뜨기 전에 백 번 영차한", "산 하나를 옮겼다는", "쇠벌레 천 마리를 쫓은"]
const UNIQUES := [
    {"slot": "weapon", "name": "한돌의 첫 망치", "note": "돌 하나로 괴물을 잡았다는 그 망치. 진짜인지는 아무도 모른다.", "aff": [["dmg", 30], ["atk_spd", 12]], "burn": false},
    {"slot": "trinket", "name": "불씨 품은 곡옥", "note": "쇠를 먹는 짐승은 불로만 죽는다던가.", "aff": [["dmg", 12]], "burn": true},
    {"slot": "armor", "name": "채석장 반장의 덧옷", "note": "도끼눈이 아끼던 옷. 왜 여기 떨어져 있을까.", "aff": [["hp", 45], ["armor", 12]], "burn": false},
    {"slot": "trinket", "name": "영차 방울", "note": "흔들면 몸이 저절로 움직인다.", "aff": [["atk_spd", 22], ["move", 10]], "burn": false},
]
const SLOT_NAME := {"weapon": "망치", "armor": "옷", "trinket": "장신구"}


static func roll_rar(min_rar: int) -> int:
    var r := randf()
    var k := 0
    if r < 0.03:
        k = 3
    elif r < 0.14:
        k = 2
    elif r < 0.42:
        k = 1
    return maxi(k, min_rar)


static func make_item(lv: int, min_rar: int) -> Dictionary:
    var rar := roll_rar(min_rar)
    if rar == 3:
        var u: Dictionary = UNIQUES[randi() % UNIQUES.size()]
        var uaff := []
        for a in u.aff:
            uaff.append({"k": a[0], "v": a[1]})
        return finish({"slot": u.slot, "rar": 3, "name": u.name, "note": u.note, "aff": uaff, "burn": u.burn}, lv)
    var slots := ["weapon", "armor", "trinket"]
    var slot: String = slots[randi() % 3]
    var names: Array = BASES[slot]
    var base: String = names[mini(2, (lv - 1) / 2 + randi() % 2)]
    var pool: Array = AFFIX.duplicate()
    var aff := []
    for i in int(G.RAR[rar].affix):
        var a: Dictionary = pool.pop_at(randi() % pool.size())
        aff.append({"k": a.k, "v": int(round(randf_range(a.lo, a.hi) * (1.0 + (lv - 1) * 0.08)))})
    var item_name := base
    if rar == 1:
        item_name = "%s %s" % [find_affix(aff[0].k).name, base]
    elif rar == 2:
        item_name = "「%s」 %s" % [SONGS[randi() % SONGS.size()], base]
    var note := "노래로 불리는 물건. 누가 처음 불렀는지는 모른다." if rar == 2 else ""
    return finish({"slot": slot, "rar": rar, "name": item_name, "note": note, "aff": aff, "burn": false}, lv)


static func find_affix(k: String) -> Dictionary:
    for a in AFFIX:
        if a.k == k:
            return a
    return {}


static func finish(it: Dictionary, lv: int) -> Dictionary:
    var m: float = G.RAR[it.rar].mult
    if it.slot == "weapon":
        it["min"] = int(round((4 + lv * 1.6) * m))
        it["max"] = int(round((8 + lv * 2.6) * m))
    if it.slot == "armor":
        it["armor"] = int(round((3 + lv * 1.8) * m))
    if it.slot == "trinket":
        it.aff.append({"k": "dmg", "v": int(round(3 * m))})
    it["score"] = score(it)
    return it


static func aff_sum(it: Dictionary, k: String) -> float:
    var s := 0.0
    for a in it.aff:
        if a.k == k:
            s += a.v
    return s


static func score(it: Dictionary) -> float:
    var s := 0.0
    if it.slot == "weapon":
        s += it["min"] + it["max"]
    if it.slot == "armor":
        s += it["armor"] * 1.5
    s += aff_sum(it, "atk_spd") * 0.9 + aff_sum(it, "armor") * 1.5 + aff_sum(it, "hp") * 0.5
    s += aff_sum(it, "dmg") * 1.1 + aff_sum(it, "life_hit") * 4.0 + aff_sum(it, "move") * 0.8 + aff_sum(it, "rope_cd") * 0.6
    if it.burn:
        s += 12.0
    return s


static func lines(it: Dictionary) -> Array:
    var out := []
    if it.slot == "weapon":
        out.append("피해 %d~%d" % [it["min"], it["max"]])
    if it.slot == "armor":
        out.append("방어 %d" % it["armor"])
    for a in it.aff:
        out.append(find_affix(a.k).fmt % a.v)
    if it.burn:
        out.append("맞은 적이 불탄다")
    return out
