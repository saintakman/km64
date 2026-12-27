class_name DKInteractable
extends StaticBody3D
## Oyuncunun bakıp kullanabildiği nesne. steps: tık ve tekerlek yukarı +1, sağ tık ve tekerlek aşağı -1.

signal used(steps: int)

const TALK_LAYER := 2         ## bakınca bulunur ama oyuncunun yolunu kesmez
const TALK_WAIT := 1.0        ## konuşmada bir sonraki satır için beklenen süre

## Bakınca ekranda görünecek metni döndürür.
var prompt := Callable()
var wait := 0.0               ## iki kullanım arasında geçmesi gereken en az saniye

var _free_at := 0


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


## Oyuncunun tıkı. Art arda basınca bekleme süresi dolmadan ikinci kez çalışmaz.
func use(steps: int) -> void:
	var now := Time.get_ticks_msec()
	if now < _free_at:
		return
	_free_at = now + int(wait * 1000.0)
	used.emit(steps)
