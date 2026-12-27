class_name DKQuietButton
extends Button
## Kutusuz düğme: yalnızca yazı. Üstüne gelince ya da seçilince altına ince bir çizgi uzar.

const SPEED := 6.0

var line_color := Color.WHITE
var underline := true             ## hat üstündeki düğmelerde çizgi yerine tren gösterir

var _line := 0.0


func _init() -> void:
	for state in ["normal", "disabled", "hover", "pressed", "focus", "hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		add_theme_color_override(state, Color.WHITE)
	add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.42))
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _process(delta: float) -> void:
	var goal := 1.0 if not disabled and (is_hovered() or has_focus()) else 0.0
	if _line != goal:
		_line = move_toward(_line, goal, delta * SPEED)
		queue_redraw()


## Seçili değilken ve seçiliyken yazının rengi.
func tint(rest: Color, lit: Color) -> void:
	add_theme_color_override("font_color", rest)
	for state in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		add_theme_color_override(state, lit)


## Yazının düğme içindeki yeri.
func words_rect() -> Rect2:
	var font_size := get_theme_font_size("font_size")
	var wide := minf(DKType.width(get_theme_font("font"), atr(text), font_size), size.x)
	var x := 0.0
	match alignment:
		HORIZONTAL_ALIGNMENT_CENTER:
			x = (size.x - wide) * 0.5
		HORIZONTAL_ALIGNMENT_RIGHT:
			x = size.x - wide
	return Rect2(x, (size.y - font_size) * 0.5, wide, font_size)


func _draw() -> void:
	if underline and _line > 0.0:
		var words := words_rect()
		draw_rect(Rect2(words.position.x, words.end.y + 2.5, words.size.x * smoothstep(0.0, 1.0, _line), 1.25), line_color)
