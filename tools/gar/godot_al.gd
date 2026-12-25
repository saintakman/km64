extends SceneTree
## dokular.py ve parcalar.py çıktısını oyunun yükleyeceği iki dosyaya çevirir:
## Doku dizisi ekran kartı ister, --headless ile boş kaydedilir:
##   godot --script tools/gar/godot_al.gd -- <doku klasörü> <parça klasörü>


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var images: Array[Image] = []
	for file in DirAccess.get_files_at(args[0]):
		var image := Image.load_from_file(args[0] + "/" + file)
		image.convert(Image.FORMAT_RGB8)
		image.generate_mipmaps()
		images.append(image)
	var layers := Texture2DArray.new()
	layers.create_from_images(images)
	print("dokular ", ResourceSaver.save(layers, "res://assets/gar/dokular.res", ResourceSaver.FLAG_COMPRESS))
	var about: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[1] + "/gar.json"))
	var blob := FileAccess.get_file_as_bytes(args[1] + "/gar.bin")
	var library := MeshLibrary.new()
	var cursor := 0
	for part in about:
		var count := int(about[part][0])
		var index_count := int(about[part][1])
		var rows := blob.slice(cursor, cursor + count * 48).to_float32_array()
		cursor += count * 48
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		var uvs := PackedVector2Array()
		var colors := PackedColorArray()
		for i in count:
			var r := i * 12
			points.append(Vector3(rows[r], rows[r + 1], rows[r + 2]))
			normals.append(Vector3(rows[r + 3], rows[r + 4], rows[r + 5]))
			uvs.append(Vector2(rows[r + 6], rows[r + 7]))
			colors.append(Color(rows[r + 8], rows[r + 9], rows[r + 10], rows[r + 11]))
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = blob.slice(cursor, cursor + index_count * 4).to_int32_array()
		cursor += index_count * 4
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var id := library.get_last_unused_item_id()
		library.create_item(id)
		library.set_item_name(id, part)
		library.set_item_mesh(id, mesh)
	print("parçalar ", ResourceSaver.save(library, "res://assets/gar/parcalar.res", ResourceSaver.FLAG_COMPRESS))
	quit()
