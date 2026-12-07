extends Control

const CLASS_NAMES := {
	"skill_4001": "Sensor Class",
}
const SENJUTSU_NAMES := {
	"toad": "Toad Sage",
}

var status: Label
var info_class: Label
var info_senjutsu: Label
var info_rank: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var c: Dictionary = Session.selected
	print("character_data keys: ", Session.char_data.get("character_data", {}).keys())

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
	root.add_theme_constant_override("separation", 16)
	margin.add_child(root)

	var header := HBoxContainer.new()
	root.add_child(header)
	var logo := TextureRect.new()
	logo.texture = load("res://assets/logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(260, 70)
	header.add_child(logo)
	var sp1 := Control.new()
	sp1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(sp1)
	var character_data: Dictionary = Session.char_data.get("character_data", {})
	header.add_child(_stat_label("GOLD", _fmt(character_data.get("character_gold", c.get("character_gold", 0)))))
	header.add_child(_stat_label("TP", _fmt(character_data.get("character_tp", c.get("character_tp", 0)))))
	header.add_child(_stat_label("SS", _fmt(character_data.get("character_ss", c.get("character_ss", 0)))))
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 20)
	root.add_child(body)

	var nav := VBoxContainer.new()
	nav.custom_minimum_size = Vector2(240, 0)
	nav.add_theme_constant_override("separation", 10)
	body.add_child(nav)
	for item in ["Inventory", "Shop", "Skill", "Senjutsu", "Talent"]:
		var b := Button.new()
		b.text = item
		b.custom_minimum_size = Vector2(0, 52)
		b.pressed.connect(_on_nav.bind(item))
		nav.add_child(b)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(spacer)

	var info := PanelContainer.new()
	info.custom_minimum_size = Vector2(320, 0)
	body.add_child(info)
	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 12)
	info.add_child(iv)

	var name_label := Label.new()
	name_label.text = "%s  Lv %d" % [_s(c.get("character_name")), int(c.get("character_level", 0))]
	name_label.add_theme_font_size_override("font_size", 26)
	iv.add_child(name_label)

	var id_label := Label.new()
	id_label.text = "ID %d" % int(c.get("char_id", 0))
	iv.add_child(id_label)

	info_rank = Label.new()
	iv.add_child(info_rank)
	info_class = Label.new()
	iv.add_child(info_class)
	info_senjutsu = Label.new()
	iv.add_child(info_senjutsu)
	_refresh_info()

	var change := Button.new()
	change.text = "Ganti Karakter"
	change.custom_minimum_size = Vector2(0, 48)
	change.pressed.connect(_on_change)
	iv.add_child(change)

	var battle := Button.new()
	battle.text = "Mulai Battle"
	battle.custom_minimum_size = Vector2(0, 52)
	battle.pressed.connect(_placeholder.bind("Battle"))
	iv.add_child(battle)

	status = Label.new()
	root.add_child(status)

func _refresh_info() -> void:
	var rank_v = _pick(["character_rank", "rank"])
	info_rank.text = "Rank: %s" % ("-" if rank_v == null else str(int(rank_v)))

	var class_v = _pick(["character_class", "class"])
	var class_key := "-" if class_v == null else str(class_v)
	info_class.text = "Class: %s" % CLASS_NAMES.get(class_key, class_key)

	var sen_v = _pick(["character_senjutsu", "senjutsu_type"])
	var sen_key := "-" if sen_v == null else str(sen_v)
	info_senjutsu.text = "Senjutsu: %s" % SENJUTSU_NAMES.get(sen_key, sen_key)

# Ambil nilai pertama yang ada, cari di data karakter lengkap dulu, lalu di data ringkas.
# Cari nilai di character_data dulu, lalu di level atas char_data, lalu di data ringkas.
func _pick(keys: Array) -> Variant:
	var cd: Dictionary = Session.char_data.get("character_data", {})
	for k in keys:
		if cd.has(k) and cd[k] != null:
			return cd[k]
		if Session.char_data.has(k) and Session.char_data[k] != null:
			return Session.char_data[k]
		if Session.selected.has(k) and Session.selected[k] != null:
			return Session.selected[k]
	return null

func _stat_label(key: String, value: String) -> Label:
	var l := Label.new()
	l.text = "%s  %s" % [key, value]
	l.add_theme_font_size_override("font_size", 16)
	return l

func _placeholder(item: String) -> void:
	status.text = "%s belum dibuat." % item

func _on_nav(item: String) -> void:
	if item == "Senjutsu":
		get_tree().change_scene_to_file("res://scenes/Senjutsu.tscn")
	elif item == "Inventory":
		get_tree().change_scene_to_file("res://scenes/Inventory.tscn")
	elif item == "Skill":
		get_tree().change_scene_to_file("res://scenes/Skill.tscn")
	elif item == "Talent":
		get_tree().change_scene_to_file("res://scenes/Talent.tscn")
	else:
		_placeholder(item)

func _on_change() -> void:
	get_tree().change_scene_to_file("res://scenes/CharacterSelect.tscn")

func _s(v) -> String:
	return "-" if v == null else str(v)

func _fmt(v) -> String:
	var s := str(int(v) if v != null else 0)
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "." + out
	return out
