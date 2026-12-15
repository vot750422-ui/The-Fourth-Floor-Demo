class_name SessionInputRouter
extends RefCounted
## Owns the session input context (EXPLORE/DIALOGUE/MODAL/SCRIPTED/TRANSITION).
## Tracks which context is active plus the movement flags to restore when the
## UI layer releases control. Pure state: no signals, no tree queries.

enum InputContext { EXPLORE, DIALOGUE, MODAL, SCRIPTED, TRANSITION }

var context: InputContext = InputContext.EXPLORE
## Movement flag captured before the UI took over; restored on release.
var movement_before_ui: bool = true
## Context captured when a transition started; restored once it settles.
var context_before_transition: InputContext = InputContext.EXPLORE
## Movement flag captured when a transition started.
var movement_before_transition: bool = true
## Set once the session asked the title host to shut down.
var exiting: bool = false


func enter_ui(next_context: InputContext, movement_enabled: bool) -> void:
	movement_before_ui = movement_enabled
	context = next_context


func enter_transition(movement_enabled: bool) -> void:
	context_before_transition = context
	movement_before_transition = movement_enabled
	context = InputContext.TRANSITION


func exit_transition() -> void:
	context = context_before_transition


func exit_to_explore() -> void:
	context = InputContext.EXPLORE


func is_explore() -> bool:
	return context == InputContext.EXPLORE


func is_dialogue() -> bool:
	return context == InputContext.DIALOGUE


func is_modal() -> bool:
	return context == InputContext.MODAL


func is_scripted() -> bool:
	return context == InputContext.SCRIPTED


func is_transition() -> bool:
	return context == InputContext.TRANSITION


func blocks_world_input() -> bool:
	return context in [InputContext.SCRIPTED, InputContext.TRANSITION]


func reset() -> void:
	context = InputContext.EXPLORE
	movement_before_ui = true
	context_before_transition = InputContext.EXPLORE
	movement_before_transition = true
	exiting = false
