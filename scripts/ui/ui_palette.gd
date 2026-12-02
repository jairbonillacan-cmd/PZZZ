class_name UiPalette
extends RefCounted
## Tokens visuales "Mesa de Tasación": taller nocturno de tasador.
## Carbón cálido + papel crema + un solo acento ámbar (la lámpara). Los colores de estado son apagados
## para que la carta 3D siga siendo lo más saturado de la pantalla.

# Superficies (de más profunda a más elevada)
const INK: Color = Color("#0E0C0A")
const PANEL: Color = Color(0.082, 0.071, 0.061, 0.94)
const PANEL_SOFT: Color = Color(0.082, 0.071, 0.061, 0.80)
const RAISED: Color = Color("#231E19")
const RAISED_HOVER: Color = Color("#2E2721")
const SCRIM: Color = Color(0.03, 0.025, 0.02, 0.78)

# Líneas
const LINE: Color = Color("#3A3129")
const LINE_STRONG: Color = Color("#5A4D40")

# Texto
const PAPER: Color = Color("#F3EBDC")
const PAPER_DIM: Color = Color("#C9BEAB")
const PAPER_MUTED: Color = Color("#8C8172")

# Acento único
const LAMP: Color = Color("#F2A93B")
const LAMP_DEEP: Color = Color("#B9781C")
const LAMP_TINT: Color = Color("#3A2A14")

# Estados
const MINT: Color = Color("#7DD3A0")
const MINT_TINT: Color = Color("#17281E")
const BRICK: Color = Color("#E8745F")
const BRICK_TINT: Color = Color("#2E1915")
const SKY: Color = Color("#8DBDE3")
const SKY_TINT: Color = Color("#152331")
const UV: Color = Color("#B39AF2")
const UV_TINT: Color = Color("#211A33")

# Rareza (franja de la etiqueta)
const RARITY_COMMON: Color = Color("#9C9384")
const RARITY_UNCOMMON: Color = Color("#7DD3A0")
const RARITY_HOLO: Color = Color("#8DBDE3")
const RARITY_DOUBLE: Color = Color("#F2A93B")
const RARITY_ILLUSTRATION: Color = Color("#DE93CF")
const RARITY_HYPER: Color = Color("#F6D66B")

# Escala tipográfica (px sobre la base 1920x1080)
const FS_CAPTION: int = 12
const FS_BODY: int = 15
const FS_BUTTON: int = 15
const FS_TITLE: int = 20
const FS_DISPLAY: int = 30

const RADIUS: int = 6

static var _font_regular: Font = null
static var _font_semibold: Font = null
static var _font_bold: Font = null
static var _font_caption: Font = null


static func clear_caches() -> void:
	_font_regular = null
	_font_semibold = null
	_font_bold = null
	_font_caption = null


static func rarity_color(rarity: String) -> Color:
	match rarity.to_lower():
		"hyper_rare_gold":
			return RARITY_HYPER
		"illustration_rare":
			return RARITY_ILLUSTRATION
		"double_rare_ex":
			return RARITY_DOUBLE
		"holo_rare":
			return RARITY_HOLO
		"uncommon":
			return RARITY_UNCOMMON
		_:
			return RARITY_COMMON


static func rarity_label(rarity: String) -> String:
	match rarity.to_lower():
		"hyper_rare_gold":
			return "Hiper Rara"
		"illustration_rare":
			return "Rara Ilustración"
		"double_rare_ex":
			return "Doble Rara"
		"holo_rare":
			return "Holo Rara"
		"uncommon":
			return "Infrecuente"
		"common":
			return "Común"
		_:
			return rarity.capitalize()


## Fuente condensada del sistema (Bahnschrift en Windows) con respaldo a la fuente por defecto del motor.
static func _make_system_font(weight: int) -> Font:
	var sf: SystemFont = SystemFont.new()
	sf.font_names = PackedStringArray(["Bahnschrift", "DIN Alternate", "Barlow Semi Condensed", "Roboto Condensed", "Arial Narrow"])
	sf.font_weight = weight
	sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	sf.hinting = TextServer.HINTING_LIGHT
	sf.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	return sf


static func font_regular() -> Font:
	if _font_regular == null:
		_font_regular = _make_system_font(400)
	return _font_regular


static func font_semibold() -> Font:
	if _font_semibold == null:
		_font_semibold = _make_system_font(600)
	return _font_semibold


static func font_bold() -> Font:
	if _font_bold == null:
		_font_bold = _make_system_font(700)
	return _font_bold


## Versalitas espaciadas para rótulos pequeños (EFECTIVO, DÍA, META...).
static func font_caption() -> Font:
	if _font_caption == null:
		var fv: FontVariation = FontVariation.new()
		fv.base_font = font_semibold()
		fv.spacing_glyph = 1
		_font_caption = fv
	return _font_caption
