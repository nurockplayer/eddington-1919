class_name V2Palette
extends RefCounted
## Unified 1919 Royal Astronomical Society copperplate-journal visual design system.
## Every v2 screen, dialogue slip, instrument console, and modal draws from this single source.

const Fonts := preload("res://scripts/fonts.gd")
const Settings := preload("res://scripts/settings.gd")
const NOTO_SERIF := preload("res://assets/fonts/NotoSerifTC-Variable.ttf")
const WENKAI := preload("res://assets/fonts/LXGWWenKaiTC-Regular.ttf")
const WENKAI_BOLD := preload("res://assets/fonts/LXGWWenKaiTC-Bold.ttf")

const PAPER         := Color(0.945, 0.914, 0.847, 1.0) # Warm ivory cotton paper (#F1E9D8)
const PAPER_SOFT    := Color(0.965, 0.941, 0.890, 0.96)
const PAPER_DARK    := Color(0.875, 0.824, 0.725, 1.0) # Aged folio shadow
const PAPER_CARD    := Color(0.922, 0.882, 0.800, 0.97)
const INK           := Color(0.125, 0.102, 0.082, 1.0) # Deep sepia copperplate ink (#201A15)
const INK_SOFT      := Color(0.245, 0.205, 0.168, 1.0)
const INK_MUTED     := Color(0.420, 0.365, 0.305, 1.0)
const BRASS         := Color(0.718, 0.537, 0.275, 1.0) # Antique instrument brass (#B78946)
const BRASS_BRIGHT  := Color(0.865, 0.690, 0.390, 1.0)
const BRASS_DARK    := Color(0.420, 0.305, 0.155, 1.0)
const DEEP_BG       := Color(0.068, 0.058, 0.050, 1.0) # Dark walnut / matte frame
const NIGHT_SKY     := Color(0.065, 0.095, 0.185, 1.0) # Prussian blue totality sky
const NIGHT_PANEL   := Color(0.085, 0.105, 0.165, 0.94)
const SAFELIGHT_BG  := Color(0.145, 0.042, 0.038, 0.95)
const SAFELIGHT_RED := Color(0.845, 0.315, 0.235, 1.0)
const SAFELIGHT_TXT := Color(0.955, 0.855, 0.775, 1.0)
const ACCENT_GOOD   := Color(0.245, 0.485, 0.335, 1.0)
const ACCENT_WARN   := Color(0.765, 0.345, 0.180, 1.0)
const ACCENT_ALERT  := Color(0.745, 0.185, 0.165, 1.0)


static var _cached_display := {}
static var _cached_serif := {}
static var _cached_bold := {}
static var _cached_sans := {}


static func display_font() -> Font:
	var locale := L.current()
	if not _cached_display.has(locale):
		var fv := FontVariation.new()
		fv.base_font = Fonts.SERIF_FACES.get(locale, NOTO_SERIF)
		fv.variation_opentype = {"wght": 620}
		fv.spacing_glyph = 1
		fv.fallbacks = [WENKAI_BOLD, Fonts.TC, Fonts.JP, Fonts.KR]
		if Fonts.SERIF_FACES.has(locale):
			fv.variation_embolden = 0.5
			fv.fallbacks = [Fonts.cjk()]
		_cached_display[locale] = fv
	return _cached_display[locale]


static func serif_font() -> Font:
	var locale := L.current()
	if not _cached_serif.has(locale):
		var fv := FontVariation.new()
		fv.base_font = WENKAI
		fv.spacing_glyph = 0
		fv.fallbacks = [NOTO_SERIF, Fonts.TC, Fonts.JP, Fonts.KR]
		if Fonts.SERIF_FACES.has(locale):
			fv.base_font = Fonts.SERIF_FACES[locale]
			fv.fallbacks = [Fonts.cjk()]
		_cached_serif[locale] = fv
	return _cached_serif[locale]


static func bold_font() -> Font:
	var locale := L.current()
	if not _cached_bold.has(locale):
		var fv := FontVariation.new()
		fv.base_font = WENKAI_BOLD
		fv.fallbacks = [NOTO_SERIF, Fonts.TC]
		if Fonts.SERIF_FACES.has(locale):
			fv.base_font = Fonts.SERIF_FACES[locale]
			fv.variation_embolden = 0.5
			fv.fallbacks = [Fonts.cjk()]
		_cached_bold[locale] = fv
	return _cached_bold[locale]


static func sans_font() -> Font:
	var locale := L.current()
	if not _cached_sans.has(locale):
		var fv := FontVariation.new()
		fv.base_font = WENKAI
		fv.fallbacks = [Fonts.TC, Fonts.JP, Fonts.KR]
		_cached_sans[locale] = Fonts.cjk() if locale in ["ja", "ko"] else fv
	return _cached_sans[locale]


static func panel_box(bg: Color = PAPER, border: Color = INK_SOFT, border_w: int = 2, pad_x: int = 20, pad_y: int = 16, radius: int = 3, shadow: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	if shadow > 0:
		sb.shadow_color = Color(0.03, 0.02, 0.015, 0.42)
		sb.shadow_size = shadow
		sb.shadow_offset = Vector2(0, 4)
	return sb


static func make_label(text_: String, px: int = 20, color: Color = INK, use_serif: bool = true, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, use_display: bool = false) -> Label:
	var l := Label.new()
	l.text = text_
	l.horizontal_alignment = align
	_set_wrap(l)
	l.add_theme_color_override("font_color", color)
	var font: Callable = display_font if use_display else (serif_font if use_serif else sans_font)
	if text_.begins_with("v2.") and text_.count(".") >= 2:
		bind_caption(l, font)
	else:
		l.add_theme_font_override("font", font.call())
	if px >= 18:
		l.add_theme_constant_override("line_spacing", 6)
	Settings.track_font(l, px)
	return l


static func make_display_label(text_: String, px: int = 28, color: Color = INK, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	return make_label(text_, px, color, true, align, true)


static func bind_caption(control: Control, font: Callable, render := Callable()) -> void:
	if render.is_valid():
		control.set_meta("caption_render", render)
	else:
		control.set_meta("caption_id", control.text)
	control.set_meta("caption_font", font)
	refresh_caption(control)


static func refresh_captions(panel: Control) -> void:
	for control: Control in panel.find_children("*", "Control", true, false):
		if (control is Label or control is RichTextLabel) and control.autowrap_mode != TextServer.AUTOWRAP_OFF:
			_set_wrap(control)
		if control.has_meta("caption_font"):
			refresh_caption(control)


static func refresh_caption(control: Control) -> void:
	if control.has_meta("caption_render"):
		var render: Callable = control.get_meta("caption_render")
		control.text = render.call()
	else:
		control.text = L.t(control.get_meta("caption_id"))
	var font: Callable = control.get_meta("caption_font")
	control.add_theme_font_override("font", font.call())


static func _set_wrap(control: Control) -> void:
	var korean := L.current() == "ko"
	# ICU's Korean phrase line breaks keep Hangul syllables in the same word together.
	control.language = "ko@lw=phrase" if korean else ""
	control.autowrap_mode = TextServer.AUTOWRAP_WORD if korean else TextServer.AUTOWRAP_WORD_SMART


static func make_rich(bbcode: String = "", px: int = 20, color: Color = INK, use_serif: bool = true) -> RichTextLabel:
	var r := RichTextLabel.new()
	_set_wrap(r)
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.text = bbcode
	r.add_theme_color_override("default_color", color)
	var f := serif_font() if use_serif else sans_font()
	r.add_theme_font_override("normal_font", f)
	r.add_theme_font_override("bold_font", bold_font())
	r.add_theme_font_override("italics_font", f)
	r.add_theme_constant_override("line_separation", 7)
	Settings.track_font(r, px)
	return r


static func style_button(btn: Button, variant: String = "paper", px: int = 20) -> void:
	btn.focus_mode = Control.FOCUS_ALL
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_override("font", serif_font() if variant != "compact" else sans_font())
	Settings.track_font(btn, px)

	var bg_n: Color
	var bg_h: Color
	var bg_p: Color
	var bg_d: Color
	var bd_n: Color
	var bd_h: Color
	var fg_n: Color
	var fg_h: Color
	var fg_d: Color

	match variant:
		"primary":
			bg_n = INK
			bg_h = Color(0.205, 0.165, 0.125, 1.0)
			bg_p = BRASS_DARK
			bg_d = Color(0.32, 0.29, 0.25, 0.7)
			bd_n = BRASS
			bd_h = BRASS_BRIGHT
			fg_n = PAPER
			fg_h = PAPER_SOFT
			fg_d = Color(0.72, 0.68, 0.62, 0.8)
		"brass":
			bg_n = Color(0.18, 0.145, 0.105, 0.94)
			bg_h = Color(0.27, 0.215, 0.145, 0.98)
			bg_p = BRASS_DARK
			bg_d = Color(0.14, 0.12, 0.10, 0.65)
			bd_n = BRASS
			bd_h = BRASS_BRIGHT
			fg_n = PAPER
			fg_h = Color(1.0, 0.96, 0.86, 1.0)
			fg_d = Color(0.55, 0.50, 0.44, 0.7)
		"safelight":
			bg_n = Color(0.24, 0.075, 0.068, 0.94)
			bg_h = Color(0.36, 0.115, 0.095, 0.98)
			bg_p = Color(0.48, 0.16, 0.12, 1.0)
			bg_d = Color(0.14, 0.06, 0.06, 0.6)
			bd_n = Color(0.68, 0.26, 0.20, 0.9)
			bd_h = SAFELIGHT_RED
			fg_n = SAFELIGHT_TXT
			fg_h = Color(1.0, 0.94, 0.88, 1.0)
			fg_d = Color(0.58, 0.42, 0.38, 0.65)
		"dark":
			bg_n = Color(0.125, 0.105, 0.088, 0.90)
			bg_h = Color(0.195, 0.160, 0.125, 0.96)
			bg_p = Color(0.265, 0.210, 0.148, 1.0)
			bg_d = Color(0.095, 0.082, 0.070, 0.60)
			bd_n = Color(0.58, 0.47, 0.32, 0.68)
			bd_h = BRASS_BRIGHT
			fg_n = PAPER
			fg_h = Color(1.0, 0.98, 0.92, 1.0)
			fg_d = Color(0.56, 0.50, 0.44, 0.65)
		_:
			# "paper" / "compact"
			bg_n = PAPER_CARD
			bg_h = Color(0.985, 0.965, 0.915, 1.0)
			bg_p = PAPER_DARK
			bg_d = Color(0.84, 0.80, 0.73, 0.75)
			bd_n = INK_MUTED
			bd_h = BRASS_DARK
			fg_n = INK
			fg_h = INK
			fg_d = INK_MUTED

	var pad_x := 18 if variant != "compact" else 12
	var pad_y := 10 if variant != "compact" else 6
	btn.add_theme_stylebox_override("normal", panel_box(bg_n, bd_n, 1, pad_x, pad_y, 3, 4))
	btn.add_theme_stylebox_override("hover", panel_box(bg_h, bd_h, 2, pad_x, pad_y, 3, 6))
	btn.add_theme_stylebox_override("focus", panel_box(bg_h, bd_h, 2, pad_x, pad_y, 3, 6))
	btn.add_theme_stylebox_override("pressed", panel_box(bg_p, bd_h, 2, pad_x, pad_y, 3, 2))
	btn.add_theme_stylebox_override("disabled", panel_box(bg_d, Color(bd_n.r, bd_n.g, bd_n.b, 0.4), 1, pad_x, pad_y, 3, 0))

	btn.add_theme_color_override("font_color", fg_n)
	btn.add_theme_color_override("font_hover_color", fg_h)
	btn.add_theme_color_override("font_focus_color", fg_h)
	btn.add_theme_color_override("font_pressed_color", fg_h)
	btn.add_theme_color_override("font_disabled_color", fg_d)


static func make_button(text_: String, variant: String = "paper", px: int = 20, min_size := Vector2(0, 44)) -> Button:
	var b := Button.new()
	b.text = text_
	b.custom_minimum_size = min_size
	style_button(b, variant, px)
	if text_.begins_with("v2.") and text_.count(".") >= 2:
		bind_caption(b, sans_font if variant == "compact" else serif_font)
	return b


static func make_divider(color: Color = Color(INK_MUTED.r, INK_MUTED.g, INK_MUTED.b, 0.45)) -> ColorRect:
	var d := ColorRect.new()
	d.color = color
	d.custom_minimum_size = Vector2(0, 1)
	d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return d


static func load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is Texture2D:
			return res
	var abs_path := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_path):
		var img := Image.new()
		if img.load(abs_path) == OK:
			return ImageTexture.create_from_image(img)
	return null
