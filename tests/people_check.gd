## 얼굴·목소리 자료 시험: 대사마다 녹음이 있고 길이가 알맞은지, 초상마다 그림과 얼굴 자리가 맞는지, 시나리오 사람에게 얼굴이 있는지.
##   godot --headless --path . --script tests/people_check.gd
## 끝나면 종료 코드 0(문제 없음) 또는 1.
extends SceneTree

const Calls = preload("res://src/core/calls.gd")

var bad := 0


func _init() -> void:
	var voices := _json("res://data/voices.json")
	var lips := _json("res://data/lips.json")      # 입 모양 표(tools/ai/voice/lips.py)
	var n := 0
	var sec := 0.0
	var longest := ["", 0.0]
	for who in voices:
		var lines: Dictionary = voices[who].lines
		for key in lines:
			var path := "res://assets/voice/%s/%s.ogg" % [who, key]
			if not ResourceLoader.exists(path):
				_no("녹음 없음 %s" % path)
				continue
			var a: AudioStream = load(path)
			var t := a.get_length()
			# 한 글자에 0.06~0.55초, 앞뒤 여유
			var syl := 0
			for ch in String(lines[key]):
				if ch.unicode_at(0) >= 0xAC00 and ch.unicode_at(0) <= 0xD7A3:
					syl += 1
			if t < syl * 0.06 or t > syl * 0.55 + 1.6:
				_no("길이가 이상함 %s %.1f초 (%d글자)" % [path, t, syl])
			# 입 모양은 1초에 25번, 두 글자씩. 녹음을 바꾸고 표를 다시 만들지 않으면 입이 어긋난다
			var lip := String(lips.get(who, {}).get(key, ""))
			if lip == "":
				_no("입 모양 없음 %s/%s" % [who, key])
			elif absf(lip.length() / 50.0 - t) > 0.25:
				_no("입 모양과 녹음의 길이가 다름 %s/%s %.1f초·%.1f초" % [who, key, lip.length() / 50.0, t])
			n += 1
			sec += t
			if t > float(longest[1]):
				longest = [path.get_file(), t]
	# 대사 표에 없는 녹음
	for who in DirAccess.get_directories_at("res://assets/voice"):
		for f in DirAccess.get_files_at("res://assets/voice/" + who):
			if f.ends_with(".ogg") and not voices.get(who, {}).get("lines", {}).has(f.get_basename()):
				_no("대사 표에 없는 녹음 %s/%s" % [who, f])
	print("목소리 %d줄 · %.0f초 · 가장 긴 줄 %s %.1f초" % [n, sec, longest[0], longest[1]])
	_calls(voices)
	var faces := _json("res://data/portraits.json")
	var alt := 0
	for id in faces:
		var path := "res://assets/portraits/%s.webp" % id
		if not ResourceLoader.exists(path):
			_no("그림 없음 %s" % path)
			continue
		var tx: Texture2D = load(path)
		if tx.get_width() != 640 or tx.get_height() != 832:
			_no("그림 크기가 640×832가 아님 %s %s" % [id, tx.get_size()])
		var im := tx.get_image()
		if im != null and not im.has_mipmaps():
			_no("밉맵이 꺼져 있음 %s" % id)
		var fc: Array = faces[id].face
		if fc[0] < 0.2 or fc[0] > 0.8 or fc[1] < 0.12 or fc[1] > 0.55 or fc[2] < 0.15 or fc[2] > 0.6:
			_no("얼굴 자리가 이상함 %s %s" % [id, fc])
		# 눈 · 입 조각이 아직 없는 얼굴은 가만히 있는 그림으로 나온다(입 자리는 조각이 있을 때만 쓴다)
		if faces[id].has("alt") and not faces[id].has("lips"):
			_no("입 자리 표시 없음 %s(tools/ai/mouth_marks.py)" % id)
		if faces[id].has("alt"):
			alt += 1
			if not ResourceLoader.exists("res://assets/portraits/%s_t.webp" % id):
				_no("눈·입 조각 없음 %s" % id)
	print("초상 %d장 · 눈과 입이 움직이는 얼굴 %d" % [faces.size(), alt])
	var bare := []
	var guests: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/guests.json")).people
	for id in guests:
		if not faces.has(guests[id].get("portrait", id)):      # 기연에서 이미 만난 셋은 그때의 얼굴을 함께 쓴다
			bare.append(id)
			_no("새 사람의 얼굴이 없음 %s" % id)
	print("새 사람 가운데 얼굴이 없어 그림자로 나오는 사람 %d: %s" % [bare.size(), ", ".join(PackedStringArray(bare))])
	_arms()
	# 시나리오에 나오는 사람은 모두 얼굴과 목소리가 있어야 한다(시대마다)
	var ids := []
	for sid in World.SCENARIOS:
		var sc := _json("res://data/scenarios/%s.json" % sid)
		var here: Array = (sc.get("chars", {}) as Dictionary).keys()
		if here.is_empty():
			_no("시나리오에 사람이 없음 %s" % sid)
		for id in here:
			if not id in ids:
				ids.append(id)
			if not faces.has(id):
				_no("얼굴 없는 사람 %s" % id)
			if not voices.has(id):
				_no("목소리 없는 사람 %s" % id)
				continue
			# 누구를 보내도 제 말로 설득하고, 다른 편이던 사람은 누구나 대답이 있어야 한다
			var need := ["recruit"] if sc.chars[id].get("faction", "") == "han" else ["recruit", "join", "refuse"]
			for k in need:
				if not voices[id].lines.has(k):
					_no("%s의 말이 없음: %s" % [id, k])
	# 기연에서 만나는 사람도 얼굴과 목소리가 있어야 한다
	var enc := _json("res://data/encounters.json")
	for m in enc.get("meets", []):
		var who := String(m.get("person", ""))
		if not faces.has(who):
			_no("얼굴 없는 사람(기연) %s" % who)
		if not voices.has(who) or not voices[who].lines.has("meet"):
			_no("목소리 없는 사람(기연) %s" % who)
	# 막사의 말: 두 사람이 모두 어느 시나리오엔가 있고, 말마다 글이 있어야 한다
	var talks: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/talks.json"))
	if not talks is Array or (talks as Array).is_empty():
		_no("막사의 말(data/talks.json)을 읽지 못함")
		talks = []
	for t in talks:
		if t.who.size() != 2:
			_no("막사의 말 %s: 두 사람이 아님" % t.id)
		for cid in t.who:
			if not ids.has(cid):
				_no("막사의 말 %s: 없는 사람 %s" % [t.id, cid])
		for s in t.say:
			if not s[0] in t.who or not voices.has(s[0]) or not voices[s[0]].lines.has(s[1]):
				_no("막사의 말 %s: 글이 없음 %s" % [t.id, s])
	print("막사의 말 %d 확인" % (talks as Array).size())
	print("시나리오 사람 %d명 · 기연 %d 확인 · 문제 %d" % [ids.size(), (enc.get("meets", []) as Array).size(), bad])
	quit(1 if bad > 0 else 0)


## 싸움에서 상대나 동료의 이름을 부르는 말은 그 사람이 없을 때의 말도 있어야 한다(src/core/calls.gd)
func _calls(voices: Dictionary) -> void:
	var called := RegEx.create_from_string("한신|유방|한왕|대장군|대왕|패왕|항우|폐하|장량|팽월|영포")
	var fight := RegEx.create_from_string("^(enter|fall|taunt|m_|duo|x_chase|chase|w_)")
	# 저를 밝히는 말, 제 임금을 부르는 말, 옛 벗을 말하는 말, 묻혀 있는 이야기 싸움의 말
	const OWN := ["xiangyu/enter", "caojiu/fall", "zhonglimei/fall_liubang", "xiangbo/enter", "yingbu/enter"]
	# 나라를 부르는 말: 듣는 쪽이나 맞선 쪽이 그 나라가 아닐 때의 말도 있어야 한다
	var land := RegEx.create_from_string("한나라 졸개|한나라 놈|초나라 놈|진의 군대|조나라 놈|제나라 놈")
	var n := 0
	for who in voices:
		for key in voices[who].lines:
			var k: String = who + "/" + key
			var t: String = voices[who].lines[key]
			if land.search(t) != null and not Calls.TO.has(k):
				_no("맞은편 나라가 다를 수 있는 말 %s 「%s」 — calls.gd에 적을 것" % [k, t])
			if fight.search(key) == null or called.search(t) == null or k in OWN:
				continue
			n += 1
			if not Calls.TO.has(k):
				_no("없는 사람을 부를 수 있는 말 %s 「%s」 — calls.gd에 적을 것" % [k, t])
	for k in Calls.TO:
		var e: Array = Calls.TO[k]
		var who := String(k).get_slice("/", 0)
		if not voices.get(who, {}).get("lines", {}).has(String(k).get_slice("/", 1)):
			_no("calls.gd의 %s는 대사 표에 없음" % k)
		var c := Calls.fit(who, String(k).get_slice("/", 1), [])
		var t: String = c.text if c.text != "" else String(voices.get(c.who, {}).get("lines", {}).get(c.key, ""))
		if t == "":
			_no("calls.gd의 %s는 바꿀 말이 없음" % k)
		if land.search(t) != null:
			_no("바꾼 말도 나라를 부름 %s 「%s」" % [k, t])
		if c.who == who and called.search(t) != null and not String(e[1]) in OWN and not (who + "/" + String(c.key)) in OWN:
			_no("바꾼 말도 사람을 부름 %s 「%s」" % [k, t])
		if Calls.fit(who, String(k).get_slice("/", 1), [e[0]]).key != String(k).get_slice("/", 1):
			_no("그 사람이 있는데 말이 바뀜 %s" % k)
	print("이름을 부르는 말 %d줄, 모두 그 사람이 있을 때만" % n)


func _json(p: String) -> Dictionary:
	var f := FileAccess.open(p, FileAccess.READ)
	var d: Variant = JSON.parse_string(f.get_as_text()) if f != null else null
	if d is Dictionary:
		return d
	_no("읽지 못함 " + p)
	return {}


func _no(t: String) -> void:
	bad += 1
	print("문제: ", t)


## 이야기에 나오는 사람은 누구든 싸움터에서 제 필살기를 쓴다. 표에 없는 사람을 부장으로 고르면 싸움터에 서지 않던 흠이 있었다(12/31)
func _arms() -> void:
	var t := _json("res://data/skills.json")
	var seen := {}
	for era in World.SCENARIOS:
		var w := World.new_game(era, 1)
		for cid in w.chars:
			if seen.has(cid):
				continue
			seen[cid] = true
			var k: Dictionary = t.get(cid, {})
			if not t["_종류"].has(k.get("type", "")) or String(k.get("name", "")) == "" or String(k.get("hanja", "")) == "":
				_no("필살기가 없음 %s %s" % [cid, w.cname(cid)])
			var book: Array = k.get("book", [])
			if not book.all(func(x): return t["_꾀"].has(x)) or (not book.is_empty() and not k.get("own", "") in book):
				_no("책사의 꾀가 어긋남 %s" % cid)
	print("필살기 %d명" % seen.size())
