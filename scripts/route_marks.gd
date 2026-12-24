class_name DKRouteMarks
extends RefCounted
## Oyuncunun haritaya koyduğu işaretler. Harita menüsü ve duvardaki harita aynı listeyi çizer.

signal changed

const KINDS := ["cross", "circle", "question", "alert"]
const PICK_RADIUS := 12.0      ## harita pikseli
const LIMIT := 40

var items: Array = []          ## {"kind": String, "at": Vector2} harita pikseli


func add(kind: String, at: Vector2) -> bool:
	if items.size() >= LIMIT:
		return false
	items.append({"kind": kind, "at": at})
	changed.emit()
	return true


## Noktaya en yakın işareti siler.
func remove_at(at: Vector2) -> bool:
	var best := -1
	var best_distance := PICK_RADIUS
	for i in items.size():
		var distance: float = at.distance_to(items[i]["at"])
		if distance <= best_distance:
			best = i
			best_distance = distance
	if best < 0:
		return false
	items.remove_at(best)
	changed.emit()
	return true
