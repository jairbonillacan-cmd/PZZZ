class_name HudProspectBar
extends HudActionBar
## Barra de inspección previa de cartas ajenas (mercado, subasta, convención) con compra directa.

signal flip_requested
signal zoom_requested
signal corner_requested
signal guide_requested
signal lamp_requested
signal uv_requested
signal buy_requested
signal back_requested

var _caption: Label = null
var _btn_buy: HudKeyButton = null


func _init() -> void:
	super("ProspectPreviewBar")
	_caption = HudStyle.make_caption("Inspección previa", UiPalette.LAMP)
	_caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_control(_caption)
	add_separator()
	add_action("flip", "V", "Voltear", func() -> void: flip_requested.emit())
	add_action("zoom", "Z", "Zoom", func() -> void: zoom_requested.emit())
	add_action("corner", "C", "Esquinas", func() -> void: corner_requested.emit())
	var guide_btn: HudKeyButton = add_action("guide", "G", "Guía", func() -> void: guide_requested.emit())
	guide_btn.toggle_mode = true
	add_action("lamp", "L", "Lámpara", func() -> void: lamp_requested.emit())
	var uv_btn: HudKeyButton = add_action("uv", "U", "UV", func() -> void: uv_requested.emit())
	uv_btn.toggle_mode = true
	add_separator()
	_btn_buy = add_action("buy", "", "Comprar", func() -> void: buy_requested.emit(), "primary")
	add_action("back", "Esc", "Devolver", func() -> void: back_requested.emit(), "quiet")


func configure(context_tag: String, asking_price: float) -> void:
	var show_primary: bool = false
	var primary_label: String = "Comprar"
	match context_tag:
		"market":
			_caption.text = "CAZA RAW · REVISA ANTES DE PAGAR"
			show_primary = true
			primary_label = "Comprar"
		"auction":
			_caption.text = "SUBASTA · INSPECCIÓN"
			show_primary = asking_price > 0.0
			primary_label = "Pujar"
		_:
			_caption.text = "CONVENCIÓN · INSPECCIÓN"
			show_primary = asking_price > 0.0
			primary_label = "Comprar"
	_btn_buy.visible = show_primary
	_btn_buy.set_label(primary_label)
	_btn_buy.set_badge("$%.2f" % asking_price)
	reset_size()
