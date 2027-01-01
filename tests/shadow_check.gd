extends Node
## 그림자극의 손 살피기(12/29 운영자: "사람의 손이 보였다 안보였다 해"): 서장 둘과 끝맺음 둘을 처음부터 끝까지 빨리 돌리며
## 사람마다 두 손바닥이 늘 소매 끝 바깥에 있는지 잰다. 막 사이의 극(between.gd)은 이 네 편의 장면을 빌려 쓴다.
## godot --headless --path . res://tests/shadow_check.tscn [-- --list]

const SHOWS := {"hanzhong": "res://src/story/prologue.gd", "xingyang": "res://src/story/xingyang.gd", "xingyang_end": "res://src/story/bigwind.gd",
	"hanzhong_end": "res://src/story/tiptoe.gd", "altar": "", "yield": "", "decoy": ""}          # 빈 것은 between.gd의 극
const OUT := 0.03          # 손바닥이 소매 끝에서 적어도 이만큼 나와 있어야 한다(m)


func _ready() -> void:
	await get_tree().process_frame
	var bad := {}
	var seen := 0
	var people := {}
	for id in SHOWS:
		var s: Node = (load(SHOWS[id]) as GDScript).new() if SHOWS[id] != "" else load("res://src/story/between.gd").new(id)
		add_child(s)
		await get_tree().process_frame
		for b in (s.beats as Array).size():
			s.call("_go", b)
			for i in 60:
				s.call("_process", 0.1)
				for m in s.men:
					var d = s.men[m]
					if not is_instance_valid(d) or not d.is_inside_tree():
						continue
					for side in ["r", "l"]:
						var key := "%s %s/%s/%s" % [id, s.scene_id, m, side]
						people[key] = true
						seen += 1
						if d.has_meta("sl"):
							continue          # 긴 소매로 춤추는 사람: 손은 늘 소매 속
						# 옛 관절에 소매를 달면 팔을 굽힐 때 손이 숨는다
						for jn in ["arm_", "elbow_"]:
							for c in (d.j[jn + side] as Node).get_children():
								if c is MeshInstance3D:
									bad[key] = "소매가 옛 관절에 달려 있다"
						var sk: Skeleton3D = d.skel
						var fore: Transform3D = sk.get_bone_global_pose(d._b["DEF-forearm." + side.to_upper()])
						fore.basis = fore.basis * (d._g0[d._b["DEF-forearm." + side.to_upper()]] as Basis).inverse()
						var palm: Vector3 = fore.affine_inverse() * (sk.global_transform.affine_inverse() * s.call("_hand", m, side))
						if d.has_meta("limb_elbow_" + side):
							for c in (d.get_meta("limb_elbow_" + side) as Node).get_children():
								if c is MeshInstance3D and c.mesh.get_aabb().position.y - OUT < palm.y:
									bad[key] = "손이 소매 속에 있다(%.2f m)" % (palm.y - c.mesh.get_aabb().position.y)
						if sk.get_bone_pose_scale(d._b["DEF-hand." + side.to_upper()]).x < 0.9:
							bad[key] = "손이 줄어들어 있다"
		s.queue_free()
		await get_tree().process_frame
	for k in bad:
		print("[그림자]   ! %s — %s" % [k, bad[k]])
	print("[그림자] 살핀 손 %d개(%d번) · 문제 %d" % [people.size(), seen, bad.size()])
	get_tree().quit(1 if not bad.is_empty() else 0)
