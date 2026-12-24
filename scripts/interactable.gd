class_name DKInteractable
extends StaticBody3D
## Oyuncunun bakıp kullanabildiği nesne. steps: tık ve tekerlek yukarı +1, sağ tık ve tekerlek aşağı -1.

signal used(steps: int)

const TALK_LAYER := 2         ## bakınca bulunur ama oyuncunun yolunu kesmez

## Bakınca ekranda görünecek metni döndürür.
var prompt := Callable()


static func create(parent: Node3D, at: Vector3, size: Vector3, prompt_text: Callable) -> DKInteractable:
	var item := DKInteractable.new()
	item.position = at
	item.prompt = prompt_text
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	item.add_child(collision)
	parent.add_child(item)
	return item
