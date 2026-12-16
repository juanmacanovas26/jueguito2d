class_name OrnamentFrame
extends Control
## High-Definition Medieval Fantasy Ornamental Overlay (WoW / Imperium AO /
## Argentum Online / Black Desert Online).
##
## Composites 3D-lit HD sculpted textures (heraldic ruby crown crests, WoW
## stone-and-gold Gryphon endcap statues, 20-segment WoW gilded XP bar notches,
## and HD filigree dividers) on top of HD NinePatch PanelContainers.

enum Style {
	WINDOW,     ## Major dialogs: HD top heraldic ruby crown crest
	UNIT_FRAME, ## Top-left hero plate: compact ruby top crest
	DOCK,       ## Bottom-center WoW Action Bar: HD Left & Right Gryphon statues!
	MINIMAP,    ## Top-right tactical plate: compact crown accent
	PORTRAIT,   ## Sculpted gold shield-medallion clasp around hero portrait
	TOAST,      ## Heraldic scroll diamond endcaps
	BAR_TICKS,  ## Classic WoW 20-segment gilded XP/HP bar notches + sheen
}

@export var frame_style: Style = Style.WINDOW:
	set(v):
		frame_style = v
		queue_redraw()

@export var gem_color: Color = Color(0.92, 0.20, 0.24, 1.0):
	set(v):
		gem_color = v
		queue_redraw()

const COL_IRON_DARK := Color(0.03, 0.03, 0.045, 0.96)
const COL_GOLD := Color(0.86, 0.69, 0.34, 1.0)
const COL_GOLD_HI := Color(1.0, 0.89, 0.58, 1.0)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 3


static func attach(parent: Control, style: Style, gem: Color = Color(0.92, 0.20, 0.24, 1.0)) -> OrnamentFrame:
	var inst: OrnamentFrame = OrnamentFrame.new()
	inst.name = "OrnamentOverlay"
	inst.frame_style = style
	inst.gem_color = gem
	inst.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inst.top_level = false
	inst.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(inst)
	return inst


## Returns an HD 3D-lit sculpted gold filigree divider with central ruby gem.
static func make_ornate_divider(_gem: Color = Color(0.90, 0.72, 0.34, 1.0)) -> Control:
	var div: TextureRect = TextureRect.new()
	div.texture = UiTheme.TEX_DIVIDER_HD
	div.custom_minimum_size = Vector2(0.0, 14.0)
	div.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	div.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	div.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return div


func _draw() -> void:
	var ox: float = 0.0
	var oy: float = 0.0
	var w: float = size.x
	var h: float = size.y
	var par: Node = get_parent()
	if par is PanelContainer:
		var sb: StyleBox = (par as Control).get_theme_stylebox("panel")
		if sb != null:
			var ml: float = maxf(0.0, sb.content_margin_left)
			var mr: float = maxf(0.0, sb.content_margin_right)
			var mt: float = maxf(0.0, sb.content_margin_top)
			var mb: float = maxf(0.0, sb.content_margin_bottom)
			ox = -ml
			oy = -mt
			w += ml + mr
			h += mt + mb
	if w < 12.0 or h < 8.0:
		return
	draw_set_transform(Vector2(ox, oy))

	match frame_style:
		Style.BAR_TICKS:
			_draw_bar_ticks(w, h)
		Style.PORTRAIT:
			_draw_portrait_clasp(w, h)
		Style.TOAST:
			_draw_toast_scroll(w, h)
		Style.WINDOW:
			var csz: Vector2 = UiTheme.TEX_CREST_CROWN_HD.get_size()
			var aspect: float = csz.y / maxf(1.0, csz.x)
			var ch: float = 42.0
			var cw: float = minf(ch / maxf(0.15, aspect), w * 0.42)
			ch = cw * aspect
			draw_texture_rect(UiTheme.TEX_CREST_CROWN_HD, Rect2((w - cw) * 0.5, -ch * 0.62, cw, ch), false)
		Style.UNIT_FRAME, Style.MINIMAP:
			var csz2: Vector2 = UiTheme.TEX_CREST_CROWN_HD.get_size()
			var aspect2: float = csz2.y / maxf(1.0, csz2.x)
			var ch2: float = 30.0
			var cw2: float = minf(ch2 / maxf(0.15, aspect2), w * 0.44)
			ch2 = cw2 * aspect2
			draw_texture_rect(UiTheme.TEX_CREST_CROWN_HD, Rect2((w - cw2) * 0.5, -ch2 * 0.60, cw2, ch2), false)
		Style.DOCK:
			# Iconic World of Warcraft sculpted Gryphon Endcap Statues gripping
			# the left and right ends of the main action bar (true aspect 188:256,
			# cleanly clear of the bottom-right MicroDock even at 1280x720).
			var gw: float = 76.0
			var gh: float = 104.0
			var gy: float = h - gh + 2.0
			draw_texture_rect(UiTheme.TEX_GRYPHON_L_HD, Rect2(-gw + 10.0, gy, gw, gh), false)
			draw_texture_rect(UiTheme.TEX_GRYPHON_R_HD, Rect2(w - 10.0, gy, gw, gh), false)


func _draw_portrait_clasp(w: float, h: float) -> void:
	draw_rect(Rect2(0.5, 0.5, w - 1.0, h - 1.0), COL_IRON_DARK, false, 2.0)
	draw_rect(Rect2(2.0, 2.0, w - 4.0, h - 4.0), COL_GOLD, false, 2.0)
	draw_line(Vector2(2.0, 2.0), Vector2(w - 2.0, 2.0), COL_GOLD_HI, 1.4)
	var cx: float = w * 0.5
	var d_pts: PackedVector2Array = PackedVector2Array([
		Vector2(cx, h - 6.0), Vector2(cx + 7.5, h - 0.5),
		Vector2(cx, h + 5.0), Vector2(cx - 7.5, h - 0.5),
	])
	draw_colored_polygon(d_pts, COL_GOLD)
	draw_polyline(PackedVector2Array([d_pts[0], d_pts[1], d_pts[2], d_pts[3], d_pts[0]]), COL_IRON_DARK, 1.2, true)
	draw_circle(Vector2(cx, h - 0.5), 2.8, gem_color)


func _draw_toast_scroll(w: float, h: float) -> void:
	draw_rect(Rect2(0.5, 0.5, w - 1.0, h - 1.0), COL_IRON_DARK, false, 1.8)
	draw_rect(Rect2(2.0, 2.0, w - 4.0, h - 4.0), COL_GOLD, false, 1.5)
	var cy: float = h * 0.5
	for sx: float in [5.0, w - 5.0]:
		var d_pts: PackedVector2Array = PackedVector2Array([
			Vector2(sx, cy - 6.0), Vector2(sx + 6.0, cy),
			Vector2(sx, cy + 6.0), Vector2(sx - 6.0, cy),
		])
		draw_colored_polygon(d_pts, COL_GOLD)
		draw_circle(Vector2(sx, cy), 2.2, gem_color)


func _draw_bar_ticks(w: float, h: float) -> void:
	# Glossy curved top specular sheen
	draw_rect(Rect2(2.0, 1.0, w - 4.0, maxf(2.0, h * 0.30)), Color(1.0, 0.98, 0.92, 0.16), true)
	# Classic World of Warcraft 20-segment gilded divider notches on wide bars (10 on shorter)
	var segments: int = 20 if w >= 360.0 else 10
	for i in range(1, segments):
		var tx: float = w * (float(i) / float(segments))
		var is_major: bool = (i % 5 == 0)
		var tick_h: float = h * (0.70 if is_major else 0.42)
		draw_line(Vector2(tx, 1.0), Vector2(tx, tick_h), Color(0.04, 0.03, 0.02, 0.62), 1.3 if is_major else 1.0)
		draw_line(Vector2(tx + 1.0, 1.0), Vector2(tx + 1.0, tick_h * 0.72), Color(0.98, 0.86, 0.52, 0.34), 1.0)
	draw_rect(Rect2(0.5, 0.5, w - 1.0, h - 1.0), Color(0.72, 0.56, 0.28, 0.90), false, 1.4)
