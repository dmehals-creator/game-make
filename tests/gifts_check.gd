extends SceneTree
## 보물 선물(gifts.gd): 글이 다 있는지 · 건네면 충성과 능력이 셈대로 붙는지 · 돌려받으면 제자리인지 · 한 사람이 둘까지인지 ·
## 저장(옛 저장도) · 떠난 사람의 보물 · 기연에서 곳간으로 · 이어지는 이야기 · 책사의 조언.
##   godot --headless --path . --script tests/gifts_check.gd      문제가 없으면 종료 코드 0

const KEYS := ["str", "int", "pol", "cha"]

var bad := 0
var seen := 0


func _init() -> void:
	_words()
	for id in World.SCENARIOS:
		_all(id)
		_turns(id)
		_saved(id)
		_gone(id)
		_found(id)
		_told(id)
	_lords()
	print("[보물] 살핀 것 %d · 문제 %d" % [seen, bad])
	quit(1 if bad > 0 else 0)


func _ok(cond: bool, what: String) -> void:
	seen += 1
	if not cond:
		bad += 1
		print("[보물] 문제: ", what)


func _new(id: String, n := 7, lord := "") -> World:
	var w := World.new_game(id, n) if lord == "" else World.new_game(id, n, lord)
	Turn.start(w)
	return w


func _stat(w: World, cid: String) -> Dictionary:
	var out := {}
	for k in KEYS:
		out[k] = int(w.chars[cid][k])
	return out


## 자료: 보물마다 부르는 능력과 말, 인연이 있는 사람은 이야기 속의 사람
func _words() -> void:
	var d := Encounters.data()
	var known := {}
	for id in World.SCENARIOS:
		known.merge(World.new_game(id, 1).chars)
	for rid in d.treasures:
		var r: Dictionary = d.treasures[rid]
		_ok(r.get("fit", "") in KEYS, "%s: 부르는 능력이 없음" % rid)
		_ok(String(r.get("glad", "")).length() > 6, "%s: 어울리는 사람의 말이 없음" % rid)
		for c in r.get("own", {}):
			_ok(known.has(c) and String(r.own[c]).length() > 6, "%s: 인연 %s 이상함" % [rid, c])
	for k in ["plain", "sharp", "back"]:
		_ok(d.gifts[k].size() >= 2, "말이 모자람 %s" % k)


## 모든 보물 × 모든 우리 사람: 셈대로 붙고, 돌려받으면 제자리
func _all(id: String) -> void:
	var w := _new(id)
	var n := {"own": 0, "suit": 0, "plain": 0}
	for rid in Encounters.data().treasures:
		for cid in w.chars_of(w.player):
			w.vault = [rid]
			w.chars[cid].loyalty = 50
			var was := _stat(w, cid)
			var suit := Gifts.suits(w, cid, rid)
			n["own" if Gifts.own(cid, rid) else ("suit" if suit else "plain")] += 1
			var want := Gifts.stats(w, cid, rid)
			var r := Gifts.give(w, cid, rid)
			_ok(r.ok and w.vault.is_empty() and Encounters.relics_of(w, cid) == [rid], "%s → %s 건네지 않음" % [rid, cid])
			_ok(String(r.say).length() > 6 and not String(r.say).contains("{"), "%s → %s 말이 없음" % [rid, cid])
			var up := 0 if w.is_lord(cid) else (Gifts.KNOW if Gifts.own(cid, rid) else (Gifts.FIT if suit else Gifts.PLAIN))
			_ok(int(w.chars[cid].loyalty) == 50 + up, "%s → %s 충성 %d" % [rid, cid, int(w.chars[cid].loyalty)])
			for k in KEYS:
				var base := int(Encounters.relic(rid).stats.get(k, 0))
				var add := mini(100 - int(was[k]), roundi(base * (Gifts.MORE if suit else 1.0)))
				_ok(int(w.chars[cid][k]) == int(was[k]) + add and int(want.get(k, 0)) == add, "%s → %s %s %d → %d" % [rid, cid, k, was[k], int(w.chars[cid][k])])
			_ok(not Gifts.give(w, cid, rid).ok, "곳간에 없는데 건넴")
			var b := Gifts.take(w, cid, rid)
			_ok(b.ok and w.vault == [rid] and _stat(w, cid) == was, "%s ← %s 제자리가 아님" % [rid, cid])
			_ok(int(w.chars[cid].loyalty) == 50 + up - (0 if w.is_lord(cid) else Gifts.TAKEN), "%s ← %s 충성 %d" % [rid, cid, int(w.chars[cid].loyalty)])
			_ok(not Gifts.take(w, cid, rid).ok, "지니지 않았는데 돌려받음")
	print("[보물] %s: 인연 %d · 어울림 %d · 그 밖 %d" % [id, n.own, n.suit, n.plain])


## 둘까지 · 남의 사람에게는 못 줌 · 아무 차례로 주고받아도 능력이 어긋나지 않음 · 어울리는지는 제 능력으로 봄
func _turns(id: String) -> void:
	var w := _new(id)
	var ours := w.chars_of(w.player)
	var a: String = ours[1]
	w.vault = ["salve", "rice_ball", "night_sword"]
	_ok(Gifts.give(w, a, "salve").ok and Gifts.give(w, a, "rice_ball").ok and not Gifts.give(w, a, "night_sword").ok, "%s: 셋을 지님" % id)
	_ok(not a in Gifts.ranked(w, "night_sword"), "%s: 둘을 지닌 사람이 줄에 있음" % id)
	for cid in w.chars:
		if w.chars[cid].faction != w.player:
			_ok(not Gifts.give(w, cid, "night_sword").ok, "남의 사람에게 건넴 %s" % cid)
			break
	w = _new(id)
	var before := {}
	for c in w.chars_of(w.player):
		before[c] = _stat(w, c)
	w.vault = Encounters.data().treasures.keys()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 600:
		if rng.randf() < 0.55 and not w.vault.is_empty():
			var rid: String = w.vault[rng.randi() % w.vault.size()]
			var who := Gifts.ranked(w, rid)
			if not who.is_empty():
				Gifts.give(w, who[rng.randi() % who.size()], rid)
		else:
			var h := Gifts.held(w)
			if not h.is_empty():
				var x: Array = h[rng.randi() % h.size()]
				Gifts.take(w, x[1], x[0])
		_ok(w.vault.size() + Gifts.held(w).size() == Encounters.data().treasures.size(), "%s: 보물이 사라지거나 늘어남" % id)
		for c in w.chars_of(w.player):
			for k in KEYS:
				if int(w.chars[c][k]) > 100 or Encounters.relics_of(w, c).size() > Gifts.MOST:
					_ok(false, "%s: %s 넘침" % [id, c])
	for x in Gifts.held(w):
		Gifts.take(w, x[1], x[0])
	for c in before:
		_ok(_stat(w, c) == before[c], "%s: %s 주고받은 뒤 능력이 어긋남 %s → %s" % [id, c, before[c], _stat(w, c)])


## 저장하고 불러오기 · 이 판 전의 저장(곳간도 적어 둔 능력도 없음)
func _saved(id: String) -> void:
	var w := _new(id)
	var a: String = w.chars_of(w.player)[1]
	w.vault = ["salve", "horn_bow"]
	Gifts.give(w, a, "salve")
	var x := World.from_dict(bytes_to_var(var_to_bytes(w.to_dict())))
	_ok(x.vault == ["horn_bow"] and Encounters.relics_of(x, a) == ["salve"] and x.chars[a].gifts == w.chars[a].gifts, "%s: 저장에서 보물이 어긋남" % id)
	var old := w.to_dict().duplicate(true)
	old.erase("vault")
	old.chars[a].erase("gifts")
	x = World.from_dict(bytes_to_var(var_to_bytes(old)))
	var cha := int(x.chars[a].cha)
	_ok(x.vault.is_empty(), "%s: 옛 저장의 곳간이 비지 않음" % id)
	_ok(Gifts.take(x, a, "salve").ok and x.vault == ["salve"] and int(x.chars[a].cha) == cha - 2, "%s: 옛 저장의 보물을 돌려받지 못함" % id)


## 세상을 떠난 우리 사람의 것은 곳간으로, 베인 포로의 것도. 등을 돌린 사람은 지닌 채로 떠난다
func _gone(id: String) -> void:
	var w := _new(id)
	var ours := w.chars_of(w.player).filter(func(c): return not w.is_lord(c))
	w.vault = ["night_sword", "salve", "wall_books"]
	Gifts.give(w, ours[0], "night_sword")
	Gifts.give(w, ours[1], "salve")
	Events.apply_effects(w, [{"char_status": ours[0], "status": "dead"}])
	_ok("night_sword" in w.vault and Encounters.relics_of(w, ours[0]).is_empty(), "%s: 떠난 사람의 보물이 돌아오지 않음" % id)
	w.chars[ours[1]].merge({"faction": "", "status": "captive", "captor": w.player}, true)
	Orders.execute(w, ours[1])
	_ok("salve" in w.vault, "%s: 벤 포로의 보물이 돌아오지 않음" % id)
	Gifts.give(w, ours[2], "wall_books")
	Turn._betray(w, ours[2])
	_ok(not "wall_books" in w.vault and Encounters.relics_of(w, ours[2]) == ["wall_books"], "%s: 등을 돌린 사람의 보물이 이상함" % id)


## 기연에서 얻은 보물은 곳간으로 들고, 같은 기연은 다시 오지 않는다 · 이어지는 이야기로 지니고 간다
func _found(id: String) -> void:
	var w := _new(id)
	var n := 0
	for m in Encounters.data().meets:
		for ch in m.choices:
			for ef in ch.get("ok", {}).get("effects", []):
				if not ef.has("treasure"):
					continue
				var got := {}
				var cid: String = w.chars_of(w.player)[0]
				var was := _stat(w, cid)
				Encounters.apply(w, w.provs_of(w.player)[0], cid, [ef], got)
				_ok(ef.treasure in w.vault and got.get("relic", "") == ef.treasure and _stat(w, cid) == was, "%s: %s 곳간에 들지 않음" % [m.id, ef.treasure])
				_ok(Encounters._owned(w, m), "%s: 얻은 보물의 기연이 또 옴" % m.id)
				n += 1
	_ok(n >= 9, "%s: 보물을 주는 기연이 적음 %d" % [id, n])
	var all := w.vault.size()
	var a: String = w.chars_of(w.player)[1]
	Gifts.give(w, a, w.vault[0])
	var bag := Encounters.pack(w)
	_ok(not Encounters.pack_text(w, bag).contains("{") and Encounters.pack_text(w, bag) != "", "%s: 보따리 글이 이상함" % id)
	var x := _new("xingyang")
	x.vault.clear()
	Encounters.unpack(x, bag)
	_ok(x.vault.size() + Gifts.held(x).size() == all, "%s: 이어지는 이야기에서 보물이 어긋남 %d/%d" % [id, x.vault.size() + Gifts.held(x).size(), all])


## 책사: 곳간에 보물이 있으면 알맞은 사람에게 주자고 하고, 그대로 하면 된다
func _told(id: String) -> void:
	var w := _new(id)
	var who: String = w.chars_of(w.player).filter(func(c): return not w.is_lord(c))[0]
	Court.appoint(w, "advisor", who)
	for c in w.chars_of(w.player):
		w.chars[c].loyalty = 90
	w.vault = ["wall_books"]
	var out := []
	Advice._hearts(w, out)
	var g := out.filter(func(x): return x.do.do == "gift")
	_ok(g.size() == 1, "%s: 책사가 보물을 말하지 않음" % id)
	if g.size() == 1:
		_ok(not w.is_lord(g[0].do.who) and Gifts.suits(w, g[0].do.who, "wall_books"), "%s: 책사가 고른 사람이 이상함 %s" % [id, g[0].do.who])
		_ok(Advice.run(w, g[0].do).ok and w.vault.is_empty(), "%s: 책사의 말대로 되지 않음" % id)
	print("[보물] %s 책사: %s — %s" % [id, g[0].text if g.size() > 0 else "", g[0].label if g.size() > 0 else ""])


## 어느 임금으로 해도: 곳간의 것을 모두 알맞은 사람에게(사람이 모자라면 남는다)
func _lords() -> void:
	for id in World.SCENARIOS:
		for x in Lords.list(id):
			if x == "han":
				continue
			var w := _new(id, 3, x)
			w.vault = ["night_sword", "wall_books", "rice_ball"]
			var room := 0
			for c in w.chars_of(w.player):
				room += Gifts.MOST
			var n := Gifts.auto(w)
			_ok(n == mini(3, room), "%s/%s: 보물이 남음 %d" % [id, x, n])
