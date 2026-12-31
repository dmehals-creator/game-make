extends SceneTree
## bake_body.py가 낸 새 몸(json)을 게임이 바로 읽는 메시(.res)로 묶는다.
## 실행: godot --headless --path . --script tools/blender/pack_body.gd -- 폴더/hanxin_new.json res://assets/bodies/hanxin.res


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[0]))
	var n := (d["pat"] as Array).size()
	var v := PackedVector3Array()
	var nr := PackedVector3Array()
	var t := PackedFloat32Array()
	var c := PackedColorArray()
	var u := PackedVector2Array()
	var u2 := PackedVector2Array()
	var cu := PackedFloat32Array()
	for k in n:
		v.append(Vector3(d["v"][k * 3], d["v"][k * 3 + 1], d["v"][k * 3 + 2]))
		nr.append(Vector3(d["n"][k * 3], d["n"][k * 3 + 1], d["n"][k * 3 + 2]).normalized())
		t.append_array([d["t"][k * 3], d["t"][k * 3 + 1], d["t"][k * 3 + 2], 1.0])
		c.append(Color(d["c"][k * 4], d["c"][k * 4 + 1], d["c"][k * 4 + 2], d["c"][k * 4 + 3]))
		u.append(Vector2(d["uv"][k * 2], d["uv"][k * 2 + 1]))
		u2.append(Vector2(d["uv2"][k * 2], d["uv2"][k * 2 + 1]))
		cu.append_array([d["rest"][k * 3], d["rest"][k * 3 + 1], d["rest"][k * 3 + 2], d["pat"][k]])
	# 바깥 붓선(outline.gdshader)이 모난 모서리에서 끊기지 않게: 같은 자리에 겹친 정점의 법선을 모아 접선 틀의 값으로 적는다(뼈를 따라 돌게)
	var sum := {}
	for k in n:
		var at := (Vector3(cu[k * 4], cu[k * 4 + 1], cu[k * 4 + 2]) * 4000.0).round()
		sum[at] = (sum.get(at, Vector3.ZERO) as Vector3) + nr[k]
	var round_n := PackedByteArray()
	for k in n:
		var q: Vector3 = sum[(Vector3(cu[k * 4], cu[k * 4 + 1], cu[k * 4 + 2]) * 4000.0).round()]
		q = q.normalized() if q.length() > 0.3 else nr[k]
		var tv := Vector3(t[k * 4], t[k * 4 + 1], t[k * 4 + 2])
		tv = (tv - nr[k] * nr[k].dot(tv)).normalized()
		var w := Vector3(q.dot(tv), q.dot(nr[k].cross(tv)), q.dot(nr[k]))
		for v1 in [w.x, w.y, w.z, 0.0]:
			round_n.append(roundi(clampf(v1, -1.0, 1.0) * 127.0) & 0xFF)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_CUSTOM1] = round_n
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nr
	arr[Mesh.ARRAY_TANGENT] = t
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV] = u
	arr[Mesh.ARRAY_TEX_UV2] = u2
	arr[Mesh.ARRAY_CUSTOM0] = cu
	arr[Mesh.ARRAY_BONES] = PackedInt32Array(d["b"])
	arr[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array(d["w"])
	arr[Mesh.ARRAY_INDEX] = PackedInt32Array(d["i"])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGBA8_SNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	print("묶음 ", error_string(ResourceSaver.save(m, a[1], ResourceSaver.FLAG_COMPRESS)))
	quit()
