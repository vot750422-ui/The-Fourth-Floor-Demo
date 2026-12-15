class_name PrototypeDisplay
extends RefCounted
## Window sizing only. Canvas logic remains 640x360 with integer viewport stretching.


static func fit_window_to_screen(window: Window) -> void:
	if DisplayServer.get_name() == "headless" or Engine.is_embedded_in_editor():
		return
	# Starting maximized makes Godot launch a native game window (no Game bar).
	# Normalize it to a fitted window before the user chooses a display mode.
	if window.mode == Window.MODE_MAXIMIZED:
		window.mode = Window.MODE_WINDOWED
	if window.mode != Window.MODE_WINDOWED:
		return
	var screen: int = DisplayServer.window_get_current_screen(window.get_window_id())
	var usable: Rect2i = DisplayServer.screen_get_usable_rect(screen)
	var available: Vector2i = usable.size - Vector2i(32, 64)
	if window.size.x <= available.x and window.size.y <= available.y:
		return
	var factor: int = clampi(floori(minf(available.x / 640.0, available.y / 360.0)), 1, 3)
	window.size = Vector2i(640, 360) * factor
	window.position = usable.position + (usable.size - window.size) / 2


static func set_fullscreen(window: Window, enabled: bool) -> void:
	if Engine.is_embedded_in_editor() or DisplayServer.get_name() == "headless":
		return
	if enabled:
		window.mode = Window.MODE_FULLSCREEN
		return
	var screen: int = DisplayServer.window_get_current_screen(window.get_window_id())
	var usable: Rect2i = DisplayServer.screen_get_usable_rect(screen)
	var available: Vector2i = usable.size - Vector2i(32, 64)
	var factor: int = clampi(floori(minf(available.x / 640.0, available.y / 360.0)), 1, 3)
	# Choose the final fitted size directly, leaving room for window decorations.
	window.mode = Window.MODE_WINDOWED
	window.size = Vector2i(640, 360) * factor
	window.position = usable.position + (usable.size - window.size) / 2
