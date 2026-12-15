class_name NpcChatEntry
extends Resource
## Reusable state-conditional dialogue entry for store and future-chapter NPCs.

@export var entry_id: StringName = &""
@export var npc_id: StringName = &""
@export var scene_id: StringName = &"store"
@export var min_noodle_state: int = 0
@export var max_noodle_state: int = 99
@export var required_held_item: StringName = &""
@export var required_flavor: StringName = &""
@export var required_action_tag: StringName = &""
@export var talk_count_min: int = 0
@export var talk_count_max: int = 99
@export var lines: Array[DialogueLine] = []
@export var choice_a_label: String = ""
@export var choice_a_lines: Array[DialogueLine] = []
@export var choice_b_label: String = ""
@export var choice_b_lines: Array[DialogueLine] = []
@export var unlock_phone_note: String = ""
@export var allow_silent_anomaly: bool = false
