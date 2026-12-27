class_name DKMenuStyle
extends RefCounted
## Menülerin ortak görünümü. Ekran arayüzü sessizdir: kutu yok, beyaz yazı, gerekirse koyu cam (glass, words, link).
## Oyunun içindeki kâğıtlar krem zeminli ve daktilo yazılıdır (sheet, typed).

const BIG := DKType.TEXT      ## başlıklar, 16 ve katları
const SMALL := DKType.TEXT    ## 13
const SMALL_SIZE := 13
const PAPER := Color8(238, 231, 214)
const INK := Color8(42, 41, 38)
const FADED := Color8(110, 106, 97)
const RED := Color8(172, 30, 28)
const HOVER := Color8(214, 204, 178)
const BUTTON_CORNER := 4
const WHITE := Color(1, 1, 1)
const SOFT := Color(1, 1, 1, 0.74)
const ROSE := Color8(255, 179, 170)          ## uyarı ve tehlikeli seçenek
const GLASS := Color8(20, 26, 32, 236)
const LARGE_FROM := 16                       ## bu boydan sonra ince yazı
const TITLE_FROM := 22


static func box(fill: Color, border: Color, width: int, corner := BUTTON_CORNER) -> StyleBoxFlat:
	var out := StyleBoxFlat.new()
	out.bg_color = fill
	out.border_color = border
	out.set_border_width_all(width)
	out.set_corner_radius_all(corner)
	out.set_content_margin_all(0)
	return out


static func label(parent: Node, text: String, rect: Rect2, color := INK, font_size := SMALL_SIZE, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var out := Label.new()
	out.text = text
	out.position = rect.position
	out.horizontal_alignment = align
	out.add_theme_font_override("font", SMALL if font_size == SMALL_SIZE else BIG)
	out.add_theme_font_size_override("font_size", font_size)
	out.add_theme_color_override("font_color", color)
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(out)
	out.size = rect.size      # yazı tipi verildikten sonra: önce verilirse kutu varsayılan yazının enine büyür, yazı kayar
	return out


## Dünyanın üstüne yazılan beyaz yazı; yumuşak gölgesi karda da okutur.
static func words(parent: Node, text: String, rect: Rect2, font_size := SMALL_SIZE, align := HORIZONTAL_ALIGNMENT_LEFT, color := WHITE) -> Label:
	var out := label(parent, text, rect, color, font_size, align)
	out.add_theme_font_override("font", font_for(font_size))
	shade(out)
	out.size = rect.size
	return out


static func font_for(font_size: int) -> Font:
	return DKType.TITLE if font_size >= TITLE_FROM else DKType.LARGE if font_size >= LARGE_FROM else DKType.TEXT


static func shade(out: Control) -> void:
	out.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.4))
	out.add_theme_constant_override("shadow_outline_size", 5)
	out.add_theme_constant_override("shadow_offset_x", 0)
	out.add_theme_constant_override("shadow_offset_y", 1)


## Kutusuz düğme.
static func link(parent: Node, text: String, rect: Rect2, font_size := SMALL_SIZE, align := HORIZONTAL_ALIGNMENT_CENTER) -> DKQuietButton:
	var out := DKQuietButton.new()
	parent.add_child(out)
	out.text = text
	out.alignment = align
	out.position = rect.position
	out.add_theme_font_override("font", font_for(font_size))
	out.add_theme_font_size_override("font_size", font_size)
	out.size = rect.size
	out.set_deferred("size", rect.size)
	return out


## Hat çizgisindeki bir durağın düğmesi.
static func stop(parent: Node, track: DKLineTrack, index: int, text: String, rect: Rect2, font_size: int, align := HORIZONTAL_ALIGNMENT_LEFT) -> DKQuietButton:
	var out := link(parent, text, rect, font_size, align)
	out.underline = false
	out.tint(SOFT, WHITE)
	track.follow(out, index)
	return out


static func glass_box() -> StyleBoxFlat:
	return box(GLASS, GLASS, 0)


## Yazının okunması gereken yerde koyu cam.
static func glass(parent: Node, rect: Rect2) -> Panel:
	var out := Panel.new()
	out.position = rect.position
	out.size = rect.size
	out.add_theme_stylebox_override("panel", glass_box())
	parent.add_child(out)
	return out


## Oyunun içindeki kâğıt.
static func sheet(parent: Node, rect: Rect2) -> Panel:
	var out := glass(parent, rect)
	out.add_theme_stylebox_override("panel", box(PAPER, PAPER, 0, 1))
	return out
