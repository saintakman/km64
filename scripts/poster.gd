class_name DKPoster
extends RefCounted
## Duvardaki afişler ve çerçeveli tablolar. Resimler assets/posters içindedir, tools/afisler.py çizer.
##   DKPoster.hang(root, "tarife", Vector3(...), PI * 0.5, 0.36, katman)

const FOLDER := "res://assets/posters/"
const POSTERS := ["tarife", "kagit", "goz", "baraj", "komur", "rapor", "harita", "kuzey", "cay", "memur",
	"omuz", "fisilti", "sicak", "makas", "cocuk", "yildiz", "ekmek", "bavul", "telsiz", "kar", "ihbar", "maden", "birlik", "kapilar"]
const PAINTINGS := ["huslar", "gol", "viyaduk", "semaver", "baskan", "atlas"]

static var _materials := {}


static func size_of(id: String, width: float) -> Vector2:
	if id == "arma":
		return Vector2(width, width)
	var texture: Texture2D = load(FOLDER + id + ".png")
	var size := Vector2(width, width * texture.get_height() / texture.get_width())
	return size * (1.14 if PAINTINGS.has(id) else 1.0)      # çerçeveyle


## at: resmin ortası, duvarın yüzünde. yaw 0 iken +Z'ye bakar. width metre, boy resmin oranından çıkar.
static func hang(root: Node3D, id: String, at: Vector3, yaw: float, width: float, layers: int) -> Node3D:
	if id == "arma":
		return DKFlag.plaque(root, at + Basis(Vector3.UP, yaw) * Vector3(0, 0, 0.014), yaw, width, layers)
	var texture: Texture2D = load(FOLDER + id + ".png")
	var size := Vector2(width, width * texture.get_height() / texture.get_width())
	var holder := Node3D.new()
	holder.name = "Poster_" + id
	holder.position = at
	holder.rotation.y = yaw
	root.add_child(holder)
	var sheet := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	sheet.mesh = quad
	sheet.material_override = _material(id, texture)
	sheet.layers = layers
	sheet.visibility_range_end = 26.0 if layers == DKTrainCar.INSIDE else 80.0
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.position.z = 0.012
	holder.add_child(sheet)
	var box := DKGreybox.new(holder, layers)
	if PAINTINGS.has(id):
		var wood := DKGreybox.paint(Color(0.33, 0.22, 0.12))
		var edge := width * 0.07
		for side in [-1, 1]:
			box.box("frame", wood, Vector3(0, side * (size.y + edge) * 0.5, 0.012), Vector3(size.x + edge * 2.0, edge, 0.026), false)
			box.box("frame", wood, Vector3(side * (size.x + edge) * 0.5, 0, 0.012), Vector3(edge, size.y, 0.026), false)
	else:
		var pin := DKGreybox.paint(DKTrainCar.BRASS, 0.03, 0.01)
		for x in [-1, 1]:
			for y in [-1, 1]:
				box.box("pin", pin, Vector3(x * size.x * 0.46, y * size.y * 0.47, 0.014), Vector3.ONE * width * 0.03, false)
	box.finish()
	return holder


static func _material(id: String, texture: Texture2D) -> StandardMaterial3D:
	if not _materials.has(id):
		var material := StandardMaterial3D.new()
		material.albedo_texture = texture
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		material.emission_enabled = true
		material.emission_texture = texture
		material.emission_energy_multiplier = 0.1
		material.roughness = 1.0
		_materials[id] = material
	return _materials[id]
