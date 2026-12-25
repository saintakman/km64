extends SceneTree
## birlestir.py çıktısını oyunun yükleyeceği .res dosyasına çevirir:
##   godot --headless --script tools/yolcular/godot_al.gd -- <birlestir çıktısı>
## Dokular (.png) assets/yolcular/ içine ayrıca kopyalanır.


var _blob: PackedByteArray
var _cursor := 0


func _initialize() -> void:
	var source: String = OS.get_cmdline_user_args()[0]
	for file in DirAccess.get_files_at(source):
		if file.get_extension() == "bin":
			_convert(source, file.get_basename())
	quit()


func _convert(source: String, model: String) -> void:
	var about: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("%s/%s.json" % [source, model]))
	_blob = FileAccess.get_file_as_bytes("%s/%s.bin" % [source, model])
	var out := DKFigureModel.new()
	out.height = about["scale"]
	out.skin = Skin.new()
	for joint in about["joints"]:
		var at := Vector3(joint[0], joint[1], joint[2])
		out.joints.append(at)
		out.skin.add_bind(out.skin.get_bind_count(), Transform3D(Basis.IDENTITY, -at))
	_cursor = 0
	for level in about["levels"]:
		var n := int(level["vertices"])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _vectors(_take(n * 12).to_float32_array())
		arrays[Mesh.ARRAY_NORMAL] = _vectors(_take(n * 12).to_float32_array())
		var flat: PackedFloat32Array = _take(n * 8).to_float32_array()
		var uvs := PackedVector2Array()
		for i in n:
			uvs.append(Vector2(flat[i * 2], flat[i * 2 + 1]))
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_BONES] = _take(n * 16).to_int32_array()
		arrays[Mesh.ARRAY_WEIGHTS] = _take(n * 16).to_float32_array()
		var count := int(level["indices"])
		arrays[Mesh.ARRAY_INDEX] = _take(count * 4).to_int32_array()
		var tool := SurfaceTool.new()
		tool.create_from_arrays(arrays)
		tool.generate_tangents()
		out.levels.append(tool.commit())
	print(model, " ", ResourceSaver.save(out, "res://assets/yolcular/%s.res" % model, ResourceSaver.FLAG_COMPRESS))


func _vectors(flat: PackedFloat32Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in flat.size() / 3:
		out.append(Vector3(flat[i * 3], flat[i * 3 + 1], flat[i * 3 + 2]))
	return out


func _take(bytes: int) -> PackedByteArray:
	_cursor += bytes
	return _blob.slice(_cursor - bytes, _cursor)
