extends SceneTree
## 단추를 진짜로 눌러 보는 시험: 키보드·게임패드·마우스 입력을 엔진에 그대로 넣고, 가야 할 곳에 갔는지 본다.
## 봇(tests/autotest.gd)은 함수를 바로 부르므로 "단추가 안 눌리는 것"은 모른다.
## (12/24에 이 방법으로 게임패드 A·B가 처음부터 모든 창에서 먹지 않던 것을 찾았다)
##   godot --headless --path . --fixed-fps 30 --script tests/press.gd -- --route pad_tale     (다 맞으면 종료 코드 0)
##   손으로 눌러 보기: -- --keys "1:pad_a,2:down,3:ok" --sec 5 [--jump map --seed 3 …]        (바뀔 때마다 상태를 적는다)
## 적는 법 "초:할 일" — 키 up down left right ok esc space tab, 게임패드 pad_a pad_b pad_x pad_y pad_up … pad_lb pad_rb pad_l3 pad_back pad_start,
## 막대 ax1=-1(왼쪽 막대를 위로), to_title(화면을 처음 화면으로), 마우스 click960x540 · tap글(그 글이 적힌 단추를 마우스로) · foe(지휘 화면에서 지금 고른 꾀가 통하는 적 부대를 마우스로) · our0(우리 부대를), >글(그 글의 단추가 잡힐 때까지 pad_down), 확인 ?이름=값(같다) · ?이름~값(들어 있다) — 이름은 _state()의 것

const ROUTES := {
	# 게임패드: 처음 화면 → 열전 → 한신 → 유수 → 앞 이야기를 넘기고 → 작전 회의 → 하늘에서 명령 → 멈춤
	"pad_tale": {"sec": 12.5, "keys": "0.8:?focus~천하,1:pad_down,1.3:?focus~열전,1.4:pad_a,2:?mode=select,2.2:pad_a,2.8:?focus~정형,3:pad_down,3.3:?focus~유수,3.5:pad_a,4.6:?story=weishui,4.6:?phase=intro,"
		+ "5.4:pad_a,5.9:pad_a,6.4:pad_a,6.7:pad_a,6.9:?phase=council,7.4:pad_a,7.8:?phase=hold,8.4:pad_lb,8.7:?view=true,8.8:pad_rb,9:?unit=좌군,9.1:pad_down,9.4:?orders~0,9.5:pad_b,9.7:?unit=-,9.8:pad_lb,10.1:?view=false,"
		+ "10.4:pad_start,10.8:?paused=true,11:pad_down,11.4:pad_start,11.9:?paused=false"},
	# 게임패드: 처음 화면 → 천하 → 해를 고르고 → 임금을 고르고 → 지도 → 처음 화면에서 이어 하기 / 하던 이야기가 있는 임금이면 오른쪽의 「이어 하기 · 처음부터」로 옮겨 간다
	"pad_era": {"sec": 18.8, "args": ["--seed", "3"], "keys": "0.8:?focus~천하,1:pad_a,1.6:?mode=eras,1.7:?focus~한중,1.8:pad_right,2.1:?focus~형양,2.3:pad_b,2.9:?mode=title,3:pad_a,3.6:pad_right,3.9:?focus~형양,4:pad_a,"
		+ "4.6:?focus~유방,4.7:pad_right,5:?focus~항우,5.1:pad_b,5.7:?focus~한중,5.8:pad_right,6.1:?focus~형양,6.2:pad_a,6.8:?focus~유방,6.9:pad_a,7.9:?mode=prologue,8.1:pad_start,10.3:?mode=map,10.4:?lord=han,"
		+ "10.5:to_title,11.3:?mode=title,11.4:?focus~이어 하기 — 형양,11.6:pad_up,11.9:?focus~천하,12:pad_a,12.6:?focus~형양,12.7:pad_a,13.3:?focus~하던 이야기,13.4:pad_a,13.7:?focus~이어 하기,13.8:pad_right,14.1:?focus~처음부터,"
		+ "14.2:pad_down,14.5:?focus~처음부터,14.6:pad_b,14.9:?focus~유방,15:pad_b,15.6:?focus~형양,15.7:pad_a,16.3:?focus~하던 이야기,16.4:pad_a,16.7:pad_a,18.2:?mode=map"},
	# 마우스: 임금의 카드는 처음 누르면 고르기만 하고, 오른쪽의 단추(또는 한 번 더 누르기)로 시작한다
	"mouse_lords": {"sec": 6.0, "args": ["--jump", "eras", "--lords", "--era", "hanzhong", "--seed", "3"], "keys": "1:?focus~유방,1.1:tap장한,1.6:?mode=eras,1.7:?focus~장한,1.8:tap영포,2.3:?mode=eras,2.4:?focus~영포,2.5:tap영포의 이야기를 시작한다,5.4:?mode=map,5.5:?lord=jiujiang"},
	# 키보드: 처음 화면 → 열전 → 뒤로 → 항우 → 거록
	"key_tale": {"sec": 6.0, "keys": "0.8:?focus~천하,1:down,1.3:?focus~열전,1.4:ok,2:?mode=select,2.2:ok,2.8:?focus~정형,3:esc,3.5:?mode=select,3.6:right,3.9:ok,5.4:?story=julu"},
	# 게임패드: 천하 지도 — 창을 넘기고, 땅을 고르고, 창을 열고 닫고, 달을 넘긴다
	"pad_map": {"sec": 15.0, "args": ["--jump", "map", "--seed", "3"], "keys": "1:pad_a,1.6:pad_a,2.2:pad_a,2.8:pad_a,3.4:pad_a,4:pad_a,4.6:pad_a,5.4:?dlg=false,5.6:pad_rb,6.2:?focus!-,6.3:pad_start,6.7:?land=,6.9:pad_start,7.5:?dlg=true,7.7:pad_b,8.3:?dlg=false,"
		+ "8.5:pad_back,9.6:?dlg=true"},
	# 게임패드: 열전 다섯 싸움을 차례로 — 앞 이야기를 넘기고, 칼을 몇 번 쓰고, 멈춤에서 처음부터 다시, 또 멈춤에서 처음 화면으로
	"pad_tour": {"tour": ["", "weishui", "julu", "pengcheng", "gaixia"]},
	# 지휘 화면에서 책사의 꾀 고르기: 키보드(Tab → X → X 다음 꾀 → Enter)와 게임패드(LB → LT+Y → A)
	"key_wits": {"sec": 9.0, "args": ["--jump", "battle", "--campaign", "field", "--allies", "fankuai,zhangliang", "--phase", "hold", "--gauge", "100"], "keys": "3:tab,3.6:?view=true,3.7:?wit=-,3.8:x,4.1:?wit!-,4.3:esc,4.6:?wit=-,4.7:?view=true,4.8:x,5.1:?wit!-,5.3:ok,5.8:?view=false,6:?wits=1"},
	"pad_wits": {"sec": 9.0, "args": ["--jump", "battle", "--campaign", "field", "--allies", "chenping,fankuai", "--phase", "hold", "--gauge", "100"], "keys": "3:pad_lb,3.6:?view=true,3.7:ax4=1,3.9:pad_x,4.2:?wit!-,4.4:pad_b,4.5:?wit!-,4.6:ax4=0,4.8:pad_b,5:?wit=-,5.1:?view=true,5.2:ax4=1,5.4:pad_x,5.6:ax4=0,5.8:pad_a,6.2:?view=false,6.4:?wits=1"},
	# 마우스: Tab → 책사 칸의 꾀 → 적 부대를 누른다. 고를 것이 없는 자리(우리 부대)를 누르면 꾀를 내려놓는다
	"mouse_wits": {"sec": 9.0, "args": ["--jump", "battle", "--campaign", "field", "--allies", "fankuai,zhangliang", "--phase", "hold", "--gauge", "100"], "keys": "3:tab,3.6:?view=true,3.8:tap가짜 명령,4.1:?wit=forge,4.3:tap이간,4.6:?wit=feud,4.8:our0,5.1:?wit=-,5.2:?unit!-,5.4:tap가짜 명령,5.7:?wit=forge,5.9:foe,6.4:?view=false,6.6:?wits=1"},
	# 일기토: 적장의 부름을 F로 받고 → 둥글게 물러서는 장면을 넘기고 → 방어 · 공격 · 꾀가 먹는지 → 넘겨서 마지막 한 칼 → 싸움터로(키보드와 게임패드)
	"key_duel": {"sec": 16.0, "args": ["--jump", "battle", "--campaign", "field", "--phase", "hold", "--duel", "ask", "--seed", "2"], "keys": "2:?duel=-,4.6:?duel=ask,4.7:f,5.2:?duel=ring,6:space,6.4:?duel=fight,6.5:?dir=0,"
		+ "6.6:+shift,6.8:-shift,7:?dir=1,7.1:j,7.4:?dir=0,7.5:k,7.7:?sly=true,8:tab,8.3:?view=false,9.6:space,10:?duel=last,15.4:?duel=-"},
	"pad_duel": {"sec": 16.0, "args": ["--jump", "battle", "--campaign", "field", "--phase", "hold", "--duel", "ask", "--seed", "2"], "keys": "2:?duel=-,4.6:?duel=ask,4.7:pad_r3,5.2:?duel=ring,6:pad_a,6.4:?duel=fight,6.5:?dir=0,"
		+ "6.6:pad_b,7:?dir=1,7.1:pad_x,7.4:?dir=0,7.5:pad_y,7.7:?sly=true,8:pad_lb,8.3:?view=false,9.6:pad_a,10:?duel=last,15.4:?duel=-"},
	# 성을 친다: 작전 회의에서 여는 길을 E로 넘기고 → 시작 → 지휘 화면에서 마우스로 길을 바꾼다
	"key_siege": {"sec": 9.0, "args": ["--jump", "battle", "--campaign", "siege", "--phase", "council", "--duel", "never", "--inside", "--way", "gate"], "keys": "2:?phase=council,2.1:?way=gate,2.2:e,2.5:?way=wall,2.6:e,2.9:?way=call,3:q,3.3:?way=wall,"
		+ "3.5:ok,4.4:?phase=hold,5.4:tab,6:?view=true,6.2:tap충차,6.6:?way=gate,6.8:tab,7.2:?view=false,7.4:?way=gate"},
	# 성을 지킨다: 1 기병 나가라 · 4 불화살(병기가 멀면 말만) · E 끓는 물(과녁이 있으면), 패드는 RT가 끓는 물이고 LB는 지휘 화면만 연다
	"key_home": {"sec": 48.0, "args": ["--jump", "battle", "--campaign", "defend", "--wall", "60", "--phase", "hold", "--duel", "never", "--foe-prep", "ladder,ram", "--prep", "fire,water,log"], "keys": "3:?mine=true,3.2:?sally=false,"
		+ "45:4,45.4:?burn=true,45.5:1,45.9:?sally=true,46:tab,46.4:?view=true,46.6:tab,47:?view=false"},
	"pad_home": {"sec": 48.0, "args": ["--jump", "battle", "--campaign", "defend", "--wall", "60", "--phase", "hold", "--duel", "never", "--foe-prep", "ladder,ram", "--prep", "fire,water,log"], "keys": "3:?mine=true,"
		+ "45:pad_right,45.4:?burn=true,45.5:pad_up,45.9:?sally=true,46:pad_lb,46.4:?view=true,46.5:?boil=false,46.6:pad_lb,47:?view=false"},
	# 넓은 지도: 작은 지도를 눌러 먼 땅으로, 「온 천하」와 「앞줄」 단추, 키보드 M, 키보드 D와 패드 오른쪽 막대로 밀기(누르고 있는 동안: +d … -d)
	"map_wide": {"sec": 14.0, "args": ["--jump", "map", "--seed", "3"], "keys": "1:pad_a,1.6:pad_a,2.2:pad_a,2.8:pad_a,3.4:pad_a,4:pad_a,4.6:pad_a,5.4:?dlg=false,5.6:mini0.82x0.5,5.8:?look=96,6.6:?wide=false,6.7:miniwide,7.6:?wide=true,"
		+ "7.7:minihome,8.6:?wide=false,8.7:m,9.6:?wide=true,9.7:m,10.6:?wide=false,10.7:mini0.4x0.5,10.8:?look=-30,10.9:+d,11.9:-d,12:?look!-30,12.1:mini0.4x0.5,12.2:?look=-30,12.3:ax2=1,13.2:ax2=0,13.3:?look!-30,13.4:?land="},
	# 손님과 겨루는 창: 나설 사람을 바꾸고 → 방향을 골라 → 판이 흐르는 동안 말을 바꾸고 → 넘기고 → 닫힌다(키보드 · 게임패드 · 마우스)
	"key_bout": {"sec": 9.0, "args": ["--jump", "map", "--seed", "3", "--map-dlg", "guest", "--join", "zhangcang"], "keys": "2.4:?focus~말로 겨룬다,2.5:right,2.8:?focus~맡긴다,2.9:left,3.2:?focus~말로 겨룬다,3.3:ok,"
		+ "3.9:?bout=talk,4:?said=0,4.1:?focus~이치로,4.2:right,4.5:?focus~실속으로,4.6:2,4.9:?said=1,5:?way=利,5.2:ok,5.6:?said=1,5.7:1,6:?said=2,6.1:?way=理,6.3:space,6.8:?bout=end,6.9:?dlg=true,7:ok,7.6:?bout=-,7.7:?dlg=false"},
	"pad_bout": {"sec": 13.0, "args": ["--jump", "map", "--seed", "3", "--map-dlg", "guest", "--join", "jinxi"], "keys": "2.4:?focus~맡긴다,2.5:pad_a,2.9:?bout=talk,3.4:pad_b,3.7:?bout=end,3.8:?dlg=true,8.5:?dlg=false,8.6:?bout=-"},
	"mouse_bout": {"sec": 9.0, "args": ["--jump", "map", "--seed", "3", "--map-dlg", "guest", "--join", "lujia", "--how", "free"], "keys": "2.2:?dlg=true,2.4:tap돌아간다,2.8:?dlg=false"},
	# 싸움이 끝난 화면: 칼을 쓰던 손이 첫 단추를 눌러 버리지 않고, 조금 뒤에는 단추가 잡힌다
	"pad_end": {"sec": 3.0, "args": ["--jump", "results", "--campaign", "field", "--lose"], "keys": "0.2:pad_a,0.4:pad_a,0.6:pad_a,0.7:?focus=-,1.6:?focus~작전 회의부터,1.8:pad_right,2.1:?focus~물러난다"},
}
const PAD := {"pad_a": 0, "pad_b": 1, "pad_x": 2, "pad_y": 3, "pad_back": 4, "pad_start": 6, "pad_l3": 7, "pad_r3": 8, "pad_lb": 9, "pad_rb": 10, "pad_up": 11, "pad_down": 12, "pad_left": 13, "pad_right": 14}
const KEYS := {"down": KEY_DOWN, "up": KEY_UP, "left": KEY_LEFT, "right": KEY_RIGHT, "ok": KEY_ENTER, "esc": KEY_ESCAPE, "space": KEY_SPACE, "tab": KEY_TAB, "z": KEY_Z, "x": KEY_X, "c": KEY_C, "m": KEY_M, "d": KEY_D,
	"f": KEY_F, "e": KEY_E, "q": KEY_Q, "j": KEY_J, "k": KEY_K, "shift": KEY_SHIFT, "1": KEY_1, "2": KEY_2, "4": KEY_4}

var n := 0
var t := 0.0
var sec := 20.0
var m = null
var keys: Array = []
var last := ""
var bad := 0
var route := ""
var seek := ""                     # 이 글의 단추가 잡힐 때까지 아래로


func _arg(k: String, d := "") -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _process(delta: float) -> bool:
	n += 1
	if n == 4:
		route = _arg("--route")
		var line := _arg("--keys")
		sec = float(_arg("--sec", "20"))
		if route != "":
			if not ROUTES.has(route):
				print("그런 길이 없다: ", route, " — ", ROUTES.keys())
				quit(1)
				return true
			if ROUTES[route].has("tour"):
				line = _tour(ROUTES[route].tour)
			else:
				line = ROUTES[route].keys
				sec = ROUTES[route].sec
			root.get_node("Game").args.append_array(PackedStringArray(ROUTES[route].get("args", [])))
		for s in line.split(",", false):
			var i := s.find(":")
			keys.append([float(s.left(i)), s.substr(i + 1)])
		m = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
		root.add_child(m)
	if m == null:
		return false
	t += delta
	while not keys.is_empty() and t >= float(keys[0][0]):
		var k: String = keys.pop_front()[1]
		if k.begins_with("?"):
			_check(k.substr(1))
		elif k.begins_with(">"):
			seek = k.substr(1)
		else:
			if route == "":
				print("[%.1f] 누름 %s" % [t, k])
			_press(k)
	if seek != "" and n % 5 == 0:
		if _focus() == seek:
			seek = ""
		else:
			_press("pad_down")
	if route == "":
		var s := str(_state())
		if s != last:
			last = s
			print("[%.1f] %s" % [t, s])
	if t > sec:
		if route != "":
			print("단추 길 %s: %s" % [route, "맞음" if bad == 0 else "어긋남 %d" % bad])
		else:
			print("끝")
		sec = INF
		root.get_node("Game").call_deferred("quit", 1 if bad > 0 else 0)
	return false


## 열전의 싸움들을 돌아보는 길을 짓는다
func _tour(tales: Array) -> String:
	var q: Array = []
	var at := [0.8]                # 이름 없는 함수는 숫자를 베껴 가므로 배열에 담는다
	var put := func(k: String, wait := 0.3) -> void:
		q.append("%.2f:%s" % [at[0], k])
		at[0] += wait
	for i in tales.size():
		var id: String = tales[i]
		var hero := {"": 0, "weishui": 0, "julu": 1, "pengcheng": 2, "gaixia": 3}[id] as int
		put.call("?mode=title", 0.1)
		put.call("pad_down", 0.4)
		put.call("?focus~열전", 0.1)
		put.call("pad_a", 0.9)
		put.call("?mode=select", 0.1)
		for k in 3:                 # 지난번에 고른 영웅에게 가 있으므로 처음으로 돌아간다
			put.call("pad_left", 0.15)
		for k in hero:
			put.call("pad_right", 0.25)
		put.call("pad_a", 0.7)
		if hero == 0:
			if id == "weishui":
				put.call("pad_down", 0.3)
			put.call("pad_a", 0.9)
		for again in 2:
			put.call("?story=" + id, 0.0)
			put.call("?phase=intro", 0.6)
			for k in 7:
				put.call("pad_a", 0.45)
			put.call("?phase=hold", 0.1)
			for k in ["pad_x", "pad_x", "pad_y", "pad_a", "pad_b", "pad_x"]:
				put.call(k, 0.25)
			put.call("pad_start", 0.4)
			put.call("?paused=true", 0.1)
			put.call(">" + ["처음부터 다시", "처음 화면으로"][again], 2.2)       # 줄 수는 배운 조작이 있느냐에 따라 다르다
			put.call("?focus=" + ["처음부터 다시", "처음 화면으로"][again], 0.1)
			put.call("pad_a", 1.2)
	put.call("?mode=title", 0.1)
	sec = at[0] + 0.3
	return ",".join(q)


## 마우스로 누를 자리
func _spot(k: String) -> Vector2:
	if k.begins_with("click"):
		var p := k.trim_prefix("click").split("x")
		return Vector2(float(p[0]), float(p[1]))
	if k.begins_with("tap"):
		for b in root.find_children("*", "Button", true, false):
			if b.is_visible_in_tree() and (String(b.text) + " ".join(PackedStringArray(b.find_children("*", "Label", true, false).map(func(l): return l.text)))).contains(k.trim_prefix("tap")):
				return b.get_global_rect().get_center()
		bad += 1
		print("[%.1f] 단추를 못 찾음 — %s" % [t, k.trim_prefix("tap")])
		return Vector2(-10, -10)
	if k.begins_with("mini"):                 # 작은 지도의 자리(0~1), 또는 그 위의 두 단추
		var v = m.map_ui.view
		var r: Rect2 = v._mini_rect()
		var at: Vector2 = v._mini_wide_btn().get_center() if k == "miniwide" else v._mini_home_btn().get_center()
		if not k in ["miniwide", "minihome"]:
			var q := k.trim_prefix("mini").split("x")
			at = r.position + Vector2(float(q[0]), float(q[1])) * r.size
		return v.get_global_transform() * at
	var war = m.current.war
	if k.begins_with("our"):
		return war.view.to_screen(war.army.alive_units(0)[int(k.substr(3))].pos, 1.0)
	for u in war.army.alive_units(1):
		if not war.wits.on_unit(m.current.allies[war.view.wit_k], war.view.wit_id, u).has("no"):
			return war.view.to_screen(u.pos, 1.0)
	bad += 1
	print("[%.1f] 이 꾀가 통하는 적 부대가 없음 — %s" % [t, war.view.wit_id])
	return Vector2(-10, -10)


## 지금 어디에 있는가
func _state() -> Dictionary:
	var d := {"mode": str(m.get("mode")), "focus": _focus(), "paused": paused}
	var mu = m.get("map_ui")
	if mu != null and is_instance_valid(mu):
		d["land"] = mu.sel
		d["lord"] = mu.w.player
		d["dlg"] = mu._dlg != null
		d["pick"] = mu.pick_mode
		d["look"] = roundi(mu.view.goal_t.x)
		d["wide"] = mu.view.wide_k() > 0.5
		var st = mu.gv.con._stage
		d["bout"] = st.step if st != null and is_instance_valid(st) else "-"
		d["way"] = st.mt.way if st != null and is_instance_valid(st) else "-"
		if st != null and is_instance_valid(st) and st.get("tk") != null:          # 말로 겨루는 창: 몇 마디 했고 마지막에 무엇으로 답했나
			d["said"] = st.tk.log.size()
			d["way"] = st._last if d.said > 0 else "-"
	var bt = m.get("current")
	if bt != null and is_instance_valid(bt) and "phase" in bt:
		d["phase"] = bt.phase
		d["story"] = bt.story.id if bt.story != null else ""
		if bt.war != null:
			d["view"] = bt.war.view.on
			d["unit"] = bt.war.view.sel.name if bt.war.view.sel != null else "-"
			d["form"] = bt.war.form
			d["wit"] = bt.war.view.wit_id if bt.war.view.wit_k >= 0 else "-"
			d["wits"] = int(bt.war.stats.get("wits", 0))
			d["orders"] = bt.war.army.alive_units(0).map(func(u): return u.order)
			var du = bt.duel
			d["duel"] = "-" if du == null or not du.on and du.ask.is_empty() else (du.step if du.on else "ask")
			d["dir"] = int(du.bout.us.dir) if du != null and du.bout != null else -1
			d["sly"] = du != null and (du.wish != "" or String(du.mv.get("name", "")) in ["bow", "horse", "taunt", "lure"])
			d["act"] = String(bt.hero.act.get("name", "-")) if bt.hero.state == "action" else "-"
			d["guard"] = bt.hero.state == "guard"
			if bt.war.siege != null:
				var sg = bt.war.siege
				d["way"] = sg.way
				d["mine"] = sg.mine
				d["sally"] = sg._sally > 0.0
				d["burn"] = sg.burn_cd > 0.0
				d["boil"] = sg.boil_cd > 0.0
	return d


func _focus() -> String:
	var f := root.gui_get_focus_owner()
	if f == null:
		return "-"
	var s := str(f.get("text")).replace("\n", " ") if f.get("text") != null else ""
	for c in f.find_children("*", "Label", true, false):
		s += " " + String(c.text)
	return s.strip_edges().left(80)


func _check(q: String) -> void:
	var st := _state()
	var op := "="
	for o in ["!", "~", "="]:
		if q.contains(o):
			op = o
			break
	var i := q.find(op)
	var have := str(st.get(q.left(i), "없음"))
	var want := q.substr(i + 1)
	var ok := have == want if op == "=" else (have.contains(want) if op == "~" else have != want)
	if not ok:
		bad += 1
	if route == "" or not ok:
		print("[%.1f] %s — %s (지금 %s)" % [t, "맞음" if ok else "어긋남", q, str(st)])


func _press(k: String) -> void:
	if k.begins_with("pad_"):
		for on in [true, false]:
			var e := InputEventJoypadButton.new()
			e.button_index = PAD[k]
			e.pressed = on
			Input.parse_input_event(e)
	elif k == "to_title":            # 단추가 아니라 화면을 바로 처음 화면으로(지도 메뉴를 거치지 않고)
		m.show_title()
	elif k.begins_with("ax"):
		var q := k.trim_prefix("ax").split("=")
		var a := InputEventJoypadMotion.new()
		a.axis = int(q[0])
		a.axis_value = float(q[1])
		Input.parse_input_event(a)
	elif k.begins_with("+") or (k.begins_with("-") and k.length() > 1):          # 누르고 있기 · 떼기
		var h := InputEventKey.new()
		h.keycode = KEYS[k.substr(1)]
		h.physical_keycode = h.keycode
		h.pressed = k.begins_with("+")
		Input.parse_input_event(h)
	elif k.begins_with("click") or k.begins_with("mini") or k.begins_with("tap") or k.begins_with("foe") or k.begins_with("our"):
		var at := _spot(k)
		if not k.begins_with("click"):
			at = root.get_final_transform() * at          # 화면 안의 자리 → 창의 자리
		var mo := InputEventMouseMotion.new()
		mo.position = at
		mo.global_position = at
		Input.parse_input_event(mo)
		for on in [true, false]:
			var b := InputEventMouseButton.new()
			b.button_index = 1
			b.pressed = on
			b.position = at
			b.global_position = at
			Input.parse_input_event(b)
	else:
		for on in [true, false]:
			var e2 := InputEventKey.new()
			e2.keycode = KEYS[k]
			e2.physical_keycode = KEYS[k]
			e2.pressed = on
			Input.parse_input_event(e2)
