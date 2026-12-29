extends SceneTree
## 성을 두고 싸우는 땅에서 어디서 어디로든 걸어서 닿는가: bulwark.gd의 way(어디를 보고 걸을지)와 walk(막히는 곳)를 함께 돌려 본다.
## 막히면 장수 둘이 계단을 사이에 두고 마주 서서 싸움이 끝나지 않는다(12/29에 자동 빌드에서 한 번 일어남).
##   godot --headless --path . --script tests/walk_check.gd      막힌 길이 없으면 종료 코드 0(약 10초)
const B = preload("res://src/battle/bulwark.gd")
const SPOTS := [Vector2(0, -60), Vector2(-24, -70), Vector2(30, -70), Vector2(12, -74), Vector2(-24, -88), Vector2(24, -88), Vector2(-40, -87), Vector2(40, -87),
	Vector2(0, -97), Vector2(-18, -97), Vector2(-24.5, -97), Vector2(18, -97), Vector2(24.5, -97), Vector2(-32, -108), Vector2(32, -108), Vector2(0, -109),
	Vector2(-18, -108), Vector2(25, -105), Vector2(-28, -96), Vector2(28, -96), Vector2(-17.5, -101), Vector2(17.5, -102.5)]


func _init() -> void:
	var bad := 0
	var all := 0
	for held in [1, 0]:
		for open in [true, false]:
			B.lay(true, held)
			B.open_gate(open)
			B.dock(0, true)
			B.dock(1, true)
			for pad in [0.9, 0.45]:          # 장수 · 병사의 굵기
				for a in SPOTS:
					for b in SPOTS:
						var za := B.zone(a)
						var zb := B.zone(b)
						# 문이 닫혔으면 바깥 ↔ 마당은 갈 수 없고, 성을 지키는 장수는 사다리로 내려가지 않는다
						if a == b or not open and (za == 0) != (zb == 0) and (held == 0 or za == 2 or zb == 2):
							continue
						all += 1
						var p: Vector2 = B.walk(a, a, pad)
						var g: Vector2 = B.walk(b, b, pad)
						var n := 0
						while p.distance_to(g) > 1.3 and n < 4000:
							var d := B.way(p, g, pad > 0.7) - p
							if d.length() < 0.02:
								break
							p = B.walk(p + d.normalized() * 0.12, p, pad)
							n += 1
						if p.distance_to(g) > 1.3:
							bad += 1
							if bad <= 12:
								print("막힘 — %s · 문 %s · 굵기 %.2f: %s에서 %s로 가다 %s에서" % ["우리 성" if held == 0 else "적의 성", "열림" if open else "닫힘", pad, a, b, p.snapped(Vector2(0.1, 0.1))])
	print("[성 걷기] 길 %d · 막힘 %d" % [all, bad])
	quit(1 if bad > 0 else 0)
