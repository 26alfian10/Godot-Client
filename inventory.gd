extends Control

const ITEMS_PATH := "res://data/items_min.json"
const CATS := [
	["Senjata", "char_weapons", true],
	["Back Item", "char_back_items", true],
	["Aksesori", "char_accessories", true],
	["Set", "char_sets", true],
	["Hair", "char_hairs", false],
	["Material", "char_materials", true],
	["Item", "char_items", true],
	["Essential", "char_essentials", true],
]

var items: Dictionary = {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(ITEMS_PATH))
	items = parsed if typeof(parsed) == TYPE_DICTIONARY else {}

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
	title.text = "  Inventory"
	title.add_theme_font_size_override("font_size", 28)
	header.add_child(title)

	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(tabs)

	var inv: Dictionary = Session.char_data.get("character_inventory", {})
	for cat in CATS:
		var page := ScrollContainer.new()
		page.name = cat[0]
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(page)
		var list := VBoxContainer.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_theme_constant_override("separation", 6)
		page.add_child(list)
		_fill(list, str(inv.get(cat[1], "")), cat[2])

func _fill(list: VBoxContainer, raw: String, show_qty: bool) -> void:
	if raw.strip_edges() == "":
		var empty := Label.new()
		empty.text = "Kosong"
		empty.add_theme_font_size_override("font_size", 18)
		list.add_child(empty)
		return

	var rows: Array = []
	for part in raw.split(",", false):
		var bits := part.split(":")
		var id := bits[0].strip_edges()
		var qty := int(bits[1]) if (show_qty and bits.size() > 1) else 1
		var info: Dictionary = items.get(id, {})
		rows.append({"id": id, "name": str(info.get("n", id)), "qty": qty, "desc": str(info.get("d", ""))})
	rows.sort_custom(func(a, b): return a["name"] < b["name"])

	for r in rows:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		list.add_child(row)

		var l := Label.new()
		l.custom_minimum_size = Vector2(380, 0)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if show_qty:
			l.text = "%s   x%d   (%s)" % [r["name"], r["qty"], r["id"]]
		else:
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
