class_name DialogueLine
extends Resource
## Authored content only. Playback state belongs to DialogueBox.

enum LineType { SPOKEN, THOUGHT, NOTICE, NARRATION }

@export var line_id: StringName = &""
@export var speaker: String = ""
@export var speaker_id: StringName = &""
@export_multiline var text: String = ""
@export var line_type: LineType = LineType.SPOKEN
@export var silent_typewriter: bool = false
@export var pause_before: float = 0.0
@export var speed_mult: float = 1.0
@export var shake_intensity: float = 0.0
@export var hold_extra: float = 0.0
