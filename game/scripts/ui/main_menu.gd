extends Control
## Entry point (project.godot run/main_scene).
##
## Splits cleanly between:
##   1) Production Mode ("JUGAR — Mis Personajes"): opens the 6-slot Character
##      Select & Character Creator screen (`character_select.tscn`).
##   2) Modo Test ("Modo Test (Nuevo)" / "Modo Test (Continuar)"): boots
##      directly into the sandbox zone using the legacy `user://savegame.json`.

const ZONE_SCENE := "res://scenes/world/praderas_del_alba.tscn"
const CHAR_SELECT_SCENE := "res://scenes/ui/character_select.tscn"

@onready var background: ColorRect = $Background
@onready var card: PanelContainer = $Center/Card
@onready var play_button: Button = $Center/Card/VBox/PlayButton
@onready var new_game_button: Button = $Center/Card/VBox/TestRow/NewGameButton
@onready var continue_button: Button = $Center/Card/VBox/TestRow/ContinueButton
@onready var quit_button: Button = $Center/Card/VBox/QuitButton
@onready var footer: Label = $Footer


func _ready() -> void:
	theme = UiTheme.get_theme()
	UiTheme.apply_menu_backdrop(background)
	card.add_theme_stylebox_override("panel", UiTheme.make_hd_window_box(34, 30, 42))
	OrnamentFrame.attach(card, OrnamentFrame.Style.WINDOW, Color(0.92, 0.22, 0.24, 1.0))
	UiTheme.style_primary_button(play_button)
	UiTheme.style_test_button(new_game_button)
	UiTheme.style_test_button(continue_button)

	continue_button.disabled = not SaveSystem.has_test_save()

	# Reflect current character count in the footer.
	var occupied := 0
	for slot_info: Dictionary in SaveSystem.list_character_slots():
		if bool(slot_info.get("occupied", false)):
			occupied += 1
	footer.text = "v0.3 Pre-Alfa  •  Praderas del Alba  •  %d/%d personajes creados (%d slots bloqueados)" % [
		occupied, SaveSystem.UNLOCKED_SLOTS, SaveSystem.TOTAL_SLOTS - SaveSystem.UNLOCKED_SLOTS
	]

	play_button.pressed.connect(_on_play_pressed)
	new_game_button.pressed.connect(_on_test_new_pressed)
	continue_button.pressed.connect(_on_test_continue_pressed)
	quit_button.pressed.connect(_on_quit_pressed)


func _on_play_pressed() -> void:
	get_tree().change_scene_to_file(CHAR_SELECT_SCENE)


func _on_test_new_pressed() -> void:
	SaveSystem.enter_test_mode(false)
	get_tree().change_scene_to_file(ZONE_SCENE)


func _on_test_continue_pressed() -> void:
	SaveSystem.enter_test_mode(true)
	get_tree().change_scene_to_file(ZONE_SCENE)


func _on_quit_pressed() -> void:
	get_tree().quit()
