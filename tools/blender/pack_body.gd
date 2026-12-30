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
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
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
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	print("묶음 ", error_string(ResourceSaver.save(m, a[1], ResourceSaver.FLAG_COMPRESS)))
	quit()
