extends CanvasLayer

const PORTRAIT_VISUAL_SET := preload("res://resources/visuals/lpc_male_set.tres")

const SLOT_SHORT_LABELS := {
	"helmet": "Yelmo",
	"shoulders": "Homb.",
	"armor": "Torso",
	"arms": "Braz.",
	"wrists": "Munec.",
	"weapon": "Arma",
	"secondary": "Sec.",
	"gloves": "Guant.",
	"legs": "Piern.",
	"feet": "Botas",
}

const SLOT_DISPLAY_NAMES := {
	"helmet": "Yelmo",
	"shoulders": "Hombreras",
	"armor": "Armadura",
	"arms": "Brazales",
	"wrists": "Munequeras",
	"weapon": "Arma",
	"secondary": "Mano Sec.",
	"gloves": "Guantes",
	"legs": "Piernas",
	"feet": "Botas",
	"consumable": "Consumible",
	"material": "Material",
	"currency": "Moneda",
}

const RARITY_LABELS := {
	"common": "Comun",
	"uncommon": "Poco comun",
	"rare": "Raro",
	"epic": "Epico",
	"legendary": "Legendario",
	"mythic": "Mitico",
}

const KIT_LABELS := {
	0: "GUERRERO",
	1: "MAGO",
	2: "ARQUERO",
}

## Anatomical slot guide targets on the 316x294 paperdoll backdrop:
## slot_name -> [slot_center_in_EquipRow, body_anchor_on_hero]
const PAPERDOLL_GUIDES := {
	"helmet": [Vector2(58.0, 30.0), Vector2(146.0, 82.0)],
	"shoulders": [Vector2(58.0, 88.0), Vector2(138.0, 118.0)],
	"armor": [Vector2(58.0, 146.0), Vector2(146.0, 140.0)],
	"arms": [Vector2(58.0, 204.0), Vector2(132.0, 156.0)],
	"wrists": [Vector2(58.0, 262.0), Vector2(128.0, 174.0)],
	"weapon": [Vector2(258.0, 30.0), Vector2(182.0, 152.0)],
	"secondary": [Vector2(258.0, 88.0), Vector2(178.0, 136.0)],
	"gloves": [Vector2(258.0, 146.0), Vector2(184.0, 174.0)],
	"legs": [Vector2(258.0, 204.0), Vector2(168.0, 200.0)],
	"feet": [Vector2(258.0, 262.0), Vector2(168.0, 232.0)],
}

const COL_EMERALD := Color(0.36, 0.90, 0.54, 1.0)
const COL_CORAL := Color(0.98, 0.42, 0.38, 1.0)

# --- Top-Left Unit Frame ---
@onready var unit_frame: PanelContainer = $UnitFrame
@onready var portrait_panel: PanelContainer = $UnitFrame/Margin/HBox/PortraitPanel
@onready var portrait_clip: Control = $UnitFrame/Margin/HBox/PortraitPanel/PortraitClip
@onready var name_label: Label = $UnitFrame/Margin/HBox/RightCol/IdentityRow/NameLabel
@onready var test_badge: Label = $UnitFrame/Margin/HBox/RightCol/IdentityRow/TestBadge
@onready var gold_icon: TextureRect = $UnitFrame/Margin/HBox/RightCol/IdentityRow/GoldIcon
@onready var gold_label: Label = $UnitFrame/Margin/HBox/RightCol/IdentityRow/GoldLabel
@onready var hp_bar: ProgressBar = $UnitFrame/Margin/HBox/RightCol/HpBar
@onready var hp_text: Label = $UnitFrame/Margin/HBox/RightCol/HpBar/HpText
@onready var mana_bar: ProgressBar = $UnitFrame/Margin/HBox/RightCol/ManaBar
@onready var mana_text: Label = $UnitFrame/Margin/HBox/RightCol/ManaBar/ManaText
@onready var stamina_bar: ProgressBar = $UnitFrame/Margin/HBox/RightCol/StaminaBar
@onready var stamina_text: Label = $UnitFrame/Margin/HBox/RightCol/StaminaBar/StaminaText
@onready var style_text: Label = $UnitFrame/Margin/HBox/RightCol/StyleText

# --- Top-Right Minimap & Zone Plate ---
@onready var minimap_panel: PanelContainer = $MinimapPanel
@onready var zone_label: Label = $MinimapPanel/Margin/VBox/HeaderRow/ZoneLabel
@onready var zoom_btn: Button = $MinimapPanel/Margin/VBox/HeaderRow/ZoomBtn
@onready var minimap_view: MinimapView = $MinimapPanel/Margin/VBox/MinimapView
@onready var coords_label: Label = $MinimapPanel/Margin/VBox/FooterRow/CoordsLabel

# --- Bottom-Center WoW Action Bar, Stance Bar & Bottom-Right Micro Menu ---
@onready var stance_dock: PanelContainer = $StanceDock
@onready var kit_warrior_btn: Button = $StanceDock/Margin/KitGroup/KitWarriorBtn
@onready var kit_mage_btn: Button = $StanceDock/Margin/KitGroup/KitMageBtn
@onready var kit_archer_btn: Button = $StanceDock/Margin/KitGroup/KitArcherBtn
@onready var action_dock: PanelContainer = $ActionDock
@onready var skill_bar: SkillBar = $ActionDock/Margin/VBox/SkillBar
@onready var xp_bar: ProgressBar = $ActionDock/Margin/VBox/XpBar
@onready var level_text: Label = $ActionDock/Margin/VBox/XpBar/LevelText
@onready var micro_dock: PanelContainer = $MicroDock
@onready var inv_btn: Button = $MicroDock/Margin/SysGroup/InvBtn
@onready var skills_btn: Button = $MicroDock/Margin/SysGroup/SkillsBtn
@onready var craft_btn: Button = $MicroDock/Margin/SysGroup/CraftBtn
@onready var build_btn: Button = $MicroDock/Margin/SysGroup/BuildBtn
@onready var help_btn: Button = $MicroDock/Margin/SysGroup/HelpBtn
@onready var pause_btn: Button = $MicroDock/Margin/SysGroup/PauseBtn

# --- Spellbook & Disciplines Window (K) ---
@onready var skillbook_panel: PanelContainer = $SkillBookPanel
@onready var cap_summary_label: Label = $SkillBookPanel/Margin/VBox/HeaderRow/CapSummaryLabel
@onready var open_keybinds_btn: Button = $SkillBookPanel/Margin/VBox/HeaderRow/OpenKeybindsBtn
@onready var close_skillbook_btn: Button = $SkillBookPanel/Margin/VBox/HeaderRow/CloseSkillBookBtn
@onready var assign_banner: PanelContainer = $SkillBookPanel/Margin/VBox/AssignBanner
@onready var assign_label: Label = $SkillBookPanel/Margin/VBox/AssignBanner/HBox/AssignLabel
@onready var cancel_assign_btn: Button = $SkillBookPanel/Margin/VBox/AssignBanner/HBox/CancelAssignBtn
@onready var cap_bar: ProgressBar = $SkillBookPanel/Margin/VBox/BodySplit/LeftDisciplines/CapBar
@onready var cap_bar_label: Label = $SkillBookPanel/Margin/VBox/BodySplit/LeftDisciplines/CapBar/CapBarLabel
@onready var disciplines_list: VBoxContainer = $SkillBookPanel/Margin/VBox/BodySplit/LeftDisciplines/DiscScroll/DisciplinesList
@onready var abil_header: Label = $SkillBookPanel/Margin/VBox/BodySplit/RightAbilities/AbilHeader
@onready var abilities_list: VBoxContainer = $SkillBookPanel/Margin/VBox/BodySplit/RightAbilities/AbilScroll/AbilitiesList

# --- Keybinds Configuration Window ---
@onready var keybinds_panel: PanelContainer = $KeybindsPanel
@onready var quick_bind_btn: Button = $KeybindsPanel/Margin/VBox/HeaderRow/QuickBindBtn
@onready var reset_binds_btn: Button = $KeybindsPanel/Margin/VBox/HeaderRow/ResetBindsBtn
@onready var close_keybinds_btn: Button = $KeybindsPanel/Margin/VBox/HeaderRow/CloseKeybindsBtn
@onready var bind_status_banner: PanelContainer = $KeybindsPanel/Margin/VBox/BindStatusBanner
@onready var bind_status_label: Label = $KeybindsPanel/Margin/VBox/BindStatusBanner/BindStatusLabel
@onready var main_binds_list: VBoxContainer = $KeybindsPanel/Margin/VBox/BindsScroll/Columns/MainCol/MainBindsList
@onready var upper_binds_list: VBoxContainer = $KeybindsPanel/Margin/VBox/BindsScroll/Columns/UpperCol/UpperBindsList

# --- Floating Banner & Controls Help ---
@onready var toast_label: Label = $Toast
@onready var help_panel: PanelContainer = $HelpPanel
@onready var help: Label = $HelpPanel/Margin/VBox/Help
@onready var close_help_btn: Button = $HelpPanel/Margin/VBox/HeaderRow/CloseHelpBtn

# --- Interactive Paperdoll Inventory Panel ---
@onready var inv_panel: PanelContainer = $InvPanel
@onready var inv_title: Label = $InvPanel/Margin/VBox/HeaderRow/InvTitle
@onready var close_inv_btn: Button = $InvPanel/Margin/VBox/HeaderRow/CloseInvBtn
@onready var equip_row: Control = $InvPanel/Margin/VBox/BodySplit/LeftPaperdoll/EquipRow
@onready var paperdoll_backdrop: Control = $InvPanel/Margin/VBox/BodySplit/LeftPaperdoll/EquipRow/PaperdollBackdrop
@onready var paperdoll_clip: Control = $InvPanel/Margin/VBox/BodySplit/LeftPaperdoll/EquipRow/PaperdollClip
@onready var preview_badge: Label = $InvPanel/Margin/VBox/BodySplit/LeftPaperdoll/EquipRow/PreviewBadge
@onready var stats_panel: PanelContainer = $InvPanel/Margin/VBox/BodySplit/LeftPaperdoll/StatsPanel
@onready var stats_text: Label = $InvPanel/Margin/VBox/BodySplit/LeftPaperdoll/StatsPanel/StatsText
@onready var combat_stats_pane: PanelContainer = $InvPanel/Margin/VBox/BodySplit/CombatStatsPane
@onready var combat_stats_box: VBoxContainer = $InvPanel/Margin/VBox/BodySplit/CombatStatsPane/VBox/Scroll/CombatStatsBox
@onready var filter_all_btn: Button = $InvPanel/Margin/VBox/BodySplit/RightBag/FilterRow/FilterAllBtn
@onready var filter_gear_btn: Button = $InvPanel/Margin/VBox/BodySplit/RightBag/FilterRow/FilterGearBtn
@onready var filter_cons_btn: Button = $InvPanel/Margin/VBox/BodySplit/RightBag/FilterRow/FilterConsBtn
@onready var filter_mat_btn: Button = $InvPanel/Margin/VBox/BodySplit/RightBag/FilterRow/FilterMatBtn
@onready var inv_list: ItemList = $InvPanel/Margin/VBox/BodySplit/RightBag/InvList
@onready var inspector_panel: PanelContainer = $InvPanel/Margin/VBox/BodySplit/RightBag/InspectorPanel
@onready var inspect_icon_frame: PanelContainer = $InvPanel/Margin/VBox/BodySplit/RightBag/InspectorPanel/HBox/IconFrame
@onready var inspect_icon: TextureRect = $InvPanel/Margin/VBox/BodySplit/RightBag/InspectorPanel/HBox/IconFrame/InspectIcon
@onready var inspect_name: Label = $InvPanel/Margin/VBox/BodySplit/RightBag/InspectorPanel/HBox/InfoCol/InspectName
@onready var inspect_meta: Label = $InvPanel/Margin/VBox/BodySplit/RightBag/InspectorPanel/HBox/InfoCol/InspectMeta
@onready var inspect_stats: Label = $InvPanel/Margin/VBox/BodySplit/RightBag/InspectorPanel/HBox/InfoCol/InspectStats
@onready var inspect_action_btn: Button = $InvPanel/Margin/VBox/BodySplit/RightBag/InspectorPanel/HBox/InspectActionBtn

# --- Visual Crafting Workshop Panel ---
@onready var craft_panel: PanelContainer = $CraftPanel
@onready var craft_title: Label = $CraftPanel/Margin/VBox/HeaderRow/CraftTitle
@onready var close_craft_btn: Button = $CraftPanel/Margin/VBox/HeaderRow/CloseCraftBtn
@onready var craft_all_btn: Button = $CraftPanel/Margin/VBox/BodySplit/LeftCatalog/CraftFilterRow/CraftAllBtn
@onready var craft_gear_btn: Button = $CraftPanel/Margin/VBox/BodySplit/LeftCatalog/CraftFilterRow/CraftGearBtn
@onready var craft_pot_btn: Button = $CraftPanel/Margin/VBox/BodySplit/LeftCatalog/CraftFilterRow/CraftPotBtn
@onready var craft_list: ItemList = $CraftPanel/Margin/VBox/BodySplit/LeftCatalog/CraftList
@onready var result_card: PanelContainer = $CraftPanel/Margin/VBox/BodySplit/RightWorkbench/ResultCard
@onready var result_icon_frame: PanelContainer = $CraftPanel/Margin/VBox/BodySplit/RightWorkbench/ResultCard/HBox/ResultIconFrame
@onready var result_icon: TextureRect = $CraftPanel/Margin/VBox/BodySplit/RightWorkbench/ResultCard/HBox/ResultIconFrame/ResultIcon
@onready var result_name: Label = $CraftPanel/Margin/VBox/BodySplit/RightWorkbench/ResultCard/HBox/ResultInfo/ResultName
@onready var result_meta: Label = $CraftPanel/Margin/VBox/BodySplit/RightWorkbench/ResultCard/HBox/ResultInfo/ResultMeta
@onready var result_stats: Label = $CraftPanel/Margin/VBox/BodySplit/RightWorkbench/ResultCard/HBox/ResultInfo/ResultStats
@onready var ingredients_list: VBoxContainer = $CraftPanel/Margin/VBox/BodySplit/RightWorkbench/IngScroll/IngredientsList
@onready var craft_status_label: Label = $CraftPanel/Margin/VBox/BodySplit/RightWorkbench/CraftFooter/CraftStatusLabel
@onready var craft_all_action_btn: Button = $CraftPanel/Margin/VBox/BodySplit/RightWorkbench/CraftFooter/CraftAllActionBtn
@onready var craft_action_btn: Button = $CraftPanel/Margin/VBox/BodySplit/RightWorkbench/CraftFooter/CraftActionBtn

# --- Build Mode & Modals ---
@onready var build_panel: PanelContainer = $BuildPanel
@onready var build_categories: VBoxContainer = $BuildPanel/Margin/VBox/CategoriesScroll/Categories
@onready var build_selected_label: Label = $BuildPanel/Margin/VBox/SelectedLabel
@onready var modal_dimmer: ColorRect = $ModalDimmer
@onready var pause_panel: PanelContainer = $PausePanel
@onready var resume_button: Button = $PausePanel/Margin/VBox/ResumeButton
@onready var pause_keybinds_button: Button = $PausePanel/Margin/VBox/PauseKeybindsButton
@onready var save_button: Button = $PausePanel/Margin/VBox/SaveButton
@onready var save_quit_button: Button = $PausePanel/Margin/VBox/SaveQuitButton
@onready var quit_button: Button = $PausePanel/Margin/VBox/QuitButton
@onready var discovery_panel: PanelContainer = $DiscoveryPanel
@onready var discovery_choices: VBoxContainer = $DiscoveryPanel/Margin/VBox/Choices
@onready var discovery_dismiss_button: Button = $DiscoveryPanel/Margin/VBox/DismissButton

## Built from BuildCatalog in _ready() — one shared exclusive group for every
## kind button regardless of which category it's in.
var _build_kind_group := ButtonGroup.new()
## id -> its Button, so the 1-9 hotbar can select the same way a click would.
var _build_kind_buttons: Dictionary = {}
## Flat id order, index 0..8 == hotbar keys 1..9 (see BuildCatalog.all_ids()).
var _build_hotbar_ids: Array[String] = []

var _toast_time: float = 0.0
var _inv_open: bool = false
var _craft_open: bool = false
var _skillbook_open: bool = false
var _keybinds_open: bool = false
var _capturing_bind_slot: int = -1
var _help_open: bool = false
var _paused: bool = false
var _last_inv: Inventory = null
var _inv_ids: Array = []
var _recipe_ids: Array = []
var _player: Node = null

var _portrait_visual: CharacterVisual = null
var _portrait_sig: String = ""
var _paperdoll_visual: CharacterVisual = null
var _inv_filter: String = "all"
var _selected_bag_item_id: String = ""
var _preview_slot: String = ""
var _preview_item_id: String = ""

var _craft_filter: String = "all"
var _selected_recipe_id: String = ""

var _last_kit_idx: int = -1
var _hp_ratio: float = 1.0
var _pulse_clock: float = 0.0
var _hud_sync_timer: float = 0.0


func _ready() -> void:
	Game.player_stats_changed.connect(_on_stats)
	Game.inventory_changed.connect(_on_inv)
	Game.toast_msg.connect(_on_toast)
	Game.discovery_offered.connect(_on_discovery_offered)

	# Inventory signals
	if inv_list:
		inv_list.item_activated.connect(_on_item_activated)
		inv_list.item_selected.connect(_on_bag_item_selected)
	if equip_row:
		for node: Node in equip_row.get_children():
			if node is Button:
				var b: Button = node as Button
				var slot_name: String = str(b.name)
				b.pressed.connect(_on_equip_slot_pressed.bind(slot_name))
				b.mouse_entered.connect(_on_equip_slot_hovered.bind(slot_name))
	if paperdoll_backdrop:
		paperdoll_backdrop.draw.connect(_on_paperdoll_backdrop_draw)
	if filter_all_btn:
		filter_all_btn.pressed.connect(_set_inv_filter.bind("all"))
	if filter_gear_btn:
		filter_gear_btn.pressed.connect(_set_inv_filter.bind("gear"))
	if filter_cons_btn:
		filter_cons_btn.pressed.connect(_set_inv_filter.bind("consumable"))
	if filter_mat_btn:
		filter_mat_btn.pressed.connect(_set_inv_filter.bind("material"))
	if inspect_action_btn:
		inspect_action_btn.pressed.connect(_on_inspect_action_pressed)

	# Crafting signals
	if craft_list:
		craft_list.item_activated.connect(_on_craft_activated)
		craft_list.item_selected.connect(_on_craft_recipe_selected)
	if craft_all_btn:
		craft_all_btn.pressed.connect(_set_craft_filter.bind("all"))
	if craft_gear_btn:
		craft_gear_btn.pressed.connect(_set_craft_filter.bind("gear"))
	if craft_pot_btn:
		craft_pot_btn.pressed.connect(_set_craft_filter.bind("potion"))
	if craft_action_btn:
		craft_action_btn.pressed.connect(_on_craft_button_pressed.bind(1))
	if craft_all_action_btn:
		craft_all_action_btn.pressed.connect(_on_craft_all_pressed)

	# Close / Zoom buttons
	if close_inv_btn:
		close_inv_btn.pressed.connect(_toggle_inventory)
	if close_craft_btn:
		close_craft_btn.pressed.connect(_toggle_craft)
	if close_skillbook_btn:
		close_skillbook_btn.pressed.connect(_toggle_skillbook)
	if open_keybinds_btn:
		open_keybinds_btn.pressed.connect(_toggle_keybinds)
	if close_keybinds_btn:
		close_keybinds_btn.pressed.connect(_toggle_keybinds)
	if quick_bind_btn:
		quick_bind_btn.pressed.connect(_on_quick_bind_pressed)
	if reset_binds_btn:
		reset_binds_btn.pressed.connect(_on_reset_binds_pressed)
	if pause_keybinds_button:
		pause_keybinds_button.pressed.connect(_on_pause_keybinds_pressed)
	if cancel_assign_btn and skill_bar:
		cancel_assign_btn.pressed.connect(skill_bar.cancel_assign_skill)
	if skill_bar:
		skill_bar.assignment_changed.connect(_on_skill_bar_assignment_changed)
		skill_bar.keybinds_changed.connect(_on_skill_bar_keybinds_changed)
	if close_help_btn:
		close_help_btn.pressed.connect(_toggle_help)
	if zoom_btn and minimap_view:
		zoom_btn.pressed.connect(minimap_view.cycle_zoom)

	# Action Dock quick buttons
	if kit_warrior_btn:
		kit_warrior_btn.pressed.connect(_on_kit_button_pressed.bind(0))
	if kit_mage_btn:
		kit_mage_btn.pressed.connect(_on_kit_button_pressed.bind(1))
	if kit_archer_btn:
		kit_archer_btn.pressed.connect(_on_kit_button_pressed.bind(2))
	if inv_btn:
		inv_btn.pressed.connect(_toggle_inventory)
	if skills_btn:
		skills_btn.pressed.connect(_toggle_skillbook)
	if craft_btn:
		craft_btn.pressed.connect(_toggle_craft)
	if build_btn:
		build_btn.pressed.connect(_toggle_build_mode)
	if help_btn:
		help_btn.pressed.connect(_toggle_help)
	if pause_btn:
		pause_btn.pressed.connect(_toggle_pause)

	# Modal buttons
	if resume_button:
		resume_button.pressed.connect(_toggle_pause)
	if save_button:
		save_button.pressed.connect(_on_save_pressed)
	if save_quit_button:
		save_quit_button.pressed.connect(_on_save_and_quit_to_menu)
	if quit_button:
		quit_button.pressed.connect(_on_quit_game)
	if discovery_dismiss_button:
		discovery_dismiss_button.pressed.connect(_on_discovery_dismiss)

	_build_palette()
	_setup_live_portrait()
	_setup_live_paperdoll()

	if help:
		help.text = (
			"Combate: LMB atacar / cargar | RMB bloquear | Shift esquivar\n"
			+ "Barra: Shift + arrastrar mueve tecnicas | Click der. quita\n"
			+ "Ventanas: I personaje | K grimorio | C crafteo | B construir\n"
			+ "Mundo: G recolectar | ESC pausa y atajos de barra"
		)

	hp_bar.max_value = 100.0
	stamina_bar.max_value = 100.0
	if mana_bar:
		mana_bar.max_value = 100.0
	if xp_bar:
		xp_bar.max_value = Skills.SKILL_CAP
		xp_bar.value = 0.0

	if inv_panel:
		inv_panel.visible = false
	if craft_panel:
		craft_panel.visible = false
	if skillbook_panel:
		skillbook_panel.visible = false
	if keybinds_panel:
		keybinds_panel.visible = false
	if help_panel:
		help_panel.visible = false
	if toast_label:
		toast_label.visible = false
	if pause_panel:
		pause_panel.visible = false
	if build_panel:
		build_panel.visible = false
	if discovery_panel:
		discovery_panel.visible = false
	if modal_dimmer:
		modal_dimmer.visible = false

	_apply_fantasy_theme()
	_refresh_inv_filter_buttons()
	_refresh_craft_filter_buttons()
	_refresh_craft_list()
	_refresh_sys_buttons()
	_sync_live_hud_state()


func _setup_live_portrait() -> void:
	if portrait_clip == null:
		return
	_portrait_visual = CharacterVisual.new()
	_portrait_visual.visual_set = PORTRAIT_VISUAL_SET
	_portrait_visual.animate_idle = false
	_portrait_visual.position = Vector2(32.0, 62.0)
	_portrait_visual.scale = Vector2(1.75, 1.75)
	_portrait_visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait_clip.add_child(_portrait_visual)
	_portrait_visual.set_direction(CharacterFacing.Direction.SOUTH)


func _setup_live_paperdoll() -> void:
	if paperdoll_clip == null:
		return
	_paperdoll_visual = CharacterVisual.new()
	_paperdoll_visual.visual_set = PORTRAIT_VISUAL_SET
	_paperdoll_visual.animate_idle = false
	_paperdoll_visual.position = Vector2(88.0, 168.0)
	_paperdoll_visual.scale = Vector2(3.35, 3.35)
	_paperdoll_visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	paperdoll_clip.add_child(_paperdoll_visual)
	_paperdoll_visual.set_direction(CharacterFacing.Direction.SOUTH)


func _apply_fantasy_theme() -> void:
	var t: Theme = UiTheme.get_theme()
	for child: Node in get_children():
		if child is Control and child != build_panel:
			(child as Control).theme = t

	# HD 9-patch sculpted medieval docks & windows (loaded directly from res://assets/ui/frames/*.png)
	if unit_frame:
		unit_frame.add_theme_stylebox_override("panel", UiTheme.make_hd_dock_box(0, 0))
		OrnamentFrame.attach(unit_frame, OrnamentFrame.Style.UNIT_FRAME, Color(0.92, 0.22, 0.24, 1.0))
	if portrait_panel:
		portrait_panel.add_theme_stylebox_override("panel", UiTheme.make_recessed_box(UiTheme.COL_GOLD, 4, 0, 0))
		OrnamentFrame.attach(portrait_panel, OrnamentFrame.Style.PORTRAIT, Color(0.94, 0.22, 0.26, 1.0))
	if minimap_panel:
		minimap_panel.add_theme_stylebox_override("panel", UiTheme.make_hd_dock_box(0, 0))
	if stance_dock:
		stance_dock.add_theme_stylebox_override("panel", UiTheme.make_hd_dock_box(0, 0))
	if action_dock:
		action_dock.add_theme_stylebox_override("panel", UiTheme.make_hd_dock_box(0, 0))
		OrnamentFrame.attach(action_dock, OrnamentFrame.Style.DOCK, Color(0.92, 0.22, 0.24, 1.0))
	if micro_dock:
		micro_dock.add_theme_stylebox_override("panel", UiTheme.make_hd_dock_box(0, 0))
	if help_panel:
		help_panel.add_theme_stylebox_override("panel", UiTheme.make_hd_window_box(0, 0))
		OrnamentFrame.attach(help_panel, OrnamentFrame.Style.WINDOW, UiTheme.COL_GOLD_BRIGHT)
	if inv_panel:
		inv_panel.add_theme_stylebox_override("panel", UiTheme.make_hd_window_box(0, 0))
		OrnamentFrame.attach(inv_panel, OrnamentFrame.Style.WINDOW, Color(0.92, 0.22, 0.24, 1.0))
		var inv_vbox: Node = inv_panel.get_node_or_null("Margin/VBox")
		if inv_vbox:
			var div_inv: Control = OrnamentFrame.make_ornate_divider(Color(0.92, 0.24, 0.26, 1.0))
			inv_vbox.add_child(div_inv)
			inv_vbox.move_child(div_inv, 1)
	if craft_panel:
		craft_panel.add_theme_stylebox_override("panel", UiTheme.make_hd_window_box(0, 0))
		OrnamentFrame.attach(craft_panel, OrnamentFrame.Style.WINDOW, Color(0.96, 0.56, 0.18, 1.0))
		var craft_vbox: Node = craft_panel.get_node_or_null("Margin/VBox")
		if craft_vbox:
			var div_craft: Control = OrnamentFrame.make_ornate_divider(Color(0.96, 0.56, 0.18, 1.0))
			craft_vbox.add_child(div_craft)
			craft_vbox.move_child(div_craft, 1)
	if skillbook_panel:
		skillbook_panel.add_theme_stylebox_override("panel", UiTheme.make_hd_window_box(0, 0))
		OrnamentFrame.attach(skillbook_panel, OrnamentFrame.Style.WINDOW, Color(0.45, 0.78, 1.0, 1.0))
		var sb_vbox: Node = skillbook_panel.get_node_or_null("Margin/VBox")
		if sb_vbox:
			var div_sb: Control = OrnamentFrame.make_ornate_divider(Color(0.45, 0.78, 1.0, 1.0))
			sb_vbox.add_child(div_sb)
			sb_vbox.move_child(div_sb, 1)
	if keybinds_panel:
		keybinds_panel.add_theme_stylebox_override("panel", UiTheme.make_hd_window_box(0, 0))
		OrnamentFrame.attach(keybinds_panel, OrnamentFrame.Style.WINDOW, Color(0.38, 0.86, 1.0, 1.0))
		var kb_vbox: Node = keybinds_panel.get_node_or_null("Margin/VBox")
		if kb_vbox:
			var div_kb: Control = OrnamentFrame.make_ornate_divider(Color(0.38, 0.86, 1.0, 1.0))
			kb_vbox.add_child(div_kb)
			kb_vbox.move_child(div_kb, 1)
	if bind_status_banner:
		bind_status_banner.add_theme_stylebox_override("panel", UiTheme.make_recessed_box(UiTheme.COL_BRONZE, 6, 14, 9))
	if assign_banner:
		assign_banner.add_theme_stylebox_override("panel", UiTheme.make_recessed_box(UiTheme.COL_GOLD_BRIGHT, 6, 14, 8))
	if cap_bar:
		UiTheme.style_bar(cap_bar, Color(0.76, 0.58, 0.22, 0.96), 3)
	if combat_stats_pane:
		combat_stats_pane.add_theme_stylebox_override("panel", UiTheme.make_recessed_box(Color(0.55, 0.43, 0.22, 0.88), 6, 8, 8))
		var cs_vbox: Node = combat_stats_pane.get_node_or_null("VBox")
		if cs_vbox:
			var div_cs: Control = OrnamentFrame.make_ornate_divider(UiTheme.COL_GOLD_BRIGHT)
			cs_vbox.add_child(div_cs)
			cs_vbox.move_child(div_cs, 1)
	if stats_panel:
		stats_panel.add_theme_stylebox_override("panel", UiTheme.make_recessed_box(Color(0.58, 0.45, 0.24, 0.85), 5, 8, 5))
	if inspector_panel:
		inspector_panel.add_theme_stylebox_override("panel", UiTheme.make_recessed_box(UiTheme.COL_BRONZE, 6, 10, 8))
	if inspect_icon_frame:
		inspect_icon_frame.add_theme_stylebox_override("panel", UiTheme.make_recessed_box(UiTheme.COL_GOLD, 6, 4, 4))
	if result_card:
		result_card.add_theme_stylebox_override("panel", UiTheme.make_recessed_box(UiTheme.COL_BRONZE, 7, 10, 9))
	if result_icon_frame:
		result_icon_frame.add_theme_stylebox_override("panel", UiTheme.make_recessed_box(UiTheme.COL_GOLD, 6, 4, 4))
	if pause_panel:
		pause_panel.add_theme_stylebox_override("panel", UiTheme.make_hd_window_box(0, 0))
		OrnamentFrame.attach(pause_panel, OrnamentFrame.Style.WINDOW, Color(0.92, 0.22, 0.24, 1.0))
		var p_vbox: Node = pause_panel.get_node_or_null("Margin/VBox")
		if p_vbox:
			var div_p: Control = OrnamentFrame.make_ornate_divider(Color(0.92, 0.24, 0.26, 1.0))
			p_vbox.add_child(div_p)
			p_vbox.move_child(div_p, 1)
	if discovery_panel:
		discovery_panel.add_theme_stylebox_override("panel", UiTheme.make_hd_window_box(0, 0))
		OrnamentFrame.attach(discovery_panel, OrnamentFrame.Style.WINDOW, Color(0.38, 0.84, 1.0, 1.0))
		var d_vbox: Node = discovery_panel.get_node_or_null("Margin/VBox")
		if d_vbox:
			var div_d: Control = OrnamentFrame.make_ornate_divider(Color(0.38, 0.84, 1.0, 1.0))
			d_vbox.add_child(div_d)
			d_vbox.move_child(div_d, 1)

	# Resource & progression bars + classic WoW/IAO gilded bar ticks
	UiTheme.style_bar(hp_bar, Color(0.76, 0.15, 0.17, 0.98), 3)
	UiTheme.style_bar(mana_bar, Color(0.16, 0.46, 0.88, 0.98), 3)
	UiTheme.style_bar(stamina_bar, Color(0.17, 0.65, 0.34, 0.98), 3)
	UiTheme.style_bar(xp_bar, Color(0.82, 0.62, 0.20, 0.98), 3)
	if xp_bar:
		OrnamentFrame.attach(xp_bar, OrnamentFrame.Style.BAR_TICKS)
	if hp_bar:
		OrnamentFrame.attach(hp_bar, OrnamentFrame.Style.BAR_TICKS)

	# Floating Toast scroll banner style
	if toast_label:
		var toast_sb: StyleBoxFlat = UiTheme.make_hud_dock_box(Color(0.058, 0.068, 0.098, 0.95), UiTheme.COL_GOLD, 1, 4, 18, 6)
		toast_label.add_theme_stylebox_override("normal", toast_sb)
		toast_label.add_theme_color_override("font_color", UiTheme.COL_GOLD_BRIGHT)
		OrnamentFrame.attach(toast_label, OrnamentFrame.Style.TOAST, Color(0.92, 0.22, 0.24, 1.0))

	# Procedural HUD icons
	if gold_icon:
		gold_icon.texture = UiTheme.get_hud_icon("coin")
	if kit_warrior_btn:
		kit_warrior_btn.icon = UiTheme.get_hud_icon("sword")
		UiTheme.style_micro_button(kit_warrior_btn, false)
	if kit_mage_btn:
		kit_mage_btn.icon = UiTheme.get_hud_icon("staff")
		UiTheme.style_micro_button(kit_mage_btn, false)
	if kit_archer_btn:
		kit_archer_btn.icon = UiTheme.get_hud_icon("bow")
		UiTheme.style_micro_button(kit_archer_btn, false)
	if inv_btn:
		inv_btn.icon = UiTheme.get_hud_icon("bag")
	if skills_btn:
		skills_btn.icon = UiTheme.get_hud_icon("book")
	if craft_btn:
		craft_btn.icon = UiTheme.get_hud_icon("anvil")
	if build_btn:
		build_btn.icon = UiTheme.get_hud_icon("build")
	if pause_btn:
		pause_btn.icon = UiTheme.get_hud_icon("menu")
	if zoom_btn:
		UiTheme.style_micro_button(zoom_btn, false)
	if open_keybinds_btn:
		UiTheme.style_chip_button(open_keybinds_btn, false)
	if quick_bind_btn:
		UiTheme.style_test_button(quick_bind_btn)
	if reset_binds_btn:
		UiTheme.style_micro_button(reset_binds_btn, false)
	if cancel_assign_btn:
		UiTheme.style_danger_button(cancel_assign_btn)

	UiTheme.style_close_button(close_inv_btn)
	UiTheme.style_close_button(close_craft_btn)
	UiTheme.style_close_button(close_skillbook_btn)
	UiTheme.style_close_button(close_keybinds_btn)
	UiTheme.style_close_button(close_help_btn)

	if inspect_action_btn:
		UiTheme.style_primary_button(inspect_action_btn)
	if craft_action_btn:
		UiTheme.style_primary_button(craft_action_btn)
	if craft_all_action_btn:
		UiTheme.style_chip_button(craft_all_action_btn, true)
	if resume_button:
		UiTheme.style_primary_button(resume_button)
	if save_quit_button:
		UiTheme.style_primary_button(save_quit_button)
	if quit_button:
		UiTheme.style_danger_button(quit_button)


func _build_palette() -> void:
	if build_categories == null:
		return
	_build_hotbar_ids = BuildCatalog.all_ids()
	for cat: Array in BuildCatalog.CATEGORIES:
		var category_id: String = str(cat[0])
		var cat_meta: Dictionary = cat[1] as Dictionary
		var category_label: String = str(cat_meta.get("label", category_id))
		var ids: Array[String] = BuildCatalog.ids_in_category(category_id)
		if ids.is_empty():
			continue

		var header: Label = Label.new()
		header.add_theme_color_override("font_color", Color(0.84, 0.76, 0.56, 1.0))
		header.add_theme_font_size_override("font_size", 11)
		header.text = category_label
		build_categories.add_child(header)

		var grid: GridContainer = GridContainer.new()
		grid.columns = 5
		grid.add_theme_constant_override("h_separation", 4)
		grid.add_theme_constant_override("v_separation", 4)
		build_categories.add_child(grid)

		for id: String in ids:
			var button: Button = Button.new()
			button.custom_minimum_size = Vector2(40, 40)
			button.toggle_mode = true
			button.button_group = _build_kind_group
			button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			button.expand_icon = true
			button.tooltip_text = BuildCatalog.label_for(id)
			grid.add_child(button)
			_build_kind_buttons[id] = button
			button.toggled.connect(_on_build_kind_toggled.bind(id))
			button.icon = BuildIcons.get_icon(id)

	var first_button: Button = _build_kind_buttons.get(Game.build_selected_kind) as Button
	if first_button:
		first_button.button_pressed = true
	if build_selected_label:
		build_selected_label.text = "Seleccion: %s" % BuildCatalog.label_for(Game.build_selected_kind)


func _process(delta: float) -> void:
	if _toast_time > 0.0:
		_toast_time -= delta
		if toast_label:
			if _toast_time <= 0.0:
				toast_label.visible = false
				toast_label.modulate.a = 1.0
			elif _toast_time < 0.45:
				toast_label.modulate.a = clampf(_toast_time / 0.45, 0.0, 1.0)

	# Subtle low-HP danger pulse (<30% HP)
	if hp_bar:
		if _hp_ratio < 0.30 and _hp_ratio > 0.0:
			_pulse_clock += delta * 6.0
			var pulse: float = 0.5 + 0.5 * sin(_pulse_clock)
			hp_bar.modulate = Color(1.0, 0.82 + 0.18 * pulse, 0.82 + 0.18 * pulse, 1.0)
		elif hp_bar.modulate != Color.WHITE:
			hp_bar.modulate = Color.WHITE

	_hud_sync_timer += delta
	if _hud_sync_timer >= 0.12:
		_hud_sync_timer = 0.0
		_sync_live_hud_state()


func _sync_live_hud_state() -> void:
	var p: Node = _get_player()
	var zone: Node = Game.get_world()
	if zone_label and zone != null and "zone_name" in zone:
		zone_label.text = str(zone.get("zone_name"))
	if p == null:
		return

	if coords_label and p is Node2D:
		var pos: Vector2 = (p as Node2D).global_position
		coords_label.text = "X: %d   Y: %d" % [int(round(pos.x)), int(round(pos.y))]

	if test_badge:
		test_badge.visible = SaveSystem.test_mode
	if stance_dock:
		stance_dock.visible = SaveSystem.test_mode
	if name_label:
		var cname: String = ""
		if "character_name" in p:
			cname = str(p.get("character_name"))
		if cname != "":
			name_label.text = cname
		elif SaveSystem.test_mode:
			name_label.text = "Heroe de Prueba"
		else:
			name_label.text = "Aventurero"

	if "kit" in p:
		var k: int = int(p.get("kit"))
		if k != _last_kit_idx:
			_last_kit_idx = k
			_refresh_kit_buttons(k)

	_sync_portrait_from_player(p)


func _sync_portrait_from_player(p: Node) -> void:
	if _portrait_visual == null or not ("visual" in p):
		return
	var pv: CharacterVisual = p.get("visual") as CharacterVisual
	if pv == null:
		return
	var helm: String = str(p.call("get_equipped", "helmet")) if p.has_method("get_equipped") else ""
	var chest: String = str(p.call("get_equipped", "armor")) if p.has_method("get_equipped") else ""
	var shldr: String = str(p.call("get_equipped", "shoulders")) if p.has_method("get_equipped") else ""
	var sig: String = "%s|%s|%s|%s|%s|%s|%s|%s|%s" % [
		pv.body_piece, pv.head_piece, pv.hair_piece, pv.body_type,
		pv.eyebrows_piece, pv.beard_piece, helm, chest, shldr
	]
	if sig == _portrait_sig:
		return
	_portrait_sig = sig
	_portrait_visual.set_appearance(
		pv.body_piece, pv.head_piece, pv.hair_piece,
		pv.body_type, pv.eyebrows_piece, pv.beard_piece
	)
	for slot_name: String in ["helmet", "armor", "shoulders"]:
		var item_id: String = str(p.call("get_equipped", slot_name)) if p.has_method("get_equipped") else ""
		var vs: String = str(ItemDB.get_item(item_id).get("visual_state", "")) if item_id != "" else ""
		_portrait_visual.set_equipment(slot_name, vs)
	_portrait_visual.set_direction(CharacterFacing.Direction.SOUTH)


func _sync_paperdoll() -> void:
	if _paperdoll_visual == null:
		return
	var p: Node = _get_player()
	if p == null or not ("visual" in p):
		return
	var pv: CharacterVisual = p.get("visual") as CharacterVisual
	if pv == null:
		return
	_paperdoll_visual.set_appearance(
		pv.body_piece, pv.head_piece, pv.hair_piece,
		pv.body_type, pv.eyebrows_piece, pv.beard_piece
	)
	for slot_name: String in CharacterVisual.SLOTS:
		var item_id: String = str(p.call("get_equipped", slot_name)) if p.has_method("get_equipped") else ""
		if _preview_slot == slot_name and _preview_item_id != "":
			item_id = _preview_item_id
		var vs: String = str(ItemDB.get_item(item_id).get("visual_state", "")) if item_id != "" else ""
		_paperdoll_visual.set_equipment(slot_name, vs)
	_paperdoll_visual.set_direction(CharacterFacing.Direction.SOUTH)
	if preview_badge:
		preview_badge.visible = (_preview_slot != "" and _preview_item_id != "")
	if paperdoll_backdrop:
		paperdoll_backdrop.queue_redraw()


func _on_paperdoll_backdrop_draw() -> void:
	if paperdoll_backdrop == null:
		return
	var w: float = paperdoll_backdrop.size.x
	var h: float = paperdoll_backdrop.size.y
	# Recessed dark gothic stone alcove behind the hero
	var stage: Rect2 = Rect2(66.0, 6.0, w - 132.0, h - 12.0)
	paperdoll_backdrop.draw_rect(stage, Color(0.036, 0.042, 0.064, 0.94), true)
	paperdoll_backdrop.draw_rect(stage, Color(0.55, 0.43, 0.22, 0.85), false, 1.8)
	paperdoll_backdrop.draw_rect(stage.grow(-3.0), Color(0.86, 0.69, 0.34, 0.30), false, 1.0)

	# Gothic arch flourish crowning the pedestal alcove
	var arch_c: Vector2 = Vector2(w * 0.5, 58.0)
	paperdoll_backdrop.draw_arc(arch_c, 68.0, PI * 1.12, PI * 1.88, 32, Color(0.68, 0.53, 0.26, 0.32), 1.4, true)

	# Concentric runic floor rings under the hero's boots
	var foot_center: Vector2 = Vector2(w * 0.5, 244.0)
	paperdoll_backdrop.draw_set_transform(foot_center, 0.0, Vector2(1.0, 0.36))
	paperdoll_backdrop.draw_circle(Vector2.ZERO, 58.0, Color(0.14, 0.18, 0.24, 0.46))
	paperdoll_backdrop.draw_arc(Vector2.ZERO, 58.0, 0.0, TAU, 48, Color(0.80, 0.62, 0.30, 0.68), 2.2, true)
	paperdoll_backdrop.draw_arc(Vector2.ZERO, 40.0, 0.0, TAU, 36, Color(0.50, 0.78, 0.90, 0.38), 1.5, true)
	paperdoll_backdrop.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Subtle anatomical connector lines from each equipment slot toward the hero
	for slot_key: Variant in PAPERDOLL_GUIDES.keys():
		var sname: String = str(slot_key)
		var pts: Array = PAPERDOLL_GUIDES[slot_key] as Array
		var p_slot: Vector2 = pts[0] as Vector2
		var p_body: Vector2 = pts[1] as Vector2
		var is_target: bool = (sname == _preview_slot)
		var line_col: Color = Color(0.56, 0.92, 1.0, 0.85) if is_target else Color(0.55, 0.44, 0.26, 0.26)
		var mid: Vector2 = Vector2(lerpf(p_slot.x, p_body.x, 0.45), p_slot.y)
		paperdoll_backdrop.draw_line(p_slot, mid, line_col, 2.0 if is_target else 1.0)
		paperdoll_backdrop.draw_line(mid, p_body, line_col, 2.0 if is_target else 1.0)
		paperdoll_backdrop.draw_circle(p_body, 3.0 if is_target else 1.8, line_col)

	# Highlight ring around the target slot when previewing an equippable bag item
	if _preview_slot != "" and equip_row != null:
		var slot_btn: Control = equip_row.get_node_or_null(_preview_slot) as Control
		if slot_btn != null:
			var r: Rect2 = Rect2(slot_btn.position, slot_btn.size).grow(3.0)
			paperdoll_backdrop.draw_rect(r, Color(0.40, 0.88, 1.0, 0.22), true)
			paperdoll_backdrop.draw_rect(r, Color(0.56, 0.94, 1.0, 0.96), false, 2.0)


func _refresh_kit_buttons(active_kit: int) -> void:
	UiTheme.style_micro_button(kit_warrior_btn, active_kit == 0)
	UiTheme.style_micro_button(kit_mage_btn, active_kit == 1)
	UiTheme.style_micro_button(kit_archer_btn, active_kit == 2)


func _refresh_sys_buttons() -> void:
	UiTheme.style_micro_button(inv_btn, _inv_open)
	UiTheme.style_micro_button(skills_btn, _skillbook_open)
	UiTheme.style_micro_button(craft_btn, _craft_open)
	UiTheme.style_micro_button(build_btn, Game.build_mode)
	UiTheme.style_micro_button(help_btn, _help_open)
	UiTheme.style_micro_button(pause_btn, _paused)


func _refresh_inv_filter_buttons() -> void:
	UiTheme.style_chip_button(filter_all_btn, _inv_filter == "all")
	UiTheme.style_chip_button(filter_gear_btn, _inv_filter == "gear")
	UiTheme.style_chip_button(filter_cons_btn, _inv_filter == "consumable")
	UiTheme.style_chip_button(filter_mat_btn, _inv_filter == "material")


func _refresh_craft_filter_buttons() -> void:
	UiTheme.style_chip_button(craft_all_btn, _craft_filter == "all")
	UiTheme.style_chip_button(craft_gear_btn, _craft_filter == "gear")
	UiTheme.style_chip_button(craft_pot_btn, _craft_filter == "potion")


func _set_inv_filter(mode: String) -> void:
	_inv_filter = mode
	_refresh_inv_filter_buttons()
	if _last_inv != null:
		_refresh_inv_list(_last_inv)


func _set_craft_filter(mode: String) -> void:
	_craft_filter = mode
	_refresh_craft_filter_buttons()
	_refresh_craft_list()


func _update_modal_dimmer() -> void:
	if modal_dimmer == null:
		return
	var show_dim: bool = _paused or (discovery_panel != null and discovery_panel.visible)
	modal_dimmer.visible = show_dim


func _on_kit_button_pressed(kit_idx: int) -> void:
	if _paused or Game.build_mode:
		return
	var p: Node = _get_player()
	if p != null and p.has_method("_switch_kit_live"):
		p.call("_switch_kit_live", kit_idx)
		_last_kit_idx = kit_idx
		_refresh_kit_buttons(kit_idx)


func _input(event: InputEvent) -> void:
	# Active keybind capture from the KeybindsPanel list (accepts any key + Shift/Ctrl/Alt)
	if _capturing_bind_slot < 0:
		return
	if not (event is InputEventKey):
		return
	var kev: InputEventKey = event as InputEventKey
	if not kev.pressed or kev.echo:
		return
	var kc: int = kev.physical_keycode if kev.physical_keycode != 0 else kev.keycode
	if kc == KEY_ESCAPE:
		_capturing_bind_slot = -1
		ActionKeybinds.capturing = false
		ActionKeybinds.mark_input_consumed()
		_refresh_keybinds_panel()
		get_viewport().set_input_as_handled()
		return
	if ActionKeybinds.is_modifier_only(kc):
		return
	var slot_i: int = _capturing_bind_slot
	_capturing_bind_slot = -1
	ActionKeybinds.capturing = false
	ActionKeybinds.mark_input_consumed()
	if kc == KEY_BACKSPACE or kc == KEY_DELETE:
		ActionKeybinds.clear_binding(slot_i)
		Game.toast("Ranura %d: sin tecla" % (slot_i + 1))
	else:
		ActionKeybinds.set_binding(slot_i, kc, kev.shift_pressed, kev.ctrl_pressed, kev.alt_pressed)
		Game.toast("Ranura %d -> [%s]" % [slot_i + 1, ActionKeybinds.full_label(slot_i)])
	if skill_bar:
		skill_bar.refresh_keybind_labels()
	_refresh_keybinds_panel()
	if _skillbook_open:
		_refresh_skillbook()
	get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _capturing_bind_slot >= 0:
		return
	if skill_bar and skill_bar.is_quick_bind_mode():
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kev: InputEventKey = event as InputEventKey
		if kev.keycode == KEY_ESCAPE:
			if skill_bar and skill_bar.is_assigning():
				skill_bar.cancel_assign_skill()
			elif _keybinds_open:
				_toggle_keybinds()
			elif _inv_open:
				_toggle_inventory()
			elif _skillbook_open:
				_toggle_skillbook()
			elif _craft_open:
				_toggle_craft()
			elif _help_open:
				_toggle_help()
			elif discovery_panel and discovery_panel.visible:
				_on_discovery_dismiss()
			elif Game.build_mode:
				_toggle_build_mode()
			else:
				_toggle_pause()
			return
		if _paused:
			return
		if kev.keycode == KEY_B:
			_toggle_build_mode()
			return
		if kev.keycode == KEY_F2:
			Game.gm_mode = not Game.gm_mode
			Game.toast("GM mode ON (float + no damage, middle-click to teleport)" if Game.gm_mode else "GM mode OFF")
			return
		if Game.build_mode:
			if kev.keycode == KEY_Z and kev.ctrl_pressed:
				var zone: Node = Game.get_world()
				if zone and zone.has_method("undo_build_action"):
					Game.toast("Deshecho" if bool(zone.call("undo_build_action")) else "Nada para deshacer")
				return
			if kev.keycode == KEY_G:
				var zone: Node = Game.get_world()
				if zone and zone.has_method("generate_roof_over_walls"):
					var added: int = int(zone.call("generate_roof_over_walls"))
					if added > 0:
						Game.toast("Techo generado (%d celdas)" % added)
					elif Game.build_roof_material == "none":
						Game.toast("Techo en 'sin techo' — cambialo con R")
					else:
						Game.toast("Nada que techar")
				return
			if kev.keycode == KEY_H:
				var zone: Node = Game.get_world()
				var roof: TileMapLayer = zone.get_node_or_null("Roof") as TileMapLayer if zone else null
				if roof:
					roof.visible = not roof.visible
					Game.toast("Techo: %s" % ("visible" if roof.visible else "oculto"))
				return
			if kev.keycode == KEY_Q:
				Game.build_rotation = wrapf(Game.build_rotation - PI / 4.0, 0.0, TAU)
			elif kev.keycode == KEY_E:
				Game.build_rotation = wrapf(Game.build_rotation + PI / 4.0, 0.0, TAU)
			elif kev.keycode == KEY_T:
				Game.build_snap_to_grid = not Game.build_snap_to_grid
				Game.toast("Snap a grilla: ON" if Game.build_snap_to_grid else "Snap a grilla: OFF")
			elif kev.keycode == KEY_BRACKETLEFT or kev.keycode == KEY_BRACKETRIGHT:
				var step: int = -1 if kev.keycode == KEY_BRACKETLEFT else 1
				Game.build_brush_size = clampi(
					Game.build_brush_size + step, 1, Game.MAX_BRUSH_SIZE)
				if PaintLayer.is_paint_id(Game.build_selected_kind):
					Game.toast("Pincel: radio %dpx"
						% int(PaintLayer.radius_for(Game.build_brush_size)))
				else:
					Game.toast("Pincel: %dx%d" % [Game.build_brush_size, Game.build_brush_size])
			elif kev.keycode == KEY_R:
				var roof_labels: Dictionary = {"slate": "pizarra", "red": "teja roja", "none": "SIN TECHO"}
				match Game.build_roof_material:
					"slate": Game.build_roof_material = "red"
					"red": Game.build_roof_material = "none"
					_: Game.build_roof_material = "slate"
				Game.toast("Techo: %s" % str(roof_labels.get(Game.build_roof_material, Game.build_roof_material)))
			elif kev.keycode == KEY_Y:
				var wall_labels: Dictionary = {"stone": "piedra", "brick": "ladrillo", "plain": "lisa", "wood": "madera"}
				match Game.build_wall_material:
					"stone": Game.build_wall_material = "brick"
					"brick": Game.build_wall_material = "plain"
					"plain": Game.build_wall_material = "wood"
					_: Game.build_wall_material = "stone"
				Game.toast("Material pared: %s" % str(wall_labels.get(Game.build_wall_material, Game.build_wall_material)))
			elif kev.keycode >= KEY_1 and kev.keycode <= KEY_9:
				var idx: int = kev.keycode - KEY_1
				if idx < _build_hotbar_ids.size():
					var button: Button = _build_kind_buttons.get(_build_hotbar_ids[idx]) as Button
					if button:
						button.button_pressed = true
			return
		if kev.keycode == KEY_F1:
			Game.debug_hitboxes = not Game.debug_hitboxes
		elif kev.keycode == KEY_I:
			_toggle_inventory()
		elif kev.keycode == KEY_K:
			_toggle_skillbook()
		elif kev.keycode == KEY_C:
			_toggle_craft()


func _toggle_inventory() -> void:
	_inv_open = not _inv_open
	if _inv_open:
		_close_other_windows("inv")
	if inv_panel:
		inv_panel.visible = _inv_open
	if _inv_open:
		_preview_slot = ""
		_preview_item_id = ""
		_selected_bag_item_id = ""
		_ensure_inventory_ref()
		if _last_inv:
			_refresh_inv_list(_last_inv)
		_sync_paperdoll()
		_refresh_combat_stats()
		_clear_inspector()
	_refresh_sys_buttons()


func _toggle_craft() -> void:
	_craft_open = not _craft_open
	if _craft_open:
		_close_other_windows("craft")
	if craft_panel:
		craft_panel.visible = _craft_open
	if _craft_open:
		_ensure_inventory_ref()
		_refresh_craft_list()
	_refresh_sys_buttons()


func _toggle_skillbook() -> void:
	_skillbook_open = not _skillbook_open
	if _skillbook_open:
		_close_other_windows("skillbook")
	else:
		if skill_bar and skill_bar.is_assigning():
			skill_bar.cancel_assign_skill()
	if skillbook_panel:
		skillbook_panel.visible = _skillbook_open
	if _skillbook_open:
		_refresh_skillbook()
	_refresh_sys_buttons()


func _close_other_windows(keep: String) -> void:
	if keep != "inv" and _inv_open:
		_inv_open = false
		if inv_panel:
			inv_panel.visible = false
	if keep != "craft" and _craft_open:
		_craft_open = false
		if craft_panel:
			craft_panel.visible = false
	if keep != "skillbook" and _skillbook_open:
		_skillbook_open = false
		if skillbook_panel:
			skillbook_panel.visible = false
		if skill_bar and skill_bar.is_assigning():
			skill_bar.cancel_assign_skill()
	if keep != "keybinds" and _keybinds_open:
		_keybinds_open = false
		_capturing_bind_slot = -1
		ActionKeybinds.capturing = false
		if keybinds_panel:
			keybinds_panel.visible = false
		if skill_bar and skill_bar.is_quick_bind_mode():
			skill_bar.set_quick_bind_mode(false)


func _toggle_keybinds() -> void:
	_keybinds_open = not _keybinds_open
	if _keybinds_open:
		_close_other_windows("keybinds")
		_capturing_bind_slot = -1
		ActionKeybinds.capturing = false
	else:
		_capturing_bind_slot = -1
		ActionKeybinds.capturing = false
		if skill_bar and skill_bar.is_quick_bind_mode():
			skill_bar.set_quick_bind_mode(false)
	if keybinds_panel:
		keybinds_panel.visible = _keybinds_open
	if _keybinds_open:
		_refresh_keybinds_panel()
	_refresh_sys_buttons()


func _on_pause_keybinds_pressed() -> void:
	if _paused:
		_toggle_pause()
	if not _keybinds_open:
		_toggle_keybinds()


func _on_quick_bind_pressed() -> void:
	if skill_bar == null:
		return
	_capturing_bind_slot = -1
	var next_on: bool = not skill_bar.is_quick_bind_mode()
	skill_bar.set_quick_bind_mode(next_on)
	if next_on:
		Game.toast("Modo rapido: pasa el mouse por una ranura y presiona tu tecla")
	_refresh_keybinds_panel()


func _on_reset_binds_pressed() -> void:
	_capturing_bind_slot = -1
	ActionKeybinds.reset_defaults()
	if skill_bar:
		skill_bar.refresh_keybind_labels()
	_refresh_keybinds_panel()
	if _skillbook_open:
		_refresh_skillbook()
	Game.toast("Atajos restaurados a los valores predeterminados")


func _on_skill_bar_keybinds_changed() -> void:
	if _keybinds_open:
		_refresh_keybinds_panel()
	if _skillbook_open:
		_refresh_skillbook()


func _refresh_keybinds_panel() -> void:
	if main_binds_list == null or upper_binds_list == null:
		return
	var quick_on: bool = skill_bar != null and skill_bar.is_quick_bind_mode()
	if quick_bind_btn:
		quick_bind_btn.text = "Salir Rapido" if quick_on else "Modo Rapido"
		if quick_on:
			UiTheme.style_primary_button(quick_bind_btn)
		else:
			UiTheme.style_test_button(quick_bind_btn)

	if bind_status_label:
		if _capturing_bind_slot >= 0:
			bind_status_label.text = "Presiona una tecla o combinacion (Shift / Ctrl / Alt + tecla) para Ranura %d   •   ESC cancelar  |  Backspace limpiar" % (_capturing_bind_slot + 1)
			bind_status_label.add_theme_color_override("font_color", UiTheme.COL_GOLD_BRIGHT)
		elif quick_on:
			bind_status_label.text = "MODO RAPIDO ACTIVO: Pasa el cursor sobre cualquier ranura de la barra abajo y presiona la tecla deseada (ESC terminar)."
			bind_status_label.add_theme_color_override("font_color", UiTheme.COL_TEXT_TEST)
		else:
			bind_status_label.text = "Hace click en un atajo para reasignarlo (acepta Shift / Ctrl / Alt + tecla). Shift + arrastrar mueve tecnicas en la barra."
			bind_status_label.add_theme_color_override("font_color", Color(0.86, 0.84, 0.76, 0.96))

	for child: Node in main_binds_list.get_children():
		child.queue_free()
	for child: Node in upper_binds_list.get_children():
		child.queue_free()

	var p: Node = _get_player()
	for i in range(12):
		main_binds_list.add_child(_make_keybind_row(i, p))
	for i in range(12, 24):
		upper_binds_list.add_child(_make_keybind_row(i, p))


func _make_keybind_row(bind_idx: int, p: Node) -> PanelContainer:
	var capturing_this: bool = (_capturing_bind_slot == bind_idx)
	var row_box: PanelContainer = PanelContainer.new()
	var bcol: Color = UiTheme.COL_GOLD_BRIGHT if capturing_this else Color(0.36, 0.30, 0.22, 0.70)
	row_box.add_theme_stylebox_override("panel", UiTheme.make_recessed_box(bcol, 4, 8, 5))

	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	row_box.add_child(hb)

	# Small preview icon of whatever ability currently occupies this slot
	var sid: String = str(p.call("get_action_slot", bind_idx)) if (p != null and p.has_method("get_action_slot")) else ""
	var ic: TextureRect = TextureRect.new()
	ic.custom_minimum_size = Vector2(22.0, 22.0)
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if sid != "":
		ic.texture = SkillIcons.get_icon(sid)
	hb.add_child(ic)

	var lbl: Label = Label.new()
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 11)
	if sid != "":
		var sname: String = str(SkillDB.get_skill(sid).get("name", sid))
		lbl.text = "%d • %s" % [bind_idx + 1, sname]
		lbl.add_theme_color_override("font_color", UiTheme.COL_TEXT_IVORY)
	else:
		lbl.text = "Ranura %d" % (bind_idx + 1)
		lbl.add_theme_color_override("font_color", UiTheme.COL_TEXT_MUTED)
	lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hb.add_child(lbl)

	var bind_btn: Button = Button.new()
	bind_btn.custom_minimum_size = Vector2(96.0, 24.0)
	bind_btn.add_theme_font_size_override("font_size", 10)
	bind_btn.text = "Presiona..." if capturing_this else ActionKeybinds.full_label(bind_idx)
	UiTheme.style_chip_button(bind_btn, capturing_this)
	bind_btn.pressed.connect(_on_begin_capture_bind.bind(bind_idx))
	hb.add_child(bind_btn)

	var clr_btn: Button = Button.new()
	clr_btn.custom_minimum_size = Vector2(22.0, 24.0)
	clr_btn.add_theme_font_size_override("font_size", 10)
	clr_btn.text = "x"
	clr_btn.tooltip_text = "Quitar atajo"
	UiTheme.style_close_button(clr_btn)
	clr_btn.pressed.connect(_on_clear_bind_pressed.bind(bind_idx))
	hb.add_child(clr_btn)

	return row_box


func _on_begin_capture_bind(bind_idx: int) -> void:
	if skill_bar and skill_bar.is_quick_bind_mode():
		skill_bar.set_quick_bind_mode(false)
	_capturing_bind_slot = -1 if _capturing_bind_slot == bind_idx else bind_idx
	ActionKeybinds.capturing = (_capturing_bind_slot >= 0)
	_refresh_keybinds_panel()


func _on_clear_bind_pressed(bind_idx: int) -> void:
	_capturing_bind_slot = -1
	ActionKeybinds.clear_binding(bind_idx)
	if skill_bar:
		skill_bar.refresh_keybind_labels()
	_refresh_keybinds_panel()
	if _skillbook_open:
		_refresh_skillbook()


func _toggle_help() -> void:
	_help_open = not _help_open
	if help_panel:
		help_panel.visible = _help_open
	_refresh_sys_buttons()


func _ensure_inventory_ref() -> void:
	if _last_inv != null and is_instance_valid(_last_inv):
		return
	var p: Node = _get_player()
	if p != null and "inventory" in p:
		_last_inv = p.get("inventory") as Inventory


func _on_discovery_offered(ability_ids: Array) -> void:
	if discovery_choices == null or discovery_panel == null:
		return
	for child: Node in discovery_choices.get_children():
		child.queue_free()
	for id: Variant in ability_ids:
		var sid: String = str(id)
		var def: Dictionary = SkillDB.get_skill(sid)
		var button: Button = Button.new()
		button.custom_minimum_size = Vector2(240, 38)
		button.text = str(def.get("name", sid))
		button.icon = SkillIcons.get_icon(sid)
		button.expand_icon = true
		UiTheme.style_primary_button(button)
		button.pressed.connect(_on_discovery_choice.bind(sid))
		discovery_choices.add_child(button)
	discovery_panel.visible = true
	_update_modal_dimmer()


func _on_discovery_choice(skill_id: String) -> void:
	var p: Node = _get_player()
	if p and p.has_method("learn_ability") and bool(p.call("learn_ability", skill_id)):
		if Game.has_method("toast"):
			var def: Dictionary = SkillDB.get_skill(skill_id)
			Game.toast("Aprendida: %s" % str(def.get("name", skill_id)))
	if discovery_panel:
		discovery_panel.visible = false
	_update_modal_dimmer()
	if _skillbook_open:
		_refresh_skillbook()


func _on_discovery_dismiss() -> void:
	if discovery_panel:
		discovery_panel.visible = false
	_update_modal_dimmer()
	if _skillbook_open:
		_refresh_skillbook()


func _toggle_pause() -> void:
	_paused = not _paused
	get_tree().paused = _paused
	if pause_panel:
		pause_panel.visible = _paused
	_update_modal_dimmer()
	_refresh_sys_buttons()


func _toggle_build_mode() -> void:
	Game.build_mode = not Game.build_mode
	if build_panel:
		build_panel.visible = Game.build_mode
	if Game.build_mode:
		Game.build_rotation = 0.0
	else:
		var player: Node = Game.get_local_player()
		if player and ("camera" in player) and player.get("camera") != null:
			var cam: Camera2D = player.get("camera") as Camera2D
			if cam:
				cam.zoom = Vector2(1.0, 1.0)
	_refresh_sys_buttons()


func _on_build_kind_toggled(is_pressed: bool, kind: String) -> void:
	if not is_pressed:
		return
	Game.build_selected_kind = kind
	if build_selected_label:
		build_selected_label.text = "Seleccion: %s" % BuildCatalog.label_for(kind)
	var effective: int = RoadAutotiler.brush_size_for(kind, Game.build_brush_size)
	if effective > Game.build_brush_size:
		Game.toast("Camino auto: minimo %dx%d — los caminos necesitan 2 celdas de ancho"
			% [effective, effective])


func _on_save_pressed() -> void:
	Game.toast("Partida guardada" if SaveSystem.save_game() else "No se pudo guardar")


func _on_save_and_quit_to_menu() -> void:
	SaveSystem.save_game()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")


func _on_quit_game() -> void:
	get_tree().quit()


func _on_toast(text: String) -> void:
	if toast_label:
		toast_label.text = text
		toast_label.modulate.a = 1.0
		toast_label.visible = true
		_toast_time = 2.4


func _on_inv(inv: Inventory) -> void:
	_last_inv = inv
	if _inv_open:
		_refresh_inv_list(inv)
		_sync_paperdoll()
	if _craft_open:
		_refresh_craft_list()
	_portrait_sig = ""


func _get_player() -> Node:
	if _player and is_instance_valid(_player):
		return _player
	_player = Game.get_local_player()
	return _player


# ==============================================================================
# INTERACTIVE PAPERDOLL INVENTORY & ITEM INSPECTOR
# ==============================================================================

func _on_bag_item_selected(index: int) -> void:
	if index < 0 or index >= _inv_ids.size():
		return
	var item_id: String = str(_inv_ids[index])
	_selected_bag_item_id = item_id
	var def: Dictionary = ItemDB.get_item(item_id)
	var itype: String = str(def.get("type", ""))
	if DataIntegrity.EQUIPPABLE_TYPES.has(itype):
		_preview_slot = itype
		_preview_item_id = item_id
	else:
		_preview_slot = ""
		_preview_item_id = ""
	_sync_paperdoll()
	_show_inspector(item_id, false)


func _on_equip_slot_hovered(slot: String) -> void:
	var p: Node = _get_player()
	if p == null or not p.has_method("get_equipped"):
		return
	var equipped_id: String = str(p.call("get_equipped", slot))
	if equipped_id == "":
		return
	_preview_slot = ""
	_preview_item_id = ""
	_sync_paperdoll()
	_show_inspector(equipped_id, true)


func _clear_inspector() -> void:
	if inspect_icon:
		inspect_icon.texture = null
	if inspect_icon_frame:
		inspect_icon_frame.add_theme_stylebox_override("panel", UiTheme.make_recessed_box(UiTheme.COL_BRONZE, 6, 4, 4))
	if inspect_name:
		inspect_name.text = "Selecciona un objeto"
		inspect_name.add_theme_color_override("font_color", UiTheme.COL_TEXT_GOLD)
	if inspect_meta:
		inspect_meta.text = "Click en la bolsa para probarlo en el personaje"
	if inspect_stats:
		inspect_stats.text = ""
	if inspect_action_btn:
		inspect_action_btn.visible = false


func _show_inspector(item_id: String, is_equipped: bool) -> void:
	var def: Dictionary = ItemDB.get_item(item_id)
	var rarity_key: String = str(def.get("rarity", "common"))
	var rcol: Color = ItemIcons.rarity_color(item_id)
	var itype: String = str(def.get("type", ""))

	if inspect_icon:
		inspect_icon.texture = ItemIcons.get_icon(item_id)
	if inspect_icon_frame:
		inspect_icon_frame.add_theme_stylebox_override("panel", UiTheme.make_recessed_box(rcol, 6, 4, 4))
	if inspect_name:
		inspect_name.text = ItemDB.display_name(item_id)
		inspect_name.add_theme_color_override("font_color", rcol)
	if inspect_meta:
		var slot_lbl: String = str(SLOT_DISPLAY_NAMES.get(itype, itype.capitalize()))
		var rar_lbl: String = str(RARITY_LABELS.get(rarity_key, rarity_key.capitalize()))
		var tag: String = "Equipado — Click en slot para quitar" if is_equipped else "%s  •  %s" % [rar_lbl, slot_lbl]
		inspect_meta.text = tag
	if inspect_stats:
		inspect_stats.text = _item_compare_line(item_id, is_equipped)

	if inspect_action_btn:
		if is_equipped:
			inspect_action_btn.visible = false
		elif DataIntegrity.EQUIPPABLE_TYPES.has(itype):
			inspect_action_btn.visible = true
			inspect_action_btn.text = "Equipar"
		elif ItemDB.is_consumable(item_id):
			inspect_action_btn.visible = true
			inspect_action_btn.text = "Usar"
		else:
			inspect_action_btn.visible = false


func _item_compare_line(item_id: String, is_equipped: bool) -> String:
	var def: Dictionary = ItemDB.get_item(item_id)
	var itype: String = str(def.get("type", ""))
	var cur_def: Dictionary = {}
	if not is_equipped and DataIntegrity.EQUIPPABLE_TYPES.has(itype):
		var p: Node = _get_player()
		if p != null and p.has_method("get_equipped"):
			var cur_id: String = str(p.call("get_equipped", itype))
			if cur_id != "":
				cur_def = ItemDB.get_item(cur_id)

	var bits: Array[String] = []
	var fields: Array[Array] = [
		["dmg_bonus", "DMG"],
		["spell_bonus", "HECHIZO"],
		["defense_bonus", "DEF"],
		["heal", "CURA HP"],
		["restore_mana", "MANA"],
	]
	for f: Array in fields:
		var key: String = str(f[0])
		var lbl: String = str(f[1])
		var val: float = float(def.get(key, 0.0))
		var cur_val: float = float(cur_def.get(key, 0.0))
		if val != 0.0:
			var entry: String = "+%d %s" % [int(round(val)), lbl]
			if not cur_def.is_empty():
				var diff: int = int(round(val - cur_val))
				if diff > 0:
					entry += " (+%d)" % diff
				elif diff < 0:
					entry += " (%d)" % diff
			bits.append(entry)
	var gold_val: int = int(def.get("value", 0))
	bits.append("%d oro" % gold_val)
	return "   •   ".join(bits)


func _on_inspect_action_pressed() -> void:
	if _selected_bag_item_id == "":
		return
	for i in range(_inv_ids.size()):
		if str(_inv_ids[i]) == _selected_bag_item_id:
			_on_item_activated(i)
			return


func _on_item_activated(index: int) -> void:
	if index < 0 or index >= _inv_ids.size():
		return
	var item_id: String = str(_inv_ids[index])
	var p: Node = _get_player()
	if p == null:
		return
	if ItemDB.is_weapon(item_id):
		p.call("equip_weapon", item_id)
	elif ItemDB.is_armor(item_id):
		p.call("equip_armor", item_id)
	elif ItemDB.is_helmet(item_id):
		p.call("equip_helmet", item_id)
	elif ItemDB.is_legs(item_id):
		p.call("equip_legs", item_id)
	elif ItemDB.is_feet(item_id):
		p.call("equip_feet", item_id)
	elif ItemDB.is_arms(item_id):
		p.call("equip_arms", item_id)
	elif ItemDB.is_gloves(item_id):
		p.call("equip_gloves", item_id)
	elif ItemDB.is_shoulders(item_id):
		p.call("equip_shoulders", item_id)
	elif ItemDB.is_wrists(item_id):
		p.call("equip_wrists", item_id)
	elif ItemDB.is_secondary(item_id):
		p.call("equip_secondary", item_id)
	elif ItemDB.is_consumable(item_id):
		p.call("use_consumable", item_id)
	else:
		if Game.has_method("toast"):
			Game.toast("No se puede usar: %s" % ItemDB.display_name(item_id))
	_preview_slot = ""
	_preview_item_id = ""
	_selected_bag_item_id = ""
	_refresh_inv_list(_last_inv)
	_sync_paperdoll()
	_clear_inspector()
	_portrait_sig = ""


func _on_equip_slot_pressed(slot: String) -> void:
	var p: Node = _get_player()
	if p == null or not p.has_method("unequip"):
		return
	if bool(p.call("unequip", slot)):
		_preview_slot = ""
		_preview_item_id = ""
		_refresh_inv_list(_last_inv)
		_sync_paperdoll()
		_clear_inspector()
		_portrait_sig = ""


func _refresh_equip_slots() -> void:
	if equip_row == null:
		return
	var p: Node = _get_player()
	for node: Node in equip_row.get_children():
		if not (node is Button):
			continue
		var button: Button = node as Button
		var slot: String = str(button.name)
		var item_id: String = ""
		if p and p.has_method("get_equipped"):
			item_id = str(p.call("get_equipped", slot))
		if item_id == "":
			button.icon = null
			button.text = str(SLOT_SHORT_LABELS.get(slot, "-"))
			button.disabled = true
			button.tooltip_text = "%s — vacio" % str(SLOT_DISPLAY_NAMES.get(slot, slot.capitalize()))
			button.modulate = Color(1.0, 1.0, 1.0, 0.65)
			button.add_theme_stylebox_override("disabled", UiTheme.make_recessed_box(Color(0.35, 0.30, 0.22, 0.72), 6, 3, 3))
		else:
			var rarity_col: Color = ItemIcons.rarity_color(item_id)
			button.icon = ItemIcons.get_icon(item_id)
			button.text = ""
			button.disabled = false
			button.tooltip_text = "%s\n%s\nClick para desequipar" % [
				ItemDB.display_name(item_id), _item_stat_line(item_id)]
			button.modulate = Color.WHITE
			button.add_theme_stylebox_override("normal", UiTheme.make_button_box(Color(0.085, 0.10, 0.145, 0.96), rarity_col, 2, 6, 4, 4))
			button.add_theme_stylebox_override("hover", UiTheme.make_button_box(Color(0.15, 0.17, 0.24, 0.98), rarity_col.lightened(0.28), 2, 6, 4, 4))


func _item_stat_line(item_id: String) -> String:
	var def: Dictionary = ItemDB.get_item(item_id)
	var bits: Array[String] = []
	var stat_fields: Array[Array] = [
		["dmg_bonus", "+%s dmg"],
		["spell_bonus", "+%s spell"],
		["defense_bonus", "+%s def"],
		["heal", "+%s hp"],
		["restore_mana", "+%s mp"],
	]
	for field: Array in stat_fields:
		var key: String = str(field[0])
		var fmt: String = str(field[1])
		var v: float = float(def.get(key, 0.0))
		if v != 0.0:
			bits.append(fmt % str(int(v)))
	bits.append("%s · %d oro" % [str(def.get("rarity", "common")), int(def.get("value", 0))])
	return "  ".join(bits)


func _matches_inv_filter(item_id: String) -> bool:
	if _inv_filter == "all":
		return true
	var itype: String = str(ItemDB.get_item(item_id).get("type", ""))
	if _inv_filter == "gear":
		return DataIntegrity.EQUIPPABLE_TYPES.has(itype)
	if _inv_filter == "consumable":
		return ItemDB.is_consumable(item_id)
	if _inv_filter == "material":
		return itype == "material" or itype == "currency"
	return true


func _refresh_inv_list(inv: Inventory) -> void:
	if inv_list == null or inv == null:
		return
	_refresh_equip_slots()
	inv_list.clear()
	_inv_ids.clear()
	var p: Node = _get_player()
	if inv_title:
		inv_title.text = "Hoja de Personaje e Inventario — %d oro" % inv.gold

	if stats_text:
		var reduction: float = 0.0
		var dmg: float = 0.0
		var spell: float = 0.0
		if p:
			if p.has_method("defense_reduction"):
				reduction = float(p.call("defense_reduction"))
			if p.has_method("_melee_base_damage") and p.has_method("_weapon_dmg_bonus"):
				dmg = float(p.call("_melee_base_damage")) + float(p.call("_weapon_dmg_bonus"))
			if p.has_method("_weapon_spell_bonus"):
				spell = float(p.call("_weapon_spell_bonus"))
		var sline: String = "DMG %d   |   ARMOR %d%%" % [int(round(dmg)), int(round(reduction * 100.0))]
		if spell > 0.0:
			sline += "   |   SP +%d" % int(round(spell))
		stats_text.text = sline
	_refresh_combat_stats()

	for s: Dictionary in inv.get_filled_slots():
		var id: String = str(s.get("id", ""))
		if not _matches_inv_filter(id):
			continue
		var amt: int = int(s.get("amount", 0))
		var item_name: String = ItemDB.display_name(id)
		_inv_ids.append(id)
		var short_name: String = item_name if item_name.length() <= 10 else item_name.substr(0, 9) + "."
		var label: String = "%s x%d" % [short_name, amt] if amt > 1 else short_name
		var idx: int = inv_list.add_item(label, ItemIcons.get_icon(id))
		inv_list.set_item_custom_fg_color(idx, ItemIcons.rarity_color(id))
		inv_list.set_item_tooltip(idx, "%s%s\n%s" % [
			item_name, (" (x%d)" % amt) if amt > 1 else "", _item_stat_line(id)
		])


## Populates the WoW-like Combat Stats sheet from Player.get_combat_stats().
## Data-driven by sections so any future stat (Crit %, Haste, Lifesteal,
## Resistances, etc.) shows up cleanly with hover tooltips automatically.
func _refresh_combat_stats() -> void:
	if combat_stats_box == null:
		return
	for child: Node in combat_stats_box.get_children():
		child.queue_free()
	var p: Node = _get_player()
	if p == null or not p.has_method("get_combat_stats"):
		return
	var sections: Array = p.call("get_combat_stats") as Array
	for sec_idx in range(sections.size()):
		var sec: Dictionary = sections[sec_idx] as Dictionary
		var sec_title: String = str(sec.get("section", ""))
		var hdr: Label = Label.new()
		hdr.text = sec_title
		hdr.add_theme_font_size_override("font_size", 10)
		hdr.add_theme_color_override("font_color", UiTheme.COL_GOLD)
		if sec_idx > 0:
			var sp: Control = Control.new()
			sp.custom_minimum_size = Vector2(0.0, 4.0)
			combat_stats_box.add_child(sp)
		combat_stats_box.add_child(hdr)

		var rows: Array = sec.get("rows", []) as Array
		for r_idx in range(rows.size()):
			var row_data: Dictionary = rows[r_idx] as Dictionary
			var row_bg: PanelContainer = PanelContainer.new()
			var bg_col: Color = Color(0.08, 0.092, 0.13, 0.65) if (r_idx % 2 == 0) else Color(0.055, 0.064, 0.092, 0.45)
			var sb: StyleBoxFlat = StyleBoxFlat.new()
			sb.bg_color = bg_col
			sb.set_corner_radius_all(4)
			sb.content_margin_left = 10
			sb.content_margin_right = 10
			sb.content_margin_top = 5
			sb.content_margin_bottom = 5
			row_bg.add_theme_stylebox_override("panel", sb)
			row_bg.tooltip_text = str(row_data.get("tooltip", ""))
			combat_stats_box.add_child(row_bg)

			var hb: HBoxContainer = HBoxContainer.new()
			hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row_bg.add_child(hb)

			var lbl: Label = Label.new()
			lbl.text = str(row_data.get("label", ""))
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.add_theme_font_size_override("font_size", 11)
			lbl.add_theme_color_override("font_color", UiTheme.COL_TEXT_MUTED)
			lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hb.add_child(lbl)

			var val: Label = Label.new()
			val.text = str(row_data.get("value", ""))
			val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			val.add_theme_font_size_override("font_size", 11)
			var boosted: bool = bool(row_data.get("boosted", false))
			val.add_theme_color_override("font_color", COL_EMERALD if boosted else UiTheme.COL_TEXT_IVORY)
			val.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hb.add_child(val)


# ==============================================================================
# VISUAL CRAFTING WORKSHOP (ICONS + 0/3 INGREDIENT CARDS + PROGRESS)
# ==============================================================================

func _matches_craft_filter(recipe: Dictionary) -> bool:
	if _craft_filter == "all":
		return true
	var out_id: String = str(recipe.get("output_id", ""))
	if _craft_filter == "gear":
		var itype: String = str(ItemDB.get_item(out_id).get("type", ""))
		return DataIntegrity.EQUIPPABLE_TYPES.has(itype)
	if _craft_filter == "potion":
		return ItemDB.is_consumable(out_id)
	return true


func _max_craftable(recipe: Dictionary, inv: Inventory) -> int:
	if inv == null:
		return 0
	var inputs: Dictionary = recipe.get("inputs", {}) as Dictionary
	if inputs.is_empty():
		return 0
	var limit: int = 999
	for mat_key: Variant in inputs.keys():
		var mat_id: String = str(mat_key)
		var need: int = maxi(1, int(inputs[mat_key]))
		var have: int = inv.count_item(mat_id)
		limit = mini(limit, have / need)
	return maxi(0, limit)


func _refresh_craft_list() -> void:
	if craft_list == null:
		return
	_ensure_inventory_ref()
	craft_list.clear()
	_recipe_ids.clear()

	var selected_row: int = -1
	for recipe: Dictionary in CraftDB.get_recipes():
		if not _matches_craft_filter(recipe):
			continue
		var rid: String = str(recipe.get("id", ""))
		var out_id: String = str(recipe.get("output_id", ""))
		var can_make: int = _max_craftable(recipe, _last_inv)
		var rname: String = ItemDB.display_name(out_id)
		var row_label: String = "%s  [x%d]" % [rname, can_make] if can_make > 0 else rname
		var idx: int = craft_list.add_item(row_label, ItemIcons.get_icon(out_id))
		if can_make > 0:
			craft_list.set_item_custom_fg_color(idx, ItemIcons.rarity_color(out_id))
		else:
			craft_list.set_item_custom_fg_color(idx, Color(0.55, 0.54, 0.52, 0.78))
		_recipe_ids.append(rid)
		if rid == _selected_recipe_id:
			selected_row = idx

	if selected_row < 0 and _recipe_ids.size() > 0:
		selected_row = 0
		_selected_recipe_id = str(_recipe_ids[0])
	if selected_row >= 0:
		craft_list.select(selected_row)
		_refresh_craft_workbench(_selected_recipe_id)
	else:
		_selected_recipe_id = ""
		_clear_craft_workbench()


func _on_craft_recipe_selected(index: int) -> void:
	if index < 0 or index >= _recipe_ids.size():
		return
	_selected_recipe_id = str(_recipe_ids[index])
	_refresh_craft_workbench(_selected_recipe_id)


func _clear_craft_workbench() -> void:
	if result_icon:
		result_icon.texture = null
	if result_name:
		result_name.text = "Sin recetas"
	if result_meta:
		result_meta.text = ""
	if result_stats:
		result_stats.text = ""
	if ingredients_list:
		for child: Node in ingredients_list.get_children():
			child.queue_free()
	if craft_action_btn:
		craft_action_btn.disabled = true
	if craft_all_action_btn:
		craft_all_action_btn.visible = false
	if craft_status_label:
		craft_status_label.text = ""


func _refresh_craft_workbench(recipe_id: String) -> void:
	var recipe: Dictionary = CraftDB.get_recipe(recipe_id)
	if recipe.is_empty():
		_clear_craft_workbench()
		return
	_ensure_inventory_ref()

	var out_id: String = str(recipe.get("output_id", ""))
	var out_amt: int = int(recipe.get("output_amount", 1))
	var out_def: Dictionary = ItemDB.get_item(out_id)
	var rcol: Color = ItemIcons.rarity_color(out_id)
	var rarity_key: String = str(out_def.get("rarity", "common"))
	var itype: String = str(out_def.get("type", ""))

	if result_icon:
		result_icon.texture = ItemIcons.get_icon(out_id)
	if result_icon_frame:
		result_icon_frame.add_theme_stylebox_override("panel", UiTheme.make_recessed_box(rcol, 6, 4, 4))
	if result_name:
		result_name.text = "%s%s" % [ItemDB.display_name(out_id), ("  x%d" % out_amt) if out_amt > 1 else ""]
		result_name.add_theme_color_override("font_color", rcol)
	if result_meta:
		result_meta.text = "%s  •  %s" % [
			str(RARITY_LABELS.get(rarity_key, rarity_key.capitalize())),
			str(SLOT_DISPLAY_NAMES.get(itype, itype.capitalize()))
		]
	if result_stats:
		result_stats.text = _item_compare_line(out_id, true)

	# Rebuild visual Ingredient Cards with icons, 0/3 counters, and progress bars
	if ingredients_list:
		for child: Node in ingredients_list.get_children():
			child.queue_free()
		var inputs: Dictionary = recipe.get("inputs", {}) as Dictionary
		for mat_key: Variant in inputs.keys():
			var mat_id: String = str(mat_key)
			var need: int = maxi(1, int(inputs[mat_key]))
			var have: int = _last_inv.count_item(mat_id) if _last_inv != null else 0
			ingredients_list.add_child(_make_ingredient_card(mat_id, have, need))

	var max_make: int = _max_craftable(recipe, _last_inv)
	if craft_action_btn:
		craft_action_btn.disabled = (max_make <= 0)
		craft_action_btn.text = "Forjar" if max_make > 0 else "Sin mats"
	if craft_all_action_btn:
		craft_all_action_btn.visible = (max_make > 1)
		craft_all_action_btn.text = "Forjar x%d" % max_make
	if craft_status_label:
		if max_make > 0:
			craft_status_label.text = "Puedes forjar hasta %d" % max_make
			craft_status_label.add_theme_color_override("font_color", COL_EMERALD)
		else:
			craft_status_label.text = "Faltan ingredientes"
			craft_status_label.add_theme_color_override("font_color", COL_CORAL)


func _make_ingredient_card(mat_id: String, have: int, need: int) -> PanelContainer:
	var ok: bool = have >= need
	var card: PanelContainer = PanelContainer.new()
	var border_col: Color = Color(0.28, 0.72, 0.44, 0.90) if ok else Color(0.74, 0.28, 0.26, 0.85)
	card.add_theme_stylebox_override("panel", UiTheme.make_recessed_box(border_col, 6, 12, 9))

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)

	# Framed real ingredient icon
	var icon_box: PanelContainer = PanelContainer.new()
	icon_box.custom_minimum_size = Vector2(40, 40)
	icon_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_box.add_theme_stylebox_override("panel", UiTheme.make_recessed_box(ItemIcons.rarity_color(mat_id), 5, 3, 3))
	row.add_child(icon_box)

	var icon_rect: TextureRect = TextureRect.new()
	icon_rect.texture = ItemIcons.get_icon(mat_id)
	icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon_rect.custom_minimum_size = Vector2(32, 32)
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_box.add_child(icon_rect)

	# Name + slim completion bar
	var mid: VBoxContainer = VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mid.add_theme_constant_override("separation", 4)
	row.add_child(mid)

	var name_lbl: Label = Label.new()
	name_lbl.text = ItemDB.display_name(mat_id)
	name_lbl.add_theme_font_size_override("font_size", 12)
	name_lbl.add_theme_color_override("font_color", UiTheme.COL_TEXT_IVORY if ok else Color(0.86, 0.78, 0.76, 0.92))
	mid.add_child(name_lbl)

	var pbar: ProgressBar = ProgressBar.new()
	pbar.custom_minimum_size = Vector2(0, 7)
	pbar.max_value = float(need)
	pbar.value = float(mini(have, need))
	pbar.show_percentage = false
	UiTheme.style_bar(pbar, Color(0.22, 0.76, 0.42, 0.96) if ok else Color(0.82, 0.34, 0.28, 0.96), 2)
	mid.add_child(pbar)

	# Crisp right-aligned count badge (e.g. "0 / 4" in red or "4 / 4" in green)
	var count_lbl: Label = Label.new()
	count_lbl.text = "%d / %d" % [have, need]
	count_lbl.custom_minimum_size = Vector2(54, 0)
	count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	count_lbl.add_theme_font_size_override("font_size", 14)
	count_lbl.add_theme_color_override("font_color", COL_EMERALD if ok else COL_CORAL)
	row.add_child(count_lbl)

	return card


func _on_craft_activated(index: int) -> void:
	if index < 0 or index >= _recipe_ids.size():
		return
	_selected_recipe_id = str(_recipe_ids[index])
	_on_craft_button_pressed(1)


func _on_craft_button_pressed(times: int) -> void:
	if _selected_recipe_id == "":
		return
	var p: Node = _get_player()
	if p == null or not p.has_method("try_craft"):
		return
	for _i in range(maxi(1, times)):
		p.call("try_craft", _selected_recipe_id)
	_ensure_inventory_ref()
	if _inv_open and _last_inv:
		_refresh_inv_list(_last_inv)
	_refresh_craft_list()


func _on_craft_all_pressed() -> void:
	if _selected_recipe_id == "":
		return
	_ensure_inventory_ref()
	var recipe: Dictionary = CraftDB.get_recipe(_selected_recipe_id)
	var count: int = _max_craftable(recipe, _last_inv)
	if count > 0:
		_on_craft_button_pressed(count)


# ==============================================================================
# SPELLBOOK & DISCIPLINES WINDOW (K) — ZEIGARNIK PROGRESS + WOW BAR ASSIGNMENT
# ==============================================================================

const COMBAT_DISCIPLINES: Array[String] = ["heavy_swords", "spellcraft", "archery"]
const TRADE_DISCIPLINES: Array[String] = ["woodcutting", "mining", "blacksmithing"]
const DISCOVERY_DISCIPLINES: Array[String] = ["heavy_swords", "spellcraft", "archery"]
const DISCOVERY_MILESTONES: Array[float] = [25.0, 50.0, 75.0]

const KIT_TAG_LABELS := {
	"warrior": "Guerrero",
	"mage": "Mago",
	"archer": "Arquero",
	"": "Hibrida",
}


func _on_skill_bar_assignment_changed() -> void:
	_update_assign_banner()
	if _skillbook_open:
		_refresh_skillbook()


func _update_assign_banner() -> void:
	if assign_banner == null or skill_bar == null:
		return
	var active: bool = skill_bar.is_assigning()
	assign_banner.visible = active
	if active and assign_label:
		var sid: String = skill_bar.assigning_skill_id()
		var sname: String = str(SkillDB.get_skill(sid).get("name", sid))
		assign_label.text = "Colocando %s — Elegi una ranura en tu barra de accion (ESC cancelar)" % sname


func _refresh_skillbook() -> void:
	var p: Node = _get_player()
	_update_assign_banner()
	if p == null:
		return
	var prog: Skills = p.get("progression") as Skills
	var total_pts: float = prog.total_points() if prog != null else 0.0
	if cap_summary_label:
		cap_summary_label.text = "Maestria Total: %.0f / %.0f" % [total_pts, Skills.TOTAL_CAP]
	if cap_bar:
		cap_bar.max_value = Skills.TOTAL_CAP
		cap_bar.value = total_pts
	if cap_bar_label:
		cap_bar_label.text = "Maestria Total  %.1f / %.0f" % [total_pts, Skills.TOTAL_CAP]

	# 1. Left column: Disciplines progression + next mastery revelation countdown
	if disciplines_list:
		for child: Node in disciplines_list.get_children():
			child.queue_free()
		_add_discipline_section("COMBATE", COMBAT_DISCIPLINES, prog)
		_add_discipline_section("OFICIOS Y RECOLECCION", TRADE_DISCIPLINES, prog)

	# 2. Right column: Known Abilities + locked mysteries
	if abilities_list:
		for child: Node in abilities_list.get_children():
			child.queue_free()
		var known: Array = p.get("known_abilities") as Array if "known_abilities" in p else []
		var total_skills_count: int = SkillDB.SKILLS.size()
		if abil_header:
			abil_header.text = "TECNICAS CONOCIDAS: %d / %d   (click derecho en barra para quitar)" % [known.size(), total_skills_count]

		for raw_id: Variant in known:
			var sid: String = str(raw_id)
			abilities_list.add_child(_make_ability_card(sid, p))

		var undiscovered: int = 0
		for raw_k: Variant in SkillDB.SKILLS.keys():
			if not known.has(str(raw_k)):
				undiscovered += 1
		if undiscovered > 0:
			var teaser: PanelContainer = PanelContainer.new()
			teaser.add_theme_stylebox_override("panel", UiTheme.make_recessed_box(Color(0.42, 0.36, 0.28, 0.72), 6, 14, 12))
			var tv: VBoxContainer = VBoxContainer.new()
			tv.add_theme_constant_override("separation", 5)
			teaser.add_child(tv)
			var t1: Label = Label.new()
			t1.text = "Secretos aun velados  (+%d tecnicas)" % undiscovered
			t1.add_theme_font_size_override("font_size", 12)
			t1.add_theme_color_override("font_color", UiTheme.COL_TEXT_GOLD)
			tv.add_child(t1)
			var t2: Label = Label.new()
			t2.text = "Alcanza los rangos 25, 50 y 75 en las sendas de combate para despertar nuevas tecnicas y forjar tu estilo."
			t2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			t2.add_theme_font_size_override("font_size", 11)
			t2.add_theme_color_override("font_color", UiTheme.COL_TEXT_MUTED)
			tv.add_child(t2)
			abilities_list.add_child(teaser)


func _add_discipline_section(title: String, ids: Array[String], prog: Skills) -> void:
	var sec_lbl: Label = Label.new()
	sec_lbl.text = title
	sec_lbl.add_theme_font_size_override("font_size", 10)
	sec_lbl.add_theme_color_override("font_color", UiTheme.COL_GOLD)
	disciplines_list.add_child(sec_lbl)

	for skill_id: String in ids:
		var pts: float = prog.get_points(skill_id) if prog != null else 0.0
		var display: String = str(Skills.NAMES.get(skill_id, skill_id.capitalize()))
		var has_disc: bool = DISCOVERY_DISCIPLINES.has(skill_id)

		var next_milestone: float = -1.0
		for m: float in DISCOVERY_MILESTONES:
			if pts < m:
				next_milestone = m
				break
		var near_milestone: bool = has_disc and next_milestone > 0.0 and (next_milestone - pts) <= 6.0

		var card: PanelContainer = PanelContainer.new()
		var border_col: Color = UiTheme.COL_GOLD_BRIGHT if near_milestone else Color(0.42, 0.34, 0.22, 0.78)
		card.add_theme_stylebox_override("panel", UiTheme.make_recessed_box(border_col, 6, 12, 10))
		disciplines_list.add_child(card)

		var vb: VBoxContainer = VBoxContainer.new()
		vb.add_theme_constant_override("separation", 5)
		card.add_child(vb)

		var top_r: HBoxContainer = HBoxContainer.new()
		vb.add_child(top_r)

		var name_l: Label = Label.new()
		name_l.text = display
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_l.add_theme_font_size_override("font_size", 12)
		name_l.add_theme_color_override("font_color", UiTheme.COL_TEXT_IVORY)
		top_r.add_child(name_l)

		var val_l: Label = Label.new()
		val_l.text = "%.1f / %.0f" % [pts, Skills.SKILL_CAP]
		val_l.add_theme_font_size_override("font_size", 11)
		val_l.add_theme_color_override("font_color", UiTheme.COL_GOLD_BRIGHT if near_milestone else UiTheme.COL_TEXT_GOLD)
		top_r.add_child(val_l)

		var bar: ProgressBar = ProgressBar.new()
		bar.custom_minimum_size = Vector2(0.0, 10.0)
		bar.max_value = Skills.SKILL_CAP
		bar.value = pts
		bar.show_percentage = false
		var bar_col: Color = Color(0.84, 0.56, 0.20, 0.96) if has_disc else Color(0.24, 0.66, 0.44, 0.96)
		UiTheme.style_bar(bar, bar_col, 2)
		vb.add_child(bar)

		if has_disc:
			var hint: Label = Label.new()
			hint.add_theme_font_size_override("font_size", 10)
			if next_milestone > 0.0:
				var rem: float = next_milestone - pts
				hint.text = "Siguiente revelacion de poder en %.1f pts (Rango %.0f)" % [rem, next_milestone]
				hint.add_theme_color_override("font_color", UiTheme.COL_GOLD_BRIGHT if near_milestone else UiTheme.COL_TEXT_MUTED)
			else:
				hint.text = "Todas las revelaciones de esta senda dominadas"
				hint.add_theme_color_override("font_color", COL_EMERALD)
			vb.add_child(hint)


func _make_ability_card(skill_id: String, p: Node) -> PanelContainer:
	var def: Dictionary = SkillDB.get_skill(skill_id)
	var sname: String = str(def.get("name", skill_id))
	var cd: float = float(def.get("cooldown", 0.0))
	var mp: float = float(def.get("mana_cost", 0.0))
	var st: float = float(def.get("stamina_cost", 0.0))
	var kit_key: String = SkillDB.kit_of(skill_id)
	var school_lbl: String = str(KIT_TAG_LABELS.get(kit_key, kit_key.capitalize()))

	var bound_slot: int = int(p.call("slot_of_ability", skill_id)) if p.has_method("slot_of_ability") else -1
	var is_assigning_this: bool = skill_bar != null and skill_bar.is_assigning() and skill_bar.assigning_skill_id() == skill_id

	var card: PanelContainer = PanelContainer.new()
	var bcol: Color = UiTheme.COL_GOLD_BRIGHT if is_assigning_this else (Color(0.46, 0.68, 0.44, 0.85) if bound_slot >= 0 else UiTheme.COL_BRONZE)
	card.add_theme_stylebox_override("panel", UiTheme.make_recessed_box(bcol, 6, 12, 10))

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)

	# Framed real skill icon
	var icon_box: PanelContainer = PanelContainer.new()
	icon_box.custom_minimum_size = Vector2(46.0, 46.0)
	icon_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_box.add_theme_stylebox_override("panel", UiTheme.make_recessed_box(UiTheme.COL_GOLD, 5, 3, 3))
	row.add_child(icon_box)

	var icon_rect: TextureRect = TextureRect.new()
	icon_rect.texture = SkillIcons.get_icon(skill_id)
	icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon_rect.custom_minimum_size = Vector2(38.0, 38.0)
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_box.add_child(icon_rect)

	# Name + school + stats
	var info: VBoxContainer = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_theme_constant_override("separation", 2)
	row.add_child(info)

	var title_r: HBoxContainer = HBoxContainer.new()
	title_r.add_theme_constant_override("separation", 6)
	info.add_child(title_r)

	var nl: Label = Label.new()
	nl.text = sname
	nl.add_theme_font_size_override("font_size", 13)
	nl.add_theme_color_override("font_color", UiTheme.COL_GOLD_BRIGHT)
	title_r.add_child(nl)

	var sl: Label = Label.new()
	sl.text = "•  %s" % school_lbl
	sl.add_theme_font_size_override("font_size", 10)
	sl.add_theme_color_override("font_color", UiTheme.COL_TEXT_MUTED)
	title_r.add_child(sl)

	var cost_txt: String = "Sin costo"
	if mp > 0.0:
		cost_txt = "%d Mana" % int(round(mp))
	elif st > 0.0:
		cost_txt = "%d Energia" % int(round(st))
	var stats_l: Label = Label.new()
	stats_l.text = "CD %.1fs  •  %s" % [cd, cost_txt]
	stats_l.add_theme_font_size_override("font_size", 10)
	stats_l.add_theme_color_override("font_color", Color(0.82, 0.86, 0.90, 0.92))
	info.add_child(stats_l)

	var bind_l: Label = Label.new()
	bind_l.add_theme_font_size_override("font_size", 10)
	if bound_slot >= 0:
		bind_l.text = "En barra: [%s]" % SkillBar.label_for_slot(bound_slot)
		bind_l.add_theme_color_override("font_color", COL_EMERALD)
	else:
		bind_l.text = "Sin asignar en barra"
		bind_l.add_theme_color_override("font_color", Color(0.62, 0.60, 0.56, 0.85))
	info.add_child(bind_l)

	# Action buttons (Asignar / Quitar)
	var btn_col: VBoxContainer = VBoxContainer.new()
	btn_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn_col.add_theme_constant_override("separation", 4)
	row.add_child(btn_col)

	var assign_btn: Button = Button.new()
	assign_btn.custom_minimum_size = Vector2(82.0, 26.0)
	assign_btn.add_theme_font_size_override("font_size", 10)
	assign_btn.text = "Eligiendo..." if is_assigning_this else ("Mover" if bound_slot >= 0 else "Asignar")
	if is_assigning_this:
		UiTheme.style_chip_button(assign_btn, true)
	else:
		UiTheme.style_primary_button(assign_btn)
	assign_btn.pressed.connect(_on_assign_ability_pressed.bind(skill_id))
	btn_col.add_child(assign_btn)

	if bound_slot >= 0:
		var unbind_btn: Button = Button.new()
		unbind_btn.custom_minimum_size = Vector2(82.0, 22.0)
		unbind_btn.add_theme_font_size_override("font_size", 9)
		unbind_btn.text = "Quitar"
		UiTheme.style_micro_button(unbind_btn, false)
		unbind_btn.pressed.connect(_on_unassign_slot_pressed.bind(bound_slot))
		btn_col.add_child(unbind_btn)

	return card


func _on_assign_ability_pressed(skill_id: String) -> void:
	if skill_bar == null:
		return
	if skill_bar.is_assigning() and skill_bar.assigning_skill_id() == skill_id:
		skill_bar.cancel_assign_skill()
	else:
		skill_bar.begin_assign_skill(skill_id)


func _on_unassign_slot_pressed(slot_idx: int) -> void:
	var p: Node = _get_player()
	if p != null and p.has_method("clear_action_slot"):
		p.call("clear_action_slot", slot_idx)
		_refresh_skillbook()


# ==============================================================================
# STATS SIGNAL
# ==============================================================================

func _on_stats(
	hp: float,
	max_hp: float,
	stamina: float,
	max_stamina: float,
	mana: float,
	max_mana: float,
	defend_style: String,
	defense_msg: String,
	primary_skill_name: String,
	primary_skill_points: float,
	total_skill_points: float,
	gold: int,
	level: int = 1,
	level_progress: Vector2 = Vector2.ZERO
) -> void:
	hp_bar.max_value = maxf(1.0, max_hp)
	hp_bar.value = hp
	_hp_ratio = clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
	stamina_bar.max_value = maxf(1.0, max_stamina)
	stamina_bar.value = stamina
	if mana_bar:
		mana_bar.max_value = maxf(1.0, max_mana)
		mana_bar.value = mana
	# The XP bar is the character level's progress (LevelDB); full at the cap.
	var at_cap := level_progress.y <= 0.0
	if xp_bar:
		xp_bar.max_value = 1.0 if at_cap else level_progress.y
		xp_bar.value = 1.0 if at_cap else level_progress.x
		xp_bar.tooltip_text = "%s %.1f / %.0f   •   Total %.0f / %.0f" % [
			primary_skill_name, primary_skill_points, Skills.SKILL_CAP,
			total_skill_points, Skills.TOTAL_CAP]

	if hp_text:
		hp_text.text = "%.0f / %.0f" % [hp, max_hp]
	if mana_text:
		mana_text.text = "%.0f / %.0f" % [mana, max_mana]
	if stamina_text:
		stamina_text.text = "%.0f / %.0f" % [stamina, max_stamina]
	if gold_label:
		gold_label.text = str(gold)

	if level_text:
		if at_cap:
			level_text.text = "Nivel %d (máx.)" % level
		else:
			level_text.text = "Nivel %d  %.0f/%.0f XP" % [level, level_progress.x, level_progress.y]

	if style_text:
		var p: Node = _get_player()
		var kit_name: String = "Aventurero"
		var weapon_lbl: String = ""
		if p != null and "kit" in p:
			var k_idx: int = int(p.get("kit"))
			match k_idx:
				0:
					kit_name = "Guerrero"
				1:
					kit_name = "Mago"
				2:
					kit_name = "Arquero"
		if p != null and "equipped" in p:
			var eq_d: Dictionary = p.get("equipped") as Dictionary
			var wid: String = str(eq_d.get("weapon", ""))
			if wid != "":
				weapon_lbl = ItemDB.display_name(wid)
		var base_lbl: String = ("%s  •  %s" % [kit_name, weapon_lbl]) if weapon_lbl != "" else kit_name
		if defense_msg != "":
			style_text.text = "%s  •  %s" % [kit_name, defense_msg]
			style_text.add_theme_color_override("font_color", UiTheme.COL_GOLD_BRIGHT)
		else:
			style_text.text = base_lbl
			style_text.add_theme_color_override("font_color", Color(0.76, 0.72, 0.62, 0.95))
	if _inv_open:
		_refresh_combat_stats()
	if _skillbook_open:
		_refresh_skillbook()
