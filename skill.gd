extends Control

const SKILLS_PATH := "res://data/skills_min.json"

var skills: Dictionary = {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(SKILLS_PATH))
	skills = parsed if typeof(parsed) == TYPE_DICTIONARY else {}

	var bg := TextureRect.new()
	bg.texture = load("res://assets/login_bg.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.55)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		margin.add_theme_constant_override(side, 32)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	margin.add_child(root)

	var header := HBoxContainer.new()
	root.add_child(header)
	var back := Button.new()
	back.text = "< Kembali"
	back.custom_minimum_size = Vector2(160, 46)
	back.pressed.connect(_on_back)
	header.add_child(back)
	var title := Label.new()
	title.text = "  Skill"
	title.add_theme_font_size_override("font_size", 28)
	header.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)

	var inv: Dictionary = Session.char_data.get("character_inventory", {})
	_fill(list, str(inv.get("char_skills", "")))

func _fill(list: VBoxContainer, raw: String) -> void:
	if raw.strip_edges() == "":
		var empty := Label.new()
		empty.text = "Belum punya skill."
		empty.add_theme_font_size_override("font_size", 18)
		list.add_child(empty)
		return

	var rows: Array = []
	for part in raw.split(",", false):
		var id := part.split(":")[0].strip_edges()
		if id == "":
			continue
		var info: Dictionary = skills.get(id, {})
		rows.append({"id": id, "name": str(info.get("n", id)), "desc": str(info.get("d", ""))})
	rows.sort_custom(func(a, b): return a["name"] < b["name"])

	for r in rows:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		list.add_child(row)

		var l := Label.new()
		l.custom_minimum_size = Vector2(380, 0)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.text = "%s   (%s)" % [r["name"], r["id"]]
		l.add_theme_font_size_override("font_size", 18)
		row.add_child(l)

		var d := Label.new()
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d.text = r["desc"]
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.add_theme_font_size_override("font_size", 14)
		d.modulate = Color(0.8, 0.8, 0.8)
		row.add_child(d)

func _on_back() -> void:
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
