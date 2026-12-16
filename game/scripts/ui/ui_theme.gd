class_name UiTheme
extends RefCounted
## Shared Dark-Fantasy MMORPG UI theme & style factory.
##
## Gives the entire game one coherent visual personality: forged obsidian-slate
## panels, antique bronze & gilded gold bevel borders, warm parchment ivory
## typography, and distinct button roles (primary gold CTA, secondary bronze,
## arcane-teal test mode, crimson danger, locked slot). Cached once at runtime.

const COL_BG_DEEP := Color(0.07, 0.08, 0.11, 0.96)
const COL_BG_PANEL := Color(0.10, 0.115, 0.155, 0.95)
const COL_BG_CARD := Color(0.125, 0.145, 0.195, 0.94)
const COL_BG_LOCKED := Color(0.08, 0.085, 0.105, 0.84)

const COL_BRONZE := Color(0.55, 0.44, 0.26, 0.95)
const COL_GOLD := Color(0.86, 0.70, 0.36, 1.0)
const COL_GOLD_BRIGHT := Color(0.98, 0.86, 0.54, 1.0)
const COL_IRON := Color(0.32, 0.36, 0.44, 0.85)

const COL_TEXT_IVORY := Color(0.95, 0.91, 0.82, 1.0)
const COL_TEXT_MUTED := Color(0.70, 0.67, 0.60, 0.92)
const COL_TEXT_GOLD := Color(0.96, 0.84, 0.50, 1.0)
const COL_TEXT_DANGER := Color(0.96, 0.46, 0.42, 1.0)
const COL_TEXT_TEST := Color(0.56, 0.90, 0.98, 1.0)

const MENU_BG_SHADER := preload("res://assets/shaders/menu_bg.gdshader")
const TEX_WINDOW_HD := preload("res://assets/ui/frames/panel_window_hd.png")
const TEX_DOCK_HD := preload("res://assets/ui/frames/panel_dock_hd.png")
const TEX_SLOT_FRAME_HD := preload("res://assets/ui/frames/slot_frame_hd.png")
const TEX_SLOT_EMPTY_HD := preload("res://assets/ui/frames/slot_empty_hd.png")
const TEX_GRYPHON_L_HD := preload("res://assets/ui/frames/gryphon_left_hd.png")
const TEX_GRYPHON_R_HD := preload("res://assets/ui/frames/gryphon_right_hd.png")
const TEX_CREST_CROWN_HD := preload("res://assets/ui/frames/crest_crown_hd.png")
const TEX_DIVIDER_HD := preload("res://assets/ui/frames/divider_filigree_hd.png")
const TEX_MINIMAP_RING_HD := preload("res://assets/ui/frames/minimap_ring_hd.png")

static var _cached_theme: Theme = null
static var _padlock_tex: ImageTexture = null
static var _hud_icons: Dictionary = {}


static func get_theme() -> Theme:
	if _cached_theme != null:
		return _cached_theme
	var t := Theme.new()

	# Panels
	var panel_sb := make_panel_box(COL_BG_PANEL, COL_BRONZE, 2, 6, 14)
	t.set_stylebox("panel", "PanelContainer", panel_sb)
	t.set_stylebox("panel", "Panel", panel_sb)

	# Default Buttons (Secondary Obsidian-Bronze)
	t.set_stylebox("normal", "Button", make_button_box(Color(0.14, 0.16, 0.21, 0.96), COL_BRONZE, 1))
	t.set_stylebox("hover", "Button", make_button_box(Color(0.20, 0.22, 0.28, 0.98), COL_GOLD, 2))
	t.set_stylebox("pressed", "Button", make_button_box(Color(0.09, 0.11, 0.15, 0.98), COL_GOLD_BRIGHT, 2))
	t.set_stylebox("disabled", "Button", make_button_box(Color(0.09, 0.10, 0.12, 0.72), Color(0.24, 0.25, 0.28, 0.6), 1))
	t.set_stylebox("focus", "Button", make_button_box(Color(0.18, 0.20, 0.26, 0.96), COL_GOLD_BRIGHT, 2))
	t.set_color("font_color", "Button", COL_TEXT_IVORY)
	t.set_color("font_hover_color", "Button", COL_GOLD_BRIGHT)
	t.set_color("font_pressed_color", "Button", Color(1.0, 0.95, 0.78))
	t.set_color("font_disabled_color", "Button", Color(0.48, 0.47, 0.44, 0.75))

	# Labels
	t.set_color("font_color", "Label", COL_TEXT_IVORY)

	# LineEdit (Character Name input)
	var le_norm := make_panel_box(Color(0.07, 0.085, 0.12, 0.98), COL_BRONZE, 2, 4, 8)
	var le_focus := make_panel_box(Color(0.09, 0.105, 0.15, 0.98), COL_GOLD_BRIGHT, 2, 4, 8)
	t.set_stylebox("normal", "LineEdit", le_norm)
	t.set_stylebox("focus", "LineEdit", le_focus)
	t.set_color("font_color", "LineEdit", COL_TEXT_IVORY)
	t.set_color("font_placeholder_color", "LineEdit", Color(0.55, 0.53, 0.48, 0.75))
	t.set_color("caret_color", "LineEdit", COL_GOLD_BRIGHT)
	t.set_color("selection_color", "LineEdit", Color(0.75, 0.58, 0.24, 0.45))

	# ItemList (Inventory / Crafting)
	var il_bg := make_panel_box(Color(0.075, 0.088, 0.12, 0.96), Color(0.38, 0.32, 0.20, 0.85), 1, 4, 6)
	var il_sel := make_panel_box(Color(0.24, 0.20, 0.12, 0.92), COL_GOLD, 1, 3, 4)
	t.set_stylebox("panel", "ItemList", il_bg)
	t.set_stylebox("selected", "ItemList", il_sel)
	t.set_stylebox("selected_focus", "ItemList", il_sel)
	t.set_color("font_color", "ItemList", COL_TEXT_IVORY)
	t.set_color("font_selected_color", "ItemList", COL_GOLD_BRIGHT)

	# ProgressBar base background
	var pb_bg := make_panel_box(Color(0.06, 0.065, 0.085, 0.95), Color(0.45, 0.37, 0.22, 0.90), 1, 3, 0)
	t.set_stylebox("background", "ProgressBar", pb_bg)

	_cached_theme = t
	return t


static func make_panel_box(bg: Color, border: Color, border_w: int = 2,
		radius: int = 6, pad: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 3)
	return sb


static func make_button_box(bg: Color, border: Color, border_w: int = 1,
		radius: int = 4, pad_h: int = 14, pad_v: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


static func style_primary_button(btn: Button) -> void:
	btn.add_theme_stylebox_override("normal", make_button_box(Color(0.42, 0.30, 0.11, 0.98), COL_GOLD, 2, 5, 18, 10))
	btn.add_theme_stylebox_override("hover", make_button_box(Color(0.54, 0.40, 0.16, 1.0), COL_GOLD_BRIGHT, 2, 5, 18, 10))
	btn.add_theme_stylebox_override("pressed", make_button_box(Color(0.32, 0.22, 0.08, 1.0), COL_GOLD_BRIGHT, 2, 5, 18, 10))
	btn.add_theme_stylebox_override("disabled", make_button_box(Color(0.14, 0.13, 0.12, 0.72), Color(0.30, 0.28, 0.24, 0.6), 1, 5, 18, 10))
	btn.add_theme_color_override("font_color", Color(1.0, 0.96, 0.84))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.99, 0.92))


static func style_test_button(btn: Button) -> void:
	btn.add_theme_stylebox_override("normal", make_button_box(Color(0.09, 0.17, 0.22, 0.96), Color(0.28, 0.62, 0.74, 0.9), 1, 5, 16, 9))
	btn.add_theme_stylebox_override("hover", make_button_box(Color(0.13, 0.25, 0.32, 0.98), Color(0.48, 0.86, 0.98, 1.0), 2, 5, 16, 9))
	btn.add_theme_stylebox_override("pressed", make_button_box(Color(0.07, 0.13, 0.18, 0.98), Color(0.65, 0.94, 1.0, 1.0), 2, 5, 16, 9))
	btn.add_theme_color_override("font_color", COL_TEXT_TEST)
	btn.add_theme_color_override("font_hover_color", Color(0.84, 0.97, 1.0))


static func style_danger_button(btn: Button) -> void:
	btn.add_theme_stylebox_override("normal", make_button_box(Color(0.26, 0.09, 0.10, 0.96), Color(0.68, 0.26, 0.24, 0.95), 1, 5, 14, 8))
	btn.add_theme_stylebox_override("hover", make_button_box(Color(0.38, 0.12, 0.13, 0.98), Color(0.95, 0.42, 0.38, 1.0), 2, 5, 14, 8))
	btn.add_theme_stylebox_override("pressed", make_button_box(Color(0.20, 0.06, 0.07, 1.0), Color(1.0, 0.55, 0.50, 1.0), 2, 5, 14, 8))
	btn.add_theme_color_override("font_color", Color(1.0, 0.82, 0.80))


static func style_chip_button(btn: Button, selected: bool) -> void:
	if selected:
		btn.add_theme_stylebox_override("normal", make_button_box(Color(0.34, 0.25, 0.11, 0.98), COL_GOLD_BRIGHT, 2, 4, 10, 6))
		btn.add_theme_stylebox_override("hover", make_button_box(Color(0.40, 0.30, 0.13, 1.0), COL_GOLD_BRIGHT, 2, 4, 10, 6))
		btn.add_theme_color_override("font_color", Color(1.0, 0.96, 0.82))
	else:
		btn.add_theme_stylebox_override("normal", make_button_box(Color(0.11, 0.13, 0.18, 0.92), Color(0.34, 0.31, 0.26, 0.80), 1, 4, 10, 6))
		btn.add_theme_stylebox_override("hover", make_button_box(Color(0.17, 0.19, 0.25, 0.96), COL_GOLD, 1, 4, 10, 6))
		btn.add_theme_color_override("font_color", COL_TEXT_IVORY)


static func style_bar(bar: ProgressBar, fill_col: Color, radius: int = 3) -> void:
	if bar == null:
		return
	var bg := make_panel_box(Color(0.045, 0.05, 0.072, 0.96), Color(0.46, 0.37, 0.22, 0.92), 1, radius, 0)
	bg.shadow_size = 2
	bg.shadow_offset = Vector2(0, 1)
	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_col
	fill.border_color = fill_col.lightened(0.34)
	fill.border_width_top = 1
	fill.set_corner_radius_all(maxi(1, radius - 1))
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)


## HD 9-patch sculpted medieval frame StyleBoxTexture (3D-shaded bronze/gold + gems).
static func make_hd_window_box(pad_h: int = 0, pad_v: int = 0, pad_top: int = -1) -> StyleBoxTexture:
	var sb: StyleBoxTexture = StyleBoxTexture.new()
	sb.texture = TEX_WINDOW_HD
	sb.texture_margin_left = 44.0
	sb.texture_margin_top = 44.0
	sb.texture_margin_right = 44.0
	sb.texture_margin_bottom = 44.0
	sb.content_margin_left = float(pad_h)
	sb.content_margin_right = float(pad_h)
	sb.content_margin_top = float(pad_top if pad_top >= 0 else pad_v)
	sb.content_margin_bottom = float(pad_v)
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	return sb


## HD 9-patch heavy forged iron & gold dock frame (UnitFrame, ActionBar, MicroMenu).
static func make_hd_dock_box(pad_h: int = 0, pad_v: int = 0) -> StyleBoxTexture:
	var sb: StyleBoxTexture = StyleBoxTexture.new()
	sb.texture = TEX_DOCK_HD
	sb.texture_margin_left = 34.0
	sb.texture_margin_top = 34.0
	sb.texture_margin_right = 34.0
	sb.texture_margin_bottom = 34.0
	sb.content_margin_left = float(pad_h)
	sb.content_margin_right = float(pad_h)
	sb.content_margin_top = float(pad_v)
	sb.content_margin_bottom = float(pad_v)
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	return sb


## Forged obsidian-gold frame for HUD unit frame, minimap, and bottom action dock.
static func make_hud_dock_box(bg: Color = Color(0.065, 0.075, 0.105, 0.92),
		border: Color = COL_BRONZE, border_w: int = 2, radius: int = 8,
		pad_h: int = 10, pad_v: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.58)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 3)
	return sb


## Recessed slot well for equipment slots, portrait frames, and stat pills.
static func make_recessed_box(border: Color = Color(0.42, 0.34, 0.21, 0.90),
		radius: int = 5, pad_h: int = 8, pad_v: int = 4) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.045, 0.052, 0.075, 0.94)
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


## Compact micro-button used on the bottom Action Dock (kits & utility toggles).
static func style_micro_button(btn: Button, active: bool = false) -> void:
	if btn == null:
		return
	if active:
		btn.add_theme_stylebox_override("normal", make_button_box(Color(0.34, 0.25, 0.10, 0.96), COL_GOLD_BRIGHT, 2, 5, 6, 4))
		btn.add_theme_stylebox_override("hover", make_button_box(Color(0.42, 0.31, 0.13, 0.98), COL_GOLD_BRIGHT, 2, 5, 6, 4))
		btn.add_theme_stylebox_override("pressed", make_button_box(Color(0.26, 0.19, 0.08, 1.0), COL_GOLD_BRIGHT, 2, 5, 6, 4))
		btn.add_theme_color_override("font_color", Color(1.0, 0.96, 0.80))
		btn.add_theme_color_override("font_hover_color", Color(1.0, 0.99, 0.90))
	else:
		btn.add_theme_stylebox_override("normal", make_button_box(Color(0.095, 0.11, 0.15, 0.94), Color(0.42, 0.34, 0.21, 0.88), 1, 5, 6, 4))
		btn.add_theme_stylebox_override("hover", make_button_box(Color(0.16, 0.18, 0.24, 0.98), COL_GOLD, 1, 5, 6, 4))
		btn.add_theme_stylebox_override("pressed", make_button_box(Color(0.07, 0.08, 0.12, 0.98), COL_GOLD_BRIGHT, 2, 5, 6, 4))
		btn.add_theme_color_override("font_color", COL_TEXT_IVORY)
		btn.add_theme_color_override("font_hover_color", COL_GOLD_BRIGHT)


## Compact close "[x]" button for floating HUD windows.
static func style_close_button(btn: Button) -> void:
	if btn == null:
		return
	btn.add_theme_stylebox_override("normal", make_button_box(Color(0.18, 0.08, 0.09, 0.90), Color(0.54, 0.28, 0.24, 0.85), 1, 4, 6, 2))
	btn.add_theme_stylebox_override("hover", make_button_box(Color(0.32, 0.11, 0.12, 0.98), Color(0.92, 0.44, 0.38, 1.0), 1, 4, 6, 2))
	btn.add_theme_stylebox_override("pressed", make_button_box(Color(0.14, 0.05, 0.06, 1.0), Color(1.0, 0.55, 0.48, 1.0), 1, 4, 6, 2))
	btn.add_theme_color_override("font_color", Color(0.96, 0.82, 0.80))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.95, 0.92))


## Crisp procedural 16x16 pixel-art icons for the MMORPG HUD (never relies on
## unicode symbols that could render as missing-glyph tofu boxes).
static func get_hud_icon(icon_name: String) -> ImageTexture:
	if _hud_icons.has(icon_name):
		return _hud_icons[icon_name] as ImageTexture
	var sz: int = 16
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var gold: Color = Color(0.95, 0.78, 0.34, 1.0)
	var hi: Color = Color(1.0, 0.94, 0.66, 1.0)
	var shade: Color = Color(0.62, 0.44, 0.16, 1.0)
	var dark: Color = Color(0.14, 0.11, 0.08, 1.0)
	var steel: Color = Color(0.76, 0.82, 0.90, 1.0)
	var steel_dark: Color = Color(0.42, 0.47, 0.56, 1.0)

	match icon_name:
		"coin":
			for y in range(2, 14):
				for x in range(2, 14):
					var dx: float = float(x) - 7.5
					var dy: float = float(y) - 7.5
					var r: float = sqrt(dx * dx + dy * dy)
					if r <= 5.8:
						if r >= 4.7:
							img.set_pixel(x, y, dark)
						elif r >= 3.8:
							img.set_pixel(x, y, shade if dy > 0.0 else hi)
						else:
							var ridge: bool = (absf(dx) < 1.1 and absf(dy) < 2.6)
							img.set_pixel(x, y, hi if ridge else gold)
		"bag":
			# Leather & bronze adventurer pouch
			var leather: Color = Color(0.62, 0.40, 0.22, 1.0)
			var leather_hi: Color = Color(0.80, 0.56, 0.32, 1.0)
			for y in range(2, 14):
				for x in range(3, 13):
					var in_neck: bool = y <= 5 and x >= 5 and x <= 10
					var in_body: bool = y >= 5 and y <= 13 and (x >= 3 and x <= 12)
					if in_neck or in_body:
						var border: bool = (y == 2 or y == 13 or x == 3 or x == 12 or (y < 5 and (x == 5 or x == 10)))
						if y == 5 and x >= 4 and x <= 11:
							img.set_pixel(x, y, gold)
						elif border:
							img.set_pixel(x, y, dark)
						elif y == 8 and x >= 7 and x <= 8:
							img.set_pixel(x, y, hi)
						else:
							img.set_pixel(x, y, leather_hi if x <= 7 and y <= 9 else leather)
		"anvil":
			# Forging anvil for Crafting
			for y in range(4, 14):
				for x in range(2, 14):
					var top_bar: bool = (y >= 4 and y <= 6 and x >= 2 and x <= 13)
					var waist: bool = (y >= 7 and y <= 10 and x >= 5 and x <= 10)
					var base: bool = (y >= 11 and y <= 13 and x >= 3 and x <= 12)
					if top_bar or waist or base:
						var edge: bool = (y == 4 or y == 13 or x == 2 or x == 13)
						img.set_pixel(x, y, hi if y == 4 else (steel_dark if edge or y >= 11 else steel))
		"build":
			# Mason hammer / square for Build Mode
			for i in range(3, 13):
				img.set_pixel(i, 15 - i, shade)
				if i + 1 < 15:
					img.set_pixel(i + 1, 15 - i, gold)
			for y in range(2, 7):
				for x in range(7, 14):
					var edge: bool = (y == 2 or y == 6 or x == 7 or x == 13)
					img.set_pixel(x, y, hi if y == 3 else (steel_dark if edge else steel))
		"menu":
			# Three crisp gilded bars
			for bar_y in [4, 7, 10]:
				for x in range(3, 13):
					img.set_pixel(x, bar_y, hi)
					img.set_pixel(x, bar_y + 1, gold)
		"sword":
			# Diagonal warrior blade
			for i in range(2, 12):
				var bx: int = 14 - i
				var by: int = i
				img.set_pixel(bx, by, hi)
				if bx - 1 >= 1:
					img.set_pixel(bx - 1, by, steel)
			for g in range(3, 9):
				img.set_pixel(g, g + 4, gold)
			img.set_pixel(3, 12, shade)
			img.set_pixel(2, 13, gold)
		"staff":
			# Arcane orb staff
			for i in range(5, 14):
				img.set_pixel(15 - i, i, shade)
			for y in range(2, 7):
				for x in range(9, 14):
					var d: float = Vector2(float(x) - 11.0, float(y) - 4.0).length()
					if d <= 2.3:
						img.set_pixel(x, y, Color(0.60, 0.94, 1.0, 1.0) if d < 1.2 else Color(0.24, 0.62, 0.98, 1.0))
		"bow":
			# Curved ranger bow + string
			for y in range(2, 14):
				var curve_x: int = 4 + int(round(4.5 * sin(float(y - 2) / 11.0 * PI)))
				img.set_pixel(curve_x, y, gold)
				img.set_pixel(curve_x + 1, y, shade)
				img.set_pixel(4, y, Color(0.85, 0.85, 0.82, 0.85))
			for x in range(4, 13):
				img.set_pixel(x, 8, hi if x >= 11 else steel)
		"book":
			# Gilded dark-fantasy grimoire / spellbook
			var cover: Color = Color(0.46, 0.16, 0.24, 1.0)
			var cover_hi: Color = Color(0.66, 0.24, 0.34, 1.0)
			var page: Color = Color(0.94, 0.88, 0.72, 1.0)
			for y in range(2, 14):
				for x in range(3, 13):
					var is_border: bool = (x == 3 or x == 12 or y == 2 or y == 13)
					var is_spine: bool = (x == 4)
					var is_pages: bool = (x == 11 and y >= 3 and y <= 12)
					if is_border:
						img.set_pixel(x, y, dark)
					elif is_pages:
						img.set_pixel(x, y, page)
					elif is_spine:
						img.set_pixel(x, y, gold)
					elif (x == 7 or x == 8) and (y == 7 or y == 8):
						img.set_pixel(x, y, hi)
					else:
						img.set_pixel(x, y, cover_hi if y <= 6 else cover)

	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_hud_icons[icon_name] = tex
	return tex


static func make_divider() -> Control:
	return OrnamentFrame.make_ornate_divider(COL_GOLD_BRIGHT)


static func apply_menu_backdrop(rect: ColorRect) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = MENU_BG_SHADER
	rect.material = mat


## Crisp 24x24 forged bronze padlock icon for locked character slots.
static func get_padlock_icon() -> ImageTexture:
	if _padlock_tex != null:
		return _padlock_tex
	var sz := 28
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var bronze := Color(0.72, 0.60, 0.38, 1.0)
	var hi := Color(0.92, 0.80, 0.54, 1.0)
	var dark := Color(0.18, 0.15, 0.12, 1.0)
	# Shackle arch (top)
	for y in range(3, 14):
		for x in range(7, 21):
			var dx := float(x) - 13.5
			var dy := float(y) - 10.5
			if y <= 10:
				var r := sqrt(dx * dx + dy * dy)
				if r >= 4.0 and r <= 6.8:
					img.set_pixel(x, y, hi if r > 5.6 else bronze)
			else:
				if (x >= 7 and x <= 9) or (x >= 18 and x <= 20):
					img.set_pixel(x, y, bronze)
	# Lock body (bottom rectangle)
	for y in range(13, 25):
		for x in range(5, 23):
			var edge := (x == 5 or x == 22 or y == 13 or y == 24)
			img.set_pixel(x, y, hi if y == 13 else (dark if edge else bronze))
	# Keyhole
	for y in range(16, 22):
		for x in range(12, 16):
			var is_top := y <= 18 and Vector2(float(x) - 13.5, float(y) - 17.2).length() <= 1.8
			var is_stem := y >= 18 and (x == 13 or x == 14)
			if is_top or is_stem:
				img.set_pixel(x, y, dark)
	_padlock_tex = ImageTexture.create_from_image(img)
	return _padlock_tex
