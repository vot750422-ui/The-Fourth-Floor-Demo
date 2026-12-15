class_name NpcChatProfile
extends Resource
## Reusable NPC banter profile containing ordered entries and neutral short fallback lines.

@export var npc_id: StringName = &""
@export var display_name: String = ""
@export var scene_id: StringName = &"store"
@export var voice_id: StringName = &"staff"
@export var entries: Array[NpcChatEntry] = []
@export var fallback_lines: Array[DialogueLine] = []
