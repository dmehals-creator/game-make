## 지도 창 시험: 창과 사건을 하나씩 열어 보고, 화면을 넘치는 창이 없는지 잰다(넘치면 종료 코드 1).
##   godot --headless --path . -- --autotest --dialogs
## 처음 나라(열한 명)와 다 모인 나라(서른여섯 명·긴 숫자·포로 넷) 두 벌로 본다.
## 나누어 함께 돌리기: --part 1/3 · 2/3 · 3/3 (명부 굴리기는 첫 묶음에서만)
## 고친 창만 보기: --only guest,rumors,build
## 멈추는 창을 찾을 때는 --loud
## 형양(205년): --scenario xingyang 을 함께 주면 그 시대의 창과 사건을 본다
## 임금마다: --lord all(또는 yong,wei)이면 그 해의 임금마다 큰 창 몇과 제 사건을 모두 열어 본다
extends Node

const BIG := ["--map-people", "36", "--map-nums", "112858,1170454,264000", "--posts", "fill"]      # 책사의 귀띔까지 든 창
const KINDS := [
	["none"], ["court"], ["court", "--seat", "general"], ["attack"], ["move"], ["scheme"], ["recruit", "--join", "longju,xiangbo,jibu,xiangyu"], ["reward"], ["trade"], ["chronicle"], ["menu"],
	["scheme", "--kind", "counter"], ["scheme", "--kind", "song"], ["scheme", "--kind", "supply"], ["scheme", "--kind", "bait"], ["scheme", "--kind", "north"],
	["scheme", "--kind", "lure"], ["scheme", "--kind", "flood"], ["scheme", "--kind", "bluff"],
	["roster", "--join", "hanxin", "--relics", "hanxin:strategy_book,hanxin:night_sword,hanxin:black_horse"],
	["defend"], ["end", "--map-months", "12"], ["end", "--map-months", "12", "--how", "defeat"], ["end", "--map-months", "12", "--how", "timeout"], ["build"], ["facility"], ["join"], ["found"], ["persuade", "--join", "zhonglimei", "--asker", "hanxin"],
	["persuade", "--join", "zhonglimei", "--won", "0"], ["report"], ["roster"], ["roster", "--join", "hanxin"],
	["guest", "--fold", "--map-months", "3"], ["guest", "--join", "shentujia", "--how", "army"], ["guest", "--join", "zhujia"],
	["guest", "--join", "jinxi", "--fold", "--map-months", "4"], ["guest", "--join", "zhangcang", "--fold", "--map-months", "5", "--advisor", "xiaohe"], ["guest", "--join", "shusuntong", "--how", "free", "--tries", "1"],
	["guest", "--join", "jinxi", "--way", "auto", "--ended"], ["guest", "--join", "zhangcang", "--way", "auto", "--ended"], ["guest", "--join", "wurui", "--way", "talk", "--ended"], ["guest", "--join", "kuaitong", "--way", "talk", "--relics", "xiaohe:strategy_book,xiaohe:counting_rods"], ["gifts", "--vault", "night_sword,rice_ball,wall_books", "--relics", "hanxin:strategy_book,hanxin:black_horse,xiaohe:salve"], ["gifts", "--vault", "yellow_stone", "--relics", "xiaohe:wall_books", "--sel", "wall_books"], ["none", "--vault", "night_sword"], ["reward", "--vault", "night_sword"], ["roster", "--join", "hanxin", "--vault", "night_sword"], ["rumors"], ["raze"], ["roster", "--tab", "장수"], ["roster", "--tab", "글"], ["tale"], ["tale", "--tale", "even_meat"],
	["news", "--map-months", "2"], ["news", "--map-months", "5"], ["news", "--map-months", "8"], ["news", "--map-months", "13"],
	["none", "--act", "2"], ["march", "--act", "2"], ["home", "--act", "2"], ["home", "--act", "2", "--grade", "정", "--saved", "0.2"], ["news", "--act", "2", "--map-months", "2"],
	["none", "--act", "3"], ["lords", "--act", "3"], ["finale", "--act", "3"], ["end", "--act", "3"], ["end", "--act", "3", "--how", "defeat"],
]

## 형양에만 있는 창: 패왕의 마음 · 제후에게 · 땅의 약속 · 해하 · 이름난 싸움 · 거짓 봉화 · 패왕이 쳐들어옴
const KINDS_XY := [
	["none"], ["court"], ["court", "--seat", "chancellor"], ["attack"], ["move"], ["scheme"], ["scheme", "--kind", "beacon"], ["scheme", "--kind", "song"], ["scheme", "--kind", "bait"], ["scheme", "--kind", "discord"], ["scheme", "--kind", "flood"],
	["recruit", "--join", "longju,xiangbo,jibu,weibao"], ["reward"], ["trade"], ["chronicle"], ["menu"], ["save"], ["load"], ["defend"], ["defend", "--by-lord"], ["build"], ["facility"], ["join"], ["found"], ["report"], ["roster"],
	["guest", "--join", "zhaoping"], ["guest", "--join", "chenying", "--fold", "--map-months", "4"],
	["guest", "--join", "lujia", "--how", "free"], ["guest", "--join", "yuansheng", "--way", "auto", "--ended"], ["guest", "--join", "kuaitong", "--way", "talk", "--tries", "2", "--relics", "zhangliang:yellow_stone,zhangliang:strategy_book"], ["gifts", "--vault", "counting_rods,salve", "--relics", "hanxin:strategy_book,hanxin:night_sword,hanxin:black_horse"], ["gifts", "--vault", "counting_rods", "--who", "guanying"], ["rumors"], ["raze"], ["roster", "--tab", "제후"], ["tale"],
	["mind"], ["mind", "--rich"], ["lords"], ["lords", "--rich"], ["fief", "--join", "hanxin", "--rich"], ["fief", "--join", "pengyue", "--rich"], ["fief", "--join", "yingbu", "--rich"], ["finale", "--rich"], ["raid", "--rich"],
	["special", "--special", "anyi"], ["special", "--special", "jingxing"], ["special", "--special", "lixia"], ["special", "--special", "weishui"], ["special", "--special", "sishui"],
	["end", "--map-months", "34"], ["end", "--map-months", "34", "--how", "defeat"], ["end", "--map-months", "34", "--how", "timeout"],
	["news", "--map-months", "2"], ["news", "--map-months", "6"], ["news", "--map-months", "11"], ["news", "--map-months", "18"], ["news", "--map-months", "26"],
	["sight", "--sight", "xingyang"], ["sight", "--sight", "chenggao"], ["sight", "--sight", "luoyang"], ["sight", "--sight", "wan"], ["sight", "--sight", "anyi"],
	["sight", "--sight", "jingxing"], ["sight", "--sight", "handan"], ["sight", "--sight", "lixia"], ["sight", "--sight", "linzi"], ["sight", "--sight", "waihuang"],
	["sight", "--sight", "dingtao"], ["sight", "--sight", "suiyang"], ["sight", "--sight", "chen"], ["sight", "--sight", "pengcheng"], ["sight", "--sight", "xiapi"],
]

## 임금마다 볼 창(출병 · 명부 · 끝은 큰 나라로도). 쪽지(note)는 창이 아니라 지도 위에 뜬다
const KINDS_LORD := [["scheme", "--kind", "envoy"], ["court"], ["defend"], ["attack"], ["recruit"], ["note"], ["none"], ["roster"], ["end"], ["end", "--how", "defeat"], ["end", "--how", "timeout"]]

var main: Node
var scen := "hanzhong"
var seat := "nanzheng"         # 사람을 모아 둘 땅


func run() -> void:
	# 화면 없이(headless) 돌리면 창이 정사각이라 세로가 길게 잡힌다. 1920×1080으로 묶어야 넘치는 것이 잡힌다
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	var base := Game.args.duplicate()
	scen = Game.arg_value("--scenario", scen)
	seat = String({"xingyang": "xingyang"}.get(scen, seat))
	var bad := 0
	var n := 0
	var empty := []
	var tallest := ["", 0.0]
	if Game.has_arg("--roster-only"):
		get_tree().quit(await _roster_scroll(base))
		return
	if Game.has_arg("--album-only"):
		get_tree().quit(await _album())
		return
	if Game.has_arg("--results-only"):
		get_tree().quit(await _results())
		return
	var cases := (KINDS_XY if scen == "xingyang" else KINDS).duplicate()
	for e in World.read_scenario(scen).get("events", []):
		cases.append(["event:" + String(e.id)])
	for e in Encounters.data().get("meets", []).filter(func(m): return m.get("scen", scen) == scen):
		cases.append(["meet", "--meet", e.id])
		for i in e.choices.size():
			cases.append(["met", "--meet", e.id, "--pick", str(i)])
	if scen == "hanzhong":          # 태수의 사연은 두 해가 같다
		for t in Guests.data().tales:
			cases.append(["tale", "--tale", t.id])
	var kings := Game.arg_value("--lord", "")
	if kings != "":
		var li := base.find("--lord")
		base.remove_at(li + 1)
		base.remove_at(li)
		cases = _lord_cases(kings)
	var part := Game.arg_value("--part", "1/1").split("/")
	var k := int(part[0]) - 1
	var parts := maxi(1, int(part[1]))
	cases = range(cases.size()).filter(func(i): return i % parts == k).map(func(i): return cases[i])
	var only := Game.arg_value("--only", "").split(",", false)      # 고친 창만: --only guest,rumors,tale
	if not only.is_empty():
		cases = cases.filter(func(c): return String(c[0]) in only)
	for big in [false, true]:
		for c in cases:
			var king := String(c[c.size() - 1]) if c.size() > 2 and c[c.size() - 2] == "--lord" else ""
			if big and king != "" and not c[0] in ["none", "attack", "roster", "end"]:
				continue
			Game.args = base + PackedStringArray(["--seed", "3", "--map-sel", _capital(king) if king != "" else seat, "--map-dlg"] + c + (BIG if big else []))
			if Game.has_arg("--loud"):          # 어느 창에서 멈췄는지 찾을 때
				print("[창] 여는 중: %s%s" % [" ".join(PackedStringArray(c)), " (큰 나라)" if big else ""])
			main.start_campaign(false)
			var m: Control = main.map_ui
			for i in 6:
				await get_tree().process_frame
			var scr := m.get_viewport_rect().size
			var tag := " ".join(PackedStringArray(c)) + (" (큰 나라)" if big else "")
			n += 1
			if m._row_width(m.top) > scr.x - 36.0:
				bad += 1
				print("[창] 위 띠가 넘침: %s — %d" % [tag, m._row_width(m.top)])
			for hole in _holes(m):
				bad += 1
				print("[창] 채우지 않은 빈칸: %s — %s" % [tag, hole])
			bad += _told_dim(m, tag)
			if m._dlg == null:
				# 팽월의 유격은 창이 아니라 지도에서 땅을 고르는 것: 고를 땅이 떠 있으면 열린 것으로 친다
				if c[0] == "raid" and not m.view.targets.is_empty():
					continue
				if not c[0] in ["none", "note"] and not big:
					empty.append(tag)
				continue
			var pc: Control = m._dlg.find_children("*", "PanelContainer", true, false)[0]
			if pc.size.y > tallest[1]:
				tallest = [tag, pc.size.y]
			if pc.size.x > scr.x - 16.0 or pc.size.y > scr.y - 16.0:
				bad += 1
				print("[창] 화면을 넘침: %s — %d×%d(화면 %d×%d)" % [tag, pc.size.x, pc.size.y, scr.x, scr.y])
	if k == 0:
		bad += await _columns(base, "" if kings == "" else (Lords.list(scen)[1] if kings == "all" else kings.get_slice(",", 0)))
	if k == 0 and kings != "":
		bad += await _throne()
	if k == 0 and kings == "":
		bad += await _roster_scroll(base)
		bad += await _album()
		bad += await _results()
	var vs := get_viewport().get_visible_rect().size
	if vs != Vector2(1920, 1080):
		bad += 1
		print("[창] 화면 크기가 1920×1080이 아님: %s" % str(vs))
	print("[창] %d개를 열어 봄 · 넘침 %d · 가장 큰 창 %s %d · 열리지 않은 것 %s" % [n, bad, tallest[0], tallest[1], str(empty)])
	Game.quit(0 if bad == 0 else 1)


var _caps := {}
func _capital(f: String) -> String:
	if not _caps.has(f):
		_caps[f] = Events.capital(World.new_game(scen, 1, f), f)
	return _caps[f]


func _lord_cases(kings: String) -> Array:
	var out := []
	var told := {}                  # 여러 임금이 함께 겪는 일은 한 번만
	for f in (Lords.list(scen).filter(func(x): return x != "han") if kings == "all" else Array(kings.split(","))):
		for c in KINDS_LORD:
			out.append(c + ["--lord", f])
		var own: Array = Lords.info(scen, f).get("events", []).map(func(e): return e.id) + ["intro", "step1", "step2", "victory"]
		for e in World.read_scenario(scen, false, f).get("events", []):
			if e.id in own or not told.has(e.id):
				out.append(["event:" + String(e.id), "--lord", f])
			told[e.id] = true
	return out


## 채우지 않은 빈칸({who} 같은 것)이나 서식 글자(%s)가 그대로 남은 글
func _holes(root: Control) -> Array:
	var out := []
	for x in root.find_children("*", "Control", true, false):
		var t := ""
		if x is Label or x is Button:
			t = x.text
		elif x is RichTextLabel:
			t = x.get_parsed_text()
		if t.contains("{") or t.contains("}") or t.contains("%s") or t.contains("%d"):
			out.append(t.left(60))
	return out


## 오른쪽 칸: 어느 땅을 골라도, 적이 한 길이나 두 길로 노려도, 글과 단추가 칸의 너비를 넘지 않는가(넘으면 칸이 통째로 화면 밖으로 밀린다)
func _columns(base: PackedStringArray, king: String) -> int:
	var bad := 0
	var n := 0
	for big in [false, true]:
		Game.args = base + PackedStringArray(["--seed", "3", "--map-dlg", "none"] + (["--lord", king] if king != "" else []) + (BIG if big else []))
		main.start_campaign(false)
		var m: Control = main.map_ui
		for i in 6:
			await get_tree().process_frame
		var w: World = m.w
		var sp: Control = m.side.get_parent().get_parent()
		for pid in [""] + w.provs.keys():
			if pid != "" and w.provs[pid].offmap:
				continue
			var at: String = pid if pid != "" else w.chars[w.factions[w.player].lord].at
			var foes := w.neighbors(at).filter(func(q): return not w.is_mine(q) and not w.provs[q].offmap)
			var roads := [[]]
			if w.is_mine(at):
				for i in mini(2, foes.size()):
					roads.append(foes.slice(0, i + 1))
			for from in roads:
				for thin in ([false] if from.is_empty() else [false, true]):
					var had := int(w.provs[at].troops)
					w.omens = [] if from.is_empty() else [{"by": w.owner(from[0]), "from": from[0], "to": at,
						"with": [w.owner(from[1]), from[1]] if from.size() > 1 else [], "need": 1.0, "made": w.now() - 1}]
					if thin:
						w.provs[at].troops = 500
					m._select(pid)
					for i in 2:
						await get_tree().process_frame
					n += 1
					if sp.size.x > m.SIDE_W + 9.0:          # 8은 굴림대의 자리(오른쪽 여백 안이라 보이지 않는다)
						bad += 1
						print("[창] 오른쪽 칸이 넘침: %s%s%s 노리는 곳 %s — 너비 %d(칸 %d) · 「%s」" % [pid if pid != "" else "나라", " --lord " + king if king != "" else "", " (큰 나라)" if big else "", from, sp.size.x, m.SIDE_W, _widest(m.side)])
					w.provs[at].troops = had
					w.omens = []
		bad += await _floats(m, w)
	print("[창] 오른쪽 칸 %d가지를 봄 · 넘침 %d" % [n, bad])
	return bad


## 잠깐 떴다 사라지는 말이 그 밑의 단추를 가로막거나(몇 초 동안 눌러도 듣지 않았다, 12/31) 열린 창의 글을 덮는가
func _floats(m: Control, w: World) -> int:
	var bad := 0
	var who: String = w.factions[w.player].lord
	for tall in [300.0, 780.0, 1000.0]:
		for told in [true, false]:
			var v: VBoxContainer = m._dialog("쪽지", 1120)
			v.custom_minimum_size.y = tall
			if told:
				m.gv._tell(who, "그가 환하게 웃었다. ".repeat(5), "그 땅에 머문다", 3.0)
			else:
				m._toast_say(who, "여쭐 일이 하나 있습니다.", "태수의 사연")
			for i in 4:
				await get_tree().process_frame
			var it: Control = m._say_node
			var stops: Array = ([it] + it.find_children("*", "Control", true, false)).filter(func(c): return c.mouse_filter != Control.MOUSE_FILTER_IGNORE)
			var over: bool = it.get_index() > m.dlg_layer.get_index() and it.get_global_rect().intersects((v.get_parent() as Control).get_global_rect())
			if not stops.is_empty() or over or it.size.y > 176.0:
				bad += 1
				print("[창] 잠깐 뜨는 말이 넘침: 창 높이 %d · %s · 마우스를 막는 칸 %d · 창을 덮음 %s · 높이 %d" % [tall, "긴 말" if told else "짧은 말", stops.size(), over, it.size.y])
			m._close_dialog()
			it.free()
	return bad


## 칸을 밀어내는 가장 넓은 줄의 글
func _widest(box: Control) -> String:
	var it: Control = null
	for c in box.get_children():
		if it == null or c.get_combined_minimum_size().x > it.get_combined_minimum_size().x:
			it = c
	var t := PackedStringArray()
	for c in [it] + it.find_children("*", "Control", true, false):
		if c.get("text") != null and String(c.text) != "":
			t.append(String(c.text).replace("\n", " "))
	return " · ".join(t).left(90)


## 임금 고르는 화면: 누구에게 손을 대고 있어도(하던 이야기가 있어도) 아래의 「돌아가기」까지 화면 안에 드는가
func _throne() -> int:
	var bad := 0
	var said := []
	for kept in [false, true]:
		main.screens.show_lords(scen)
		await get_tree().process_frame
		var lv: Control = main.screens.root.get_children()[-1]
		for f in Lords.list(scen):
			lv._kept.clear()
			if kept:
				lv._kept[f] = {"date": "기원전 205년 12월", "at": 1, "old": f == Lords.HAN}
			lv.show_lord(f)
			for i in 4:
				await get_tree().process_frame
			var low := 0.0
			for b in lv.find_children("*", "Button", true, false):
				low = maxf(low, b.global_position.y + b.size.y)
			said.append(int(low))
			if low > 1064.0:
				bad += 1
				print("[창] 화면을 넘침: 임금 고르기 — %s%s %d" % [f, " (하던 이야기)" if kept else "", low])
			bad += _told_dim(lv, "임금 고르기")
	print("[창] 임금 고르기의 맨 아래 단추: 가장 낮은 것 %d(화면 1080) · 본 것 %d" % [said.max(), said.size()])
	return bad


## 마우스를 올린 단추(켜진 단추는 눌린 모습)의 글이 읽히는가. 지도의 단추는 가리키면 바탕이 먹빛으로 바뀌는데,
## 단추 위에 따로 얹은 글(이름 아래 작은 글씨 · 설전의 답)은 색이 따라 바뀌지 않아 먹 위의 먹이 되던 것(12/31)
var dimmed := {}
func _told_dim(m: Control, tag: String) -> int:
	var fresh := 0
	for dim in _dim(m):
		if not dimmed.has(dim):
			dimmed[dim] = tag
			fresh += 1
			print("[창] 가리키면 글이 안 읽힘: %s — %s" % [tag, dim])
	return fresh


func _dim(m: Control) -> Array:
	var out := []
	for b in m.find_children("*", "Button", true, false):
		if b.disabled or not b.is_visible_in_tree():
			continue
		for st in (["pressed", "hover_pressed"] if b.toggle_mode and b.button_pressed else ["normal", "hover"]):
			var sb: StyleBox = b.get_theme_stylebox(st)
			if not sb is StyleBoxFlat:
				continue
			var bg := Game.PAPER.lerp(Color(sb.bg_color, 1.0), sb.bg_color.a)
			for l in b.find_children("*", "Label", true, false) + b.find_children("*", "RichTextLabel", true, false):
				if String(l.text).strip_edges() == "" or not l.is_visible_in_tree() or l.has_theme_stylebox_override("normal"):
					continue
				var up: Node = l.get_parent()          # 제 바탕을 가진 도장은 단추의 바탕과 상관없다
				while up != b and not up is PanelContainer:
					up = up.get_parent()
				if up != b:
					continue
				var c: Color = l.get_theme_color("font_color" if l is Label else "default_color") * l.modulate
				var on := bg.lerp(Color(c, 1.0), c.a)
				var a1 := on.srgb_to_linear().get_luminance()
				var a2 := bg.srgb_to_linear().get_luminance()
				var k := (maxf(a1, a2) + 0.05) / (minf(a1, a2) + 0.05)
				if k < 2.0 and String(l.text).length() > 1:          # 한 글자는 빈자리를 알리는 흐린 도장
					out.append("「%s」 %s %.1f" % [String(l.text).left(14), st, k])
	return out


## 처음 화면의 기록첩: 다 채운 것·조금 채운 것이 화면 안에 드는가
func _album() -> int:
	var bad := 0
	for q in [["hanzhong", false], ["hanzhong", true], ["xingyang", false], ["xingyang", true]]:
		var full: bool = q[1]
		Album.live = false
		Album.demo(World.new_game(q[0], 1), full)
		for r in Album.runs:
			r["scen"] = q[0]
		main.screens.show_album(q[0])
		for i in 6:
			await get_tree().process_frame
		var pc: Control = main.screens.root.find_children("*", "PanelContainer", true, false)[0]
		print("[창] 기록첩(%s, %s): %d×%d" % [q[0], "다 채움" if full else "조금", pc.size.x, pc.size.y])
		if pc.size.x > 1904.0 or pc.size.y > 1064.0:
			bad += 1
			print("[창] 화면을 넘침: 기록첩")
		bad += _told_dim(main.screens.root, "기록첩")
	for how in ["show_title", "show_eras", "show_select", "show_saves", "show_settings"] + main.screens.BATTLES.keys():          # 처음 화면 · 해 고르기 · 열전 · 저장 · 설정 · 열전의 싸움
		if String(how).begins_with("show_"):
			main.screens.call(how)
		else:
			main.screens.show_battles(how)
		for i in 4:
			await get_tree().process_frame
		bad += _told_dim(main.screens.root, how)
	return bad


## 싸움이 끝난 뒤의 창: 정형 · 지도 싸움 · 열전 넷을 이긴 판과 진 판으로 열어 단추까지 화면 안에 드는가
## (screens.gd가 넘치면 스스로 줄이지만, 글씨가 작아지므로 줄이기 전의 크기로 잰다)
func _results() -> int:
	var bad := 0
	var said := []
	for c in [["", ""], ["", "field"], ["", "defend"], ["julu", ""], ["pengcheng", ""], ["gaixia", ""], ["weishui", ""]]:
		for lose in [false, true]:
			main.screens.show_results(main.sample_result(c[0], c[1], lose))
			for i in 6:
				await get_tree().process_frame
			var pc: Control = main.screens.root.find_children("*", "PanelContainer", true, false)[0]
			said.append("%s%s %d" % [c[0] if c[0] != "" else (c[1] if c[1] != "" else "정형"), " 짐" if lose else "", pc.size.y])
			if pc.size.x > 1904.0 or pc.size.y > main.screens.RESULT_MOST:
				bad += 1
				print("[창] 화면을 넘침: 싸움 결과 — %s" % said[-1])
			bad += _told_dim(main.screens.root, "싸움 결과")
	print("[창] 싸움 결과의 세로 길이: " + " · ".join(PackedStringArray(said)))
	return bad


## 인재 명부를 끝까지 내린 뒤 여러 사람 위로 마우스를 옮겨도 보던 자리가 그대로인가(12/23 운영자: 자꾸 위로 올라가서 볼 수 없다)
func _roster_scroll(base: PackedStringArray) -> int:
	Game.args = base + PackedStringArray(["--seed", "3", "--map-sel", seat, "--map-dlg", "roster"] + BIG)
	main.start_campaign(false)
	var m: Control = main.map_ui
	for i in 8:
		await get_tree().process_frame
	var sc: ScrollContainer = null
	for x in m._dlg.find_children("*", "ScrollContainer", true, false):
		if x.get_child(0).get_combined_minimum_size().y > x.size.y + 100.0:
			sc = x
			break
	if sc == null:
		print("[창] 명부에 굴릴 것이 없음")
		return 1
	var wheel := func(times: int) -> void:
		for i in times:
			for down in [true, false]:
				var e := InputEventMouseButton.new()
				e.button_index = MOUSE_BUTTON_WHEEL_DOWN
				e.pressed = down
				e.position = sc.get_global_rect().get_center()
				e.global_position = e.position
				get_viewport().push_input(e, true)
			await get_tree().process_frame
	await wheel.call(60)
	var end := sc.scroll_vertical
	var full := int(sc.get_v_scroll_bar().max_value - sc.get_v_scroll_bar().page)
	var worst := end
	var seen := 0
	for b in sc.find_children("*", "Button", true, false):
		var r: Rect2 = b.get_global_rect()
		if not sc.get_global_rect().grow(-4.0).has_point(r.get_center()):
			continue
		var e := InputEventMouseMotion.new()
		e.position = r.get_center()
		e.global_position = e.position
		get_viewport().push_input(e, true)
		seen += 1
		for i in 3:
			await get_tree().process_frame
			worst = mini(worst, sc.scroll_vertical)
	var ok := end >= full - 4 and worst >= end - 4 and seen >= 6
	print("[창] 명부 내려 보기: 바닥 %d/%d · 마우스를 %d칸 옮기는 동안 가장 위로 간 자리 %d — %s" % [end, full, seen, worst, "그대로" if ok else "튐"])
	return 0 if ok else 1
