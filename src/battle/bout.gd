extends RefCounted
## 일기토의 셈만(그림도 단추도 없다): 무력이 이길 몫을 정하고, 합마다 기세 저울(gauge −1 … +1)이 오간다.
## 방향은 숨을 쓰고 고르는 일이라 조금 거들고(몰아치면 숨이 차고 막으면 숨을 고른다 — 숨찬 이를 몰아쳐라),
## 꾀가 들어맞으면 상대의 무력을 깎아 판을 바꾼다. 설계 design.md 0-13절 「가」.
## 몸짓과 화면은 duel.gd, 말 탄 사람은 saddle.gd. 이 셈이 표(duel_odds)대로인지는 tests/duel_check.gd가 잰다.

const Calc = preload("res://src/strategy/battle_calc.gd")

const ATTACK := 0
const GUARD := 1
const TRICK := 2
const WORD := ["공격", "방어", "꾀"]
const GLYPH := ["攻", "守", "謀"]
const STEP := 0.20                     # 한 합에 저울이 움직이는 폭: 다섯 합쯤 앞서면 이긴다
const STAKE := [1.18, 0.80, 1.0]       # 방향마다 한 합에 걸린 크기: 공격은 크게 오가 빨리 끝나고, 방어는 작게 오간다
const EDGE := 1.6                      # 숨이 기울이는 만큼: 기운찬 공격 +0.8 … 숨찬 공격 −0.4, 방어는 0
const SPEND := 0.17                    # 한 합 몰아치면 쓰는 숨
const REST := 0.15                     # 한 합 막으면 고르는 숨
const WINDED := 0.42                   # 이 아래면 숨이 찼다
const LONG := 14                       # 이 합을 넘기면 둘 다 지쳐 한 합 한 합이 커진다
const RAGE := 6                        # 욕에 넘어가면 이만큼의 합을 앞뒤 없이 몰아친다
## 상대의 성격: 숨이 lo까지 줄도록 몰아치고, hi까지 고르면 다시 몰아친다 · plot 두어 합마다 꾀를 떠올리는 몫
const MIND := {"fierce": {"lo": 0.06, "hi": 0.44, "plot": 0.035}, "spear": {"lo": 0.30, "hi": 0.74, "plot": 0.055}, "guard": {"lo": 0.62, "hi": 0.98, "plot": 0.07}}
## 꾀: 들어맞을 바탕 몫, 지략과 무력의 차이가 보태는 몫, 깎이는 무력, 저울이 움직이는 만큼(들어맞으면 push · 들키면 miss)
const TRICKS := {
	"bow": {"name": "달아나다 돌아서서 쏘기", "glyph": "弓", "base": 0.44, "wit": 0.005, "arm": 0.003, "hurt": 14.0, "push": 0.22, "miss": 0.16},
	"horse": {"name": "말을 노리기", "glyph": "馬", "base": 0.48, "wit": 0.002, "arm": 0.008, "hurt": 8.0, "push": 0.18, "miss": 0.12},
	"taunt": {"name": "욕으로 성나게 하기", "glyph": "怒", "base": 0.40, "wit": 0.004, "arm": 0.0, "hurt": 0.0, "push": 0.06, "miss": 0.05},
	"lure": {"name": "물러나 매복으로 끌기", "glyph": "伏", "base": 0.42, "wit": 0.006, "arm": 0.0, "hurt": 11.0, "push": 0.24, "miss": 0.20},
}
const HOT := {"fierce": 0.28, "spear": 0.06, "guard": -0.16}      # 욕에 넘어가는 성격

var us := {}
var them := {}
var gauge := 0.0
var n := 0                             # 합
var over := 0                          # 1 이김 · −1 짐
var hard := 1                          # 난이도: 상대가 숨찬 우리를 알아보고 몰아치는 눈치
var reads := 0                         # 숨찬 적을 몰아치거나, 숨찬 적의 칼을 되받아 이긴 합
var rng := RandomNumberGenerator.new()
var tilt := 0.0                        # 두 사람의 꾀까지 든 어림(forecast)이 힘만으로 본 몫과 다른 만큼: 화면에 보이는 이길 몫에만
var _all := 1                          # 처음에 두 사람이 지녔던 꾀의 수


## 겨루는 한 사람. tired = 상처와 지침으로 깎인 무력 · can = 쓸 줄 아는 꾀
static func side(id: String, name: String, might: float, wit: float, temper: String, tired: float, can: Array) -> Dictionary:
	return {"id": id, "name": name, "base": might, "might": might - tired, "wit": wit, "temper": temper if MIND.has(temper) else "spear", "dir": ATTACK,
		"breath": 1.0, "can": can.duplicate(), "left": 1, "rage": 0, "plot": "", "hurts": []}


func _init(a: Dictionary, b: Dictionary, level := 1, dice := -1) -> void:
	us = a
	them = b
	hard = level
	rng.seed = dice if dice >= 0 else randi()
	us.left = 2                        # 사람은 한 판에 두 번
	them.left = 2 if float(them.wit) >= 80.0 else 1
	_mind()


## 이 방향으로 이만한 숨이면 얼마나 유리한가. 성나 몰아치는 이는 빈틈투성이다
static func poise(a: Dictionary) -> float:
	if a.dir != ATTACK:
		return 0.0
	return maxf(-0.4, EDGE * (float(a.breath) - 0.5)) - (0.5 if a.rage > 0 else 0.0)


func edge() -> float:
	return poise(us) - poise(them)


static func winded(a: Dictionary) -> bool:
	return float(a.breath) < WINDED


## 한 합의 숨: 몰아치면 쓰고 막으면 고른다
static func _breathe(a: Dictionary) -> void:
	a.breath = clampf(float(a.breath) + (-SPEND if a.dir == ATTACK else REST), 0.0, 1.0)


## 무력만으로 본 기울기(이길 몫의 로그). 저울이 어떤 폭으로 오가든 온 판의 이길 몫이 표와 같아진다
func _base() -> float:
	var w := Calc.duel_odds(us.base, them.base, float(us.base) - float(us.might), float(them.base) - float(them.might))
	return log(w / (1.0 - w))


static func _reach(l: float, g: float) -> float:
	if absf(l) < 0.001:
		return clampf((1.0 + g) * 0.5, 0.0, 1.0)
	return clampf((exp(l) - exp(-l * g)) / (exp(l) - exp(-l)), 0.0, 1.0)


## 지금 저울에서 끝내 이길 몫(남은 꾀만큼은 어림)
func chance() -> float:
	return _reach(_base() + tilt * float(int(us.left) + int(them.left)) / _all, gauge)


## 겨루기 전에 셈해 둔 이길 몫에 맞춘다: 고르는 창에서 본 수가 겨루는 첫머리에도 그대로 보이게
func lean(p: float) -> void:
	p = clampf(p, 0.01, 0.99)
	tilt = log(p / (1.0 - p)) - _base()
	_all = maxi(1, int(us.left) + int(them.left))


## 남은 판을 그림 없이 끝까지 겨룬다(넘기기와 이길 몫의 어림). 우리 쪽은 화면이 권하는 대로 반쯤 따르는 사람처럼
func play_out() -> bool:
	while over == 0 and n < 400:
		if rng.randf() < 0.5:
			if us.dir == ATTACK and float(us.breath) < 0.30:
				us.dir = GUARD
			elif us.dir == GUARD and (float(us.breath) > 0.75 or winded(them) and float(us.breath) > 0.45):
				us.dir = ATTACK
		if them.plot != "":
			play(them.plot, false)
		elif us.left > 0 and n >= 2 and rng.randf() < 0.22:
			var c := best(us, them)
			if not c.is_empty():
				play(c.id, true)
		strike()
	return over > 0


## q째 판을 속으로 겨루어 본다(같은 두 사람 · 같은 q면 늘 같은 끝)
static func rehearse(a: Dictionary, b: Dictionary, level: int, q: int) -> bool:
	var bt = new(a.duplicate(true), b.duplicate(true), level, q * 7919 + 13)
	return bt.play_out()


## 한 합. 돌려줌: 이겼나 · 걸린 크기 · 방향의 유리함(+ 우리 · − 적) · 두 사람의 방향 · 판이 끝났나
func strike() -> Dictionary:
	n += 1
	var e := edge()
	var l := _base() + e
	var s: float = STEP * STAKE[us.dir] * STAKE[them.dir] * (1.0 + 0.10 * maxf(0.0, n - LONG)) * minf(1.0, 0.55 + 0.15 * n)          # 첫 두 합은 서로 떠보는 칼
	var up := minf(s, 1.0 - gauge)
	var dn := minf(s, 1.0 + gauge)
	var p := dn / (up + dn) if absf(l) < 0.001 else (exp(l * dn) - 1.0) / (exp(l * dn) - exp(-l * up))
	var won := rng.randf() < p
	push(up if won else -dn)
	if won and e > 0.34:
		reads += 1
	var out := {"won": won, "size": s, "edge": e, "dirs": [us.dir, them.dir], "end": over != 0}
	_breathe(us)
	_breathe(them)
	if over == 0:
		us.rage = maxi(0, int(us.rage) - 1)
		_mind()
	return out


func push(v: float) -> void:
	gauge = clampf(gauge + v, -1.0, 1.0)
	over = 1 if gauge > 0.999 else (-1 if gauge < -0.999 else 0)


## 상대의 마음: 숨을 보고 몰아치거나 막는다. 꾀를 떠올리면 plot에 적어 두고 다음 틈에 부린다(그 사이 화면에 謀가 보인다)
func _mind() -> void:
	if them.rage > 0:
		them.rage = int(them.rage) - 1
		them.dir = ATTACK
		return
	if them.plot != "":
		return
	var m: Dictionary = MIND[them.temper]
	var sharp: float = clampf((float(them.wit) - 30.0) / 100.0, 0.05, 0.55) * [0.4, 1.0, 1.4][hard]          # 눈치
	if them.dir == ATTACK and float(them.breath) <= float(m.lo):
		them.dir = GUARD
	elif them.dir != ATTACK and float(them.breath) >= float(m.hi):
		them.dir = ATTACK
	elif them.dir == GUARD and winded(us) and float(them.breath) > 0.5 and rng.randf() < sharp:
		them.dir = ATTACK                  # 숨찬 우리를 알아보고 몰아친다
	if n >= 2 and them.left > 0 and not them.can.is_empty():
		var want: float = m.plot * clampf(float(them.wit) / 60.0, 0.5, 1.6) * [0.7, 1.0, 1.25][hard] * (2.0 if gauge > 0.35 else 1.0)
		if rng.randf() < want:
			var c := best(them, us)
			if not c.is_empty():
				them.plot = c.id
				them.dir = TRICK


# ---------- 꾀 ----------
## a가 b에게 부리는 꾀가 들어맞을 몫
func odds(id: String, a: Dictionary, b: Dictionary) -> float:
	var k: Dictionary = TRICKS[id]
	var o: float = k.base + k.wit * (float(a.wit) - float(b.wit)) + k.arm * (float(a.might) - float(b.might))
	if id == "taunt":
		o += HOT[b.temper]
	if id == "bow":
		o += float(a.get("aim", 0.0))          # 활을 돕는 보물
	if b.dir == GUARD:
		o += 0.10                      # 지키기만 하면 꾀를 부릴 틈을 준다
	elif b.dir == ATTACK and b.rage <= 0:
		o -= 0.12                      # 바짝 몰아치면 틈이 없다
	if winded(b):
		o += 0.08
	if id == "bow" and b.id == "xiangyu":
		o *= 0.45                      # 누번의 활 잘 쏘는 이도 항우가 눈을 부릅뜨고 꾸짖자 손을 떨었다(『사기』 항우본기)
	return clampf(o, 0.08, 0.80)


## 상처가 깎는 무력. 아흔이 넘는 사람은 덜 휘청인다
static func hurt(id: String, b: Dictionary) -> float:
	return roundf(float(TRICKS[id].hurt) * (0.7 if float(b.base) >= 90.0 else 1.0))


## 이 꾀를 부렸을 때 끝내 이길 몫이 얼마나 느나(고를 때의 잣대)
func gain(id: String, a: Dictionary, b: Dictionary) -> float:
	var mine := a == us
	var g := gauge if mine else -gauge
	var o := odds(id, a, b)
	var la := float(a.base) - float(a.might)
	var lb := float(b.base) - float(b.might)
	var w0 := Calc.duel_odds(a.base, b.base, la, lb)
	var w1 := Calc.duel_odds(a.base, b.base, la, lb + hurt(id, b))
	var l0 := log(w0 / (1.0 - w0))
	var l1 := log(w1 / (1.0 - w1)) + (0.55 if id == "taunt" else 0.0)
	return o * _reach(l1, minf(1.0, g + float(TRICKS[id].push))) + (1.0 - o) * _reach(l0, maxf(-1.0, g - float(TRICKS[id].miss))) - _reach(l0, g)


## 지금 가장 나은 꾀 {id, name, glyph, odds}. 없으면 빈 것
## 얻는 것이 엇비슷하면 더 잘 들어맞을 꾀를 고른다(열에 하나도 안 맞을 꾀를 권하지 않게)
func best(a: Dictionary, b: Dictionary) -> Dictionary:
	var top := ""
	var v := -9.0
	for id in a.can:
		if id == "taunt" and b.rage > 0:
			continue
		var g := gain(id, a, b) + 0.15 * odds(id, a, b)
		if g > v:
			v = g
			top = id
	if top == "":
		return {}
	return {"id": top, "name": TRICKS[top].name, "glyph": TRICKS[top].glyph, "odds": odds(top, a, b)}


## 꾀를 부린다. 돌려줌: {ok, id, mine, lost 깎인 무력}
func play(id: String, mine: bool) -> Dictionary:
	var a: Dictionary = us if mine else them
	var b: Dictionary = them if mine else us
	var ok := rng.randf() < odds(id, a, b)
	a.left = maxi(0, int(a.left) - 1)
	a.can.erase(id)
	a.plot = ""
	var lost := 0.0
	var k: Dictionary = TRICKS[id]
	# 꾀만으로 판이 끝나지는 않는다(끝은 늘 칼로)
	if ok:
		lost = hurt(id, b)
		b.might = float(b.might) - lost
		if lost > 0.0:
			b.hurts.append(id)
		if id == "taunt":
			b.rage = RAGE
			b.dir = ATTACK
			b.plot = ""
	push(clampf((float(k.push) if ok else -float(k.miss)) * (1.0 if mine else -1.0), -0.94 - gauge, 0.94 - gauge))
	if not mine:
		them.dir = ATTACK if float(them.breath) > 0.4 else GUARD
	return {"ok": ok, "id": id, "mine": mine, "lost": lost}
