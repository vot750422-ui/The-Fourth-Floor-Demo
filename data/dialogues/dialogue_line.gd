class_name DialogueLine
extends Resource
## Authored content only. Playback state belongs to DialogueBox.

enum LineType { SPOKEN, THOUGHT, NOTICE }

@export var line_id: StringName = &""
@export var speaker: String = ""
@export var speaker_id: StringName = &""
@export_multiline var text: String = ""
@export var line_type: LineType = LineType.SPOKEN
@export var silent_typewriter: bool = false
