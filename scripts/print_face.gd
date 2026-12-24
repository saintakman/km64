class_name DKPrintFace
extends Control
## Eşyaların üzerindeki baskılar: propaganda bardağı ve sigara paketi. Piksel fontla çizilir, dokuya çevrilir.

const FONT := preload("res://assets/fonts/unifont-latin.otf")
const SIZES := {"mug": Vector2i(192, 64), "pack": Vector2i(64, 96)}
const RED := Color8(172, 30, 28)
const CREAM := Color8(232, 224, 204)
const NAVY := Color8(30, 40, 66)

var kind := ""
var text := ""


## Baskının dokusunu üretir. parent sahnede olmalı.
static func texture(parent: Node, face_kind: String, face_text: String) -> ViewportTexture:
	var viewport := SubViewport.new()
	viewport.size = SIZES[face_kind]
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	var face := DKPrintFace.new()
	face.kind = face_kind
	face.text = face_text
	face.size = Vector2(viewport.size)
	viewport.add_child(face)
	parent.add_child(viewport)
	return viewport.get_texture()


func _draw() -> void:
	if kind == "mug":
		_draw_mug()
	else:
		_draw_pack()


## Bardağın çevresi: bir yüzde slogan, öbür yüzde hiç kapanmayan göz.
func _draw_mug() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), CREAM)
	draw_rect(Rect2(0, 58, size.x, 6), RED)
	var lines := text.split(" ")
	for i in lines.size():
		# Yazı dokunun dikişine taşar, bu yüzden iki uçta da çizilir
		for x in [119, 119 - 192]:
			draw_string(FONT, Vector2(x, 17 + i * 18), lines[i], HORIZONTAL_ALIGNMENT_CENTER, 96, 16, RED if i != 1 else NAVY)
	var eye := Vector2(48, 30)
	for i in 16:
		var ray := Vector2.from_angle(TAU * i / 16.0)
		draw_line(eye + ray * 20.0, eye + ray * 27.0, RED, 2.0)
	var lid := PackedVector2Array()
	for i in 13:
		lid.append(eye + Vector2(-20 + i * 40.0 / 12.0, -11.0 * sin(PI * i / 12.0)))
	for i in range(11, 0, -1):
		lid.append(eye + Vector2(-20 + i * 40.0 / 12.0, 11.0 * sin(PI * i / 12.0)))
	draw_colored_polygon(lid, Color.WHITE)
	lid.append(lid[0])
	draw_polyline(lid, NAVY, 2.0)
	draw_circle(eye, 8.0, NAVY)
	draw_circle(eye + Vector2(2, -2), 2.0, Color.WHITE)


## Kırmızı paket: krem kuşak, marka ve iki ray çizgisi.
func _draw_pack() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), RED)
	draw_rect(Rect2(0, 0, size.x, 22), RED.darkened(0.18))
	draw_rect(Rect2(0, 38, size.x, 24), CREAM)
	draw_string(FONT, Vector2(0, 56), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, RED)
	for x in [24, 38]:
		draw_rect(Rect2(x, 66, 2, 26), CREAM)
	for y in range(68, 92, 6):
		draw_rect(Rect2(20, y, 24, 2), CREAM)
