class_name RpgTheme
extends RefCounted
## Helper estático de estilo: botones tipo tablón de madera, paneles de piedra
## con borde dorado inca y textos con contorno. No necesita assets.
## Úsalo así:  RpgTheme.apply_button($MiBoton)

# --- Paleta andina / inca ---
const COL_WOOD := Color("7a5230")
const COL_WOOD_LIGHT := Color("9a6a3d")
const COL_WOOD_DARK := Color("3b2412")
const COL_STONE := Color("3f3b36")
const COL_STONE_DARK := Color("1f1c19")
const COL_GOLD := Color("e0b43c")
const COL_GOLD_DARK := Color("8a6a16")
const COL_TEXT := Color("f4e6c0")
const COL_OUTLINE := Color("120c06")

# Opcional: coloca aquí una fuente pixel/épica (OFL) y se usará automáticamente.
const FONT_PATH := "res://assets/fonts/pixel_font.ttf"


static func _font() -> Font:
	if ResourceLoader.exists(FONT_PATH):
		return load(FONT_PATH) as Font
	return null


static func _box(bg: Color, border: Color, border_w: int = 3, bottom_extra: int = 5, top_pad: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.border_width_bottom = border_w + bottom_extra # efecto "grosor" del tablón
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 10 + top_pad
	sb.content_margin_bottom = 10
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 3)
	return sb


static func apply_button(btn: Button, font_size: int = 22) -> void:
	var normal := _box(COL_WOOD, COL_WOOD_DARK)
	var hover := _box(COL_WOOD_LIGHT, COL_GOLD)
	var pressed := _box(COL_WOOD_DARK.lightened(0.12), COL_GOLD_DARK, 3, 1, 4)
	var disabled := _box(COL_STONE, COL_STONE_DARK)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover.duplicate())
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_color_override("font_color", COL_TEXT)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_focus_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", COL_GOLD)
	btn.add_theme_color_override("font_disabled_color", Color(0.6, 0.58, 0.54))
	btn.add_theme_color_override("font_outline_color", COL_OUTLINE)
	btn.add_theme_constant_override("outline_size", 4)
	btn.add_theme_font_size_override("font_size", font_size)
	var f := _font()
	if f:
		btn.add_theme_font_override("font", f)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func apply_panel(panel: Control) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(COL_STONE.r, COL_STONE.g, COL_STONE.b, 0.96)
	sb.border_color = COL_GOLD
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(6)
	sb.shadow_color = Color(0, 0, 0, 0.6)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 4)
	panel.add_theme_stylebox_override("panel", sb)


static func apply_title(label: Label, font_size: int = 64, color: Color = COL_GOLD) -> void:
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", COL_OUTLINE)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	label.add_theme_constant_override("outline_size", 10)
	label.add_theme_constant_override("shadow_offset_x", 3)
	label.add_theme_constant_override("shadow_offset_y", 4)
	label.add_theme_font_size_override("font_size", font_size)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var f := _font()
	if f:
		label.add_theme_font_override("font", f)


static func apply_label(label: Label, font_size: int = 18, color: Color = COL_TEXT) -> void:
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", COL_OUTLINE)
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_font_size_override("font_size", font_size)
	var f := _font()
	if f:
		label.add_theme_font_override("font", f)


static func apply_body_text(rtl: RichTextLabel, font_size: int = 20) -> void:
	rtl.add_theme_color_override("default_color", COL_TEXT)
	rtl.add_theme_font_size_override("normal_font_size", font_size)
	rtl.add_theme_font_size_override("bold_font_size", font_size)
	var f := _font()
	if f:
		rtl.add_theme_font_override("normal_font", f)
		rtl.add_theme_font_override("bold_font", f)
