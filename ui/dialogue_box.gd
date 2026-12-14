extends Control
## Bottom-of-screen dialogue box with speaker name and typewriter text.
## Driven by the Dialogue autoload; advancing is handled there.

const SPEAKER_COLORS := {
	"Gabriel": Color(1.0, 0.62, 0.32),
	"Aeryn": Color(0.55, 0.92, 0.75),
	"Will": Color(0.7, 0.8, 0.95),
	"Elira": Color(0.55, 0.75, 1.0),
	"???": Color(1.0, 0.55, 0.25),
}

var speaker_label: Label
var text_label: RichTextLabel
var hint_label: Label
var _typing: bool = false
var _shown: float = 0.0
var chars_per_sec: float = 55.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 0.0
	anchor_right = 1.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = 60
	offset_right = -60
	offset_top = -200
	offset_bottom = -22
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.04, 0.06, 0.88)
	sb.border_color = Color(0.78, 0.56, 0.3, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(panel)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(v)
	speaker_label = Label.new()
	speaker_label.add_theme_font_size_override("font_size", 20)
	v.add_child(speaker_label)
	text_label = RichTextLabel.new()
	text_label.bbcode_enabled = true
	text_label.scroll_active = false
	text_label.fit_content = true
	text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_label.add_theme_font_size_override("normal_font_size", 19)
	text_label.add_theme_font_size_override("italics_font_size", 19)
	v.add_child(text_label)
	hint_label = Label.new()
	hint_label.text = "tap / click / F  >"
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint_label.add_theme_font_size_override("font_size", 13)
	hint_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.45))
	v.add_child(hint_label)
	visible = false


func show_line(line: Dictionary) -> void:
	visible = true
	var kind := str(line.get("kind", "say"))
	var speaker := str(line.get("speaker", ""))
	var text := str(line.get("text", ""))
	var col: Color = SPEAKER_COLORS.get(speaker, Color(0.95, 0.85, 0.65))
	speaker_label.add_theme_color_override("font_color", col)
	match kind:
		"thought":
			speaker_label.text = (speaker + " (thinking)") if speaker != "" else ""
			text_label.text = "[i][color=#cfe0ff]" + text + "[/color][/i]"
		"whisper":
			speaker_label.text = "A whisper"
			text_label.text = "[i][color=#ffa060]" + text + "[/color][/i]"
		"narration":
			speaker_label.text = ""
			text_label.text = "[color=#d9d2c3]" + text + "[/color]"
		_:
			speaker_label.text = speaker
			text_label.text = text
	_shown = 0.0
	_typing = true
	text_label.visible_characters = 0


func _process(delta: float) -> void:
	if not _typing:
		return
	_shown += delta * chars_per_sec
	var total := text_label.get_total_character_count()
	if _shown >= total:
		skip_typing()
	else:
		text_label.visible_characters = int(_shown)


func is_typing() -> bool:
	return _typing


func skip_typing() -> void:
	_typing = false
	text_label.visible_characters = -1


func hide_box() -> void:
	_typing = false
	visible = false
