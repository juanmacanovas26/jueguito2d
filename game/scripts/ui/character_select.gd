extends Control
## Production Character Select (6 slots: 3 unlocked + 3 locked) & full
## Character Creator with clean front-facing LPC paperdoll preview.
##
## Mode 0 (SELECT):
##   - Left:   6 character slots (occupied heroes, empty slots with Crear,
##             and locked account slots with padlock emblem).
##   - Center: Crowned runic pedestal showing the front-facing 4.4x LPC hero.
##   - Right:  Selected hero identity, mastery progress, gold, gear +
##             bottom-anchored "ENTRAR AL MUNDO" & 2-step "Borrar Personaje".
##
## Mode 1 (CREATE):
##   - Left:   Character Name (validation + random medieval name button),
##             Gender, 6 playable LPC Races, compatible Hairstyles & Beards.
##   - Center: Same front-facing 4.4x hero updating live as you customize.
##   - Right:  3 Starting Vocations (Guerrero / Mago / Arquero) +
##             bottom-anchored "CREAR Y ENTRAR AL MUNDO" & "Cancelar".

const MAIN_MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const ZONE_SCENE := "res://scenes/world/praderas_del_alba.tscn"
const VISUAL_SET := preload("res://resources/visuals/lpc_male_set.tres")

const RACES: Array[Dictionary] = [
	{
		"label": "Humano", "male_piece": "head/Human Male", "female_piece": "head/Human Female",
		"desc": "Versátil y equilibrado en todas las artes.",
		"has_eyebrows": true, "has_beard": true, "allow_stubble": true,
		"default_hair_male": "hair/Spiked",
		"default_hair_female": "hair/Long straight",
		"hairs_male": ["", "hair/Spiked", "hair/Swoop", "hair/Messy1", "hair/Bedhead",
			"hair/Page", "hair/Shorthawk", "hair/Long", "hair/Curly short", "hair/Afro"],
		"hairs_female": ["", "hair/Ponytail", "hair/High ponytail", "hair/Braid", "hair/Princess",
			"hair/Pigtails", "hair/Long straight", "hair/Pixie", "hair/Long", "hair/Bob", "hair/Curly short", "hair/Afro"],
	},
	{
		"label": "Orco", "male_piece": "head/Orc male", "female_piece": "head/Orc female",
		"desc": "Forjado en batalla, presencia imponente.",
		"has_eyebrows": false, "has_beard": true,
		"default_hair_male": "hair/Shorthawk",
		"default_hair_female": "hair/Ponytail",
		"hairs_male": ["", "hair/Shorthawk", "hair/Spiked", "hair/Bedhead", "hair/Long"],
		"hairs_female": ["", "hair/Ponytail", "hair/High ponytail", "hair/Braid", "hair/Long", "hair/Shorthawk"],
	},
	{
		"label": "Vampiro", "male_piece": "head/Vampire", "female_piece": "head/Vampire",
		"desc": "Linaje antiguo de afinidad arcana.",
		"has_eyebrows": true, "has_beard": true,
		"default_hair_male": "hair/Swoop",
		"default_hair_female": "hair/Princess",
		"hairs_male": ["", "hair/Swoop", "hair/Long", "hair/Spiked", "hair/Messy1",
			"hair/Bedhead", "hair/Page", "hair/Shorthawk", "hair/Curly short"],
		"hairs_female": ["", "hair/Princess", "hair/Long straight", "hair/Ponytail", "hair/High ponytail",
			"hair/Braid", "hair/Long", "hair/Bob", "hair/Pixie", "hair/Pigtails"],
	},
	{
		"label": "No-Muerto", "male_piece": "head/Skeleton", "female_piece": "head/Skeleton",
		"desc": "Inmune al miedo, eterno caminante.",
		"has_eyebrows": false, "has_beard": false,
		"default_hair_male": "", "default_hair_female": "",
		"hairs_male": [""], "hairs_female": [""],
	},
	{
		"label": "Lagarto", "male_piece": "head/Lizard male", "female_piece": "head/Lizard female",
		"desc": "Escamas recias de los pantanos del sur.",
		"has_eyebrows": false, "has_beard": false,
		"default_hair_male": "", "default_hair_female": "",
		"hairs_male": [""], "hairs_female": [""],
	},
	{
		"label": "Minotauro", "male_piece": "head/Minotaur", "female_piece": "head/Minotaur female",
		"desc": "Fuerza bruta de las montañas viejas.",
		"has_eyebrows": false, "has_beard": false,
		"default_hair_male": "", "default_hair_female": "",
		"hairs_male": ["", "hair/Shorthawk", "hair/Spiked"],
		"hairs_female": ["", "hair/Shorthawk", "hair/Spiked"],
	},
]

const GENDERS: Array[Dictionary] = [
	{"label": "Masculino", "body_type": "male"},
	{"label": "Femenino", "body_type": "female"},
]

const HAIRS: Array[Dictionary] = [
	{"label": "Sin pelo", "piece": ""},
	{"label": "Puntas", "piece": "hair/Spiked"},
	{"label": "Largo", "piece": "hair/Long"},
	{"label": "Flequillo", "piece": "hair/Swoop"},
	{"label": "Despeinado", "piece": "hair/Messy1"},
	{"label": "Revuelto", "piece": "hair/Bedhead"},
	{"label": "Paje", "piece": "hair/Page"},
	{"label": "Cresta", "piece": "hair/Shorthawk"},
	{"label": "Rizado", "piece": "hair/Curly short"},
	{"label": "Melena", "piece": "hair/Bob"},
	{"label": "Afro", "piece": "hair/Afro"},
	{"label": "Coleta", "piece": "hair/Ponytail"},
	{"label": "Coleta Alta", "piece": "hair/High ponytail"},
	{"label": "Trenza", "piece": "hair/Braid"},
	{"label": "Princesa", "piece": "hair/Princess"},
	{"label": "Dos Coletas", "piece": "hair/Pigtails"},
	{"label": "Largo Lacio", "piece": "hair/Long straight"},
	{"label": "Pixie", "piece": "hair/Pixie"},
]

const BEARDS: Array[Dictionary] = [
	{"label": "Sin barba", "piece": ""},
	{"label": "3 días", "piece": "hair/5 O'clock Shadow"},
	{"label": "Corta", "piece": "hair/Trimmed Beard"},
	{"label": "Media", "piece": "hair/Medium Beard"},
	{"label": "Larga", "piece": "hair/Winter Beard"},
]

const CLASSES: Array[Dictionary] = [
	{
		"kit": 0,
		"name": "Guerrero",
		"role": "Vanguardia Cuerpo a Cuerpo",
		"desc": "Domina espada y escudo para resistir golpes y quebrar la línea enemiga.",
		"skills": "Shoulder Bash  •  Whirlwind",
		"weapon": "arming_sword",
		"secondary": "plus_shield",
		"accent": Color(0.95, 0.68, 0.30),
	},
	{
		"kit": 1,
		"name": "Mago",
		"role": "Hechicería Elemental y Control",
		"desc": "Canaliza proyectiles arcanos, congela áreas enteras e invoca rayos celestiales.",
		"skills": "Frost Nova  •  Arcane Bolt  •  Smite",
		"weapon": "simple_staff",
		"secondary": "",
		"accent": Color(0.45, 0.84, 1.0),
	},
	{
		"kit": 2,
		"name": "Arquero",
		"role": "Precisión y Movilidad",
		"desc": "Mantiene distancia con disparos cargados perforantes, abanicos y trampas.",
		"skills": "Caltrops  •  Multishot",
		"weapon": "slingshot",
		"secondary": "quiver",
		"accent": Color(0.54, 0.90, 0.56),
	},
]

const RANDOM_NAMES_MALE: Array[String] = [
	"Aldric", "Valen", "Kaelen", "Draven", "Soren", "Theron",
	"Rowan", "Garrick", "Caelum", "Bram", "Darian", "Orin",
	"Marek", "Lucian", "Fenris", "Ronan", "Alaric", "Torin",
]

const RANDOM_NAMES_FEMALE: Array[String] = [
	"Lyra", "Freya", "Isolde", "Seraphina", "Astrid", "Valeria",
	"Morgana", "Elara", "Nyx", "Kira", "Sylvia", "Rowena",
	"Elowen", "Selene", "Talia", "Brienne", "Calypso", "Yennefer",
]

enum Mode { SELECT, CREATE }

var _mode: Mode = Mode.SELECT
var _slots: Array[Dictionary] = []
var _selected_slot: int = 0
var _confirm_delete: bool = false

# Creator state
var _creating_slot: int = 0
var _create_gender_idx: int = 0
var _create_race_idx: int = 0
var _create_hair_idx: int = 0
var _create_beard_idx: int = 0
var _create_class_idx: int = 0

# UI nodes
var _header_title: Label
var _header_sub: Label
var _left_panel: PanelContainer
var _left_box: VBoxContainer
var _right_panel: PanelContainer
var _right_box: VBoxContainer
var _right_footer: VBoxContainer
var _pedestal_name: Label
var _pedestal_sub: Label
var _pedestal_footer: Label
var _pedestal_holder: Control
var _preview_visual: CharacterVisual
var _name_input: LineEdit
var _name_error: Label
var _status_banner: Label


func _ready() -> void:
	theme = UiTheme.get_theme()
	LpcLibrary.load_index()
	_build_shell()
	_refresh_slots_from_disk()
	_enter_select_mode()


# --------------------------------------------------------------- layout shell


func _make_safe_margin(left: int, top: int, right: int, bottom: int) -> MarginContainer:
	var m: MarginContainer = MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m.add_theme_constant_override("margin_left", left)
	m.add_theme_constant_override("margin_top", top)
	m.add_theme_constant_override("margin_right", right)
	m.add_theme_constant_override("margin_bottom", bottom)
	return m


func _build_shell() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	UiTheme.apply_menu_backdrop(bg)
	add_child(bg)

	var root_margin: MarginContainer = _make_safe_margin(30, 20, 30, 20)
	root_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root_margin)

	var root_v: VBoxContainer = VBoxContainer.new()
	root_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_theme_constant_override("separation", 10)
	root_margin.add_child(root_v)

	# --- Top Header Bar ---
	var top_bar: HBoxContainer = HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 16)
	root_v.add_child(top_bar)

	var title_v: VBoxContainer = VBoxContainer.new()
	title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_v.add_theme_constant_override("separation", 4)
	top_bar.add_child(title_v)

	_header_title = Label.new()
	_header_title.add_theme_font_size_override("font_size", 24)
	_header_title.add_theme_color_override("font_color", UiTheme.COL_TEXT_GOLD)
	title_v.add_child(_header_title)

	_header_sub = Label.new()
	_header_sub.custom_minimum_size = Vector2(0.0, 20.0)
	_header_sub.add_theme_font_size_override("font_size", 13)
	_header_sub.add_theme_color_override("font_color", UiTheme.COL_TEXT_MUTED)
	title_v.add_child(_header_sub)

	var back_btn: Button = Button.new()
	back_btn.text = "< Menú Principal"
	back_btn.custom_minimum_size = Vector2(168.0, 40.0)
	back_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back_btn.pressed.connect(_on_back_to_menu)
	top_bar.add_child(back_btn)

	var header_line: ColorRect = ColorRect.new()
	header_line.custom_minimum_size = Vector2(0.0, 1.0)
	header_line.color = Color(0.76, 0.60, 0.30, 0.42)
	root_v.add_child(header_line)

	# Breathing room so the center royal crest sits cleanly below the header
	var crown_gap: Control = Control.new()
	crown_gap.custom_minimum_size = Vector2(0.0, 14.0)
	root_v.add_child(crown_gap)

	# --- Main 3-Column Body ---
	var body: HBoxContainer = HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 20)
	root_v.add_child(body)

	# Left Column (Slots OR Identity/Appearance)
	_left_panel = PanelContainer.new()
	_left_panel.custom_minimum_size = Vector2(376.0, 0.0)
	_left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_left_panel.size_flags_stretch_ratio = 1.0
	_left_panel.add_theme_stylebox_override("panel", UiTheme.make_hd_window_box(0, 0))
	body.add_child(_left_panel)

	var left_pad: MarginContainer = _make_safe_margin(32, 30, 32, 28)
	_left_panel.add_child(left_pad)

	var left_scroll: ScrollContainer = ScrollContainer.new()
	left_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_pad.add_child(left_scroll)

	var left_inner_pad: MarginContainer = _make_safe_margin(0, 0, 4, 0)
	left_scroll.add_child(left_inner_pad)

	_left_box = VBoxContainer.new()
	_left_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_left_box.add_theme_constant_override("separation", 8)
	left_inner_pad.add_child(_left_box)

	# Center Column (Crowned Front-Facing Hero Stage — no rotation/animation buttons)
	var center_panel: PanelContainer = PanelContainer.new()
	center_panel.custom_minimum_size = Vector2(340.0, 0.0)
	center_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_panel.size_flags_stretch_ratio = 1.08
	center_panel.add_theme_stylebox_override("panel", UiTheme.make_hd_window_box(0, 0))
	body.add_child(center_panel)
	OrnamentFrame.attach(center_panel, OrnamentFrame.Style.WINDOW, UiTheme.COL_GOLD_BRIGHT)

	var center_pad: MarginContainer = _make_safe_margin(28, 42, 28, 26)
	center_panel.add_child(center_pad)

	var center_v: VBoxContainer = VBoxContainer.new()
	center_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_v.add_theme_constant_override("separation", 8)
	center_pad.add_child(center_v)

	_pedestal_name = Label.new()
	_pedestal_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pedestal_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_pedestal_name.add_theme_font_size_override("font_size", 26)
	_pedestal_name.add_theme_color_override("font_color", UiTheme.COL_TEXT_GOLD)
	center_v.add_child(_pedestal_name)

	_pedestal_sub = Label.new()
	_pedestal_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pedestal_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pedestal_sub.add_theme_font_size_override("font_size", 13)
	_pedestal_sub.add_theme_color_override("font_color", UiTheme.COL_TEXT_MUTED)
	center_v.add_child(_pedestal_sub)

	center_v.add_child(UiTheme.make_divider())

	# Pedestal stage control (draws runic glow disc + holds front-facing CharacterVisual)
	var stage_center: CenterContainer = CenterContainer.new()
	stage_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_v.add_child(stage_center)

	_pedestal_holder = Control.new()
	_pedestal_holder.custom_minimum_size = Vector2(300.0, 300.0)
	_pedestal_holder.draw.connect(_draw_pedestal)
	stage_center.add_child(_pedestal_holder)

	_preview_visual = CharacterVisual.new()
	_preview_visual.visual_set = VISUAL_SET
	_preview_visual.position = Vector2(150.0, 158.0)
	_preview_visual.scale = Vector2(4.4, 4.4)
	_preview_visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_pedestal_holder.add_child(_preview_visual)

	_pedestal_footer = Label.new()
	_pedestal_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pedestal_footer.add_theme_font_size_override("font_size", 12)
	_pedestal_footer.add_theme_color_override("font_color", Color(0.74, 0.69, 0.58, 0.85))
	center_v.add_child(_pedestal_footer)

	_status_banner = Label.new()
	_status_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_banner.add_theme_font_size_override("font_size", 12)
	_status_banner.add_theme_color_override("font_color", UiTheme.COL_GOLD_BRIGHT)
	_status_banner.visible = false
	center_v.add_child(_status_banner)

	# Right Column (Scrollable Details/Vocations + Bottom-Anchored Primary Actions)
	_right_panel = PanelContainer.new()
	_right_panel.custom_minimum_size = Vector2(376.0, 0.0)
	_right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right_panel.size_flags_stretch_ratio = 1.0
	_right_panel.add_theme_stylebox_override("panel", UiTheme.make_hd_window_box(0, 0))
	body.add_child(_right_panel)

	var right_pad: MarginContainer = _make_safe_margin(32, 30, 32, 28)
	_right_panel.add_child(right_pad)

	var right_outer: VBoxContainer = VBoxContainer.new()
	right_outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_outer.add_theme_constant_override("separation", 10)
	right_pad.add_child(right_outer)

	var right_scroll: ScrollContainer = ScrollContainer.new()
	right_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_outer.add_child(right_scroll)

	var right_inner_pad: MarginContainer = _make_safe_margin(0, 0, 4, 0)
	right_scroll.add_child(right_inner_pad)

	_right_box = VBoxContainer.new()
	_right_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right_box.add_theme_constant_override("separation", 10)
	right_inner_pad.add_child(_right_box)

	_right_footer = VBoxContainer.new()
	_right_footer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right_footer.add_theme_constant_override("separation", 8)
	right_outer.add_child(_right_footer)


func _set_status(msg: String) -> void:
	if _status_banner == null:
		return
	_status_banner.text = msg
	_status_banner.visible = (msg != "")


func _draw_pedestal() -> void:
	var c: Vector2 = Vector2(150.0, 224.0)
	# Soft runic golden-azure glow disc under the hero's feet
	for i in 18:
		var t: float = float(i) / 17.0
		var rx: float = lerpf(118.0, 20.0, t)
		var ry: float = rx * 0.34
		var pts: PackedVector2Array = PackedVector2Array()
		for k in 32:
			var a: float = TAU * float(k) / 32.0
			pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
		var col: Color = Color(0.86, 0.70, 0.36, 0.032) if _mode == Mode.SELECT else Color(0.32, 0.78, 1.0, 0.035)
		_pedestal_holder.draw_colored_polygon(pts, col)
	# Crisp bronze pedestal rim ellipse
	var rim: PackedVector2Array = PackedVector2Array()
	for k in 49:
		var a: float = TAU * float(k) / 48.0
		rim.append(c + Vector2(cos(a) * 102.0, sin(a) * 34.0))
	var rim_col: Color = UiTheme.COL_GOLD if _mode == Mode.SELECT else Color(0.45, 0.88, 1.0, 0.85)
	_pedestal_holder.draw_polyline(rim, Color(rim_col.r, rim_col.g, rim_col.b, 0.65), 2.0, true)


# --------------------------------------------------------------- SELECT MODE


func _refresh_slots_from_disk() -> void:
	_slots = SaveSystem.list_character_slots()
	_selected_slot = 0
	for s: Dictionary in _slots:
		if bool(s["unlocked"]) and bool(s["occupied"]):
			_selected_slot = int(s["index"])
			break


func _enter_select_mode() -> void:
	_mode = Mode.SELECT
	_confirm_delete = false
	_set_status("")
	_header_title.text = "SELECCIÓN DE PERSONAJE"
	_header_sub.text = "Elegí un héroe para entrar a las Praderas del Alba o creá uno nuevo en un espacio libre."
	_pedestal_holder.queue_redraw()
	_rebuild_select_ui()


func _rebuild_select_ui() -> void:
	_clear_box(_left_box)
	_clear_box(_right_box)
	_clear_box(_right_footer)

	var lbl: Label = Label.new()
	lbl.text = "SLOTS DE CUENTA (%d/%d DESBLOQUEADOS)" % [SaveSystem.UNLOCKED_SLOTS, SaveSystem.TOTAL_SLOTS]
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", UiTheme.COL_TEXT_GOLD)
	_left_box.add_child(lbl)

	_left_box.add_child(UiTheme.make_divider())

	for s: Dictionary in _slots:
		_left_box.add_child(_build_slot_card(s))

	var sel: Dictionary = _slots[_selected_slot]
	_update_preview_for_slot(sel)
	_build_select_right_panel(sel)


func _build_slot_card(slot: Dictionary) -> Control:
	var idx: int = int(slot["index"])
	var unlocked: bool = bool(slot["unlocked"])
	var occupied: bool = bool(slot["occupied"])
	var is_sel: bool = (idx == _selected_slot)

	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(0.0, 68.0)
	if not unlocked:
		card.add_theme_stylebox_override("panel",
			UiTheme.make_panel_box(UiTheme.COL_BG_LOCKED, Color(0.28, 0.25, 0.20, 0.55), 1, 5, 10))
	elif is_sel:
		card.add_theme_stylebox_override("panel",
			UiTheme.make_panel_box(Color(0.22, 0.18, 0.11, 0.96), UiTheme.COL_GOLD_BRIGHT, 2, 5, 10))
	else:
		card.add_theme_stylebox_override("panel",
			UiTheme.make_panel_box(UiTheme.COL_BG_CARD, UiTheme.COL_BRONZE if occupied else Color(0.42, 0.36, 0.25, 0.65), 1, 5, 10))

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)

	if not unlocked:
		var lock_rect: TextureRect = TextureRect.new()
		lock_rect.texture = UiTheme.get_padlock_icon()
		lock_rect.custom_minimum_size = Vector2(34.0, 34.0)
		lock_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		lock_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(lock_rect)

		var tv: VBoxContainer = VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.add_theme_constant_override("separation", 2)
		row.add_child(tv)

		var t1: Label = Label.new()
		t1.text = "Slot %d  —  Bloqueado" % (idx + 1)
		t1.clip_text = true
		t1.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		t1.add_theme_font_size_override("font_size", 13)
		t1.add_theme_color_override("font_color", Color(0.60, 0.56, 0.50, 0.85))
		tv.add_child(t1)

		var t2: Label = Label.new()
		t2.text = "Espacio de expansión"
		t2.clip_text = true
		t2.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		t2.add_theme_font_size_override("font_size", 11)
		t2.add_theme_color_override("font_color", Color(0.46, 0.44, 0.40, 0.75))
		tv.add_child(t2)

		var info_btn: Button = Button.new()
		info_btn.text = "Info"
		info_btn.custom_minimum_size = Vector2(64.0, 32.0)
		info_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		info_btn.pressed.connect(func():
			_set_status("Slot %d bloqueado: se desbloquea con expansión de cuenta." % (idx + 1)))
		row.add_child(info_btn)
		return card

	if not occupied:
		var plus_box: PanelContainer = PanelContainer.new()
		plus_box.custom_minimum_size = Vector2(36.0, 36.0)
		plus_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		plus_box.add_theme_stylebox_override("panel", UiTheme.make_recessed_box(Color(0.50, 0.40, 0.22, 0.75), 5, 0, 0))
		row.add_child(plus_box)

		var plus: Label = Label.new()
		plus.text = "+"
		plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		plus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		plus.add_theme_font_size_override("font_size", 20)
		plus.add_theme_color_override("font_color", UiTheme.COL_GOLD)
		plus_box.add_child(plus)

		var tv: VBoxContainer = VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.add_theme_constant_override("separation", 2)
		row.add_child(tv)

		var t1: Label = Label.new()
		t1.text = "Slot %d  —  Libre" % (idx + 1)
		t1.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		t1.add_theme_font_size_override("font_size", 14)
		t1.add_theme_color_override("font_color", UiTheme.COL_TEXT_IVORY)
		tv.add_child(t1)

		var t2: Label = Label.new()
		t2.text = "Creá un nuevo héroe desde cero"
		t2.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		t2.add_theme_font_size_override("font_size", 11)
		t2.add_theme_color_override("font_color", UiTheme.COL_TEXT_MUTED)
		tv.add_child(t2)

		var create_btn: Button = Button.new()
		create_btn.text = "Crear"
		create_btn.custom_minimum_size = Vector2(74.0, 34.0)
		create_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		UiTheme.style_primary_button(create_btn)
		create_btn.pressed.connect(func(): _enter_create_mode(idx))
		row.add_child(create_btn)
		return card

	# Occupied character slot
	var data: Dictionary = slot["data"]
	var cname: String = str(data.get("name", "Héroe %d" % (idx + 1)))
	var kit_idx: int = clampi(int(data.get("kit", 0)), 0, CLASSES.size() - 1)
	var cls: Dictionary = CLASSES[kit_idx]
	var total_sk: float = _sum_skills(data.get("skills", {}))
	var gold: int = int(data.get("gold", 0))
	var acc: Color = cls["accent"]

	var badge_box: PanelContainer = PanelContainer.new()
	badge_box.custom_minimum_size = Vector2(36.0, 36.0)
	badge_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge_box.add_theme_stylebox_override("panel",
		UiTheme.make_recessed_box(acc if is_sel else Color(acc.r, acc.g, acc.b, 0.55), 5, 0, 0))
	row.add_child(badge_box)

	var badge: Label = Label.new()
	badge.text = ["G", "M", "A"][kit_idx]
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_theme_font_size_override("font_size", 17)
	badge.add_theme_color_override("font_color", acc)
	badge_box.add_child(badge)

	var tv: VBoxContainer = VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	tv.add_theme_constant_override("separation", 2)
	row.add_child(tv)

	var t1: Label = Label.new()
	t1.text = cname
	t1.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t1.add_theme_font_size_override("font_size", 15)
	t1.add_theme_color_override("font_color", UiTheme.COL_GOLD_BRIGHT if is_sel else UiTheme.COL_TEXT_IVORY)
	tv.add_child(t1)

	var t2: Label = Label.new()
	t2.text = "%s  •  %.0f maestría  •  %d oro" % [str(cls["name"]), total_sk, gold]
	t2.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t2.add_theme_font_size_override("font_size", 11)
	t2.add_theme_color_override("font_color", UiTheme.COL_TEXT_MUTED)
	tv.add_child(t2)

	var pick_btn: Button = Button.new()
	pick_btn.text = "Elegido" if is_sel else "Ver"
	pick_btn.custom_minimum_size = Vector2(74.0, 34.0)
	pick_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if is_sel:
		UiTheme.style_chip_button(pick_btn, true)
	pick_btn.pressed.connect(func():
		_selected_slot = idx
		_confirm_delete = false
		_set_status("")
		_rebuild_select_ui())
	row.add_child(pick_btn)

	return card


func _make_kv_row(label_text: String, value_text: String, value_color: Color = UiTheme.COL_TEXT_IVORY) -> HBoxContainer:
	var r: HBoxContainer = HBoxContainer.new()
	r.add_theme_constant_override("separation", 10)

	var k_lbl: Label = Label.new()
	k_lbl.text = label_text
	k_lbl.custom_minimum_size = Vector2(96.0, 0.0)
	k_lbl.add_theme_color_override("font_color", UiTheme.COL_TEXT_MUTED)
	k_lbl.add_theme_font_size_override("font_size", 13)
	r.add_child(k_lbl)

	var v_lbl: Label = Label.new()
	v_lbl.text = value_text
	v_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v_lbl.add_theme_color_override("font_color", value_color)
	v_lbl.add_theme_font_size_override("font_size", 13)
	r.add_child(v_lbl)
	return r


func _build_select_right_panel(slot: Dictionary) -> void:
	var occupied: bool = bool(slot["occupied"])
	var idx: int = int(slot["index"])

	var h: Label = Label.new()
	h.text = "DETALLES DEL PERSONAJE"
	h.add_theme_font_size_override("font_size", 12)
	h.add_theme_color_override("font_color", UiTheme.COL_TEXT_GOLD)
	_right_box.add_child(h)
	_right_box.add_child(UiTheme.make_divider())

	if not occupied:
		var empty_card: PanelContainer = PanelContainer.new()
		empty_card.add_theme_stylebox_override("panel", UiTheme.make_recessed_box(Color(0.42, 0.34, 0.20, 0.80), 6, 14, 14))
		_right_box.add_child(empty_card)

		var msg: Label = Label.new()
		msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		msg.text = "Todavía no creaste un personaje en el Slot %d.\n\nCada espacio guarda de forma independiente el nombre, la apariencia, las maestrías, el equipo y el oro de tu aventurero." % (idx + 1)
		msg.add_theme_font_size_override("font_size", 13)
		msg.add_theme_color_override("font_color", UiTheme.COL_TEXT_MUTED)
		empty_card.add_child(msg)

		_right_footer.add_child(UiTheme.make_divider())
		var create_cta: Button = Button.new()
		create_cta.text = "CREAR PERSONAJE EN SLOT %d" % (idx + 1)
		create_cta.custom_minimum_size = Vector2(0.0, 50.0)
		create_cta.add_theme_font_size_override("font_size", 15)
		UiTheme.style_primary_button(create_cta)
		create_cta.pressed.connect(func(): _enter_create_mode(idx))
		_right_footer.add_child(create_cta)
		return

	var data: Dictionary = slot["data"]
	var cname: String = str(data.get("name", "Aventurero"))
	var kit_idx: int = clampi(int(data.get("kit", 0)), 0, CLASSES.size() - 1)
	var cls: Dictionary = CLASSES[kit_idx]
	var acc: Color = cls["accent"]
	var race_label: String = _race_label_for(str(data.get("head_piece", "head/Human Male")))
	var gender_label: String = "Femenino" if str(data.get("body_type", "male")) == "female" else "Masculino"
	var total_sk: float = _sum_skills(data.get("skills", {}))
	var gold: int = int(data.get("gold", 0))
	var eq: Dictionary = data.get("equipped", {})
	var weapon_id: String = str(eq.get("weapon", ""))
	var armor_id: String = str(eq.get("armor", ""))
	var weapon_name: String = ItemDB.display_name(weapon_id) if weapon_id != "" else "Sin arma"
	var armor_name: String = ItemDB.display_name(armor_id) if armor_id != "" else "Sin armadura"

	# 1) Identity summary card
	var id_card: PanelContainer = PanelContainer.new()
	id_card.add_theme_stylebox_override("panel",
		UiTheme.make_recessed_box(Color(acc.r, acc.g, acc.b, 0.55), 6, 14, 12))
	_right_box.add_child(id_card)

	var id_v: VBoxContainer = VBoxContainer.new()
	id_v.add_theme_constant_override("separation", 6)
	id_card.add_child(id_v)

	var name_row: HBoxContainer = HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	id_v.add_child(name_row)

	var hero_lbl: Label = Label.new()
	hero_lbl.text = cname
	hero_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hero_lbl.add_theme_font_size_override("font_size", 18)
	hero_lbl.add_theme_color_override("font_color", UiTheme.COL_GOLD_BRIGHT)
	name_row.add_child(hero_lbl)

	var cls_lbl: Label = Label.new()
	cls_lbl.text = str(cls["name"])
	cls_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cls_lbl.add_theme_font_size_override("font_size", 13)
	cls_lbl.add_theme_color_override("font_color", acc)
	name_row.add_child(cls_lbl)

	id_v.add_child(_make_kv_row("Raza", "%s (%s)" % [race_label, gender_label]))
	id_v.add_child(_make_kv_row("Zona", "Praderas del Alba"))

	# 2) Progression & Gold card
	var prog_card: PanelContainer = PanelContainer.new()
	prog_card.add_theme_stylebox_override("panel",
		UiTheme.make_recessed_box(Color(0.42, 0.34, 0.21, 0.85), 6, 14, 12))
	_right_box.add_child(prog_card)

	var prog_v: VBoxContainer = VBoxContainer.new()
	prog_v.add_theme_constant_override("separation", 8)
	prog_card.add_child(prog_v)

	prog_v.add_child(_make_kv_row("Maestría Total", "%.1f / %.0f" % [total_sk, Skills.TOTAL_CAP], UiTheme.COL_GOLD_BRIGHT))

	var sk_bar: ProgressBar = ProgressBar.new()
	sk_bar.custom_minimum_size = Vector2(0.0, 9.0)
	sk_bar.max_value = Skills.TOTAL_CAP
	sk_bar.value = clampf(total_sk, 0.0, Skills.TOTAL_CAP)
	sk_bar.show_percentage = false
	UiTheme.style_bar(sk_bar, Color(0.84, 0.66, 0.24, 0.96), 3)
	prog_v.add_child(sk_bar)

	var gold_row: HBoxContainer = HBoxContainer.new()
	gold_row.add_theme_constant_override("separation", 8)
	prog_v.add_child(gold_row)

	var g_key: Label = Label.new()
	g_key.text = "Oro"
	g_key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g_key.add_theme_font_size_override("font_size", 13)
	g_key.add_theme_color_override("font_color", UiTheme.COL_TEXT_MUTED)
	gold_row.add_child(g_key)

	var coin_ic: TextureRect = TextureRect.new()
	coin_ic.texture = UiTheme.get_hud_icon("coin")
	coin_ic.custom_minimum_size = Vector2(16.0, 16.0)
	coin_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin_ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	coin_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gold_row.add_child(coin_ic)

	var g_val: Label = Label.new()
	g_val.text = "%d monedas" % gold
	g_val.add_theme_font_size_override("font_size", 13)
	g_val.add_theme_color_override("font_color", UiTheme.COL_GOLD_BRIGHT)
	gold_row.add_child(g_val)

	# 3) Equipped Gear card
	var gear_card: PanelContainer = PanelContainer.new()
	gear_card.add_theme_stylebox_override("panel",
		UiTheme.make_recessed_box(Color(0.36, 0.30, 0.20, 0.80), 6, 14, 12))
	_right_box.add_child(gear_card)

	var gear_v: VBoxContainer = VBoxContainer.new()
	gear_v.add_theme_constant_override("separation", 6)
	gear_card.add_child(gear_v)

	var gear_hdr: Label = Label.new()
	gear_hdr.text = "EQUIPO ACTIVO"
	gear_hdr.add_theme_font_size_override("font_size", 11)
	gear_hdr.add_theme_color_override("font_color", UiTheme.COL_TEXT_GOLD)
	gear_v.add_child(gear_hdr)

	gear_v.add_child(_make_kv_row("Arma", weapon_name))
	gear_v.add_child(_make_kv_row("Armadura", armor_name))

	# Bottom-anchored CTA block
	_right_footer.add_child(UiTheme.make_divider())

	var play_btn: Button = Button.new()
	play_btn.text = "ENTRAR AL MUNDO"
	play_btn.custom_minimum_size = Vector2(0.0, 50.0)
	play_btn.add_theme_font_size_override("font_size", 16)
	UiTheme.style_primary_button(play_btn)
	play_btn.pressed.connect(func(): _play_selected_slot(idx))
	_right_footer.add_child(play_btn)

	var del_btn: Button = Button.new()
	del_btn.text = "¿CONFIRMAR BORRADO DEFINITIVO?" if _confirm_delete else "Borrar Personaje"
	del_btn.custom_minimum_size = Vector2(0.0, 36.0)
	UiTheme.style_danger_button(del_btn)
	del_btn.pressed.connect(func():
		if not _confirm_delete:
			_confirm_delete = true
			_rebuild_select_ui()
		else:
			SaveSystem.delete_character_slot(idx)
			_confirm_delete = false
			_refresh_slots_from_disk()
			_rebuild_select_ui()
			_set_status("Personaje eliminado del Slot %d." % (idx + 1)))
	_right_footer.add_child(del_btn)


func _update_preview_for_slot(slot: Dictionary) -> void:
	var occupied: bool = bool(slot["occupied"])
	if not occupied:
		_preview_visual.visible = false
		_pedestal_name.text = "Slot %d Libre" % (int(slot["index"]) + 1)
		_pedestal_sub.text = "Elegí 'Crear' para forjar un nuevo aventurero"
		_pedestal_footer.text = "Espacio disponible en tu cuenta"
		return

	_preview_visual.visible = true
	var data: Dictionary = slot["data"]
	var cname: String = str(data.get("name", "Aventurero"))
	var kit_idx: int = clampi(int(data.get("kit", 0)), 0, CLASSES.size() - 1)
	var cls: Dictionary = CLASSES[kit_idx]
	var bt: String = str(data.get("body_type", "male"))
	var g_lbl: String = "Femenino" if bt == "female" else "Masculino"
	_pedestal_name.text = cname
	_pedestal_sub.text = "%s  •  %s (%s)" % [str(cls["name"]), _race_label_for(str(data.get("head_piece", "head/Human Male"))), g_lbl]
	_pedestal_footer.text = "Praderas del Alba  •  Listo para la aventura"

	_preview_visual.set_appearance(
		"body/Body Color",
		str(data.get("head_piece", "head/Human Male")),
		str(data.get("hair_piece", "hair/Spiked")),
		bt,
		str(data.get("eyebrows_piece", "")),
		str(data.get("beard_piece", ""))
	)
	for s_name: String in CharacterVisual.SLOTS:
		_preview_visual.set_equipment(s_name, "")
	var eq: Dictionary = data.get("equipped", {})
	for eq_slot: Variant in eq.keys():
		var item_id: String = str(eq[eq_slot])
		if item_id != "":
			var vs: String = str(ItemDB.get_item(item_id).get("visual_state", ""))
			_preview_visual.set_equipment(str(eq_slot), vs)
	_apply_front_idle_pose()


# --------------------------------------------------------------- CREATE MODE


func _enter_create_mode(slot_idx: int) -> void:
	_mode = Mode.CREATE
	_creating_slot = slot_idx
	_create_gender_idx = 0
	_create_race_idx = 0
	_create_hair_idx = 1
	_create_beard_idx = 0
	_create_class_idx = 0
	_set_status("")
	_header_title.text = "CREAR PERSONAJE  —  SLOT %d" % (slot_idx + 1)
	_header_sub.text = "Personalizá nombre, género, raza, peinado y vocación inicial."
	_pedestal_holder.queue_redraw()
	_rebuild_create_ui()


func _rebuild_create_ui() -> void:
	var prev_name: String = _name_input.text if _name_input != null and is_instance_valid(_name_input) else ""
	_clear_box(_left_box)
	_clear_box(_right_box)
	_clear_box(_right_footer)

	# --- LEFT: Name, Gender, Race, Hair, Beard ---
	var n_lbl: Label = Label.new()
	n_lbl.text = "NOMBRE DEL PERSONAJE"
	n_lbl.add_theme_font_size_override("font_size", 12)
	n_lbl.add_theme_color_override("font_color", UiTheme.COL_TEXT_GOLD)
	_left_box.add_child(n_lbl)

	var name_row: HBoxContainer = HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	_left_box.add_child(name_row)

	_name_input = LineEdit.new()
	_name_input.placeholder_text = "Ej: Aldric, Valen, Kaelen..."
	_name_input.max_length = 18
	_name_input.custom_minimum_size = Vector2(0.0, 36.0)
	_name_input.text = prev_name
	_name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_input.text_changed.connect(func(new_t: String):
		var clean: String = new_t.strip_edges()
		_pedestal_name.text = clean if clean != "" else "Nuevo Héroe"
		if _name_error:
			_name_error.text = ""
			_name_error.visible = false)
	name_row.add_child(_name_input)

	var rnd_btn: Button = Button.new()
	rnd_btn.text = "Azar"
	rnd_btn.custom_minimum_size = Vector2(74.0, 36.0)
	rnd_btn.pressed.connect(func():
		var pool: Array[String] = RANDOM_NAMES_FEMALE if _create_gender_idx == 1 else RANDOM_NAMES_MALE
		var pick: String = pool[randi() % pool.size()]
		_name_input.text = pick
		_pedestal_name.text = pick
		if _name_error:
			_name_error.text = ""
			_name_error.visible = false)
	name_row.add_child(rnd_btn)

	_name_error = Label.new()
	_name_error.add_theme_font_size_override("font_size", 11)
	_name_error.add_theme_color_override("font_color", UiTheme.COL_TEXT_DANGER)
	_name_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name_error.visible = false
	_left_box.add_child(_name_error)

	_left_box.add_child(UiTheme.make_divider())

	# Gender selector
	var g_lbl: Label = Label.new()
	g_lbl.text = "GÉNERO"
	g_lbl.add_theme_font_size_override("font_size", 12)
	g_lbl.add_theme_color_override("font_color", UiTheme.COL_TEXT_GOLD)
	_left_box.add_child(g_lbl)

	var gender_row: HBoxContainer = HBoxContainer.new()
	gender_row.add_theme_constant_override("separation", 8)
	_left_box.add_child(gender_row)

	for i in GENDERS.size():
		var gb: Button = Button.new()
		gb.text = str(GENDERS[i]["label"])
		gb.custom_minimum_size = Vector2(0.0, 34.0)
		gb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiTheme.style_chip_button(gb, i == _create_gender_idx)
		var gi: int = i
		gb.pressed.connect(func():
			_create_gender_idx = gi
			if _create_gender_idx == 1:
				_create_beard_idx = 0
			_ensure_valid_hair_for_race(true)
			_rebuild_create_ui())
		gender_row.add_child(gb)

	_left_box.add_child(UiTheme.make_divider())

	# Race selector
	var r_lbl: Label = Label.new()
	r_lbl.text = "RAZA"
	r_lbl.add_theme_font_size_override("font_size", 12)
	r_lbl.add_theme_color_override("font_color", UiTheme.COL_TEXT_GOLD)
	_left_box.add_child(r_lbl)

	var race_grid: GridContainer = GridContainer.new()
	race_grid.columns = 2
	race_grid.add_theme_constant_override("h_separation", 8)
	race_grid.add_theme_constant_override("v_separation", 8)
	_left_box.add_child(race_grid)

	for i in RACES.size():
		var rb: Button = Button.new()
		rb.text = str(RACES[i]["label"])
		rb.custom_minimum_size = Vector2(0.0, 32.0)
		rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiTheme.style_chip_button(rb, i == _create_race_idx)
		var ri: int = i
		rb.pressed.connect(func():
			_create_race_idx = ri
			if not bool(RACES[_create_race_idx].get("has_beard", false)):
				_create_beard_idx = 0
			elif _create_beard_idx == 1 and not bool(RACES[_create_race_idx].get("allow_stubble", false)):
				_create_beard_idx = 0
			_ensure_valid_hair_for_race(false)
			_rebuild_create_ui())
		race_grid.add_child(rb)

	var race_desc: Label = Label.new()
	race_desc.text = str(RACES[_create_race_idx]["desc"])
	race_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	race_desc.add_theme_font_size_override("font_size", 11)
	race_desc.add_theme_color_override("font_color", UiTheme.COL_TEXT_MUTED)
	_left_box.add_child(race_desc)

	_left_box.add_child(UiTheme.make_divider())

	# Hair selector (filtered to hairstyles compatible with selected race & gender)
	var allowed_hairs: Array[int] = _allowed_hair_indices_for_race(_create_race_idx)
	var h_lbl: Label = Label.new()
	h_lbl.text = "PEINADO (%d DISPONIBLES)" % allowed_hairs.size()
	h_lbl.add_theme_font_size_override("font_size", 12)
	h_lbl.add_theme_color_override("font_color", UiTheme.COL_TEXT_GOLD)
	_left_box.add_child(h_lbl)

	if allowed_hairs.size() <= 1:
		var no_hair: Label = Label.new()
		no_hair.text = "Esta raza conserva su anatomía natural."
		no_hair.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		no_hair.add_theme_font_size_override("font_size", 11)
		no_hair.add_theme_color_override("font_color", UiTheme.COL_TEXT_MUTED)
		_left_box.add_child(no_hair)
	else:
		var hair_grid: GridContainer = GridContainer.new()
		hair_grid.columns = 2
		hair_grid.add_theme_constant_override("h_separation", 8)
		hair_grid.add_theme_constant_override("v_separation", 6)
		_left_box.add_child(hair_grid)

		for hi: int in allowed_hairs:
			var hb: Button = Button.new()
			hb.text = str(HAIRS[hi]["label"])
			hb.custom_minimum_size = Vector2(0.0, 30.0)
			hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			UiTheme.style_chip_button(hb, hi == _create_hair_idx)
			var pick_hi: int = hi
			hb.pressed.connect(func():
				_create_hair_idx = pick_hi
				_rebuild_create_ui())
			hair_grid.add_child(hb)

	# Beard selector (male characters of bearded races only)
	if _create_gender_idx == 0 and bool(RACES[_create_race_idx].get("has_beard", false)):
		_left_box.add_child(UiTheme.make_divider())
		var b_lbl: Label = Label.new()
		b_lbl.text = "BARBA"
		b_lbl.add_theme_font_size_override("font_size", 12)
		b_lbl.add_theme_color_override("font_color", UiTheme.COL_TEXT_GOLD)
		_left_box.add_child(b_lbl)

		var beard_grid: GridContainer = GridContainer.new()
		beard_grid.columns = 2
		beard_grid.add_theme_constant_override("h_separation", 8)
		beard_grid.add_theme_constant_override("v_separation", 6)
		_left_box.add_child(beard_grid)

		for bi in BEARDS.size():
			if bi == 1 and not bool(RACES[_create_race_idx].get("allow_stubble", false)):
				continue
			var bb: Button = Button.new()
			bb.text = str(BEARDS[bi]["label"])
			bb.custom_minimum_size = Vector2(0.0, 30.0)
			bb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			UiTheme.style_chip_button(bb, bi == _create_beard_idx)
			var pick_bi: int = bi
			bb.pressed.connect(func():
				_create_beard_idx = pick_bi
				_rebuild_create_ui())
			beard_grid.add_child(bb)

	# --- RIGHT: Starting Class / Vocation + Bottom-Anchored Confirm ---
	var c_lbl: Label = Label.new()
	c_lbl.text = "VOCACIÓN INICIAL"
	c_lbl.add_theme_font_size_override("font_size", 12)
	c_lbl.add_theme_color_override("font_color", UiTheme.COL_TEXT_GOLD)
	_right_box.add_child(c_lbl)
	_right_box.add_child(UiTheme.make_divider())

	for i in CLASSES.size():
		var cls: Dictionary = CLASSES[i]
		var is_sel: bool = (i == _create_class_idx)
		var card: PanelContainer = PanelContainer.new()
		var acc: Color = cls["accent"]
		card.add_theme_stylebox_override("panel",
			UiTheme.make_panel_box(
				Color(0.18, 0.16, 0.12, 0.96) if is_sel else UiTheme.COL_BG_CARD,
				acc if is_sel else Color(0.36, 0.32, 0.25, 0.75),
				2 if is_sel else 1, 6, 12))
		_right_box.add_child(card)

		var cv: VBoxContainer = VBoxContainer.new()
		cv.add_theme_constant_override("separation", 5)
		card.add_child(cv)

		var head_row: HBoxContainer = HBoxContainer.new()
		head_row.add_theme_constant_override("separation", 8)
		cv.add_child(head_row)

		var cname_lbl: Label = Label.new()
		cname_lbl.text = str(cls["name"])
		cname_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cname_lbl.add_theme_font_size_override("font_size", 15)
		cname_lbl.add_theme_color_override("font_color", acc if is_sel else UiTheme.COL_TEXT_IVORY)
		head_row.add_child(cname_lbl)

		var choose_btn: Button = Button.new()
		choose_btn.text = "Elegida" if is_sel else "Elegir"
		choose_btn.custom_minimum_size = Vector2(74.0, 28.0)
		UiTheme.style_chip_button(choose_btn, is_sel)
		var ci: int = i
		choose_btn.pressed.connect(func():
			_create_class_idx = ci
			_rebuild_create_ui())
		head_row.add_child(choose_btn)

		var role_lbl: Label = Label.new()
		role_lbl.text = str(cls["role"])
		role_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		role_lbl.add_theme_font_size_override("font_size", 11)
		role_lbl.add_theme_color_override("font_color", Color(0.86, 0.82, 0.74, 0.92))
		cv.add_child(role_lbl)

		var desc: Label = Label.new()
		desc.text = str(cls["desc"])
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 11)
		desc.add_theme_color_override("font_color", UiTheme.COL_TEXT_MUTED)
		cv.add_child(desc)

		var sk: Label = Label.new()
		sk.text = "Artes iniciales: " + str(cls["skills"])
		sk.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sk.add_theme_font_size_override("font_size", 11)
		sk.add_theme_color_override("font_color", UiTheme.COL_TEXT_GOLD)
		cv.add_child(sk)

	var note: Label = Label.new()
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.text = "Con el tiempo podrás dominar artes de cualquier otra senda sin quedar atado a tu vocación inicial."
	note.add_theme_font_size_override("font_size", 11)
	note.add_theme_color_override("font_color", UiTheme.COL_TEXT_MUTED)
	_right_box.add_child(note)

	# Bottom-anchored confirm & cancel
	_right_footer.add_child(UiTheme.make_divider())

	var finish_btn: Button = Button.new()
	finish_btn.text = "CREAR Y ENTRAR AL MUNDO"
	finish_btn.custom_minimum_size = Vector2(0.0, 48.0)
	finish_btn.add_theme_font_size_override("font_size", 15)
	UiTheme.style_primary_button(finish_btn)
	finish_btn.pressed.connect(_on_confirm_create)
	_right_footer.add_child(finish_btn)

	var cancel_btn: Button = Button.new()
	cancel_btn.text = "Cancelar"
	cancel_btn.custom_minimum_size = Vector2(0.0, 36.0)
	cancel_btn.pressed.connect(_enter_select_mode)
	_right_footer.add_child(cancel_btn)

	_update_preview_for_creator()


func _update_preview_for_creator() -> void:
	_preview_visual.visible = true
	var gender: Dictionary = GENDERS[_create_gender_idx]
	var bt: String = str(gender["body_type"])
	var race: Dictionary = RACES[_create_race_idx]
	var hair: Dictionary = HAIRS[_create_hair_idx]
	var cls: Dictionary = CLASSES[_create_class_idx]
	var head_piece: String = str(race["female_piece"]) if bt == "female" else str(race["male_piece"])
	var brow_piece: String = _eyebrows_for(race, bt)
	var beard_piece: String = str(BEARDS[_create_beard_idx]["piece"]) if (bt == "male" and bool(race.get("has_beard", false))) else ""

	var typed: String = _name_input.text.strip_edges() if _name_input != null else ""
	_pedestal_name.text = typed if typed != "" else "Nuevo Héroe"
	_pedestal_sub.text = "%s  •  %s (%s)  •  %s" % [str(cls["name"]), str(race["label"]), str(gender["label"]), str(hair["label"])]
	_pedestal_footer.text = "Forjando un nuevo aventurero  •  Slot %d" % (_creating_slot + 1)

	_preview_visual.set_appearance("body/Body Color", head_piece, str(hair["piece"]), bt, brow_piece, beard_piece)
	for s_name: String in CharacterVisual.SLOTS:
		_preview_visual.set_equipment(s_name, "")
	_preview_visual.set_equipment("armor", "longsleeve_shirt")
	_preview_visual.set_equipment("legs", "pants")
	_preview_visual.set_equipment("feet", "basic_boots")
	_preview_visual.set_equipment("weapon", str(cls["weapon"]))
	if str(cls["secondary"]) != "":
		_preview_visual.set_equipment("secondary", str(cls["secondary"]))
	_apply_front_idle_pose()


func _on_confirm_create() -> void:
	var raw_name: String = _name_input.text.strip_edges()
	if raw_name.length() < 3:
		_name_error.text = "El nombre debe tener al menos 3 caracteres."
		_name_error.visible = true
		return
	var bt: String = str(GENDERS[_create_gender_idx]["body_type"])
	var race: Dictionary = RACES[_create_race_idx]
	var head_piece: String = str(race["female_piece"]) if bt == "female" else str(race["male_piece"])
	var cls: Dictionary = CLASSES[_create_class_idx]
	var eq: Dictionary = {
		"armor": "longsleeve_shirt",
		"legs": "pants",
		"feet": "basic_boots",
		"weapon": str(cls["weapon"]),
	}
	if str(cls["secondary"]) != "":
		eq["secondary"] = str(cls["secondary"])

	var profile: Dictionary = {
		"name": raw_name,
		"body_type": bt,
		"head_piece": head_piece,
		"hair_piece": str(HAIRS[_create_hair_idx]["piece"]),
		"eyebrows_piece": _eyebrows_for(race, bt),
		"beard_piece": str(BEARDS[_create_beard_idx]["piece"]) if (bt == "male" and bool(race.get("has_beard", false))) else "",
		"kit": int(cls["kit"]),
		"equipped": eq,
	}
	if SaveSystem.create_character_in_slot(_creating_slot, profile):
		get_tree().change_scene_to_file(ZONE_SCENE)
	else:
		_name_error.text = "No se pudo guardar el personaje en este slot."
		_name_error.visible = true


# --------------------------------------------------------------- helpers


func _apply_front_idle_pose() -> void:
	_preview_visual.set_direction(CharacterFacing.Direction.SOUTH)
	_preview_visual.play(&"idle", true)


func _play_selected_slot(idx: int) -> void:
	if SaveSystem.select_slot_for_play(idx):
		get_tree().change_scene_to_file(ZONE_SCENE)


func _on_back_to_menu() -> void:
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func _clear_box(box: VBoxContainer) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()


func _sum_skills(skills_dict: Variant) -> float:
	if not (skills_dict is Dictionary):
		return 0.0
	var total: float = 0.0
	for k: Variant in (skills_dict as Dictionary).keys():
		total += float((skills_dict as Dictionary)[k])
	return total


func _race_label_for(head_piece: String) -> String:
	for r: Dictionary in RACES:
		if str(r["male_piece"]) == head_piece or str(r["female_piece"]) == head_piece:
			return str(r["label"])
	return "Humano"


func _hair_index_for(piece: String) -> int:
	for i in HAIRS.size():
		if str(HAIRS[i]["piece"]) == piece:
			return i
	return 0


func _eyebrows_for(race: Dictionary, bt: String) -> String:
	if not bool(race.get("has_eyebrows", false)):
		return ""
	return "hair/Thin Eyebrows" if bt == "female" else "hair/Thick Eyebrows"


func _allowed_hair_indices_for_race(race_idx: int) -> Array[int]:
	var key: String = "hairs_female" if _create_gender_idx == 1 else "hairs_male"
	var allowed_pieces: Array = RACES[race_idx].get(key, [""])
	var out: Array[int] = []
	for i in HAIRS.size():
		if allowed_pieces.has(str(HAIRS[i]["piece"])):
			out.append(i)
	if out.is_empty():
		out.append(0)
	return out


func _ensure_valid_hair_for_race(force_default: bool = false) -> void:
	var allowed: Array[int] = _allowed_hair_indices_for_race(_create_race_idx)
	if force_default or not allowed.has(_create_hair_idx):
		var def_key: String = "default_hair_female" if _create_gender_idx == 1 else "default_hair_male"
		var def_piece: String = str(RACES[_create_race_idx].get(def_key, ""))
		_create_hair_idx = _hair_index_for(def_piece)
