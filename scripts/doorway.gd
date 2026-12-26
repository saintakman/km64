class_name DKDoorway
extends Node3D
## İçine girilip çıkılan kapı: duvardan bir metre çıkan rüzgârlık ve menteşeli kanadı. Gardan ayrılanlar burada gözden
## kaybolur, gelenler buradan çıkar. Yüzü +Z'ye bakar, eşiği y = 0'dadır.
##   door.take_in(figure)      figure kapıya yürür, girer, kapı kapanınca silinir

const WIDE := 1.5
const TALL := 2.35
const DEEP := 1.05
const LEAF := 0.96
const SWING := 1.65

var busy := 0                              ## kapıyı şu an kullananlar

var _hinge := Node3D.new()
var _open := 0.0


## sign: kapının üstündeki yazı, yoksa "". at duvarın yüzündeki eşik noktasıdır.
static func create(parent: Node3D, at: Transform3D, color: Color, title := "", layers := 1) -> DKDoorway:
	var door := DKDoorway.new()
	door.transform = at
	parent.add_child(door)
	door._build(color, title, layers)
	return door


func _build(color: Color, title: String, layers: int) -> void:
	var box := DKGreybox.new(self, layers)
	var frame := DKGreybox.paint(color.darkened(0.25))
	var panel := DKGreybox.paint(color)
	var side := (WIDE - LEAF) * 0.5
	for way in [-1, 1]:
		box.box("doorway", panel, Vector3(way * (WIDE * 0.5 - side * 0.5), TALL * 0.5, DEEP * 0.5), Vector3(side, TALL, DEEP))
		box.box("doorway", frame, Vector3(way * (LEAF * 0.5 + 0.04), 1.08, DEEP + 0.02), Vector3(0.08, 2.16, 0.05), false)
	box.box("doorway", panel, Vector3(0, TALL - 0.09, DEEP * 0.5), Vector3(LEAF, 0.18, DEEP), false)
	box.box("doorway", frame, Vector3(0, TALL + 0.04, DEEP * 0.5 + 0.02), Vector3(WIDE + 0.1, 0.08, DEEP + 0.1), false)
	box.box("doordark", DKGreybox.glow(Color(0.02, 0.02, 0.025)), Vector3(0, 1.08, 0.03), Vector3(LEAF, 2.16, 0.03), false)
	box.box("doorway", DKGreybox.paint(Color(0.3, 0.29, 0.28)), Vector3(0, 0.012, DEEP * 0.5), Vector3(LEAF, 0.024, DEEP), false)
	box.finish()
	_hinge.position = Vector3(-LEAF * 0.5, 0, DEEP)
	add_child(_hinge)
	var leaf := DKGreybox.new(_hinge, layers)
	leaf.box("leaf", DKGreybox.paint(color.darkened(0.12)), Vector3(LEAF * 0.5, 1.08, 0), Vector3(LEAF - 0.02, 2.13, 0.05), false)
	for y in [0.5, 1.62]:
		leaf.box("leaf", frame, Vector3(LEAF * 0.5, y, 0.0), Vector3(LEAF - 0.24, 0.72 if y < 1.0 else 0.78, 0.062), false)
	for way in [-1, 1]:
		leaf.box("leaf", DKGreybox.paint(Color(0.66, 0.52, 0.26)), Vector3(LEAF - 0.1, 1.05, way * 0.06), Vector3(0.04, 0.16, 0.05), false)
	leaf.finish()
	# Kanat açıkken de oyuncu geçmesin: içerisi yok
	var stop := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(LEAF, 2.2, DEEP)
	shape.position = Vector3(0, 1.1, DEEP * 0.5)
	stop.add_child(shape)
	add_child(stop)
	if title != "":
		var plate := DKGreybox.new(self, layers)
		plate.box("doorsign", DKGreybox.paint(Color(0.16, 0.2, 0.24)), Vector3(0, TALL + 0.24, DEEP - 0.06), Vector3(1.1, 0.26, 0.05), false)
		plate.finish()
		DKType.sign_label(self, title, Vector3(0, TALL + 0.24, DEEP - 0.03), 0.0, DKType.fit(title, 0.012, 1.0), Color(0.92, 0.9, 0.82)).layers = layers


## Kapının önü, üst düğümün koordinatında.
func front() -> Vector3:
	return transform * Vector3(0, 0, DEEP + 0.85)


func inside() -> Vector3:
	return transform * Vector3(0, 0, 0.42)


## Kapının önündeki kişiyi içeri alır. figure kapıyla aynı üst düğümde olmalıdır.
func take_in(figure: DKFigure, then := Callable()) -> void:
	busy += 1
	figure.avoids = false
	figure.arrived.connect(func() -> void:
		figure.visible = false
		busy -= 1
		if then.is_valid():
			then.call()
		else:
			figure.queue_free(), CONNECT_ONE_SHOT)
	figure.go_to([inside()], 0.55)


## İçerideki kişiyi dışarı çıkarır.
func let_out(figure: DKFigure, then: Callable) -> void:
	busy += 1
	figure.position = inside()
	figure.rotation.y = rotation.y
	figure.visible = true
	figure.avoids = false
	figure.arrived.connect(func() -> void:
		busy -= 1
		figure.avoids = true
		then.call(), CONNECT_ONE_SHOT)
	figure.go_to([front()], 0.55)


func _process(delta: float) -> void:
	var goal := 1.0 if busy > 0 else 0.0
	if _open == goal:
		return
	_open = move_toward(_open, goal, delta * (1.7 if goal > 0.0 else 1.1))
	_hinge.rotation.y = -SWING * smoothstep(0.0, 1.0, _open)
