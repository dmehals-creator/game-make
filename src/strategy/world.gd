## 천하 지도의 상태 한 벌: 날짜, 세력, 땅, 길, 장수, 깃발, 사건 대기열, 기록.
## 규칙은 rules.gd · turn.gd · orders.gd · battle_calc.gd · events.gd · ai.gd가 이 상태를 고친다.
## 온 천하의 바탕(땅·길·사람·세력)은 data/realm.json 한 장이고, 출발마다 다른 것(누가 어디를 쥐었나·사건·목표)만 data/scenarios/<id>.json에 있다(docs/design.md 0-10절).
## 206년에 시작한 판도 막(acts.gd)을 지나며 형양의 자료로 이어진다. 저장은 to_dict()를 객체 없이 store_var로.
class_name World
extends RefCounted

## 3 = 온 천하 한 장(M4-3). 2로 저장된 판은 그때의 작은 지도(data/scenarios/old/)로 끝까지 이어 한다
const SAVE_VERSION := 3
const SCENARIOS := ["hanzhong", "xingyang"]
const SCEN_DIR := "res://data/scenarios/"
const OLD_DIR := "res://data/scenarios/old/"
const REALM := "res://data/realm.json"
const SAVE_DIR := "user://saves/"

## 난이도(0 쉬움 · 1 보통 · 2 어려움). 지도 화면이 설정에서 넣어 준다(규칙 파일은 Game을 부르지 않음). 판이 아니라 사람의 것이라 저장하지 않는다.
static var level := 1

## 지금 펼쳐진 이야기의 자료(206년에 시작한 판은 형양에서 "xingyang"으로 바뀐다)
var scen_id := ""
## 시나리오 원본(바뀌지 않음). 사건 글·특기·계략 설명을 여기서 읽는다.
var scen: Dictionary = {}
## 어느 출발로 시작한 판인가: 저장 자리·다시 시작·기록첩은 이것을 따른다
var start_id := ""
## 막: 1 관중으로 · 2 동쪽으로 · 3 형양 · 4 해하(acts.gd)
var act := 1
## 이 막의 이야기가 원전보다 몇 달 늦은가 — 사건의 날짜와 기한에 더한다
var shift := 0
## 이 판을 시작한 달
var began := 0
## 온 천하 한 장이 되기 전의 판인가(옛 지도와 옛 규칙으로 이어 한다)
var old := false
var player := "han"
var year := -206
var month := 4
var orders_left := 3
var orders_bonus := 0
## 초의 경계(0~100). 85에 이르면 항우가 서쪽으로 온다.
var chu := 30
var factions: Dictionary = {}
var provs: Dictionary = {}
var roads: Array = []
var chars: Dictionary = {}
var flags: Dictionary = {}
## 벼슬: 자리 → 사람(court.gd)
var posts: Dictionary = {}
## 이미 일어난 사건: id → 날짜 키
var fired: Dictionary = {}
## 플레이어에게 보여 줄 사건(고를 것이 있으면 고를 때까지 남음): [{id, choose}]
var queue: Array = []
## 적이 우리 땅을 치러 온 싸움(달을 넘길 때 생김, 직접 싸우거나 맡김)
var incoming: Array = []
var omens: Array = []            # 우리 땅을 노리는 적의 낌새(raids.gd): [{by, from, to, with, need, made, ask}]
var vault: Array = []            # 곳간의 보물(아직 임자를 정하지 않은 것 — gifts.gd)
## 항우가 이끄는 초군: {} 또는 {at, troops, train, chars, months}. 형양 시나리오는 처음부터 있고 상태가 더 많다(hegemon.gd)
var chu_army: Dictionary = {}
## 시간이 걸리는 계략·효과: [{kind, target, left, by}]
var schemes: Array = []
## 연대기: [{t: 날짜 키, text, kind}]
var chronicle: Array = []
var ended := ""
## 지난달 살림 보고(지도 위 숫자·'이번 달 소식'): Rules.month_economy가 채운다
var report: Dictionary = {}
## 이번 달 새로 들어온 장수(합류 장면을 띄우고 비운다)
var joined: Array = []
## 이번 달에 사고판 곡식: {t: 날짜 키, n: 석}
var trade: Dictionary = {"t": 0, "n": 0}
## 기연(encounters.gd): 열려 있는 것 [{id, at, until}] · 지난 것 {id: 날짜 키} · 몇 달 뒤 돌아올 것 [{t, text, effects, at, cid}]
var meets: Array = []
var met: Dictionary = {}
var later: Array = []
## 첩자(plots.gd): 방금 잡은 첩자 {from, at, by} · 우리 사람이 된 첩자 {세력: 머무는 마지막 달}
var spy: Dictionary = {}
var agents: Dictionary = {}
## 이 판에서 기록첩(album.gd)에 처음 적힌 것 {갈래: [id…]} — 판이 끝날 때 보여 준다
var fresh: Dictionary = {}
## 손님(guests.gd): 맞이하기를 기다리는 사람 · 다음 달에 오기로 못 박은 사람 · 잔치한 달
var guests: Dictionary = {"here": [], "due": [], "fed": {}}
## 태수의 사연(tales.gd): 지금 열린 것 {id, at, cid} · 지난 것 {id: 달} · 마지막 달
var tale: Dictionary = {}
var told: Dictionary = {}
var stats: Dictionary = {"won": 0, "lost": 0, "taken": 0, "lost_provs": 0, "betrayals": 0, "recruited": 0, "schemes_ok": 0, "schemes_fail": 0}
var rng := RandomNumberGenerator.new()


# ---------- 만들기 ----------
static func _json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("자료를 열 수 없음: " + path)
		return {}
	var d = JSON.parse_string(f.get_as_text())
	if not (d is Dictionary):
		push_error("자료 형식 오류: " + path)
		return {}
	return d


static var _realm: Dictionary = {}

## 온 천하의 바탕: 지도(map)·길(roads)·땅(provinces)·세력(factions)·사람(chars)·특기·시설. 어느 해든 같다
static func realm() -> Dictionary:
	if _realm.is_empty():
		_realm = _json(REALM)
	return _realm


## 한 출발의 자료를 바탕에 얹어 하나로 돌려준다. 자료에 이름이 없는 사람은 아직 이야기 밖(offmap)이다.
## who = 어느 임금의 판인가(lords.gd): 유방이 아니면 이야기를 그 임금의 것으로 바꾸어 단다
static func read_scenario(id: String, legacy: bool = false, who: String = "han") -> Dictionary:
	if legacy:
		return _json(OLD_DIR + id + ".json")
	var d := _json(SCEN_DIR + id + ".json")
	var r := realm()
	if d.is_empty() or r.is_empty():
		return {}
	for k in ["map", "roads", "facilities", "skills"]:
		d[k] = r[k]
	for k in ["provinces", "factions", "chars"]:
		var own: Dictionary = d[k]
		var all := {}
		for x in r[k]:
			if k == "factions" and not own.has(x):
				continue
			var m: Dictionary = r[k][x].duplicate()
			m.merge(own.get(x, {"status": "offmap"}), true)
			all[x] = m
		d[k] = all
	Guests.dress(d, id)
	if who != "han":
		Lords.dress(d, id, who)
	d.events = (d.events as Array) + (_json("res://data/intrigue.json").get("events", []) as Array)
	return d


## 이 막의 규칙(목표 goal · 지는 조건 lose · 기한 deadline · 글 words …): 막마다 따로 적힌 것이 있으면 그것을
func rule(what: String, fallback = null):
	for a in scen.get("acts", []):
		if int(a.n) == act and a.has(what):
			return a[what]
	return scen.get(what, fallback)


## 시나리오마다 다른 글: 목표 한 줄(goal) · 지는 까닭(lose) · 판의 끝(ends)
func word(what: String, fallback = ""):
	var d: Dictionary = rule("words", {})
	return d[what] if d.has(what) else scen.get("words", {}).get(what, fallback)


## 자료에 적힌 날짜 [해, 달]이 이 판에서는 언제인가
func day(a: Array) -> int:
	return key(int(a[0]), int(a[1])) + shift


## 이 판이 지나온 자료의 사건 모두(기록첩이 연대기의 갈림길을 찾을 때)
func all_events() -> Array:
	var out: Array = (scen.get("events", []) as Array).duplicate()
	if start_id != scen_id:
		out.append_array(_json(SCEN_DIR + start_id + ".json").get("events", []))
	return out


## 이 막의 기한(0 = 없음). 기한이 되어도 「한 해 더」를 고르면 그만큼 늘어난다(사건의 effects에 적힌 more)
func deadline() -> int:
	var d = rule("deadline")
	return day(d) + int(flags.get("more", 0)) if d is Array and d.size() == 2 else 0


## 지금 이야기의 자료가 펼쳐진 지 몇 달째인가 · 판을 시작한 지 몇 달째인가
func since() -> int:
	return now() - day(scen.get("start", [-206, 4]))


func played() -> int:
	return now() - began


## 지도 없이 싸울 때(본보기·열전) 쓰는 능력과 이름: 어느 시나리오에든 적힌 사람을 찾는다
static func sample_char(id: String) -> Dictionary:
	if id == "":
		return {}
	for scen in SCENARIOS:
		var c: Dictionary = new_game(scen, 1).chars.get(id, {})
		if not c.is_empty():
			return c
	return {}


static func new_game(id: String, seed_value: int = 0, who: String = "han") -> World:
	var d := read_scenario(id, false, who)
	if d.is_empty():
		return null
	var w := World.new()
	w._init_from(id, d, seed_value)
	return w


func _init_from(id: String, d: Dictionary, seed_value: int) -> void:
	scen_id = id
	start_id = id
	scen = d
	flags["_slow_growth"] = true
	act = int(d.get("act", 1))
	rng.seed = seed_value
	player = d.get("player", "han")
	var st: Array = d.get("start", [-206, 4])
	year = int(st[0])
	month = int(st[1])
	began = now()
	chu = int(d.get("chu_alert", 30))
	orders_left = int(d.get("orders_per_month", 3))
	for fid in d.factions:
		factions[fid] = _faction(d.factions[fid])
	for pid in d.provinces:
		var s: Dictionary = d.provinces[pid]
		provs[pid] = {"name": s.name, "owner": s.owner, "pos": s.pos, "terrain": s.get("terrain", "plain"),
			"capital": s.get("capital", false), "riverside": s.get("riverside", false), "offmap": s.get("offmap", false),
			"pop": float(s.pop), "wall": float(s.wall),
			"troops": int(s.troops), "train": float(s.train), "support": float(s.support),
			"slots": int(s.get("slots", 3)), "builds": (s.get("builds", []) as Array).duplicate(), "project": {},
			"governor": s.get("governor", ""), "taken": 0, "auto": bool(s.get("auto", false))}
	for r in d.roads:
		roads.append({"a": r.a, "b": r.b, "kind": r.get("kind", "plain"), "name": r.get("name", ""), "state": "open"})
	for cid in d.chars:
		chars[cid] = _person(cid, d.chars[cid])
	if not old:
		flags["act%d" % act] = now()
	Court.start(self)
	if Lords.on(self):
		Court.fill(self)
	Hegemon.start(self)
	Garrison.open(self)


## 세력 하나의 처음 모습. 임금의 초상과 목소리가 없는 나라는 lord가 비고 이름만 lord_name에 있다
static func _faction(s: Dictionary) -> Dictionary:
	return {"name": s.name, "seal": s.get("seal", ""), "lord": s.get("lord", ""), "lord_name": s.get("lord_name", ""), "color": s.color,
		"gold": int(s.get("gold", 0)), "grain": int(s.get("grain", 0)), "ai": s.get("ai", "defensive"),
		"alive": true, "war": (s.get("war", []) as Array).duplicate()}


func _person(cid: String, s: Dictionary) -> Dictionary:
	var fid: String = s.get("faction", "")
	var lord: bool = fid != "" and factions.has(fid) and factions[fid].lord == cid
	return {"name": s.name, "hanja": s.get("hanja", ""), "faction": fid, "orig": fid,
		"status": s.get("status", "active" if fid != "" else "free"), "at": s.get("at", ""),
		"str": int(s["str"]), "int": int(s["int"]), "pol": int(s["pol"]), "cha": int(s["cha"]),
		"gi": int(s.get("gi", 50)), "amb": int(s.get("amb", 30)), "skill": s.get("skill", ""),
		"title": s.get("title", ""), "loyalty": int(s.get("loyalty", 100 if lord else 80)),
		"merit": 0, "idle": 0, "away": key(int(s.away[0]), int(s.away[1])) if s.has("away") else 0, "captor": "", "acted": false, "hero": s.get("hero", false),
		"lead_after": s.get("lead_after", ""), "from": (s.get("from", []) as Array).duplicate()}


# ---------- 저장 ----------
func to_dict() -> Dictionary:
	return {"v": SAVE_VERSION, "scen_id": scen_id, "start_id": start_id, "act": act, "shift": shift, "began": began, "old": old,
		"player": player, "year": year, "month": month,
		"orders_left": orders_left, "orders_bonus": orders_bonus, "chu": chu,
		"factions": factions, "provs": provs, "roads": roads, "chars": chars, "flags": flags, "fired": fired,
		"queue": queue, "incoming": incoming, "omens": omens, "chu_army": chu_army, "schemes": schemes, "chronicle": chronicle,
		"ended": ended, "stats": stats, "report": report, "joined": joined, "trade": trade, "posts": posts,
		"meets": meets, "met": met, "later": later, "spy": spy, "agents": agents, "fresh": fresh, "guests": guests, "tale": tale, "told": told, "vault": vault, "rng_seed": rng.seed, "rng_state": rng.state}


static func from_dict(d: Dictionary) -> World:
	var v := int(d.get("v", 0))
	if v < 2 or v > SAVE_VERSION:
		push_error("저장 형식이 다름")
		return null
	var legacy: bool = v == 2 or bool(d.get("old", false))
	var sd := read_scenario(d.scen_id, legacy, String(d.get("player", "han")))
	if sd.is_empty():
		return null
	var w := World.new()
	w.scen_id = d.scen_id
	w.scen = sd
	w.old = legacy
	w.start_id = d.get("start_id", d.scen_id)
	w.act = int(d.get("act", 3 if d.scen_id == "xingyang" else 1))
	w.shift = int(d.get("shift", 0))
	for k in ["player", "year", "month", "orders_left", "orders_bonus", "chu", "ended"]:
		w.set(k, d[k])
	for k in ["factions", "provs", "roads", "chars", "flags", "fired", "queue", "incoming", "chu_army", "schemes", "chronicle", "stats", "report", "joined"]:
		w.set(k, d[k].duplicate(true))
	# 나라의 색과 도장은 저장된 것이 아니라 지금의 것으로(M4-9에서 열네 나라의 색을 새로 골랐다)
	for f in w.factions:
		if sd.factions.has(f):
			for k in ["color", "seal"]:
				w.factions[f][k] = sd.factions[f].get(k, w.factions[f].get(k, ""))
	# 12/23에 생긴 것(그 전 저장에는 없다)
	w.trade = d.get("trade", {"t": 0, "n": 0}).duplicate()
	for k in ["meets", "met", "later", "spy", "agents", "fresh", "guests", "tale", "told", "omens", "vault"]:
		if d.has(k):
			w.set(k, d[k].duplicate(true))
	w.rng.seed = d.rng_seed
	w.rng.state = d.rng_state
	w.began = int(d.get("began", w.day(sd.get("start", [-206, 4]))))
	w._mend()
	Guests.mend(w)          # 12/30에 더한 사람들
	# 12/29에 생긴 벼슬: 그 전 저장에는 이야기에 정해진 벼슬부터 채운다
	if d.has("posts"):
		w.posts = d.posts.duplicate()
	else:
		Court.start(w)
		Court.sync(w)
	Growth.settle(w)
	return w


## 어긋난 채 저장된 옛 판을 바로잡는다: M3-3까지는 항우의 군대가 흩어질 때 그사이 우리 편이 된 장수도 팽성으로 돌아갔다
func _mend() -> void:
	var home := ""
	for pid in provs_of(player):
		if home == "" or (provs[pid].capital and not provs[home].capital):
			home = pid
	if home == "":
		return
	for cid in chars:
		var c: Dictionary = chars[cid]
		if c.status == "active" and c.faction == player and not is_mine(c.at):
			c.at = home


## 저장 자리는 출발마다 따로: 한중은 옛 저장이 그대로 이어지게 옛 이름을 쓴다
## 유방이 아닌 임금의 판은 임금마다도 따로(slot_id = "hanzhong_chu")
func slot_id() -> String:
	return Lords.slot(start_id, player)


static func auto_slot(id: String) -> String:
	return "auto" if id == "hanzhong" else "auto_" + id


static func hand_slot(id: String) -> String:
	return "save1" if id == "hanzhong" else "save1_" + id


func save(slot: String) -> bool:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var path := SAVE_DIR + slot + ".sav"
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		return false
	f.store_var(to_dict(), false)
	var ok := f.get_error() == OK
	f.close()
	return ok and settle(path)


## 다 쓴 새 파일(<path>.tmp)을 제자리에 앉힌다. 쓰다가 멈춰도(정전 · 꺼짐) 먼저 있던 것이 온전히 남는다
static func settle(path: String) -> bool:
	return DirAccess.rename_absolute(path + ".tmp", path) == OK or DirAccess.copy_absolute(path + ".tmp", path) == OK


## 지나온 달: 저절로 저장할 때 달마다 하나씩 남겨 두었다가, 진 판에서 몇 달 전으로 되돌아갈 때 쓴다
const PAST_KEEP := 12


static func _past_key(id: String, file: String) -> int:
	var head := "past_%s_" % id
	if not file.begins_with(head) or not file.ends_with(".sav"):
		return 0
	var n := file.trim_prefix(head).trim_suffix(".sav")
	return -int(n) if n.is_valid_int() else 0          # 다른 임금의 판(past_hanzhong_chu_…)과 섞이지 않게


## 저장 폴더의 파일 이름(처음 켜서 폴더가 아직 없으면 빈 목록)
static func save_files() -> PackedStringArray:
	return DirAccess.get_files_at(SAVE_DIR) if DirAccess.dir_exists_absolute(SAVE_DIR) else PackedStringArray()


## 달이 바뀔 때의 저절로 저장. 앞선 판이 남긴 뒤의 달과 열두 달이 넘은 것은 치운다
func save_month() -> bool:
	var ok := save(auto_slot(slot_id()))
	save("past_%s_%d" % [slot_id(), -now()])
	for f in save_files():
		var k := _past_key(slot_id(), f)
		if k != 0 and (k > now() or k < now() - PAST_KEEP):
			DirAccess.remove_absolute(SAVE_DIR + f)
	return ok


## 이 판의 back달 전. 그 달이 없으면 그보다 앞, 그것도 없으면 그 뒤의 가장 이른 달. 다른 판의 것은 고르지 않는다(없으면 null)
func past(back: int) -> World:
	var ks := []
	for f in save_files():
		var k := _past_key(slot_id(), f)
		if k != 0 and k < now():
			ks.append(k)
	var want := now() - back
	# 바라는 달에서 앞으로 거슬러 가며, 다 없으면 그 뒤를 이른 달부터
	ks.sort_custom(func(a: int, b: int) -> bool:
		if (a <= want) != (b <= want):
			return a <= want
		return a > b if a <= want else a < b)
	for k in ks:
		var o := load_slot("past_%s_%d" % [slot_id(), -int(k)])
		if o != null and o.rng.seed == rng.seed and o.ended == "":
			return o
	return null


static func load_slot(slot: String) -> World:
	var path := SAVE_DIR + slot + ".sav"
	# 제자리에 앉히던 바로 그때 꺼졌으면 새 파일만 남아 있다
	return load_file(path if FileAccess.file_exists(path) else path + ".tmp")


static func load_file(path: String) -> World:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var d = f.get_var(false)
	if not (d is Dictionary):
		return null
	return from_dict(d)


# ---------- 날짜 ----------
static func key(y: int, m: int) -> int:
	return y * 12 + m


func now() -> int:
	return key(year, month)


func date_text() -> String:
	return "기원전 %d년 %d월" % [-year, month]


static func key_text(k: int) -> String:
	var y := int(floor(float(k - 1) / 12.0))
	var m := k - y * 12
	return "기원전 %d년 %d월" % [-y, m]


# ---------- 찾아보기 ----------
func pname(pid: String) -> String:
	return provs[pid].name if provs.has(pid) else pid


## 땅 이름의 한자(성문의 현판). 옛 자료에 없으면 빈 글자
func phanja(pid: String) -> String:
	return String(scen.get("provinces", {}).get(pid, {}).get("hanja", ""))


func cname(cid: String) -> String:
	return chars[cid].name if chars.has(cid) else cid


## 우리 나라의 이름(한 · 서초 · 구강 …)
func us() -> String:
	return fname(player)


func fname(fid: String) -> String:
	return factions[fid].name if factions.has(fid) else fid


## 지도에 적는 짧은 이름(서초 → 초)
func nick(fid: String) -> String:
	return "초" if fid == "chu" else fname(fid)


func owner(pid: String) -> String:
	return provs[pid].owner


func is_mine(pid: String) -> bool:
	return provs.has(pid) and provs[pid].owner == player


func provs_of(fid: String) -> Array:
	var out := []
	for pid in provs:
		if provs[pid].owner == fid:
			out.append(pid)
	return out


func road(a: String, b: String) -> Dictionary:
	for r in roads:
		if (r.a == a and r.b == b) or (r.a == b and r.b == a):
			return r
	return {}


## 지날 수 있는 길로 이어진 이웃 땅
func neighbors(pid: String) -> Array:
	var out := []
	for r in roads:
		if r.state != "open":
			continue
		if r.a == pid:
			out.append(r.b)
		elif r.b == pid:
			out.append(r.a)
	return out


## 그 땅에 있는 장수(세력을 주면 그 세력만)
func chars_at(pid: String, fid: String = "") -> Array:
	var out := []
	for cid in chars:
		var c: Dictionary = chars[cid]
		if c.status == "active" and c.at == pid and (fid == "" or c.faction == fid):
			out.append(cid)
	return out


func chars_of(fid: String) -> Array:
	var out := []
	for cid in chars:
		var c: Dictionary = chars[cid]
		if c.status == "active" and c.faction == fid:
			out.append(cid)
	return out


func lord(fid: String) -> String:
	return factions[fid].lord if factions.has(fid) else ""


## 그 나라 임금의 이름(초상이 없는 임금도)
func lord_text(fid: String) -> String:
	if not factions.has(fid):
		return ""
	return cname(factions[fid].lord) if factions[fid].lord != "" else String(factions[fid].get("lord_name", ""))


func is_lord(cid: String) -> bool:
	var c: Dictionary = chars[cid]
	return c.faction != "" and factions.has(c.faction) and factions[c.faction].lord == cid


## 대장이 될 수 있는가(한신은 대장군이 되기 전에는 부장까지만)
func can_lead(cid: String) -> bool:
	return chars.has(cid) and not unnamed(cid)


## 아직 이름을 얻지 못한 사람인가(206년의 한신: 단에 오르기 전). 단에 올릴 사건은 1·2막에만 있으므로 3막부터는 묻지 않는다
func unnamed(cid: String) -> bool:
	var need: String = chars[cid].get("lead_after", "")
	return need != "" and not flags.has(need) and act < 3


func active(cid: String) -> bool:
	return chars.has(cid) and chars[cid].status == "active"


func at_war(a: String, b: String) -> bool:
	if a == b or a == "" or b == "":
		return false
	return factions[a].war.has(b) or factions[b].war.has(a)


func declare_war(a: String, b: String) -> void:
	if a == b or at_war(a, b):
		return
	if b == player:
		flags["war_" + a] = now()          # 우리에게 등을 돌린 달(군사를 모으는 데 한 달 걸린다 — ai.gd)
	factions[a].war.append(b)
	factions[b].war.append(a)


func alive(fid: String) -> bool:
	return factions.has(fid) and factions[fid].alive


func gold(fid: String = "") -> int:
	return int(factions[player if fid == "" else fid].gold)


func grain(fid: String = "") -> int:
	return int(factions[player if fid == "" else fid].grain)


func troops_of(fid: String) -> int:
	var t := 0
	for pid in provs:
		if provs[pid].owner == fid:
			t += int(provs[pid].troops)
	return t


## 장수가 플레이어 편에 들었을 때(등용·사건·귀순·회유 모두 여기를 지난다):
## 합류 장면에 올리고, 무리를 데려오는 특기(판순 용사·의병)면 병사를 그 땅에 넣는다.
func on_join(cid: String) -> void:
	if not chars.has(cid):
		return
	var c: Dictionary = chars[cid]
	if not joined.has(cid):
		joined.append(cid)
	Guests.on_join(self, cid)
	if c.skill in ["bayu", "band", "baiyue"] and not c.get("brought", false) and provs.has(c.at) and is_mine(c.at):
		c.brought = true
		var p: Dictionary = provs[c.at]
		var t0 := int(p.troops)
		var tr := 55.0 if c.skill != "band" else 45.0
		p.train = (t0 * float(p.train) + 3000 * tr) / float(t0 + 3000)
		p.troops = t0 + 3000
		var who: String = {"bayu": "종(賨) 용사", "baiyue": "백월의 병사"}.get(c.skill, "무리")
		say("%s 데려온 %s 3,000명이 %s에 들었다." % [i_ga(c.name), who, pname(c.at)], "good")


## 배신하지 않는 장수(충절·의병·스스로 찾아온 사람)
static func steadfast(c: Dictionary) -> bool:
	return c.get("skill", "") in ["loyal", "band"] or c.get("came", false)


## 자리를 떠났거나 잡히거나 죽은 태수를 치운다(명령·싸움·사건 뒤마다)
func fix_governors() -> void:
	for pid in provs:
		var p: Dictionary = provs[pid]
		var g: String = p.governor
		if g != "" and (not active(g) or chars[g].at != pid or chars[g].faction != p.owner):
			p.governor = ""


# ---------- 기록·주사위 ----------
func say(text: String, kind: String = "") -> void:
	chronicle.append({"t": now(), "text": text, "kind": kind})


func roll(p: float) -> bool:
	return rng.randf() < p


func rand_i(a: int, b: int) -> int:
	return rng.randi_range(a, b)


func pick(arr: Array):
	if arr.is_empty():
		return null
	return arr[rng.randi_range(0, arr.size() - 1)]


# ---------- 한국어 조사: 앞 글자의 받침에 따라 이/가, 을/를, 은/는, 와/과, 으로/로 ----------
static func _batchim(word: String) -> int:
	if word.is_empty():
		return 0
	var c := word.unicode_at(word.length() - 1)
	if c >= 0xAC00 and c <= 0xD7A3:
		return (c - 0xAC00) % 28
	return 1


static func i_ga(word: String) -> String:
	return word + ("이" if _batchim(word) != 0 else "가")


static func eul(word: String) -> String:
	return word + ("을" if _batchim(word) != 0 else "를")


static func eun(word: String) -> String:
	return word + ("은" if _batchim(word) != 0 else "는")


static func wa(word: String) -> String:
	return word + ("과" if _batchim(word) != 0 else "와")


static func ro(word: String) -> String:
	var b := _batchim(word)
	return word + ("으로" if b != 0 and b != 8 else "로")
