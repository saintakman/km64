extends MeshInstance3D
## Hatta trenin çevresinde yağan kar: tek ağ, tek çizim (shaders/kar.gdshader). Hareketini tren sahnesi verir.

const COUNT := 1500


func _ready() -> void:
	mesh = DKStationKit.flakes(COUNT)
