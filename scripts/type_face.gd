class_name DKType
extends RefCounted
## Oyunun yazı tipleri ve üç boyutlu dünyadaki yazılar. Ekran 640x360 düzenindedir, yazılar pencerenin kendi çözünürlüğünde çizilir.

const TEXT := preload("res://assets/fonts/Barlow-Medium.ttf")                    ## menüler, uyarılar, konuşmalar
const ITALIC := preload("res://assets/fonts/Barlow-MediumItalic.ttf")              ## oyunun anlattığı olaylar
const LARGE := preload("res://assets/fonts/Barlow-Regular.ttf")                  ## 16 ve üstü ekran yazıları
const TITLE := preload("res://assets/fonts/Barlow-Light.ttf")                    ## oyunun adı, saat, hız
const SIGN := preload("res://assets/fonts/Barlow-SemiBold.ttf")                  ## tabelalar
const TYPED := preload("res://assets/fonts/CourierPrime-Regular.ttf")            ## daktiloyla yazılmış mektup ve belgeler
const TYPED_BOLD := preload("res://assets/fonts/CourierPrime-Bold.ttf")          ## daktilo başlıkları
const HAND := preload("res://assets/fonts/Caveat.ttf")                         ## el yazısı
const NEWS := preload("res://assets/fonts/OldStandard-Regular.ttf")               ## gazete
const NEWS_BOLD := preload("res://assets/fonts/OldStandard-Bold.ttf")             ## gazete başlıkları
const SIGN_SIZE := 72
const PRINT_SCALE := 4                                                          ## eşya baskıları ve belgeler bu kadar sık çizilir


## Tabela yazısı. unit, 16 birimlik yazı boyunun bir biriminin metre karşılığıdır.
static func sign_label(parent: Node, text: String, at: Vector3, yaw: float, unit: float, color: Color) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font = SIGN
	label.font_size = SIGN_SIZE
	label.outline_size = 0
	label.pixel_size = unit * 16.0 / SIGN_SIZE
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.modulate = color
	label.position = at
	label.rotation.y = yaw
	parent.add_child(label)
	return label


## Dokuya basılacak düz çizim: yerleşim size birimindedir, doku PRINT_SCALE kat sıktır.
static func print_viewport(size: Vector2i, scale := PRINT_SCALE) -> SubViewport:
	var out := SubViewport.new()
	out.size = size * scale
	out.size_2d_override = size
	out.size_2d_override_stretch = true
	out.oversampling_override = scale
	out.disable_3d = true
	out.render_target_update_mode = SubViewport.UPDATE_ONCE
	return out


static func width(font: Font, text: String, size: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## Yazı bu genişliğe (metre) sığsın diye küçültülmüş birim.
static func fit(text: String, unit: float, room: float, font: Font = SIGN) -> float:
	var long := 0.0
	for line in text.split("\n"):
		long = maxf(long, width(font, line, SIGN_SIZE) * unit * 16.0 / SIGN_SIZE)
	return unit if long <= room else unit * room / long
