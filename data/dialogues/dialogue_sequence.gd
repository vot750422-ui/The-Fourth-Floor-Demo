class_name DialogueSequence
extends Resource
## Ordered, reusable dialogue content. Never stores a current line or completion flag.

enum PlaybackMode { INTERACTIVE, CINEMATIC, AMBIENT }

@export var dialogue_id: StringName = &""
@export var playback_mode: PlaybackMode = PlaybackMode.INTERACTIVE
@export var lines: Array[DialogueLine] = []


func get_validation_error() -> String:
	if dialogue_id.is_empty():
		return "DialogueSequence cần dialogue_id."
	if lines.is_empty():
		return "DialogueSequence %s không có dòng thoại." % dialogue_id
	var seen_ids: Array[StringName] = []
	for line: DialogueLine in lines:
		if line == null:
			return "DialogueSequence %s có dòng null." % dialogue_id
		if line.line_id.is_empty() or line.line_id in seen_ids:
			return "DialogueSequence %s có line_id rỗng hoặc trùng." % dialogue_id
		if line.text.strip_edges().is_empty():
			return "DialogueLine %s thiếu nội dung." % line.line_id
		if line.line_type not in [DialogueLine.LineType.NOTICE, DialogueLine.LineType.NARRATION] and line.speaker.strip_edges().is_empty():
			return "DialogueLine %s thiếu người nói." % line.line_id
		if line.line_type < DialogueLine.LineType.SPOKEN:
			return "DialogueLine %s có loại dòng không hợp lệ." % line.line_id
		if line.line_type > DialogueLine.LineType.NARRATION:
			return "DialogueLine %s có loại dòng không hợp lệ." % line.line_id
		seen_ids.append(line.line_id)
	return ""
