class_name PauseMenu
extends CanvasLayer
## Diegetic receipt/OLED pause overlay with keyboard & mouse navigation.

signal title_requested
signal backlog_requested

@export var focus_style: StyleBox
@export var receipt_panel_style: StyleBox
@export var settings_panel_style: StyleBox

@onready var _root: Control = $RootControl
@onready var _panel: PanelContainer = $RootControl/Center/Panel
@onready var _menu: VBoxContainer = $RootControl/Center/Panel/Margin/Pages/Menu
@onready var _settings: SettingsPanel = $RootControl/Center/Panel/Margin/Pages/Settings
@onready var _confirm: VBoxContainer = $RootControl/Center/Panel/Margin/Pages/Confirm
@onready var _resume_btn: Button = $RootControl/Center/Panel/Margin/Pages/Menu/Resume
@onready var _backlog_btn: Button = $RootControl/Center/Panel/Margin/Pages/Menu/Backlog
@onready var _settings_btn: Button = $RootControl/Center/Panel/Margin/Pages/Menu/Settings
@onready var _title_btn: Button = $RootControl/Center/Panel/Margin/Pages/Menu/Title
@onready var _cancel_btn: Button = $RootControl/Center/Panel/Margin/Pages/Confirm/Cancel
@onready var _accept_btn: Button = $RootControl/Center/Panel/Margin/Pages/Confirm/Accept


func _ready() -> void:
	_root.hide()
	_resume_btn.pressed.connect(resume_game)
	_backlog_btn.pressed.connect(_on_backlog_pressed)
	_settings_btn.pressed.connect(_show_settings)
	_title_btn.pressed.connect(_show_confirm)
	_settings.back_requested.connect(_show_menu)
	_cancel_btn.pressed.connect(_show_menu)
	_accept_btn.pressed.connect(_on_title_confirmed)
	for btn: Button in [_resume_btn, _backlog_btn, _settings_btn, _title_btn, _accept_btn]:
		if focus_style != null:
			btn.add_theme_stylebox_override("focus", focus_style)
		btn.mouse_entered.connect(_play_hover)
		btn.focus_entered.connect(_play_hover)
		btn.pressed.connect(_play_select)
	if focus_style != null:
		_cancel_btn.add_theme_stylebox_override("focus", focus_style)
	_cancel_btn.mouse_entered.connect(_play_hover)
	_cancel_btn.focus_entered.connect(_play_hover)
	_cancel_btn.pressed.connect(_play_cancel)


func _input(event: InputEvent) -> void:
	var dt_node: Node = get_node_or_null("/root/DevTools")
	if dt_node != null and bool(dt_node.call("is_capturing_keyboard")):
		return
	if not event.is_action_pressed("pause") or event.is_echo():
		return
	if not _root.visible and (
			get_tree().get_nodes_in_group("diegetic_phone_open").size() > 0
			or get_tree().get_nodes_in_group("optional_npc_banter").size() > 0
			or get_tree().get_nodes_in_group("backlog_open").size() > 0
			or get_tree().get_nodes_in_group("noodle_picker_open").size() > 0
	):
		return
	if _root.visible and get_tree().get_nodes_in_group("backlog_open").size() > 0:
		return
	get_viewport().set_input_as_handled()
	if not _root.visible:
		open_pause()
	elif not _menu.visible:
		_play_cancel()
		_show_menu()
	else:
		_play_cancel()
		resume_game()


func open_pause() -> void:
	if _root.visible:
		return
	_root.show()
	_show_menu()
	get_tree().paused = true


func resume_game() -> void:
	_root.hide()
	get_tree().paused = false


func shutdown() -> void:
	_root.hide()
	set_process_input(false)
	process_mode = Node.PROCESS_MODE_DISABLED


func _show_menu() -> void:
	if is_instance_valid(_panel):
		_panel.custom_minimum_size = Vector2(248.0, 0.0)
		if receipt_panel_style != null:
			_panel.add_theme_stylebox_override("panel", receipt_panel_style)
	_menu.show()
	_settings.hide()
	_confirm.hide()
	_resume_btn.grab_focus()


func _show_settings() -> void:
	if is_instance_valid(_panel):
		_panel.custom_minimum_size = Vector2(344.0, 0.0)
		if settings_panel_style != null:
			_panel.add_theme_stylebox_override("panel", settings_panel_style)
	_menu.hide()
	_settings.show()
	_confirm.hide()
	_settings.open_settings()


func _show_confirm() -> void:
	if is_instance_valid(_panel):
		_panel.custom_minimum_size = Vector2(248.0, 0.0)
		if receipt_panel_style != null:
			_panel.add_theme_stylebox_override("panel", receipt_panel_style)
	_menu.hide()
	_settings.hide()
	_confirm.show()
	_cancel_btn.grab_focus()


func _on_backlog_pressed() -> void:
	backlog_requested.emit()


func restore_menu_focus() -> void:
	if _root.visible and _menu.visible:
		_backlog_btn.grab_focus()


func _on_title_confirmed() -> void:
	title_requested.emit()


func _play_hover() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.call("play_ui_hover")


func _play_select() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.call("play_ui_select")


func _play_cancel() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.call("play_ui_cancel" if sm.has_method("play_ui_cancel") else "play_ui_select")
