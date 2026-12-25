class_name DKMenuStyle
extends RefCounted
## Menülerin ortak görünümü: kâğıt zemin, ince çerçeve, piksel font.

const BIG := preload("res://assets/fonts/unifont-latin.otf")      ## 16 px ve katları
const SMALL := preload("res://assets/fonts/cozette.ttf")          ## 13 px
const SMALL_SIZE := 13
const PAPER := Color8(238, 231, 214)
const INK := Color8(42, 41, 38)
const FADED := Color8(110, 106, 97)
const RED := Color8(172, 30, 28)
const HOVER := Color8(214, 204, 178)


static func box(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var out := StyleBoxFlat.new()
	out.bg_color = fill
	out.border_color = border
	out.set_border_width_all(width)
	out.set_content_margin_all(0)
	return out


static func label(parent: Node, text: String, rect: Rect2, color := INK, font_size := SMALL_SIZE, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var out := Label.new()
	out.text = text
	out.position = rect.position
	out.size = rect.size
	out.horizontal_alignment = align
	out.add_theme_font_override("font", SMALL if font_size == SMALL_SIZE else BIG)
	out.add_theme_font_size_override("font_size", font_size)
	out.add_theme_color_override("font_color", color)
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(out)
	return out


static func button(parent: Node, text: String, rect: Rect2) -> Button:
	var out := Button.new()
	parent.add_child(out)
	out.text = text
	out.position = rect.position
	out.add_theme_font_override("font", SMALL)
	out.add_theme_font_size_override("font_size", SMALL_SIZE)
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		out.add_theme_color_override(state, INK)
	out.add_theme_color_override("font_disabled_color", Color8(160, 154, 140))
	out.add_theme_stylebox_override("normal", box(PAPER, INK, 1))
	out.add_theme_stylebox_override("disabled", box(PAPER, Color8(160, 154, 140), 1))
	out.add_theme_stylebox_override("hover", box(HOVER, INK, 1))
	out.add_theme_stylebox_override("pressed", box(Color8(196, 184, 154), INK, 1))
	out.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, RED, 2))
	out.size = rect.size
	out.set_deferred("size", rect.size)     # ilk karede temanın varsayılan boşluklarıyla ölçülür
	return out


static func card(parent: Node, rect: Rect2) -> Panel:
	var out := Panel.new()
	out.position = rect.position
	out.size = rect.size
	out.add_theme_stylebox_override("panel", box(PAPER, INK, 2))
	parent.add_child(out)
	return out
