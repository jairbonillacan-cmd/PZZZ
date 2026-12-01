class_name CardMaskGenerator
extends RefCounted
## Genera la textura de máscara multicapa (R = ventana holo/arte, G = marco reverse, B = borde exterior).


static func create_mask_image(
	card_def: CardDefinition,
	condition: CardCondition,
	scale_div: int = 2
) -> Image:
	var div: int = maxi(1, scale_div)
	var width: int = maxi(1, CardLayoutMetrics.TEX_WIDTH / div)
	var height: int = maxi(1, CardLayoutMetrics.TEX_HEIGHT / div)
	var inv_scale: float = 1.0 / float(div)

	var metrics: Dictionary = CardLayoutMetrics.compute(card_def, condition)
	var is_full_art: bool = bool(metrics.get("is_full_art", false))
	var raw_inner: Variant = metrics.get("front_inner_rect", Rect2())
	var inner_rect: Rect2 = raw_inner if raw_inner is Rect2 else Rect2()
	var raw_art: Variant = metrics.get("art_rect", inner_rect)
	var art_rect: Rect2 = raw_art if raw_art is Rect2 else inner_rect

	var img: Image = Image.create(width, height, false, Image.FORMAT_RGBA8)
	# Canal B = borde exterior cortado por guillotina.
	img.fill(Color(0.0, 0.0, 1.0, 1.0))

	var inner_ri: Rect2i = _scaled_rect2i(inner_rect, inv_scale, width, height)
	if is_full_art:
		# Toda el área interna es arte completo (Canal R).
		if inner_ri.size.x > 0 and inner_ri.size.y > 0:
			img.fill_rect(inner_ri, Color(1.0, 0.0, 0.0, 1.0))
	else:
		# Marco de carta (Canal G para Reverse Holo) + ventana de arte (Canal R para Holo Foil).
		if inner_ri.size.x > 0 and inner_ri.size.y > 0:
			img.fill_rect(inner_ri, Color(0.0, 1.0, 0.0, 1.0))
		var art_ri: Rect2i = _scaled_rect2i(art_rect, inv_scale, width, height)
		if art_ri.size.x > 0 and art_ri.size.y > 0:
			img.fill_rect(art_ri, Color(1.0, 0.0, 0.0, 1.0))

	return img


static func create_mask_texture(
	card_def: CardDefinition,
	condition: CardCondition,
	scale_div: int = 2
) -> ImageTexture:
	var img: Image = create_mask_image(card_def, condition, scale_div)
	return ImageTexture.create_from_image(img)


static func _scaled_rect2i(rect: Rect2, scale: float, max_w: int, max_h: int) -> Rect2i:
	var x0: int = clampi(roundi(rect.position.x * scale), 0, max_w)
	var y0: int = clampi(roundi(rect.position.y * scale), 0, max_h)
	var x1: int = clampi(roundi((rect.position.x + rect.size.x) * scale), 0, max_w)
	var y1: int = clampi(roundi((rect.position.y + rect.size.y) * scale), 0, max_h)
	return Rect2i(x0, y0, maxi(0, x1 - x0), maxi(0, y1 - y0))
