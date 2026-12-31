class_name Saves
## 저장 여러 개(M4-9, 운영자: "세이브는 여러개를 할 수 있게 해서 로드할 때 내가 고를 수 있게 하자").
## 자리마다 파일 하나(user://saves/<이름>.sav). 고르는 창은 src/ui/saves_view.gd.
##   손으로 한 저장   hand_1 … hand_40. M4-8까지의 한 자리(save1 · save1_<판>)도 그대로 같은 목록에 보인다
##   저절로 한 저장   auto · auto_<판>: 임금의 판마다 하나, 달이 바뀔 때마다(world.gd save_month)
##   밀려난 판        kept_<판>: 다른 저장을 불러오거나 처음부터 새로 시작해 저절로 한 저장이 덮일 때, 그때까지 하던 판을 하나 남긴다
##   지난 달들        past_<판>_<달>: 「지난달로 되돌아가기」가 쓴다. 목록에는 보이지 않는다
## 목록은 판을 세우지 않고 파일의 적힌 것만 읽는다(한 자리 2ms쯤).

const MOST := 40


static func _path(slot: String) -> String:
	return World.SAVE_DIR + slot + ".sav"


static func has(slot: String) -> bool:
	return FileAccess.file_exists(_path(slot))


## 파일 이름의 갈래: hand · auto · kept, 목록에 보이지 않을 것은 ""
static func kind_of(slot: String) -> String:
	if slot.begins_with("hand_") or slot == "save1" or slot.begins_with("save1_"):
		return "hand"
	if slot == "auto" or slot.begins_with("auto_"):
		return "auto"
	return "kept" if slot.begins_with("kept_") else ""


## 저장 한 자리에 적힌 것. 열 수 없는 파일이면 빈 것
static func peek(slot: String) -> Dictionary:
	var f := FileAccess.open(_path(slot), FileAccess.READ)
	if f == null or f.get_length() < 8 or int(f.get_32()) + 4 > f.get_length():          # 쓰다가 잘린 파일
		return {}
	f.seek(0)
	var d = f.get_var(false)
	if not (d is Dictionary) or not d.has("provs") or not d.has("player") or int(d.get("v", 0)) < 2 or int(d.v) > World.SAVE_VERSION:
		return {}
	var me: String = d.player
	var lord := String(d.factions.get(me, {}).get("lord", ""))
	var out := {"slot": slot, "kind": kind_of(slot), "era": String(d.get("start_id", d.scen_id)), "fid": me, "lord": lord,
		"who": String(d.chars.get(lord, {}).get("name", "")), "color": Color(String(d.factions.get(me, {}).get("color", "#2b2927"))),
		"now": World.key(int(d.year), int(d.month)), "began": int(d.get("began", 0)), "at": FileAccess.get_modified_time(_path(slot)),
		"old": int(d.v) == 2 or bool(d.get("old", false)), "ended": String(d.ended), "lands": 0, "troops": 0, "people": 0, "act": 0}
	if me == Lords.HAN and not out.old:
		out.act = int(d.get("act", 0))          # 유방의 네 막
	for p in d.provs.values():
		if p.owner == me and not p.get("offmap", false):
			out.lands += 1
			out.troops += int(p.troops)
	for c in d.chars.values():
		if c.faction == me and c.status == "active":
			out.people += 1
	return out


## 목록: 늦게 적힌 것부터. kinds로 갈래를 고른다
static func list(kinds: Array = ["hand", "auto", "kept"]) -> Array:
	var out := []
	for f in DirAccess.get_files_at(World.SAVE_DIR):
		if f.ends_with(".sav") and kind_of(f.trim_suffix(".sav")) in kinds:
			var x := peek(f.trim_suffix(".sav"))
			if not x.is_empty():
				out.append(x)
	out.sort_custom(func(a, b): return int(a.at) > int(b.at) if a.at != b.at else String(a.slot) < String(b.slot))
	return out


## 저장이 하나라도 있는가(처음 화면의 「불러오기」)
static func any() -> bool:
	return Array(DirAccess.get_files_at(World.SAVE_DIR)).any(func(f): return f.ends_with(".sav") and kind_of(f.trim_suffix(".sav")) != "")


## 비어 있는 다음 자리("" = 마흔 자리가 다 찼다)
static func fresh() -> String:
	for i in range(1, MOST + 1):
		if not has("hand_%d" % i):
			return "hand_%d" % i
	return ""


static func erase(slot: String) -> bool:
	return kind_of(slot) != "" and has(slot) and DirAccess.remove_absolute(_path(slot)) == OK


## 하던 판 w를 「밀려난 판」으로 남긴다(끝난 판은 남기지 않는다)
static func keep(w: World) -> void:
	if w != null and w.ended == "":
		w.save("kept_" + w.slot_id())


## 처음부터 새로 시작할 때: 저절로 한 저장이 하던 판이면 덮이기 전에 「밀려난 판」으로 옮겨 둔다(첫 달뿐인 판은 남길 것이 없다)
static func keep_auto(id: String) -> void:
	var a := World.auto_slot(id)
	var x := peek(a)
	if not x.is_empty() and x.ended == "" and x.now > x.began:
		DirAccess.copy_absolute(_path(a), _path("kept_" + id))


## 저장한 때: 오늘이면 「오늘 14:05」, 아니면 「12월 30일 21:40」, 다른 해면 해까지
static func when_text(at: int) -> String:
	var off := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var t := Time.get_datetime_dict_from_unix_time(at + off)
	var n := Time.get_datetime_dict_from_system()
	var clock := "%d:%02d" % [t.hour, t.minute]
	if t.year == n.year and t.month == n.month and t.day == n.day:
		return "오늘 " + clock
	return ("" if t.year == n.year else "%d년 " % t.year) + "%d월 %d일 %s" % [t.month, t.day, clock]
